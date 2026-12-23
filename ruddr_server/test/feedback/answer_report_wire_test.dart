import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

/// What came of a report, as your app's client reads the server's answer
/// (S581; feedback.md, An agent's answer; SPEC §12.1): a word a later
/// server answers, which this client was built before, reads as unknown,
/// which the app reads as out of reach.
void main() {
  group(
    'Given a stand-in for a later Ruddr server on a free port, which answers a report with later, a word this app\'s client was built before,',
    () {
      late HttpServer later;
      late List<String> paths;

      setUp(() async {
        paths = [];
        later = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => later.close(force: true));
        later.listen((request) {
          paths.add(request.uri.path);
          request.response
            ..headers.contentType = ContentType.json
            ..write(jsonEncode('later'))
            ..close().ignore();
        });
      });

      test(
        'when your app reports an answer through its client, '
        'then the report went to the server\'s feedback.answer, and it reads unknown.',
        () async {
          final client = Client('http://127.0.0.1:${later.port}/');
          addTearDown(client.close);

          final outcome = await client.feedback.answer(
            AnsweredWrong(
              quote: 'An answer.',
              words: '',
              agent: AgentKind.claude,
            ),
          );

          expect(
            [paths, outcome],
            [
              ['/feedback/answer'],
              AnswerReportOutcome.unknown,
            ],
          );
        },
      );
    },
  );
}
