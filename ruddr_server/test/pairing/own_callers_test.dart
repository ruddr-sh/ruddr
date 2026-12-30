@Timeout(Duration(minutes: 4))
library;

import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show untilDone;
import '../server_start_test.dart' show StartedServer;
import 'support/wifi_clients.dart';

/// The server answers Ruddr's own programs and no web page (S955; SPEC §15):
/// the compiled server over real HTTP, on the API's port and the Wi-Fi
/// listener's, asked as a browser asks for a page, and as each of Ruddr's own
/// programs does.
void main() {
  group(
    'Given the server with its Wi-Fi listener, and your desktop app paired with it,',
    () {
      late StartedServer server;
      late String token;

      /// The Wi-Fi listener's port, past its TLS.
      late int wifi;

      setUpAll(() async {
        server = await startWithWifi();
        token = await server.appToken;
        final qr = await onApi(
          server,
          token,
          (client) => client.pairing.code(),
        );
        wifi = await pinnedWay(server.wifiPort!, qr.key!);
      });

      Future<PairingStand> desktopStands() async => (await onApi(
        server,
        token,
        (client) => client.pairing.watch(null).first,
      )).stand;

      test(
        'when a page of a site asks to be paired in your app\'s place, '
        'then it is refused, and your app stays paired.',
        () async {
          final answer = await _asked(
            server.port,
            'POST',
            '/pairing',
            headers: {'origin': 'https://news.example'},
            body: {'method': 'claimInstead', 'platform': 'windows'},
          );

          expect(
            (answer, await desktopStands()),
            (_refused, PairingStand.paired),
          );
        },
      );

      test(
        'when a page of a site resets the pairing, '
        'then it is refused, and your app stays paired.',
        () async {
          final answer = await _asked(
            server.port,
            'POST',
            '/pairing',
            headers: {'origin': 'https://news.example'},
            body: {'method': 'reset'},
          );

          expect(
            (answer, await desktopStands()),
            (_refused, PairingStand.paired),
          );
        },
      );

      test(
        'when a page of a site loads a reset of the pairing as a picture, its request naming no origin, '
        'then it is refused, and your app stays paired.',
        () async {
          final answer = await _asked(
            server.port,
            'GET',
            '/pairing?method=reset',
            headers: {
              'sec-fetch-site': 'cross-site',
              'sec-fetch-mode': 'no-cors',
              'sec-fetch-dest': 'image',
            },
          );

          expect(
            (answer, await desktopStands()),
            (_refused, PairingStand.paired),
          );
        },
      );

      test(
        'when a page of a site sends its tab to a reset of the pairing at 0.0.0.0, its request naming neither the page nor a browser, '
        'then it is refused, and your app stays paired.',
        () async {
          final answer = await _asked(
            server.port,
            'GET',
            '/pairing?method=reset',
            host: '0.0.0.0:8740',
          );

          expect(
            (answer, await desktopStands()),
            (_refused, PairingStand.paired),
          );
        },
      );

      test(
        'when a page of a site sends its tab to a reset of the pairing at [::ffff:127.0.0.1], its request naming neither the page nor a browser, '
        'then it is refused, and your app stays paired.',
        () async {
          final answer = await _asked(
            server.port,
            'GET',
            '/pairing?method=reset',
            host: '[::ffff:7f00:1]:8740',
          );

          expect(
            (answer, await desktopStands()),
            (_refused, PairingStand.paired),
          );
        },
      );

      test(
        'when a page in an old browser, which names neither, loads a reset of the pairing as a picture at 127.0.0.1, '
        'then it is refused, and your app stays paired.',
        () async {
          final answer = await _asked(
            server.port,
            'GET',
            '/pairing?method=reset',
            host: '127.0.0.1:8740',
          );

          expect(
            (answer, await desktopStands()),
            (_refused, PairingStand.paired),
          );
        },
      );

      test(
        'when a page of a site asks whether this is Ruddr\'s server, '
        'then it is refused.',
        () async {
          final answer = await _asked(
            server.port,
            'POST',
            '/ruddr',
            headers: {'origin': 'https://news.example'},
            body: {'method': 'identify'},
          );

          expect(answer, _refused);
        },
      );

      test(
        'when a page of a site asks for your savings, '
        'then it is refused.',
        () async {
          final answer = await _asked(
            server.port,
            'POST',
            '/ruddr',
            headers: {'origin': 'https://news.example'},
            body: {'method': 'savings', 'days': 30},
          );

          expect(answer, _refused);
        },
      );

      test(
        'when a page of a site asks for the answers you reported, '
        'then it is refused.',
        () async {
          final answer = await _asked(
            server.port,
            'POST',
            '/reportedAnswers',
            headers: {'origin': 'https://news.example'},
            body: {'method': 'list', 'onlyNew': false},
          );

          expect(answer, _refused);
        },
      );

      test(
        'when a page with no origin to name, as one in a sandboxed frame, asks for a call, '
        'then it is refused.',
        () async {
          final answer = await _asked(
            server.port,
            'POST',
            '/ruddr',
            headers: {'origin': 'null'},
            body: {'method': 'identify'},
          );

          expect(answer, _refused);
        },
      );

      test(
        'when a page of a dev server on this computer asks for a call, '
        'then it is refused.',
        () async {
          final answer = await _asked(
            server.port,
            'POST',
            '/ruddr',
            headers: {'origin': 'http://localhost:5173'},
            body: {'method': 'identify'},
          );

          expect(answer, _refused);
        },
      );

      test(
        'when a page of a site opens a WebSocket, '
        'then it is refused.',
        () async {
          final answer = await _asked(
            server.port,
            'GET',
            '/v1/websocket',
            headers: {..._upgrade, 'origin': 'https://news.example'},
          );

          expect(answer, _refused);
        },
      );

      test(
        'when a browser asks with OPTIONS whether a page may call, '
        'then it is refused, with no Access-Control header.',
        () async {
          final answer = await _asked(
            server.port,
            'OPTIONS',
            '/pairing',
            headers: {
              'origin': 'https://news.example',
              'access-control-request-method': 'POST',
              'access-control-request-headers': 'content-type',
            },
          );

          expect(answer, _refused);
        },
      );

      test(
        'when a page of a site whose name was made to lead here loads a call, its request naming that site alone, '
        'then it is refused.',
        () async {
          final answer = await _asked(
            server.port,
            'GET',
            '/ruddr?method=identify',
            host: 'news.example:8740',
          );

          expect(answer, _refused);
        },
      );

      test(
        'when calls name sites, or addresses, that only look like this computer\'s, '
        'then each is refused.',
        () async {
          final answers = [
            for (final host in [
              'localhost.news.example',
              '127.0.0.1.news.example',
              'pc.tailnet.ts.net.news.example',
              'newsts.net',
              '0.0.0.0:8740',
              '[::ffff:7f00:1]:8740',
              '[::]:8740',
              '127.0.0.2:8740',
              '192.0.2.10:8740',
              '100.128.0.7:8740',
              'localhost.:8740',
              '',
            ])
              await _asked(
                server.port,
                'POST',
                '/ruddr',
                host: host,
                body: {'method': 'identify'},
              ),
          ];

          expect(answers, hasLength(12));
          expect(answers.toSet(), {_refused});
        },
      );

      test(
        'when a page of a site asks for a call on the Wi-Fi listener, '
        'then it is refused.',
        () async {
          final answer = await _asked(
            wifi,
            'POST',
            '/ruddr',
            headers: {'origin': 'https://news.example'},
            body: {'method': 'identify'},
          );

          expect(answer, _refused);
        },
      );

      test(
        'when a page of a site opens a WebSocket on the Wi-Fi listener, '
        'then it is refused.',
        () async {
          final answer = await _asked(
            wifi,
            'GET',
            '/v1/websocket',
            headers: {..._upgrade, 'origin': 'https://news.example'},
          );

          expect(answer, _refused);
        },
      );

      test(
        'when a browser asks the Wi-Fi listener with OPTIONS whether a page may call, '
        'then it is refused, with no Access-Control header.',
        () async {
          final answer = await _asked(
            wifi,
            'OPTIONS',
            '/pairing',
            headers: {
              'origin': 'https://news.example',
              'access-control-request-method': 'POST',
            },
          );

          expect(answer, _refused);
        },
      );

      test(
        'when your desktop app, or an agent\'s ruddr, calls this computer as localhost, '
        'then it is answered, with no Access-Control header.',
        () async {
          final answer = await _asked(
            server.port,
            'POST',
            '/ruddr',
            host: 'localhost:8740',
            body: {'method': 'identify'},
          );

          expect(answer, _answered);
        },
      );

      test(
        'when an app calls this computer as 127.0.0.1, '
        'then it is answered.',
        () async {
          final answer = await _asked(
            server.port,
            'POST',
            '/ruddr',
            host: '127.0.0.1:8740',
            body: {'method': 'identify'},
          );

          expect(answer, _answered);
        },
      );

      test(
        'when an app calls this computer by its IPv6 address, '
        'then it is answered.',
        () async {
          final answer = await _asked(
            server.port,
            'POST',
            '/ruddr',
            host: '[::1]:8740',
            body: {'method': 'identify'},
          );

          expect(answer, _answered);
        },
      );

      test(
        'when a debug build in an Android emulator calls this computer as 10.0.2.2, '
        'then it is answered.',
        () async {
          final answer = await _asked(
            server.port,
            'POST',
            '/ruddr',
            host: '10.0.2.2:8740',
            body: {'method': 'identify'},
          );

          expect(answer, _answered);
        },
      );

      test(
        'when a script asks with a plain GET whether the server is up, '
        'then it is answered.',
        () async {
          final answer = await _asked(server.port, 'GET', '/');

          expect(answer, _answered);
        },
      );

      test(
        'when a script asks with a plain GET whether the server is ready, '
        'then it is answered.',
        () async {
          final answer = await _asked(server.port, 'GET', '/readyz');

          expect(answer, _answered);
        },
      );

      test(
        'when your desktop app asks for a picture with its GET, one the server doesn\'t keep, '
        'then the door lets it in, and the server says it has none.',
        () async {
          final answer = await _asked(
            server.port,
            'GET',
            '/pictureBytes/read?id=0123456789abcdef.png',
            host: 'localhost:8740',
            headers: {
              'authorization': (await PairedKey(token).authHeaderValue)!,
            },
          );

          expect(answer.status, anyOf(_saysNone));
        },
      );

      test(
        'when your phone asks for a picture with its GET through Anywhere, one the server doesn\'t keep, '
        'then the door lets it in, and the server says it has none.',
        () async {
          final answer = await _asked(
            wifi,
            'GET',
            '/pictureBytes/read?id=0123456789abcdef.png',
            host: 'anywhere.invalid',
            headers: {
              'authorization': (await PairedKey(token).authHeaderValue)!,
            },
          );

          expect(answer.status, anyOf(_saysNone));
        },
      );

      test(
        'when your phone calls through tailscale serve, by this computer\'s address on your tailnet, '
        'then it is answered.',
        () async {
          final answer = await _asked(
            server.port,
            'POST',
            '/ruddr',
            host: '100.101.102.103:8740',
            headers: {
              'x-forwarded-host': '100.101.102.103:8740',
              'x-forwarded-for': '100.64.0.7',
            },
            body: {'method': 'identify'},
          );

          expect(answer, _answered);
        },
      );

      test(
        'when your phone calls through tailscale serve, by this computer\'s name on your tailnet, '
        'then it is answered.',
        () async {
          final answer = await _asked(
            server.port,
            'POST',
            '/ruddr',
            host: 'pc.tailnet.ts.net:8740',
            headers: {
              'x-forwarded-host': 'pc.tailnet.ts.net:8740',
              'x-forwarded-for': '100.64.0.7',
            },
            body: {'method': 'identify'},
          );

          expect(answer, _answered);
        },
      );

      test(
        'when your phone opens a stream through tailscale serve, by this computer\'s name on your tailnet, '
        'then the stream opens.',
        () async {
          final answer = await _asked(
            server.port,
            'GET',
            '/v1/websocket',
            host: 'pc.tailnet.ts.net:8740',
            headers: {
              ..._upgrade,
              'x-forwarded-host': 'pc.tailnet.ts.net:8740',
              'x-forwarded-for': '100.64.0.7',
            },
          );

          expect(answer, _opened);
        },
      );

      test(
        'when your phone calls on your Wi-Fi, by this computer\'s address there, '
        'then it is answered.',
        () async {
          final answer = await _asked(
            wifi,
            'POST',
            '/ruddr',
            host: '192.168.0.12:8744',
            body: {'method': 'identify'},
          );

          expect(answer, _answered);
        },
      );

      test(
        'when your phone calls on your Wi-Fi by the name you typed there for this computer, '
        'then it is answered.',
        () async {
          final answer = await _asked(
            wifi,
            'POST',
            '/ruddr',
            host: 'my-pc.local:8744',
            body: {'method': 'identify'},
          );

          expect(answer, _answered);
        },
      );

      test(
        'when your phone calls through Anywhere, whose connection names anywhere.invalid, '
        'then it is answered.',
        () async {
          final answer = await _asked(
            wifi,
            'POST',
            '/ruddr',
            host: 'anywhere.invalid',
            body: {'method': 'identify'},
          );

          expect(answer, _answered);
        },
      );

      test(
        'when your phone opens a stream through Anywhere, whose connection names anywhere.invalid, '
        'then the stream opens.',
        () async {
          final answer = await _asked(
            wifi,
            'GET',
            '/v1/websocket',
            host: 'anywhere.invalid',
            headers: _upgrade,
          );

          expect(answer, _opened);
        },
      );

      test(
        'when two calls of one page are refused, '
        'then the log says so once.',
        () async {
          for (final site in [
            'https://twice.example',
            'https://twice.example',
            'https://after.example',
          ]) {
            await _asked(
              server.port,
              'POST',
              '/ruddr',
              headers: {'origin': site},
              body: {'method': 'identify'},
            );
          }
          await server.untilSaid(_said('https://after.example'));

          expect(
            _said('https://twice.example').allMatches(server.output),
            hasLength(1),
          );
        },
      );
    },
  );

  group('Given the server, no app paired with it,', () {
    late StartedServer server;

    setUpAll(() async {
      server = await startWithWifi();
    });

    test(
      'when a page of a site asks to be paired with no code, '
      'then it is refused, and the pairing stays open for your app.',
      () async {
        final answer = await _asked(
          server.port,
          'POST',
          '/pairing',
          headers: {'origin': 'https://news.example'},
          body: {'method': 'claimWithKeys', 'platform': 'windows'},
        );
        final state = await onApi(
          server,
          null,
          (client) => client.pairing.watch(null).first,
        );

        expect((answer, state.stand), (_refused, PairingStand.open));
      },
    );
  });
}

/// How the server answers a request: its status, and whether it carries any
/// `Access-Control-` header.
typedef _Answer = ({int status, bool accessControl});

const _Answer _refused = (status: HttpStatus.forbidden, accessControl: false);
const _Answer _answered = (status: HttpStatus.ok, accessControl: false);

/// How a server says it has no such picture: a refusal in its words, or, from
/// before it had the call (S795), that it has none.
const _saysNone = [HttpStatus.badRequest, HttpStatus.notFound];

/// A WebSocket's opening, taken.
const _Answer _opened = (
  status: HttpStatus.switchingProtocols,
  accessControl: false,
);

/// The headers a WebSocket opens with (RFC 6455, 4.1), but its origin.
final _upgrade = {
  'connection': 'Upgrade',
  'upgrade': 'websocket',
  'sec-websocket-version': '13',
  'sec-websocket-key': base64.encode(List.filled(16, 7)),
};

/// The line the server's log says of a call of [site]'s page it refused.
String _said(String site) => 'door: refused a web page\'s call, of $site\n';

/// Asks 127.0.0.1's [port] for [path] by [method], with [headers], as to
/// [host] where it's named, and [body] as a call's JSON.
Future<_Answer> _asked(
  int port,
  String method,
  String path, {
  String? host,
  Map<String, String> headers = const {},
  Map<String, Object?>? body,
}) async {
  final client = HttpClient();
  try {
    final request = await client.openUrl(
      method,
      Uri.parse('http://127.0.0.1:$port$path'),
    );
    headers.forEach(request.headers.set);
    if (host != null) request.headers.set(HttpHeaders.hostHeader, host);
    if (body != null) request.write(jsonEncode(body));
    final response = await untilDone(request.close(), '$method $path answered');
    final names = <String>[];
    response.headers.forEach((name, _) => names.add(name));
    if (response.statusCode == HttpStatus.switchingProtocols) {
      (await response.detachSocket()).destroy();
    }
    return (
      status: response.statusCode,
      accessControl: names.any((name) => name.startsWith('access-control-')),
    );
  } finally {
    client.close(force: true);
  }
}
