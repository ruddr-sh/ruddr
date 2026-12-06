import 'dart:io';

import 'package:ruddr_server/src/agents/left_out.dart';
import 'package:ruddr_server/src/agents/shortcut_lists.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../hc/support/waits.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;

/// A box's lists (S230; shortcuts.md, Each agent lists its own): each
/// agent asked headless, as its kit recorded it, with its chat's own
/// launch flags, so what its role leaves out stays out; the answer kept by
/// agent, folder and role, so a list opens at once, and asked again at
/// each new session.
void main() {
  /// The lists that ask [kind]'s agent as its kit recorded it, each run
  /// adding a line to [runs], its flags kept in [flagsTo], with each
  /// answer's time one second after the last's. With [gate], each run
  /// first adds a line to [begun], then answers once [gate] exists.
  ShortcutLists listsOf(
    AgentKind kind, {
    String runs = '/dev/null',
    String flagsTo = '/dev/null',
    String? gate,
    String begun = '/dev/null',
  }) {
    var seconds = 0;
    final played = Player(
      Kit.named(kind.name),
    ).programTaking('shortcuts.jsonl', runs: runs, flagsTo: flagsTo);
    final lists = ShortcutLists(
      programs: {
        kind: [
          if (gate != null) ...[
            '/bin/sh',
            '-c',
            'echo begun >> "\$1"; '
                'while [ ! -e "\$0" ]; do sleep 0.02; done; shift; exec "\$@"',
            gate,
            begun,
          ],
          ...played,
        ],
      },
      versionOf: (_) => kind == AgentKind.codex ? '0.169.0' : null,
      now: () => DateTime.utc(2026, 11, 28, 12, 0, seconds++),
    );
    addTearDown(lists.close);
    return lists;
  }

  /// The names of [shortcuts], in order.
  List<String> names(List<AgentShortcut> shortcuts) => [
    for (final shortcut in shortcuts) shortcut.name,
  ];

  const kiwiOff = LeftOut(skills: ['probe-kiwi']);

  group(
    'Given Claude\'s recorded lists, asked in a folder holding the probe\'s skills and its command, in a role that leaves out probe-kiwi,',
    () {
      group('when a box asks for them,', () {
        late ChatShortcuts listed;
        late List<String> flags;

        setUpAll(() async {
          final kept = '${(await scratchFolder()).path}/flags';
          listed = await listsOf(
            AgentKind.claude,
            flagsTo: kept,
          ).watch(AgentKind.claude, (await scratchFolder()).path, kiwiOff).last;
          flags = File(kept).readAsLinesSync();
        });

        test(
          'then its skills are its /skills menu\'s and its own built-in ones, each with where it comes from.',
          () {
            expect(
              [
                for (final skill in listed.skills)
                  if (skill.name.startsWith('probe-') ||
                      skill.name == 'simplify')
                    (skill.name, skill.source),
              ],
              [
                ('probe-user', ShortcutSource.user),
                ('probe-pineapple', ShortcutSource.project),
                ('probe-mango', ShortcutSource.project),
                ('simplify', ShortcutSource.agent),
              ],
            );
          },
        );

        test(
          'then its commands are its initialize\'s others, less those its terminal keeps.',
          () {
            expect(
              names(listed.commands),
              containsAll(['compact', 'context', 'clear']),
            );
            expect(listed.kept.where(names(listed.commands).contains), isEmpty);
          },
        );

        test(
          'then the commands its terminal keeps are named apart, model and effort for its card.',
          () {
            expect(
              listed.kept,
              containsAll(['config', 'model', 'effort', 'color']),
            );
            expect(listed.card, ['effort', 'model']);
          },
        );

        test(
          'then its talk runs with every hook off, and probe-kiwi off, as its launch turns it off.',
          () {
            expect(flags.sublist(flags.indexOf('--settings')), [
              '--settings',
              '{"disableAllHooks":true,"skillOverrides":{"probe-kiwi":"off"}}',
            ]);
          },
        );

        test(
          'then probe-kiwi is in neither list.',
          () {
            expect([
              ...names(listed.skills),
              ...names(listed.commands),
            ], isNot(contains('probe-kiwi')));
          },
        );
      });
    },
  );

  group(
    'Given Codex\'s recorded lists, asked in a folder holding the probe\'s skills, in a role that leaves out probe-kiwi, on Codex 0.169,',
    () {
      group('when a box asks for them,', () {
        late ChatShortcuts listed;
        late List<String> flags;

        setUpAll(() async {
          final kept = '${(await scratchFolder()).path}/flags';
          listed = await listsOf(
            AgentKind.codex,
            flagsTo: kept,
          ).watch(AgentKind.codex, (await scratchFolder()).path, kiwiOff).last;
          flags = File(kept).readAsLinesSync();
        });

        test(
          'then its skills are its skills/list\'s that are on, each with where it comes from.',
          () {
            expect(
              [
                for (final skill in listed.skills)
                  if (skill.name.startsWith('probe-') ||
                      skill.name == 'imagegen')
                    (skill.name, skill.source),
              ],
              [
                ('probe-pineapple', ShortcutSource.project),
                ('probe-user', ShortcutSource.user),
                ('imagegen', ShortcutSource.agent),
              ],
            );
          },
        );

        test(
          'then its commands are its piece\'s for 0.169, less those its terminal keeps.',
          () {
            expect(
              names(listed.commands),
              allOf(
                containsAll(['compact', 'status', 'new', 'goal']),
                isNot(contains('model')),
                isNot(contains('diff')),
              ),
            );
          },
        );

        test(
          'then its talk turns probe-kiwi off with the -c flag its launch passes.',
          () {
            expect(
              flags,
              containsAllInOrder([
                'app-server',
                '-c',
                'skills.config=[{name="probe-kiwi",enabled=false}]',
              ]),
            );
          },
        );

        test(
          'then probe-kiwi, which Codex lists as off, is in neither list.',
          () {
            expect([
              ...names(listed.skills),
              ...names(listed.commands),
            ], isNot(contains('probe-kiwi')));
          },
        );
      });
    },
  );

  group(
    'Given Grok\'s recorded lists, asked with its folder trust off, in a folder of its own holding the probe\'s skills and Claude\'s command, with a skill of yours,',
    () {
      group('when a box asks for them,', () {
        late ChatShortcuts listed;
        late List<String> flags;

        setUpAll(() async {
          final kept = '${(await scratchFolder()).path}/flags';
          listed = await listsOf(AgentKind.grok, flagsTo: kept)
              .watch(
                AgentKind.grok,
                (await scratchFolder()).path,
                const LeftOut(),
              )
              .last;
          flags = File(kept).readAsLinesSync();
        });

        test('then Grok was asked by its grok inspect --json.', () {
          expect(flags, ['inspect', '--json']);
        });

        test(
          'then its skills are the folder\'s, its command among them, then yours, each with where it comes from.',
          () {
            expect(
              [for (final skill in listed.skills) (skill.name, skill.source)],
              [
                ('probe-kiwi', ShortcutSource.project),
                ('probe-pineapple', ShortcutSource.project),
                ('probe-mango', ShortcutSource.project),
                ('probe-user', ShortcutSource.user),
              ],
            );
          },
        );

        test(
          'then its commands are Grok\'s own, /compact and /new among them, and none its terminal keeps, as /resume and /fork.',
          () {
            expect(
              [
                [
                  for (final name in names(listed.commands))
                    if (const {'compact', 'new', 'resume', 'fork'}.contains(
                      name,
                    ))
                      name,
                ],
                {
                  for (final command in listed.commands) command.source,
                }.toList(),
              ],
              [
                ['new', 'compact'],
                [ShortcutSource.agent],
              ],
            );
          },
        );

        test(
          'then the commands its terminal keeps are named apart, /fork among them, /model and /effort its card\'s.',
          () {
            expect(
              [
                [
                  for (final name in listed.kept)
                    if (const {
                      'model',
                      'effort',
                      'resume',
                      'quit',
                      'fork',
                    }.contains(name))
                      name,
                ],
                listed.card,
              ],
              [
                ['effort', 'fork', 'model', 'quit', 'resume'],
                ['effort', 'model'],
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given a Grok whose inspect lists two skills, probe-run you can run as a command and probe-docs you can\'t,',
    () {
      late ShortcutLists lists;
      late String folder;

      setUp(() async {
        folder = (await scratchFolder()).path;
        final grok = File('$folder/grok.sh')
          ..writeAsStringSync(
            'printf \'%s\\n\' \'{"skills":['
            '{"name":"probe-run","description":"Runs.",'
            '"source":{"type":"user"},"userInvocable":true},'
            '{"name":"probe-docs","description":"Reads docs.",'
            '"source":{"type":"bundled"},"userInvocable":false}]}\'\n',
          );
        lists = ShortcutLists(
          programs: {
            AgentKind.grok: ['/bin/sh', grok.path],
          },
        );
        addTearDown(lists.close);
      });

      test(
        'when a box asks for its lists, '
        'then its skills are probe-run alone, as a command runs none other.',
        () async {
          final listed = await lists
              .watch(AgentKind.grok, folder, const LeftOut())
              .last;

          expect(names(listed.skills), ['probe-run']);
        },
      );
    },
  );

  group('Given Antigravity whose skills command ends refused,', () {
    late ShortcutLists lists;
    late String folder;

    setUp(() async {
      folder = (await scratchFolder()).path;
      final antigravity = File('$folder/agy.sh')
        ..writeAsStringSync(
          'printf \'%s\\n\' \'{"status":"ERROR",'
          '"error":"Could not open session"}\'\n',
        );
      lists = ShortcutLists(
        programs: {
          AgentKind.antigravity: ['/bin/sh', antigravity.path],
        },
      );
      addTearDown(lists.close);
    });

    test(
      'when a box asks for its lists, '
      'then the box is told they\'re unavailable, and nothing else fails.',
      () async {
        await expectLater(
          lists.watch(AgentKind.antigravity, folder, const LeftOut()).last,
          throwsA(
            isA<AgentException>().having(
              (error) => error.kind,
              'kind',
              AgentErrorKind.unavailable,
            ),
          ),
        );
      },
    );
  });

  group(
    'Given Codex\'s lists asked for a box of session a, in a role that leaves out probe-kiwi, its answer held back until a gate opens,',
    () {
      late ShortcutLists lists;
      late String runs;
      late String gate;
      late String folder;
      late Future<ChatShortcuts> first;

      setUp(() async {
        final scratch = (await scratchFolder()).path;
        runs = '$scratch/runs';
        gate = '$scratch/gate';
        final begun = '$scratch/begun';
        folder = (await scratchFolder()).path;
        lists = listsOf(AgentKind.codex, runs: runs, gate: gate, begun: begun);
        first = lists
            .watch(AgentKind.codex, folder, kiwiOff, session: 'a')
            .last;
        await until(
          () => File(begun).existsSync(),
          what: 'session a\'s ask under way',
        );
      });

      group('when a box of session b opens them before that answer,', () {
        setUp(() async {
          final second = lists
              .watch(AgentKind.codex, folder, kiwiOff, session: 'b')
              .last;
          File(gate).createSync();
          await Future.wait([first, second]);
        });

        test('then Codex is asked for each session.', () {
          expect(File(runs).readAsLinesSync(), hasLength(2));
        });
      });
    },
  );

  group(
    'Given Codex\'s lists asked once for a box of session a, in a role that leaves out probe-kiwi,',
    () {
      late ShortcutLists lists;
      late String runs;
      late String folder;
      late ChatShortcuts first;

      setUp(() async {
        runs = '${(await scratchFolder()).path}/runs';
        lists = listsOf(AgentKind.codex, runs: runs);
        folder = (await scratchFolder()).path;
        first = await lists
            .watch(AgentKind.codex, folder, kiwiOff, session: 'a')
            .last;
      });

      group('when a box of session a opens them again,', () {
        late List<ChatShortcuts> given;

        setUp(() async {
          given = await lists
              .watch(AgentKind.codex, folder, kiwiOff, session: 'a')
              .toList();
        });

        test('then they come once, as they were kept.', () {
          expect(
            [
              for (final each in given) each.askedAt,
            ],
            [first.askedAt],
          );
        });

        test('then Codex isn\'t asked again.', () {
          expect(File(runs).readAsLinesSync(), hasLength(1));
        });
      });

      group('when a box of session b opens them,', () {
        late List<ChatShortcuts> given;

        setUp(() async {
          given = await lists
              .watch(AgentKind.codex, folder, kiwiOff, session: 'b')
              .toList();
        });

        test(
          'then the kept ones come first, then Codex\'s answer asked anew.',
          () {
            expect(
              [for (final each in given) each.askedAt],
              [first.askedAt, isNot(first.askedAt)],
            );
          },
        );

        test('then Codex is asked again.', () {
          expect(File(runs).readAsLinesSync(), hasLength(2));
        });
      });
    },
  );
}
