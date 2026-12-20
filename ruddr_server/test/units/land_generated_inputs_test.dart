import 'dart:io';

import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/land_pool.dart';

/// A part's path can name a folder's files by how their names end (L477;
/// partHas): the generated part takes what the generator reads, each
/// model's `.spy.yaml` and each endpoint, with what it makes, so a land
/// that changes an endpoint's doc without generating again goes back at
/// the generated check, naming the file, rather than leaving its drift to
/// the next land that touches the generated files. The generated check
/// here makes `server/lib/src/generated/client.txt` from the models and
/// the endpoints, as Serverpod's makes the client, and fails naming it
/// when the tree's differs (mechanics only).
void main() {
  withServerpod(
    'The generated part\'s inputs',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, with checker one, a part generated, of server/lib/src/generated/ and the files under server/lib/src/ ending in _endpoint.dart and in .spy.yaml, checked by a generator\'s check, and a part server, of server/, '
        'and main holding the endpoint server/lib/src/chats/chats_endpoint.dart, the model server/lib/src/chats/chat.spy.yaml and the generated client made from them, '
        'and S80, changing the endpoint\'s doc alone, S81, changing the model with the client made again, and S82, changing server/lib/src/chats/chat_list.dart alone, passed,',
        () {
          late LandPool pool;

          setUpAll(() async {
            pool = await LandPool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    guard: sh $scripts/guard.sh
    check: 'true'
    parts:
      generated: { paths: [server/lib/src/generated/, server/lib/src/**/*_endpoint.dart, server/lib/src/**/*.spy.yaml], check: 'sh $scripts/generated.sh' }
      server: { paths: [server/], check: 'true' }
    checkers:
      one: {}
''',
              committed: {
                'server/lib/src/chats/chats_endpoint.dart': _endpoint,
                'server/lib/src/chats/chat.spy.yaml': _model,
                'server/lib/src/chats/chat_list.dart': 'class ChatList {}\n',
                'server/lib/src/generated/client.txt': '$_model$_endpoint',
              },
              passed: {
                'S80': {
                  'server/lib/src/chats/chats_endpoint.dart':
                      '/// Names a chat, yours.\n$_rename',
                },
                'S81': {
                  'server/lib/src/chats/chat.spy.yaml': '$_model$_field',
                  'server/lib/src/generated/client.txt':
                      '$_model$_field$_endpoint',
                },
                'S82': {
                  'server/lib/src/chats/chat_list.dart':
                      'class ChatList {\n  ChatList();\n}\n',
                },
              },
            );
            await File('${pool.scripts}/guard.sh').writeAsString(
              'shift; echo "\$GUARD_KEY" >> ${pool.scripts}/guarded.txt; '
              '"\$@"\n',
            );
            await File('${pool.scripts}/generated.sh').writeAsString(
              _generatedCheck,
            );
          });

          group(
            'when you land S80, then S81, then S82, each once the one before ended,',
            () {
              late List<String> findings;
              late List<String> s81;
              late List<String> s82;
              late List<String> landed;

              setUpAll(() async {
                final guarded = File('${pool.scripts}/guarded.txt');
                await pool.land('S80');
                await pool.untilBack('S80');
                findings = await pool.world.lineIn(
                  pool.implementer,
                  'unit S80 findings',
                );
                await guarded.delete();
                await pool.land('S81');
                await pool.untilLanded('S81');
                s81 = await guarded.readAsLines();
                await guarded.delete();
                await pool.land('S82');
                await pool.untilLanded('S82');
                s82 = await guarded.readAsLines();
                landed = await pool.landed();
              });

              test(
                'then S80 went back to its member with a blocker: the generated part\'s check failed, naming the generated client.',
                () {
                  expect(
                    [
                      findings[1].startsWith(
                        'blocker: the generated part\'s check failed with exit 1',
                      ),
                      findings.contains(
                        'generated: server/lib/src/generated/client.txt '
                        'differs from what the generator makes',
                      ),
                    ],
                    [true, true],
                    reason: findings.join('\n'),
                  );
                },
              );

              test(
                'then S81\'s land ran the generated part\'s check, after its project\'s.',
                () {
                  expect(s81, [
                    'land - check',
                    'land generated check',
                    'land server check',
                  ]);
                },
              );

              test(
                'then S82\'s land ran no generated check, its server part\'s alone after its project\'s.',
                () {
                  expect(s82, ['land - check', 'land server check']);
                },
              );

              test('then main holds S81, then S82.', () {
                expect(landed, ['feat: Add S81', 'feat: Add S82']);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// The model, as main holds it.
const _model = 'class: Chat\n';

/// The field S81 adds to the model.
const _field = 'fields:\n  name: String?\n';

/// The endpoint's method, under its doc.
const _rename = 'Future<void> rename(Session session, String? name);\n';

/// The endpoint, as main holds it.
const _endpoint = '/// Names a chat.\n$_rename';

/// The generated part's check: the client as the generator makes it, the
/// models then the endpoints under server/lib/src, in their paths' order,
/// against the tree's, naming it when they differ (mechanics only).
const _generatedCheck = r'''
made=$(find server/lib/src -name '*.spy.yaml' -o -name '*_endpoint.dart' | LC_ALL=C sort | xargs cat)
if [ "$made" != "$(cat server/lib/src/generated/client.txt)" ]; then
  echo 'generated: server/lib/src/generated/client.txt differs from what the generator makes'
  exit 1
fi
''';
