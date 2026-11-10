import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:ruddr_server/src/agents/agent_service.dart' show WithSession;
import 'package:ruddr_server/src/calls/devices.dart';
import 'package:ruddr_server/src/calls/fcm_sender.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

/// A message the fake FCM got: the project it was sent as, the token it
/// carried and its `message`.
typedef FcmSent = ({
  String project,
  String? authorization,
  Map<String, Object?> message,
});

/// What the fake FCM answers a send.
final class FcmAnswer {
  const FcmAnswer(this.status, {this.body = '{}', this.retryAfter});

  /// FCM's answer for a token that is no longer registered (its v1
  /// documentation's).
  const FcmAnswer.unregistered()
    : status = 404,
      retryAfter = null,
      body =
          '{"error":{"code":404,"message":"Requested entity was not found.",'
          '"status":"NOT_FOUND","details":[{"@type":'
          '"type.googleapis.com/google.firebase.fcm.v1.FcmError",'
          '"errorCode":"UNREGISTERED"}]}}';

  final int status;
  final String body;

  /// The Retry-After header's seconds, if any.
  final String? retryAfter;
}

/// A local stand-in for Google's token endpoint and FCM's send endpoint, on
/// a port of its own. Every request a [client] sends goes to it, whatever
/// host it names, so no test reaches Google. Gone after the test or group
/// that started it.
final class FakeFcm {
  FakeFcm._(this._server)
    : client = _ToFake(
        Uri(scheme: 'http', host: _server.address.host, port: _server.port),
      ) {
    _server.listen(_answer);
  }

  static Future<FakeFcm> start() async {
    final fake = FakeFcm._(
      await HttpServer.bind(InternetAddress.loopbackIPv4, 0),
    );
    addTearDown(fake.close);
    return fake;
  }

  final HttpServer _server;

  /// The client a sender sends through.
  final http.Client client;

  /// How many tokens Google was asked for. The Nth is `fake-access-token-N`.
  var tokenRequests = 0;

  /// Every send FCM got, in order.
  final sent = <FcmSent>[];

  final _answers = <String, List<FcmAnswer>>{};

  /// Answers the next sends to [deviceToken] with [answers], in order; the
  /// ones after them get 200.
  void answer(String deviceToken, List<FcmAnswer> answers) =>
      _answers[deviceToken] = [...answers];

  /// The sends FCM got for [deviceToken].
  List<FcmSent> sentTo(String deviceToken) => [
    for (final send in sent)
      if (send.message['token'] == deviceToken) send,
  ];

  Future<void> _answer(HttpRequest request) async {
    final body = await utf8.decodeStream(request);
    final response = request.response..headers.contentType = ContentType.json;
    final send = RegExp(
      r'^/v1/projects/([^/]+)/messages:send$',
    ).firstMatch(request.uri.path);
    if (request.uri.path == '/token') {
      tokenRequests++;
      response.write(
        jsonEncode({
          'access_token': 'fake-access-token-$tokenRequests',
          'expires_in': 3599,
          'token_type': 'Bearer',
        }),
      );
    } else if (send != null) {
      final message =
          (jsonDecode(body) as Map<String, Object?>)['message']
              as Map<String, Object?>;
      sent.add((
        project: send.group(1)!,
        authorization: request.headers.value('authorization'),
        message: message,
      ));
      final queued = _answers[message['token']];
      final answer = queued == null || queued.isEmpty
          ? const FcmAnswer(200, body: '{"name":"projects/p/messages/1"}')
          : queued.removeAt(0);
      response.statusCode = answer.status;
      if (answer.retryAfter case final seconds?) {
        response.headers.set('retry-after', seconds);
      }
      response.write(answer.body);
    } else {
      response.statusCode = 404;
    }
    await response.close();
  }

  Future<void> close() async {
    client.close();
    await _server.close(force: true);
  }
}

/// Sends each request to [_fake], keeping its path and query.
final class _ToFake extends http.BaseClient {
  _ToFake(this._fake);

  final Uri _fake;
  final _inner = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final to = request.url.replace(
      scheme: _fake.scheme,
      host: _fake.host,
      port: _fake.port,
    );
    final copy = http.Request(request.method, to)
      ..headers.addAll(request.headers)
      ..bodyBytes = await request.finalize().toBytes();
    return _inner.send(copy);
  }

  @override
  void close() => _inner.close();
}

/// The devices kept in the test's database.
Devices devicesOn(Session Function() session) =>
    Devices(withSession: _withSession(session));

WithSession _withSession(Session Function() session) =>
    <T>(action) => action(session());

/// A sender pushing through [fake] as the account at [accountPath], to
/// [devices], adding what it logs to [log]; closed after the test or group.
/// It tries again at once unless [backoff] says otherwise.
FcmSender senderThrough(
  FakeFcm fake, {
  required Devices devices,
  required String accountPath,
  required List<String> log,
  Duration Function(int retry)? backoff,
}) {
  final sender = FcmSender(
    devices: devices,
    accountPath: accountPath,
    client: fake.client,
    backoff: backoff ?? (_) => Duration.zero,
    log: log.add,
  );
  addTearDown(sender.close);
  return sender;
}

/// A scratch folder for an account file; gone after the test or group.
Future<String> accountFolder() async {
  final folder = await Directory.systemTemp.createTemp('fcm-account.');
  addTearDown(() => folder.delete(recursive: true));
  return folder.path;
}

/// Writes a service account of [project] to [path], with [mode] (such as
/// `600`), its key made for the test run.
Future<void> writeServiceAccount(
  String path, {
  required String project,
  required String mode,
}) async {
  await File(path).writeAsString(
    jsonEncode({
      'type': 'service_account',
      'project_id': project,
      'private_key_id': 'test-key',
      'private_key': await _testKey(),
      'client_email': 'ruddr-test@$project.iam.gserviceaccount.com',
      'client_id': '1',
      'token_uri': 'https://oauth2.googleapis.com/token',
    }),
  );
  final chmod = await Process.run('chmod', [mode, path]);
  if (chmod.exitCode != 0) throw StateError('chmod: ${chmod.stderr}');
}

Future<String>? _key;

/// An RSA key made by openssl for this run, the same for every account.
Future<String> _testKey() => _key ??= () async {
  final made = await Process.run('openssl', [
    'genpkey',
    '-algorithm',
    'RSA',
    '-pkeyopt',
    'rsa_keygen_bits:2048',
  ]);
  if (made.exitCode != 0) throw StateError('openssl: ${made.stderr}');
  return made.stdout as String;
}();
