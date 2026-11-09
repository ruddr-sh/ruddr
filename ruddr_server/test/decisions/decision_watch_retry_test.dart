import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';

// The HTTP bridge runs the real decision service with a watch that holds no
// time. It adds the owner's note after the empty answer, without sleeping.
void main() {
  withServerpod(
    'The CLI waits for a decision note',
    (sessionBuilder, _) {
      group('Given an empty watch followed by your note on preview/p1,', () {
        late HttpServer bridge;
        late Teammate caller;

        setUpAll(() async {
          final world = await DecisionWorld.start(
            sessionBuilder,
            hold: Duration.zero,
          );
          caller = await world.coordinatorOf('preview');
          await world.decisions.open(
            caller.token,
            topic: 'preview',
            kind: DecisionKind.one,
            waits: true,
            markdown: '# Which preview?\n## A. Beside the chat',
          );
          final decisionId = (await world.rowsOf(caller)).single.id!;
          bridge = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
          addTearDown(() => bridge.close(force: true));
          var first = true;
          bridge.listen((request) async {
            final args =
                jsonDecode(await utf8.decoder.bind(request).join()) as Map;
            final result = await world.decisions.nextNotes(
              args['token'] as String,
            );
            if (first) {
              first = false;
              await world.decisions.note(
                decisionId,
                version: 1,
                pin: 'A',
                text: 'Keep the chat visible.',
              );
            }
            request.response.headers.contentType = ContentType.json;
            request.response.write(jsonEncode(result));
            await request.response.close();
          });
        });

        group('when its agent runs decision watch,', () {
          late ProcessResult result;

          setUpAll(() async {
            final client = '${Directory.current.parent.path}/ruddr_client';
            result = await Process.run(
              Platform.resolvedExecutable,
              [
                '--packages=$client/.dart_tool/package_config.json',
                '$client/bin/ruddr.dart',
                'decision',
                'watch',
              ],
              environment: {
                'RUDDR_SERVER': 'http://127.0.0.1:${bridge.port}/',
                'RUDDR_TOKEN': caller.token,
              },
              includeParentEnvironment: false,
            );
          });

          test('then it prints the note after the empty answer.', () {
            expect(
              result.stdout,
              'preview/p1 note n1 on A · “Keep the chat visible.”\n',
            );
          });

          test('then it exits successfully without an error.', () {
            expect([result.exitCode, result.stderr], [0, '']);
          });
        });
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
