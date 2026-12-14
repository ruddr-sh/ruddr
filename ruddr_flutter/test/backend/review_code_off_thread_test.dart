import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_api.dart';

import '../support/local_servers.dart';

// A review's file's code, every line's tokens at both ends (S410), is asked
// and decoded on a thread of its own (A273; review.md, *Round 5*'s
// *Loading*): Serverpod's client decodes every answer on the caller's
// thread. The call goes through a generated client there, to its host with
// its key, and fails as the client's does. Each server is a scratch one on
// a free loopback port.

/// A call a scratch server took: its path, its body as sent and its
/// `Authorization`.
typedef TakenCall = ({String path, String body, String? key});

/// A scratch server on a free loopback port that answers each call with
/// [status] and [answer], each call it takes told to [taken]; its address.
Future<Uri> scratchServer({
  required int status,
  required String answer,
  required List<TakenCall> taken,
}) async {
  final [port] = await freePorts(1);
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  addTearDown(() => server.close(force: true));
  server.listen((request) async {
    taken.add((
      path: request.uri.path,
      body: await utf8.decoder.bind(request).join(),
      key: request.headers.value(HttpHeaders.authorizationHeader),
    ));
    request.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..write(answer);
    await request.response.close();
  });
  return Uri.parse('http://127.0.0.1:$port/');
}

/// Has every connection an [HttpClient] made on this thread from now on
/// opens refused, as the test's own thread's are, till the test ends; one
/// on another thread opens as it would.
void refuseConnectionsHere() {
  final before = HttpOverrides.current;
  HttpOverrides.global = _Refusing();
  addTearDown(() => HttpOverrides.global = before);
}

class _Refusing extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      super.createHttpClient(context)
        ..connectionFactory = (url, proxyHost, proxyPort) => Future.error(
          const SocketException("Refused on the test's own thread"),
        );
}

/// lib/picker.dart's code at head "h2" over base "b1": `final` a keyword on
/// its line 3 at the head.
final pickerCode = wire.ReviewCode(
  base: 'b1',
  head: 'h2',
  path: 'lib/picker.dart',
  oldTokens: [],
  newTokens: [
    wire.ReviewToken(
      line: 3,
      start: 2,
      length: 5,
      kind: wire.ReviewTokenKind.keyword,
    ),
  ],
  symbols: {'c1': 'build'},
);

void main() {
  setUpAll(reachLoopback);

  group(
    "Given a scratch server that answers with lib/picker.dart's code, and the app paired with the token \"t0ken\",",
    () {
      late List<TakenCall> taken;
      late ClientApi api;

      setUp(() async {
        taken = [];
        final address = await scratchServer(
          status: HttpStatus.ok,
          answer: wire.SerializationManager.encodeForProtocol(pickerCode),
          taken: taken,
        );
        api = ClientApi.at(address)..pairedToken = 't0ken';
      });

      test("when the app asks for review 42's lib/picker.dart's code, "
          'then it gets that code, decoded.', () async {
        final code = await api.reviewCode(42, 'lib/picker.dart');

        expect(code?.toJson(), pickerCode.toJson());
      });

      test(
        "when the app asks for review 42's lib/picker.dart's code, "
        'then the server is called at reviews/code with the page, the path, no commit, and the paired key.',
        () async {
          await api.reviewCode(42, 'lib/picker.dart');

          expect(taken, [
            (
              path: '/reviews/code',
              body: '{"pageId":42,"path":"lib/picker.dart","commit":null}',
              key: 'Bearer t0ken',
            ),
          ]);
        },
      );
    },
  );

  test(
    "Given a scratch server that answers with lib/picker.dart's code, the app paired with the token \"t0ken\", and every connection opened on the app's own thread refused, "
    "when the app asks for review 42's lib/picker.dart's code, "
    'then it gets that code, decoded, the call asked and read on a thread of its own.',
    () async {
      final address = await scratchServer(
        status: HttpStatus.ok,
        answer: wire.SerializationManager.encodeForProtocol(pickerCode),
        taken: [],
      );
      refuseConnectionsHere();
      final api = ClientApi.at(address)..pairedToken = 't0ken';

      final code = await api.reviewCode(42, 'lib/picker.dart');

      expect(code?.toJson(), pickerCode.toJson());
    },
  );

  test('Given a scratch server that answers every call with 403, '
      "when the app asks for review 42's lib/picker.dart's code, "
      "then the call fails as the client's own does, forbidden.", () async {
    final address = await scratchServer(
      status: HttpStatus.forbidden,
      answer: '',
      taken: [],
    );

    final asked = ClientApi.at(address).reviewCode(42, 'lib/picker.dart');

    await expectLater(asked, throwsA(isA<wire.ServerpodClientForbidden>()));
  });

  test(
    'Given no server on a free loopback port, '
    "when the app asks for review 42's lib/picker.dart's code there, "
    "then the call fails as the client's own does, on the network.",
    () async {
      final [port] = await freePorts(1);

      final asked = ClientApi.at(
        Uri.parse('http://127.0.0.1:$port/'),
      ).reviewCode(42, 'lib/picker.dart');

      await expectLater(
        asked,
        throwsA(isA<wire.ServerpodClientNetworkException>()),
      );
    },
  );
}
