import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// An item's history gains a line only when something changed (S331;
/// state.md, An item's history): a unit's step adds its unit's line when
/// that unit's status changes, never when the item moves to another of its
/// units, and each line names the unit it's about, none for the item's own
/// words. An item a server before S331 wrote keeps its versions, its
/// repeated lines reading as none once the start after it marked them,
/// and those written since reading as they say.
void main() {
  withServerpod(
    'An item\'s history, a line when something changed',
    (sessionBuilder, _) {
      group(
        'Given the coordinator\'s feature grok, "The owner: hold the Cursor work.", written before its team came, with S316 and S317 under it for its server-implementer, which worked on S316, handed it in and took S317, S316 passed by its server-reviewer since, '
        'and grok read by you up to that pass,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            await world.state.item(
              coordinator.token,
              'grok',
              kind: StateItemKind.feature,
              title: 'Grok replaces Cursor',
              markdown: 'The owner: hold the Cursor work.',
            );
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            final reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S101', 'Before them'),
            );
            await world.watchWith(implementer, 'unit S101 is yours');
            for (final (name, title) in [
              ('S316', 'Grok on the contract'),
              ('S317', 'Grok\'s accounts'),
            ]) {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf(name, title),
                item: 'grok',
              );
            }
            await world.units.drop(coordinator.token, 'S101');
            await world.endTurn(implementer);
            await world.watchWith(implementer, 'unit S316 is yours');
            await world.units.done(
              implementer.token,
              'S316',
              await world.patchAdding(coordinator, 'S316'),
              '',
            );
            await world.endTurn(implementer);
            await world.watchWith(reviewer, 'unit S316 to review, round 1');
            await world.watchWith(implementer, 'unit S317 is yours');
            await world.units.pass(reviewer.token, 'S316');
            await world.endTurn(reviewer);
            final passed = await world.viewOf(coordinator, 'grok');
            await world.state.read(
              coordinator.chatId,
              'grok',
              passed.version,
            );
          });

          group('when the implementer asks on S317 with --block,', () {
            late StateBlockView whole;
            late StateBlockView frame;

            setUpAll(() async {
              await world.units.ask(
                implementer.token,
                'S317',
                'Which account? I\'d take the owner\'s.',
                block: true,
              );
              whole = (await world.state.blockOf(coordinator.chatId, 'grok'))!;
              frame = await world.viewOf(coordinator, 'grok');
            });

            test(
              'then grok\'s history has S317\'s line once, each line naming its unit and the owner\'s words none.',
              () {
                expect(
                  [for (final line in whole.lines) (line.unit, line.text)],
                  [
                    ('S316', 'S316 · passed, round 1'),
                    ('S317', 'S317 · server-implementer works on it'),
                    ('S316', 'S316 · in review, round 1 · server-reviewer'),
                    ('S316', 'S316 · server-implementer works on it'),
                    ('S317', 'S317 · queued for server-implementer'),
                    ('S316', 'S316 · queued for server-implementer'),
                    (null, 'The owner: hold the Cursor work.'),
                  ],
                );
              },
            );

            test(
              'then grok\'s members are the implementer alone, as S317 has them.',
              () {
                expect(
                  [for (final member in whole.members) member.name],
                  ['server-implementer'],
                );
              },
            );

            test('then grok carries no news since you read it.', () {
              expect(frame.news, isNull);
            });
          });
        },
      );

      group(
        'Given the coordinator\'s feature keys, with L81, a light unit, under it, which its light-implementer works on,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate light;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            await world.state.item(
              coordinator.token,
              'keys',
              kind: StateItemKind.feature,
              title: 'Keys in one place',
              markdown: 'The owner: one place for the keys.',
            );
            light = await world.member(
              coordinator,
              'implementer',
              name: 'light-implementer',
            );
            await world.units.add(
              coordinator.token,
              member: 'light-implementer',
              brief: briefOf('L81', 'A light one'),
              item: 'keys',
            );
            await world.watchWith(light, 'unit L81 is yours');
          });

          test(
            'when the light-implementer hands it in, '
            'then keys says to you that L81 is with its coordinator, round 1.',
            () async {
              await world.units.done(
                light.token,
                'L81',
                await world.patchAdding(coordinator, 'L81'),
                '',
              );

              final keys = await world.state.blockOf(
                coordinator.chatId,
                'keys',
              );

              expect(
                keys?.lines.first.text,
                'L81 · with its coordinator, round 1',
              );
            },
          );
        },
      );

      group(
        'Given the coordinator\'s feature grok, with S316 and S317 under it for its server-implementer, which works on S101,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            final implementer = await world.member(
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
              brief: briefOf('S101', 'Before them'),
            );
            await world.watchWith(implementer, 'unit S101 is yours');
            for (final (name, title) in [
              ('S316', 'Grok replaces Cursor'),
              ('S317', 'Grok\'s accounts'),
            ]) {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf(name, title),
                item: 'grok',
              );
            }
          });

          group(
            'when the server restarts with grok\'s folder as a server before S331 left it, v1 "The owner: hold the Cursor work.", v2 "S316 · queued for server-implementer", v3 "S317 · queued for server-implementer", v4 the owner\'s words again, v5 "S316 · server-implementer works on it" and v6 "S317 · queued for server-implementer" again, '
            'and marks them,',
            () {
              late StateBlockView whole;
              late StateBlockView frame;
              late List<String> files;

              setUpAll(() async {
                final folder = world.itemFolderOf(coordinator, 'grok');
                final marked = File('${world.directory}/state/.lines-marked');
                final before = File('${world.directory}/state/.lines-before');
                await world.restart(
                  whileDown: () async {
                    await Directory(folder).delete(recursive: true);
                    for (final file in [marked, before]) {
                      if (file.existsSync()) await file.delete();
                    }
                    for (final (version, line) in [
                      (1, 'The owner: hold the Cursor work.'),
                      (2, 'S316 · queued for server-implementer'),
                      (3, 'S317 · queued for server-implementer'),
                      (4, 'The owner: hold the Cursor work.'),
                      (5, 'S316 · server-implementer works on it'),
                      (6, 'S317 · queued for server-implementer'),
                    ]) {
                      await _versionNamingNoUnit(
                        folder,
                        version,
                        line,
                        title: 'Grok replaces Cursor',
                        at: DateTime.utc(2026, 12, 3, 17, 53, version),
                      );
                    }
                  },
                );
                await until(marked.existsSync, what: 'the marks');
                whole = (await world.state.blockOf(
                  coordinator.chatId,
                  'grok',
                ))!;
                frame = await world.viewOf(coordinator, 'grok');
                files = [
                  for (final entry in Directory(folder).listSync())
                    entry.path.substring(entry.path.lastIndexOf('/') + 1),
                ]..sort();
              });

              test(
                'then grok\'s history reads v4 and v6 as none, each line naming its unit and the owner\'s words none.',
                () {
                  expect(
                    [
                      for (final line in whole.lines)
                        (line.version, line.unit, line.text),
                    ],
                    [
                      (5, 'S316', 'S316 · server-implementer works on it'),
                      (3, 'S317', 'S317 · queued for server-implementer'),
                      (2, 'S316', 'S316 · queued for server-implementer'),
                      (1, null, 'The owner: hold the Cursor work.'),
                    ],
                  );
                },
              );

              test(
                'then grok\'s frame, as the strip draws it, shows v5 as its newest line.',
                () {
                  expect(
                    [for (final line in frame.lines) (line.version, line.unit)],
                    [(5, 'S316')],
                  );
                },
              );

              test('then grok keeps its six versions, at v6.', () {
                expect(
                  [
                    whole.version,
                    files.where((name) => name.endsWith('.md')).toList(),
                  ],
                  [
                    6,
                    ['v1.md', 'v2.md', 'v3.md', 'v4.md', 'v5.md', 'v6.md'],
                  ],
                );
              });
            },
          );
        },
      );

      group(
        'Given the coordinator\'s feature grok, with S316 and S317 under it for its server-implementer, which works on S101,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            final implementer = await world.member(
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
              brief: briefOf('S101', 'Before them'),
            );
            await world.watchWith(implementer, 'unit S101 is yours');
            for (final (name, title) in [
              ('S316', 'Grok replaces Cursor'),
              ('S317', 'Grok\'s accounts'),
            ]) {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf(name, title),
                item: 'grok',
              );
            }
          });

          group(
            'when the server restarts with grok\'s folder as a marking of the versions from before S331 stopped short of it left it, v1 "The owner: hold the Cursor work." and v2 "S316 · queued for server-implementer" from before S331, and v3 the coordinator\'s own words since, "S316 · landed as 4f1c2e0, S317 next", '
            'and marks them,',
            () {
              late StateBlockView whole;

              setUpAll(() async {
                final folder = world.itemFolderOf(coordinator, 'grok');
                final marked = File('${world.directory}/state/.lines-marked');
                final grok = await StateBlock.db.findFirstRow(
                  sessionBuilder.build(),
                  where: (t) =>
                      t.chatId.equals(coordinator.chatId) &
                      t.block.equals('grok'),
                );
                await world.restart(
                  whileDown: () async {
                    await Directory(folder).delete(recursive: true);
                    if (marked.existsSync()) await marked.delete();
                    for (final (version, line) in [
                      (1, 'The owner: hold the Cursor work.'),
                      (2, 'S316 · queued for server-implementer'),
                      (3, 'S316 · landed as 4f1c2e0, S317 next'),
                    ]) {
                      await _versionNamingNoUnit(
                        folder,
                        version,
                        line,
                        title: 'Grok replaces Cursor',
                        at: DateTime.utc(2026, 12, 3, 17, 53, version),
                      );
                    }
                    // As the stopped marking left it: grok's versions up to
                    // v2 are older than S331.
                    await File(
                      '${world.directory}/state/.lines-before',
                    ).writeAsString(jsonEncode({'${grok!.id}': 2}));
                  },
                );
                await until(marked.existsSync, what: 'the marks');
                whole = (await world.state.blockOf(
                  coordinator.chatId,
                  'grok',
                ))!;
              });

              test(
                'then grok\'s history reads v3 as the item\'s own words, and v2 as S316\'s.',
                () {
                  expect(
                    [
                      for (final line in whole.lines)
                        (line.version, line.unit, line.text),
                    ],
                    [
                      (3, null, 'S316 · landed as 4f1c2e0, S317 next'),
                      (2, 'S316', 'S316 · queued for server-implementer'),
                      (1, null, 'The owner: hold the Cursor work.'),
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given the coordinator\'s feature grok, with S316 under it for its server-implementer, which works on S101,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            final implementer = await world.member(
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
              brief: briefOf('S101', 'Before them'),
            );
            await world.watchWith(implementer, 'unit S101 is yours');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S316', 'Grok replaces Cursor'),
              item: 'grok',
            );
          });

          group(
            'when the server restarts with grok\'s folder as a server before S331 left it, v1 "S316 · queued for server-implementer" and v2 the coordinator\'s own words, "S316 · waiting on CI, S317 next", '
            'and marks them,',
            () {
              late StateBlockView whole;

              setUpAll(() async {
                final folder = world.itemFolderOf(coordinator, 'grok');
                final marked = File('${world.directory}/state/.lines-marked');
                final before = File('${world.directory}/state/.lines-before');
                await world.restart(
                  whileDown: () async {
                    await Directory(folder).delete(recursive: true);
                    for (final file in [marked, before]) {
                      if (file.existsSync()) await file.delete();
                    }
                    for (final (version, line) in [
                      (1, 'S316 · queued for server-implementer'),
                      (2, 'S316 · waiting on CI, S317 next'),
                    ]) {
                      await _versionNamingNoUnit(
                        folder,
                        version,
                        line,
                        title: 'Grok replaces Cursor',
                        at: DateTime.utc(2026, 12, 3, 17, 53, version),
                      );
                    }
                  },
                );
                await until(marked.existsSync, what: 'the marks');
                whole = (await world.state.blockOf(
                  coordinator.chatId,
                  'grok',
                ))!;
              });

              test(
                'then grok\'s history reads v2 as the item\'s own words, and v1 as S316\'s.',
                () {
                  expect(
                    [
                      for (final line in whole.lines)
                        (line.version, line.unit, line.text),
                    ],
                    [
                      (2, null, 'S316 · waiting on CI, S317 next'),
                      (1, 'S316', 'S316 · queued for server-implementer'),
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given the coordinator\'s feature grok, with S316 under it for its server-implementer, which works on S101, '
        'and its feature sync, in its own words, written before its team came,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            await world.state.item(
              coordinator.token,
              'sync',
              kind: StateItemKind.feature,
              title: 'Sync',
              markdown: 'Waiting on CI',
            );
            final implementer = await world.member(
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
              brief: briefOf('S101', 'Before them'),
            );
            await world.watchWith(implementer, 'unit S101 is yours');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S316', 'Grok replaces Cursor'),
              item: 'grok',
            );
          });

          group(
            'when the server restarts with grok\'s folder as a server before S331 left it, v1 "The owner: hold the Cursor work.", v2 "S316 · queued for server-implementer" and v3 the owner\'s words again, its v1\'s record unreadable as the start marks them, '
            'and restarts again with that record whole,',
            () {
              late StateBlockView whole;

              setUpAll(() async {
                final folder = world.itemFolderOf(coordinator, 'grok');
                final state = '${world.directory}/state';
                final marked = File('$state/.lines-marked');
                final before = File('$state/.lines-before');
                final record = File('$folder/v1.json');
                late String kept;
                await world.restart(
                  whileDown: () async {
                    await Directory(folder).delete(recursive: true);
                    for (final file in [marked, before]) {
                      if (file.existsSync()) await file.delete();
                    }
                    for (final (version, line) in [
                      (1, 'The owner: hold the Cursor work.'),
                      (2, 'S316 · queued for server-implementer'),
                      (3, 'The owner: hold the Cursor work.'),
                    ]) {
                      await _versionNamingNoUnit(
                        folder,
                        version,
                        line,
                        title: 'Grok replaces Cursor',
                        at: DateTime.utc(2026, 12, 3, 17, 53, version),
                      );
                    }
                    kept = await record.readAsString();
                    await record.writeAsString('{"at": ');
                  },
                );
                // The marking ended: sync's marked, grok's left to the next
                // start, or every item's taken as marked.
                await until(
                  () =>
                      marked.existsSync() ||
                      (before.existsSync() &&
                          (jsonDecode(before.readAsStringSync()) as Map)
                                  .length ==
                              1),
                  what: 'the marking\'s end',
                );
                await world.restart(
                  whileDown: () => record.writeAsString(kept),
                );
                await until(marked.existsSync, what: 'the marks');
                whole = (await world.state.blockOf(
                  coordinator.chatId,
                  'grok',
                ))!;
              });

              test(
                'then grok\'s history reads v3 as none, its owner\'s words repeated.',
                () {
                  expect(
                    [for (final line in whole.lines) (line.version, line.unit)],
                    [(2, 'S316'), (1, null)],
                  );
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

/// Writes version [version] of the item in [folder], [line], as a server
/// before S331 wrote each, and one since writes the item's own words: its
/// record with its time [at], its title, no members, in progress, as a
/// feature, and naming no unit (mechanics only).
Future<void> _versionNamingNoUnit(
  String folder,
  int version,
  String line, {
  required String title,
  required DateTime at,
}) async {
  await Directory(folder).create(recursive: true);
  await File('$folder/v$version.json').writeAsString(
    jsonEncode({
      'at': at.toIso8601String(),
      'title': title,
      'members': const <Object>[],
      'dropped': false,
      'kind': 'feature',
    }),
  );
  await File('$folder/v$version.md').writeAsString('$line\n');
}
