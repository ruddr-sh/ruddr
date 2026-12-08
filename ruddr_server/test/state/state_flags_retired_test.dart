import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

/// No flags (S367; state-r3/p4 A; flags.md): `ruddr state flag` writes
/// nothing and says why, and the start clears once what round 3 retired:
/// every chat's flags and the notes the agents left as flags, your own
/// notes staying, and in a chat with no team, each item done and read.
void main() {
  withServerpod(
    'No flags',
    (sessionBuilder, endpoints) {
      group('Given a coordinator working alone,', () {
        late StateWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 12, 7, 12),
          );
          coordinator = await world.coordinatorOf('sync');
        });

        group(
          'when its agent flags ci "CI is slow", "Builds take an hour",',
          () {
            late Object? failure;

            setUpAll(() async {
              failure = await failureOf(
                () => world.state.flag(
                  coordinator.token,
                  'ci',
                  'CI is slow',
                  'Builds take an hour',
                ),
              );
            });

            test(
              'then the call is refused, saying flags are retired (state-r3/p4 A).',
              () {
                expect(
                  failure,
                  agentError(
                    AgentErrorKind.invalid,
                    'flags are retired: an edge the owner would meet in normal '
                    "use becomes a unit at its land, and any other stays in its "
                    "unit's record",
                  ),
                );
              },
            );

            test('then its state holds no ci (state-r3/p4 A).', () async {
              expect(await world.rowsOf(coordinator), isEmpty);
            });
          },
        );
      });

      group(
        'Given a coordinator working alone, its feature sync in progress and its feature retry done and read, '
        'and your note "Ideas" in its project and its agent\'s note "CI is slow" there, filed from its flag ci,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 12, 7, 12),
            );
            coordinator = await world.coordinatorOf('sync');
            await world.state.item(
              coordinator.token,
              'sync',
              kind: StateItemKind.feature,
              title: 'Batch sync',
              markdown: 'Checks pass',
            );
            await world.state.item(
              coordinator.token,
              'retry',
              kind: StateItemKind.feature,
              title: 'Retries',
              markdown: 'Retrying on a timeout',
            );
            await world.state.done(coordinator.token, 'retry', 'Retries hold');
            await world.projects.save(
              NoteView(
                id: '6f1b7c2a-3d4e-4f5a-8b6c-7d8e9f0a1b2c',
                projectId: world.projectOf(coordinator),
                title: 'Ideas',
                text: 'A calmer strip',
              ),
            );
            await Note.db.insertRow(
              sessionBuilder.build(),
              Note(
                uuid: '0a1b2c3d-4e5f-4a6b-8c7d-8e9f0a1b2c3d',
                projectId: world.projectOf(coordinator),
                title: 'CI is slow',
                text: 'Builds take an hour',
                updatedAt: DateTime.utc(2026, 12, 6),
                byChatId: coordinator.chatId,
                byBlock: 'ci',
              ),
            );
          });

          group(
            'when the server restarts as a server before S367 left it, with the flag ci in the panel and retry read by Mark all read at 12:00, '
            'and clears what round 3 retired,',
            () {
              late List<String> blocks;
              late List<String> notes;
              late List<String> history;

              setUpAll(() async {
                final cleared = File(
                  '${world.directory}/state/.retired-cleared',
                );
                final ci = world.folderOf(coordinator, 'ci');
                await world.restart(
                  whileDown: () async {
                    if (cleared.existsSync()) await cleared.delete();
                    await Directory(ci).create(recursive: true);
                    await File('$ci/v1.json').writeAsString(
                      jsonEncode({
                        'at': DateTime.utc(2026, 12, 6).toIso8601String(),
                        'title': 'CI is slow',
                        'members': const <Object>[],
                        'dropped': false,
                        'kind': 'flag',
                      }),
                    );
                    await File('$ci/v1.md').writeAsString(
                      'Builds take an hour\n',
                    );
                    await StateSeen.db.insertRow(
                      sessionBuilder.build(),
                      StateSeen(
                        chatId: coordinator.chatId,
                        seenAt: DateTime(2026, 12, 7, 12).toUtc(),
                      ),
                    );
                  },
                );
                await until(cleared.existsSync, what: 'what round 3 retired');
                final (state: model, told: _) = await world.state.stateOf(
                  coordinator.chatId,
                );
                blocks = [for (final view in model.blocks) view.block];
                history = [
                  for (final line in (await world.state.blockOf(
                    coordinator.chatId,
                    'retry',
                  ))!.lines)
                    line.text,
                ];
                notes = [
                  for (final note in await world.notesOf(coordinator))
                    note.title,
                ];
              });

              test(
                'then its state lists sync alone, retry gone from its list (state-r3/p1 A; state-r3/p4 A).',
                () {
                  expect(blocks, ['sync']);
                },
              );

              test(
                'then retry\'s history still holds its two lines (state-r3/p1 A).',
                () {
                  expect(history, ['Retries hold', 'Retrying on a timeout']);
                },
              );

              test(
                'then its project\'s notes hold yours alone, "Ideas" (state-r3/p4 A).',
                () {
                  expect(notes, ['Ideas']);
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
