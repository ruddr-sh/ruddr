import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// What round 3 retired in a team's chat, cleared once (S367; state-r3/p1
/// A, p4 A; state.md, A chat with a team): the blocks its agent wrote go
/// with no news, and so do its flags; its headline, its facts and the
/// items its units are under stay, Ruddr writing those from its units.
void main() {
  withServerpod(
    'What round 3 retired in a team\'s chat',
    (sessionBuilder, _) {
      group(
        'Given a coordinator whose agent wrote, before its team came, its headline "Round 3 under way", the feature notes and the fact installed, '
        'and with S316 under the item grok for its server-implementer since,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            await world.state.set(
              coordinator.token,
              'now',
              markdown: 'Round 3 under way',
            );
            await world.state.item(
              coordinator.token,
              'notes',
              kind: StateItemKind.feature,
              title: 'Notes',
              markdown: 'Drafted',
            );
            await world.state.fact(
              coordinator.token,
              'installed',
              'Installed',
              '0.227.1 on the desktop',
            );
            await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S316', 'Grok replaces Cursor'),
              item: 'grok',
            );
          });

          group(
            'when the server restarts as a server before S367 left it, with its flag ci "Builds take an hour" too, '
            'and clears what round 3 retired,',
            () {
              late List<String> blocks;
              late List<bool> folders;

              setUpAll(() async {
                final cleared = File(
                  '${world.directory}/state/.retired-cleared',
                );
                final ci = world.itemFolderOf(coordinator, 'ci');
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
                  },
                );
                await until(cleared.existsSync, what: 'what round 3 retired');
                final (:state, told: _) = await world.state.stateOf(
                  coordinator.chatId,
                );
                blocks = [for (final view in state.blocks) view.block];
                folders = [
                  for (final block in ['notes', 'ci'])
                    Directory(
                      world.itemFolderOf(coordinator, block),
                    ).existsSync(),
                ];
              });

              test(
                'then its state holds its headline, its fact and grok alone (state-r3/p1 A; state-r3/p4 A).',
                () {
                  expect(blocks, ['now', 'installed', 'grok']);
                },
              );

              test(
                'then the folders of notes and ci are gone (state-r3/p1 A; state-r3/p4 A).',
                () {
                  expect(folders, [false, false]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator on a server whose start cleared what round 3 retired, '
        'and whose agent wrote the feature notes before its team came,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            await world.state.item(
              coordinator.token,
              'notes',
              kind: StateItemKind.feature,
              title: 'Notes',
              markdown: 'Drafted',
            );
            await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
          });

          group('when the server restarts twice,', () {
            late List<String> blocks;

            setUpAll(() async {
              await world.restart();
              // The second stop waits for the first start's passes to end.
              await world.restart();
              final (:state, told: _) = await world.state.stateOf(
                coordinator.chatId,
              );
              blocks = [for (final view in state.blocks) view.block];
            });

            test(
              'then its state still holds notes (state-r3/p1 A; state-r3/p4 A).',
              () {
                expect(blocks, ['notes']);
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
