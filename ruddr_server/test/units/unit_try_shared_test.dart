@Timeout(Duration(minutes: 3))
library;

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show Teammate;
import 'support/try_team.dart';

/// A try two agents wait for (S721): each asked for the same tests, from one
/// folder as it stood, so one run answers both. Each is woken once it ends;
/// one that takes it back, or goes, stops waiting for it alone, and its run
/// is stopped once nobody waits for it.
void main() {
  withServerpod(
    'A try two agents wait for',
    (sessionBuilder, _) {
      group(
        'Given server-implementer\'s try of test/1_test.dart from its folder on GitHub, its run under way, and server-reviewer\'s ask of the same from there since,',
        () {
          late TryTeam team;
          late int number;
          late String joined;

          setUp(() async {
            team = await _team(sessionBuilder);
            final folder = await team.folder('lands');
            number = numberIn(
              await _ask(team, team.implementer, folder, ['test/1_test.dart']),
            );
            await team.runs(
              _branch(number),
              run: '91',
              jobs: {'deal': 'pass', 'app 1': 'running'},
            );
            joined = await _ask(team, team.reviewer, folder, [
              'test/1_test.dart',
            ]);
          });

          test(
            'when its run ends with its test passed, '
            'then server-reviewer had been given that try, and both are woken with what it came to.',
            () async {
              await _passes(team, '91');
              await team.aMinutePasses();
              final passed = contains(' · try $number passed · 1 test · ');

              expect(
                [
                  joined,
                  await team.told(team.implementer),
                  await team.told(team.reviewer),
                ],
                [
                  startsWith('try $number · asked for already · on GitHub · '),
                  [passed],
                  [passed],
                ],
              );
            },
          );

          test(
            'when the server starts again, and its run ends with its test passed, '
            'then both are woken with what it came to.',
            () async {
              await team.world.restart();
              await team.world.tries.idle;
              await _passes(team, '91');
              await team.aMinutePasses();
              final passed = contains(' · try $number passed · 1 test · ');

              expect(
                [
                  await team.told(team.implementer),
                  await team.told(team.reviewer),
                ],
                [
                  [passed],
                  [passed],
                ],
              );
            },
          );

          test(
            'when server-implementer drops it, and its run ends with its test passed, '
            'then server-implementer is told it goes on, and server-reviewer alone is woken.',
            () async {
              final dropped = await _drop(team, team.implementer, number);
              await _passes(team, '91');
              await team.aMinutePasses();
              final told = await team.told(team.reviewer);

              expect(
                [dropped, told, _wakesOf(team, team.implementer)],
                [
                  'try $number · dropped · it goes on, as another waits for it',
                  [contains(' · try $number passed · 1 test · ')],
                  isEmpty,
                ],
              );
              expect(team.gh.callsOf('run cancel'), isEmpty);
            },
          );

          test(
            'when server-implementer drops it twice, '
            'then the second is refused, as it took it back already.',
            () async {
              await _drop(team, team.implementer, number);

              expect(
                await _refusalOf(_drop(team, team.implementer, number)),
                'you took try $number back already',
              );
            },
          );

          test(
            'when both drop it, '
            'then the second is told its run is stopped, and its branch is gone.',
            () async {
              await _drop(team, team.implementer, number);
              final second = await _drop(team, team.reviewer, number);

              expect(second, 'try $number · dropped · its run is stopped');
              expect(team.gh.callsOf('run cancel'), [
                ['run', 'cancel', '91'],
              ]);
              expect(await team.branches(), isEmpty);
            },
          );

          test(
            'when server-implementer\'s chat is deleted, and its run ends with its test passed, '
            'then server-reviewer is woken with what it came to.',
            () async {
              await team.world.delete(team.implementer);
              await _passes(team, '91');
              await team.aMinutePasses();

              expect(await team.told(team.reviewer), [
                contains(' · try $number passed · 1 test · '),
              ]);
              expect(team.gh.callsOf('run cancel'), isEmpty);
            },
          );

          test(
            'when server-implementer\'s chat is deleted, and server-reviewer drops it, '
            'then its run is stopped, and its branch is gone.',
            () async {
              await team.world.delete(team.implementer);
              final dropped = await _drop(team, team.reviewer, number);

              expect(dropped, 'try $number · dropped · its run is stopped');
              expect(team.gh.callsOf('run cancel'), [
                ['run', 'cancel', '91'],
              ]);
              expect(await team.branches(), isEmpty);
            },
          );

          test(
            'when both their chats are deleted, '
            'then its run is stopped, and its branch is gone.',
            () async {
              await team.world.delete(team.implementer);
              await team.world.delete(team.reviewer);
              await team.gone(_branch(number));

              expect(team.gh.callsOf('run cancel'), [
                ['run', 'cancel', '91'],
              ]);
            },
          );

          test(
            'when each drops its own wake of it, '
            'then its run is stopped, and its branch is gone.',
            () async {
              for (final asker in [team.implementer, team.reviewer]) {
                await team.world.wakes.drop(
                  asker.token,
                  _codeIn(await team.world.wakes.list(asker.token)),
                );
              }
              await team.gone(_branch(number));

              expect(team.gh.callsOf('run cancel'), [
                ['run', 'cancel', '91'],
              ]);
            },
          );
        },
      );

      group(
        'Given one machine for a project\'s tries, a try on it, and server-implementer\'s try of test/1_test.dart from another folder in line, which server-reviewer asked for too,',
        () {
          late TryTeam team;
          late String folder;
          late int running;
          late int shared;

          setUp(() async {
            team = await _team(sessionBuilder);
            folder = await team.folder('lands-2');
            running = numberIn(
              await _ask(
                team,
                team.implementer,
                await team.folder('lands'),
                ['test/1_test.dart'],
              ),
            );
            shared = numberIn(
              await _ask(team, team.implementer, folder, ['test/1_test.dart']),
            );
            await _ask(team, team.reviewer, folder, ['test/1_test.dart']);
          });

          test(
            'when server-implementer asks for its test again as that folder moved on, and the one on GitHub ends, '
            'then the older goes for server-reviewer, and server-implementer waits for the new one alone.',
            () async {
              await team.write(folder, {'test/1_test.dart': 'moved on\n'});
              final asked = await _ask(team, team.implementer, folder, [
                'test/1_test.dart',
              ]);
              await team.runs(
                _branch(running),
                run: '91',
                jobs: {'deal': 'pass'},
              );
              await _passes(team, '91');
              await team.aMinutePasses();
              await team.told(team.implementer);

              expect(asked, contains(' · takes try $shared\'s place, '));
              expect(await team.branches(), [_branch(shared)]);
              expect(
                [
                  await team.world.wakes.list(team.implementer.token),
                  await team.world.wakes.list(team.reviewer.token),
                ],
                [
                  endsWith(' · wakes you once try ${numberIn(asked)} ends'),
                  endsWith(' · wakes you once try $shared ends'),
                ],
              );
            },
          );

          test(
            'when server-implementer drops it, and the one on GitHub ends, '
            'then it goes for server-reviewer.',
            () async {
              await _drop(team, team.implementer, shared);
              await team.runs(
                _branch(running),
                run: '91',
                jobs: {'deal': 'pass'},
              );
              await _passes(team, '91');
              await team.aMinutePasses();

              expect(await team.branches(), [_branch(shared)]);
            },
          );
        },
      );

      group(
        'Given one machine for a project\'s tries, a try on it, server-implementer\'s try of test/1_test.dart in line since 10:01, another since 10:02, '
        'and server-reviewer\'s of the first one\'s folder as it moved on, since 10:03,',
        () {
          late TryTeam team;
          late DateTime clock;
          late String folder;
          late int running;
          late int first;
          late int moved;

          setUp(() async {
            clock = DateTime.utc(2026, 12, 24, 10);
            team = await _team(sessionBuilder, now: () => clock);
            running = numberIn(
              await _ask(
                team,
                team.implementer,
                await team.folder('lands'),
                ['test/1_test.dart'],
              ),
            );
            clock = DateTime.utc(2026, 12, 24, 10, 1);
            folder = await team.folder('lands-2');
            first = numberIn(
              await _ask(team, team.implementer, folder, ['test/1_test.dart']),
            );
            clock = DateTime.utc(2026, 12, 24, 10, 2);
            await _ask(
              team,
              team.implementer,
              await team.folder('lands-3'),
              ['test/1_test.dart'],
            );
            clock = DateTime.utc(2026, 12, 24, 10, 3);
            await team.write(folder, {'test/1_test.dart': 'moved on\n'});
            moved = numberIn(
              await _ask(team, team.reviewer, folder, ['test/1_test.dart']),
            );
          });

          test(
            'when server-implementer asks for that one too, and the one on GitHub ends, '
            'then it takes the place of server-implementer\'s first, and goes next.',
            () async {
              final joined = await _ask(team, team.implementer, folder, [
                'test/1_test.dart',
              ]);
              await team.runs(
                _branch(running),
                run: '91',
                jobs: {'deal': 'pass'},
              );
              await _passes(team, '91');
              await team.aMinutePasses();

              expect(
                joined,
                startsWith(
                  'try $moved · asked for already · '
                  'takes try $first\'s place, next in line · ',
                ),
              );
              expect(await team.branches(), ['try/server-reviewer-$moved']);
            },
          );
        },
      );

      group(
        'Given a push of server-implementer\'s try on its way to GitHub, which is about to refuse it, and server-reviewer\'s ask of the same since,',
        () {
          late TryTeam team;
          late Future<String?> asking;
          late String joined;

          setUp(() async {
            team = await _team(sessionBuilder);
            final folder = await team.folder('lands');
            team.holdPushes(refusing: 'no new branches');
            asking = _refusalOf(
              _ask(team, team.implementer, folder, ['test/1_test.dart']),
            );
            await team.pushHeld();
            joined = await _ask(team, team.reviewer, folder, [
              'test/1_test.dart',
            ]);
          });

          test(
            'when GitHub refuses it, '
            'then server-implementer\'s call is refused with its words, and server-reviewer is woken with them.',
            () async {
              team.letPushes();
              final refused = await asking;
              await team.world.tries.idle;

              expect(
                [refused, await team.told(team.reviewer)],
                [
                  allOf(
                    startsWith('nothing was pushed: '),
                    contains('no new branches'),
                  ),
                  [
                    allOf(
                      contains(
                        ' · try ${numberIn(joined)} ran nothing, as its push '
                        'was refused: ',
                      ),
                      contains('no new branches'),
                    ),
                  ],
                ],
              );
              expect(_wakesOf(team, team.implementer), isEmpty);
            },
          );
        },
      );

      group(
        'Given a folder whose change holds a private word, which the push hook refuses,',
        () {
          late TryTeam team;
          late String folder;

          setUp(() async {
            team = await _team(sessionBuilder);
            team.refuses('a private word');
            folder = await team.folder(
              'lands',
              files: {'test/1_test.dart': 'a private word\n'},
            );
          });

          test(
            'when server-implementer and server-reviewer ask for its test at once, '
            'then both are refused with the hook\'s words, and neither waits for anything.',
            () async {
              final refused = await [
                for (final asker in [team.implementer, team.reviewer])
                  _refusalOf(
                    _ask(team, asker, folder, ['test/1_test.dart']),
                  ),
              ].wait;

              final hooks = allOf(
                startsWith('nothing was pushed: '),
                contains('holds a private word'),
              );
              expect(
                [
                  ...refused,
                  await team.world.wakes.list(team.implementer.token),
                  await team.world.wakes.list(team.reviewer.token),
                  await team.rows(),
                ],
                [hooks, hooks, 'no wakes asked', 'no wakes asked', isEmpty],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// A team whose tries run by `try.yml`, on one machine, main holding that
/// workflow and two tests, 1 and 2, its clock [now].
Future<TryTeam> _team(
  TestSessionBuilder sessionBuilder, {
  DateTime Function()? now,
}) => TryTeam.start(
  sessionBuilder,
  now: now,
  tries: 'tries: { workflow: try.yml, machines: 1 }',
  committed: const {
    '.github/workflows/try.yml': 'name: Try\n',
    'test/1_test.dart': '1\n',
    'test/2_test.dart': '2\n',
  },
);

/// [asker]'s try of [paths] from [folder]; returns its line.
Future<String> _ask(
  TryTeam team,
  Teammate asker,
  String folder,
  List<String> paths,
) => team.world.tries.ask(asker.token, folder, paths);

/// [asker]'s drop of try [number]; returns its line.
Future<String> _drop(TryTeam team, Teammate asker, int number) =>
    team.world.tries.drop(asker.token, '$number');

/// The branch of server-implementer's try [number].
String _branch(int number) => 'try/server-implementer-$number';

/// Has run [run] end with its one test passed.
Future<void> _passes(TryTeam team, String run) =>
    team.ends(run, report: {'result.json': passedWith(tests: 1)});

/// The name of the one wake [list] holds, as `w3`.
String _codeIn(String list) => list.split(' · ').first;

/// The lines of [teammate]'s wakes typed into its chat so far.
List<String> _wakesOf(TryTeam team, Teammate teammate) => [
  for (final lines in team.world.watchesOf(teammate))
    if (lines.first.startsWith('wake w')) lines.first,
];

/// The words [asking] is refused with; null for one that isn't.
Future<String?> _refusalOf(Future<String> asking) async {
  try {
    await asking;
    return null;
  } on AgentException catch (error) {
    return error.message;
  }
}
