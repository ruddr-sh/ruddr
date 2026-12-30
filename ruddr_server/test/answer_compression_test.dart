import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

import 'agents/support/fake_terminals.dart';
import 'hc/support/fake_core.dart';
import 'hc/support/waits.dart' show until, untilDone;
import 'pairing/support/wifi_clients.dart';
import 'server_start_test.dart' show StartedServer;
import 'support/proxy_stand_in.dart';

/// A call's answer goes gzipped to a caller on another machine that takes
/// it so (S616), through the Wi-Fi listener and through Tailscale's proxy
/// in front of the API's port, as the streams go deflated (S526, S550): an
/// answer of more than a kilobyte, that isn't bytes. A call of this machine
/// itself, the desktop's or the agents' command's, gets it as it is.
void main() {
  group(
    'Given the compiled server with its Wi-Fi listener on a free port and an hc core, your app paired on its API, an agent it launched, whose state\'s block now holds 40 lines of notes, '
    'and a phone paired through the listener, tailscale serve in front of the API\'s port, and chat 7 holding an image of 3,000 bytes,',
    () {
      const imageId = '20261223T010000.000Z-shot.png';
      late StartedServer server;
      late ProxyStandIn tailnet;
      late String app;
      late String agent;
      late String phone;
      late String key;

      setUpAll(() async {
        final core = await FakeHcCore.start();
        addTearDown(core.stop);
        final terminals = FakeTerminals(core);
        terminals.onRun = (address) => terminals.status(address, 'idle');
        // No Codex: the server never runs this machine's for its models.
        final noCodex = await Directory.systemTemp.createTemp('no-codex.');
        addTearDown(() => noCodex.delete(recursive: true));
        server = await startWithWifi(
          environment: {
            'HC_SOCKET': core.socketPath,
            'RUDDR_CODEX': '${noCodex.path}/codex',
          },
          agents: {'claude'},
        );
        await until(
          () => core.connections > 0,
          what: 'the server to reach the hc core',
        );
        app = await server.appToken;
        final folder = await Directory.systemTemp.createTemp('work.');
        addTearDown(() => folder.delete(recursive: true));
        await onApi(
          server,
          app,
          (client) => client.agents.launch(
            LaunchRequest(kind: AgentKind.claude, cwd: folder.path),
          ),
        );
        agent =
            (core.calls.lastWhere((call) => call.$1 == 'terminal.run').$2['env']
                    as Map)['RUDDR_TOKEN']
                as String;
        await onApi(
          server,
          agent,
          (client) => client.state.setBlock(
            agent,
            'now',
            null,
            null,
            [
              'Landing round 2',
              for (var line = 1; line <= 40; line++)
                '- Note $line: the brakes of harbor\'s sled, checked once more.',
            ].join('\n'),
          ),
        );
        final qr = await onApi(server, app, (client) => client.pairing.code());
        key = qr.key!;
        phone = await onWifi(
          server,
          key,
          null,
          (client) => client.pairing.claim(DevicePlatform.android, qr.code),
        );
        tailnet = await ProxyStandIn.tailscaleServe(server.port);
        addTearDown(tailnet.close);
        final image = File('${server.images}/7/$imageId');
        await image.parent.create(recursive: true);
        await image.writeAsBytes(List.filled(3000, 0x61));
      });

      Uri api() => Uri.parse('http://127.0.0.1:${server.port}/');
      Uri wifi() => Uri.parse('https://127.0.0.1:${server.wifiPort}/');
      Uri tailscale() => Uri.parse('http://127.0.0.1:${tailnet.port}/');

      test(
        'when your app calls agents.descriptors on the API\'s port naming gzip in its Accept-Encoding, as dart:io\'s client does, '
        'then its answer comes as it is, more than a kilobyte of JSON.',
        () async {
          final answer = await callOnWire(
            api(),
            'agents',
            'descriptors',
            token: app,
            acceptEncoding: 'gzip',
          );

          expect(
            [answer.status, answer.encoding, answer.bytes.length > 1024],
            [200, null, true],
          );
        },
      );

      test(
        'when the agent\'s command calls state.show on the API\'s port naming gzip in its Accept-Encoding, as dart:io\'s client does, '
        'then its answer comes as it is, more than a kilobyte of JSON.',
        () async {
          final answer = await callOnWire(
            api(),
            'state',
            'show',
            arguments: {'token': agent},
            token: agent,
            acceptEncoding: 'gzip',
          );

          expect(
            [answer.status, answer.encoding, answer.bytes.length > 1024],
            [200, null, true],
          );
        },
      );

      test(
        'when the phone calls agents.descriptors through tailscale serve naming gzip in its Accept-Encoding, and your app on the API\'s port, '
        'then the phone\'s answer comes gzipped, inflating to your app\'s.',
        () async {
          final forwarded = await callOnWire(
            tailscale(),
            'agents',
            'descriptors',
            token: phone,
            acceptEncoding: 'gzip',
          );
          final local = await callOnWire(
            api(),
            'agents',
            'descriptors',
            token: app,
            acceptEncoding: 'gzip',
          );

          expect(
            [forwarded.encoding, utf8.decode(gzip.decode(forwarded.bytes))],
            ['gzip', utf8.decode(local.bytes)],
          );
        },
      );

      group(
        'when the phone calls agents.descriptors through the Wi-Fi listener, once naming gzip in its Accept-Encoding and once naming none,',
        () {
          late WireAnswer named;
          late WireAnswer unnamed;

          setUpAll(() async {
            named = await callOnWire(
              wifi(),
              'agents',
              'descriptors',
              token: phone,
              acceptEncoding: 'gzip',
              pinnedTo: key,
            );
            unnamed = await callOnWire(
              wifi(),
              'agents',
              'descriptors',
              token: phone,
              pinnedTo: key,
            );
          });

          test(
            'then the one naming gzip comes gzipped, inflating to the other\'s answer.',
            () {
              expect(
                [named.encoding, utf8.decode(gzip.decode(named.bytes))],
                ['gzip', utf8.decode(unnamed.bytes)],
              );
            },
          );

          test(
            'then the one naming none comes as it is, more than a kilobyte of JSON.',
            () {
              expect(
                [unnamed.encoding, unnamed.bytes.length > 1024],
                [null, true],
              );
            },
          );
        },
      );

      test(
        'when the phone\'s client, which names gzip as dart:io\'s does, calls agents.descriptors through the Wi-Fi listener, '
        'then it reads the agents your app reads on the API\'s port.',
        () async {
          final read = await onWifi(
            server,
            key,
            phone,
            (client) => client.agents.descriptors(),
          );

          expect(
            [for (final agent in read) agent.toJson()],
            [
              for (final agent in await onApi(
                server,
                app,
                (client) => client.agents.descriptors(),
              ))
                agent.toJson(),
            ],
          );
        },
      );

      test(
        'when the phone calls projects.list through tailscale serve naming gzip, '
        'then its answer, under a kilobyte, comes as it is.',
        () async {
          final answer = await callOnWire(
            tailscale(),
            'projects',
            'list',
            token: phone,
            acceptEncoding: 'gzip',
          );

          expect(
            [answer.status, answer.encoding, answer.bytes.length < 1024],
            [200, null, true],
          );
        },
      );

      test(
        'when the phone calls chat.image for chat 7\'s image through tailscale serve naming gzip, '
        'then its answer, the image\'s bytes, comes as it is, more than a kilobyte.',
        () async {
          final answer = await callOnWire(
            tailscale(),
            'chat',
            'image',
            arguments: {'chatId': 7, 'imageId': imageId},
            token: phone,
            acceptEncoding: 'gzip',
          );

          expect(
            [answer.status, answer.encoding, answer.bytes.length > 1024],
            [200, null, true],
          );
        },
      );

      test(
        'when the phone calls chat.image for an image chat 7 doesn\'t hold, through tailscale serve naming gzip, '
        'then the call fails as not found, its answer as it is.',
        () async {
          final answer = await callOnWire(
            tailscale(),
            'chat',
            'image',
            arguments: {
              'chatId': 7,
              'imageId': '20261223T010000.000Z-gone.png',
            },
            token: phone,
            acceptEncoding: 'gzip',
          );

          expect(
            [
              answer.status,
              answer.encoding,
              utf8.decode(answer.bytes),
            ],
            [400, null, contains('"kind":"notFound"')],
          );
        },
      );
    },
  );
}

/// An answer as it came on the wire: its status, its `Content-Encoding`,
/// none for none, and its body's bytes as they came, gzipped or not.
typedef WireAnswer = ({int status, String? encoding, List<int> bytes});

/// The call of [endpoint]'s [method] with [arguments] at [server], as
/// Serverpod's client makes it, with [token], a paired app's, phone's or
/// agent's, naming [acceptEncoding] in its `Accept-Encoding`, or sending
/// none; pinned to [pinnedTo], the Wi-Fi listener's key, when named. Its
/// answer as it came, nothing inflated.
Future<WireAnswer> callOnWire(
  Uri server,
  String endpoint,
  String method, {
  Map<String, Object?> arguments = const {},
  required String token,
  String? acceptEncoding,
  String? pinnedTo,
}) async {
  final client = HttpClient()..autoUncompress = false;
  if (pinnedTo != null) {
    client.badCertificateCallback = (certificate, _, _) =>
        keyOf(certificate) == pinnedTo;
  }
  try {
    final request = await client.postUrl(server.resolve(endpoint));
    request.headers
      ..removeAll(HttpHeaders.acceptEncodingHeader)
      ..contentType = ContentType.json
      ..set(
        HttpHeaders.authorizationHeader,
        wrapAsBearerAuthHeaderValue(token),
      );
    if (acceptEncoding != null) {
      request.headers.set(HttpHeaders.acceptEncodingHeader, acceptEncoding);
    }
    request.write(jsonEncode({'method': method, ...arguments}));
    final response = await untilDone(request.close(), 'the answer');
    final bytes = await untilDone(
      response.fold(<int>[], (all, each) => all..addAll(each)),
      'the answer\'s body',
    );
    return (
      status: response.statusCode,
      encoding: response.headers.value(HttpHeaders.contentEncodingHeader),
      bytes: bytes,
    );
  } finally {
    client.close(force: true);
  }
}
