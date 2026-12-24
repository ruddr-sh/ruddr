@Timeout(Duration(minutes: 3))
library;

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show until;
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/try_team.dart';

/// The tries nobody waits for any more (L595): one asked again as its
/// folder moved on takes the place of its asker's that waits still, and
/// `ruddr unit try --drop` takes one back, waiting or on GitHub. The one
/// that goes tells no one.
void main() {
  withServerpod(
    'The tries taken back',
    (sessionBuilder, _) {
      group(
        'Given one machine for a project\'s tries, server-implementer\'s try from a first folder on it, '
        'and three of its own in line since: one from a second folder, one of test/1_test.dart and test/2_test.dart from a third, and one from a fourth,',
        () {
          late TryTeam team;
          late DateTime clock;
          late String first;
          late String third;
          late String fourth;
          late int running;
          late int before;
          late int waiting;

          setUp(() async {
            clock = DateTime.utc(2026, 12, 24, 10);
            team = await _team(sessionBuilder, now: () => clock);
            first = await team.folder('lands');
            third = await team.folder('lands-3');
            fourth = await team.folder('lands-4');
            running = numberIn(await _ask(team, first, ['test/1_test.dart']));
            clock = DateTime.utc(2026, 12, 24, 10, 1);
            before = numberIn(
              await _ask(team, await team.folder('lands-2'), [
                'test/1_test.dart',
              ]),
            );
            clock = DateTime.utc(2026, 12, 24, 10, 2);
            waiting = numberIn(
              await _ask(team, third, ['test/1_test.dart', 'test/2_test.dart']),
            );
            clock = DateTime.utc(2026, 12, 24, 10, 3);
            await _ask(team, fourth, ['test/1_test.dart']);
            clock = DateTime.utc(2026, 12, 24, 10, 4);
          });

          test(
            'when it asks for the third\'s tests again, twice, as that folder moves on, '
            'then each takes the place of the one before it, ahead of the fourth\'s.',
            () async {
              await team.write(third, {'test/1_test.dart': 'moved on\n'});
              final second = await _ask(team, third, [
                'test/1_test.dart',
                'test/2_test.dart',
              ]);
              await team.write(third, {'test/1_test.dart': 'and again\n'});
              final last = await _ask(team, third, [
                'test/1_test.dart',
                'test/2_test.dart',
              ]);
              final behind = await _ask(team, fourth, ['test/1_test.dart']);

              expect(
                [second, last, behind],
                [
                  contains(' · takes try $waiting\'s place, 1 before it · '),
                  contains(
                    ' · takes try ${numberIn(second)}\'s place, 1 before it · ',
                  ),
                  contains(' · waits for room, 2 tries before it · '),
                ],
              );
            },
          );

          test(
            'when it asks for the third\'s tests again as that folder moved on, and the two before it end, '
            'then the new one goes, the older was never pushed, and nothing is told of it.',
            () async {
              await team.write(third, {'test/1_test.dart': 'moved on\n'});
              final asked = numberIn(
                await _ask(team, third, [
                  'test/1_test.dart',
                  'test/2_test.dart',
                ]),
              );
              await _passes(team, running, run: '91');
              await team.aMinutePasses();
              await _passes(team, before, run: '92');
              await team.aMinutePasses();
              final told = await team.told(team.implementer);

              expect(await team.branches(), [_branch(asked)]);
              expect(team.pushesOf(_branch(waiting)), isEmpty);
              expect(told, isNot(contains(contains('try $waiting '))));
              expect(
                await team.world.wakes.list(team.implementer.token),
                isNot(contains('try $waiting ')),
              );
            },
          );

          test(
            'when it asks for the third\'s tests again as that folder moved on, and the server starts again, '
            'then the new one keeps the older one\'s place, ahead of the fourth\'s.',
            () async {
              await team.write(third, {'test/1_test.dart': 'moved on\n'});
              await _ask(team, third, ['test/1_test.dart', 'test/2_test.dart']);
              await team.world.restart();
              await team.world.tries.idle;

              expect(
                [
                  await _ask(team, third, [
                    'test/1_test.dart',
                    'test/2_test.dart',
                  ]),
                  await _ask(team, fourth, ['test/1_test.dart']),
                ],
                [
                  contains(' · waits for room, 1 try before it · '),
                  contains(' · waits for room, 2 tries before it · '),
                ],
              );
            },
          );

          test(
            'when it asks for the third folder\'s whole test folder, '
            'then it takes the place of the one of its two tests.',
            () async {
              expect(
                await _ask(team, third, ['test']),
                contains(' · takes try $waiting\'s place, 1 before it · '),
              );
            },
          );

          test(
            'when it asks for one of the third\'s two tests, '
            'then it goes to the line\'s end.',
            () async {
              expect(
                await _ask(team, third, ['test/1_test.dart']),
                contains(' · waits for room, 3 tries before it · '),
              );
            },
          );

          test(
            'when it asks for another test of the third\'s, '
            'then it goes to the line\'s end.',
            () async {
              expect(
                await _ask(team, third, ['test/3_test.dart']),
                contains(' · waits for room, 3 tries before it · '),
              );
            },
          );

          test(
            'when it asks for the third\'s tests from a fifth folder, '
            'then it goes to the line\'s end.',
            () async {
              expect(
                await _ask(team, await team.folder('lands-5'), [
                  'test/1_test.dart',
                  'test/2_test.dart',
                ]),
                contains(' · waits for room, 3 tries before it · '),
              );
            },
          );

          test(
            'when server-reviewer asks for the third\'s tests, from that folder as it moved on, '
            'then it goes to the line\'s end.',
            () async {
              await team.write(third, {'test/1_test.dart': 'moved on\n'});

              expect(
                await team.world.tries.ask(team.reviewer.token, third, [
                  'test/1_test.dart',
                  'test/2_test.dart',
                ]),
                contains(' · waits for room, 3 tries before it · '),
              );
            },
          );

          test(
            'when it asks for the first\'s test again as that folder moved on, '
            'then it goes to the line\'s end, and the one on GitHub runs on.',
            () async {
              await team.write(first, {'test/1_test.dart': 'moved on\n'});
              final asked = await _ask(team, first, ['test/1_test.dart']);
              await team.aMinutePasses();

              expect(
                asked,
                contains(' · waits for room, 3 tries before it · '),
              );
              expect(await team.branches(), [_branch(running)]);
              expect(team.gh.callsOf('run cancel'), isEmpty);
            },
          );

          test(
            'when it asks for another test of the third\'s, and then for that folder\'s whole test folder, '
            'then the last takes the place of both.',
            () async {
              final other = numberIn(
                await _ask(team, third, ['test/3_test.dart']),
              );
              final whole = await _ask(team, third, ['test']);

              expect(
                whole,
                contains(
                  ' · takes the place of tries $waiting and $other, '
                  '1 before it · ',
                ),
              );
            },
          );

          test(
            'when the push hook refuses the third\'s tests as that folder moved on, '
            'then the older one keeps its place.',
            () async {
              team.refuses('a private word');
              await team.write(third, {'test/1_test.dart': 'a private word\n'});
              final refused = await _refusalOf(
                _ask(team, third, ['test/1_test.dart', 'test/2_test.dart']),
              );
              await team.write(third, {'test/1_test.dart': '1\n'});

              expect(refused, startsWith('nothing was pushed: '));
              expect(
                await _ask(team, third, [
                  'test/1_test.dart',
                  'test/2_test.dart',
                ]),
                startsWith(
                  'try $waiting · asked for already · waits for room, '
                  '1 try before it · ',
                ),
              );
            },
          );

          test(
            'when it drops the third\'s, '
            'then that one leaves the line, and it\'s told nothing was pushed.',
            () async {
              final dropped = await _drop(team, waiting);
              final behind = await _ask(team, fourth, ['test/1_test.dart']);

              expect(
                dropped,
                'try $waiting · dropped · nothing was pushed',
              );
              expect(
                behind,
                contains(' · waits for room, 1 try before it · '),
              );
              expect(
                await team.world.wakes.list(team.implementer.token),
                isNot(contains('try $waiting ')),
              );
            },
          );

          test(
            'when it drops the first\'s, its run under way, '
            'then that run is stopped, its branch is gone and the next goes.',
            () async {
              await team.runs(
                _branch(running),
                run: '91',
                jobs: {'deal': 'pass', 'app 1': 'running'},
              );
              final dropped = await _drop(team, running);
              await team.world.tries.idle;

              expect(dropped, 'try $running · dropped · its run is stopped');
              expect(team.gh.callsOf('run cancel'), [
                ['run', 'cancel', '91'],
              ]);
              expect(await team.branches(), [_branch(before)]);
            },
          );

          test(
            'when it drops the first\'s, and that run and the next\'s end, '
            'then it\'s told of the next\'s alone.',
            () async {
              await team.runs(
                _branch(running),
                run: '91',
                jobs: {'deal': 'pass', 'app 1': 'running'},
              );
              await _drop(team, running);
              await team.world.tries.idle;
              await team.ends(
                '91',
                report: {'result.json': passedWith(tests: 1)},
              );
              await _passes(team, before, run: '92');
              await team.aMinutePasses();

              expect(await team.told(team.implementer), [
                contains(' · try $before passed · '),
              ]);
            },
          );

          test(
            'when it drops the first\'s before GitHub lists its run, and a minute passes with it listed, '
            'then that run is stopped, and its branch is gone.',
            () async {
              final dropped = await _drop(team, running);
              final held = team.pushesOf(_branch(running));
              await team.runs(
                _branch(running),
                run: '91',
                jobs: {'deal': 'running'},
              );
              await team.aMinutePasses();

              expect(
                dropped,
                'try $running · dropped · its run is stopped once GitHub '
                'takes it, tried again each minute',
              );
              expect(held, ['made']);
              expect(team.gh.callsOf('run cancel'), [
                ['run', 'cancel', '91'],
              ]);
              expect(team.pushesOf(_branch(running)), ['made', 'gone']);
            },
          );

          test(
            'when it drops the first\'s with no connection to GitHub, the server starts again, and a minute passes with it back, '
            'then that run is stopped, its branch is gone, and it\'s told nothing.',
            () async {
              await team.runs(
                _branch(running),
                run: '91',
                jobs: {'deal': 'pass', 'app 1': 'running'},
              );
              await team.offline();
              await _drop(team, running);
              await team.world.restart(whileDown: team.online);
              await team.aMinutePasses();

              expect(team.gh.callsOf('run cancel'), [
                ['run', 'cancel', '91'],
              ]);
              expect(team.pushesOf(_branch(running)), ['made', 'gone']);
              expect(
                await team.world.wakes.list(team.implementer.token),
                isNot(contains('try $running ')),
              );
              expect(_wakesOf(team), isEmpty);
            },
          );

          test(
            'when the first\'s ends, and it drops the second\'s as its push is on its way, '
            'then that run is stopped once GitHub lists it, and its branch is gone.',
            () async {
              await _passes(team, running, run: '91');
              team.holdPushes();
              final minute = team.aMinutePasses();
              await team.pushHeld();
              final dropping = _drop(team, before);
              await _overIn(team, before);
              team.letPushes();
              await [minute, dropping].wait;
              await team.runs(
                _branch(before),
                run: '92',
                jobs: {'deal': 'running'},
              );
              await team.aMinutePasses();

              expect(team.gh.callsOf('run cancel'), [
                ['run', 'cancel', '92'],
              ]);
              expect(team.pushesOf(_branch(before)), ['made', 'gone']);
            },
          );

          test(
            'when it drops the first\'s once it ended, '
            'then it\'s refused, as that one is over.',
            () async {
              await _passes(team, running, run: '91');
              await team.aMinutePasses();

              expect(
                await _refusalOf(_drop(team, running)),
                'try $running is over already',
              );
            },
          );

          test(
            'when its coordinator drops the third\'s, '
            'then it\'s refused, and that one keeps its place.',
            () async {
              final refused = await _refusalOf(
                team.world.tries.drop(team.coordinator.token, '$waiting'),
              );

              expect(refused, 'you asked for no try $waiting');
              expect(
                await _ask(team, third, [
                  'test/1_test.dart',
                  'test/2_test.dart',
                ]),
                contains(' · waits for room, 1 try before it · '),
              );
            },
          );

          test(
            'when it drops a try by a branch\'s name, '
            'then it\'s refused, with how a try is named.',
            () async {
              expect(
                await _refusalOf(
                  team.world.tries.drop(team.implementer.token, 'try/lands'),
                ),
                'no try try/lands: a try is named by its number, as 12',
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
/// workflow and three tests, 1 to 3, its clock [now].
Future<TryTeam> _team(
  TestSessionBuilder sessionBuilder, {
  required DateTime Function() now,
}) => TryTeam.start(
  sessionBuilder,
  tries: 'tries: { workflow: try.yml, machines: 1 }',
  committed: {
    '.github/workflows/try.yml': 'name: Try\n',
    for (var at = 1; at <= 3; at++) 'test/${at}_test.dart': '$at\n',
  },
  now: now,
);

/// server-implementer's try of [paths] from [folder]; returns its line.
Future<String> _ask(TryTeam team, String folder, List<String> paths) =>
    team.world.tries.ask(team.implementer.token, folder, paths);

/// server-implementer's drop of try [number]; returns its line.
Future<String> _drop(TryTeam team, int number) =>
    team.world.tries.drop(team.implementer.token, '$number');

/// The branch of server-implementer's try [number].
String _branch(int number) => 'try/server-implementer-$number';

/// Has try [number]'s run, [run], end with its one test passed.
Future<void> _passes(TryTeam team, int number, {required String run}) async {
  await team.runs(_branch(number), run: run, jobs: {'deal': 'pass'});
  await team.ends(run, report: {'result.json': passedWith(tests: 1)});
}

/// Waits until try [number]'s row says it's over (mechanics only).
Future<void> _overIn(TryTeam team, int number) => until(
  () async => (await team.rows()).any(
    (row) => row.id == number && row.endedAt != null,
  ),
  what: 'try $number to be over',
);

/// The lines of server-implementer's wakes typed into its chat so far.
List<String> _wakesOf(TryTeam team) => [
  for (final lines in team.world.watchesOf(team.implementer))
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
