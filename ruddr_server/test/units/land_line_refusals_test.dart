import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show agentError, failureOf;
import 'support/laid_lines.dart';
import 'support/land_pulls.dart';
import 'support/unit_world.dart' show briefOf;

/// What a line of units lacks to land (S806; lands.md, *A line of units*):
/// `ruddr unit land --line` refuses it with each thing it lacks, nothing
/// pushed, and `--dry` says the same, and which units are ready, and does
/// nothing.
void main() {
  withServerpod(
    'A line of units that lacks something',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80, S81, S82, built over S81, and S83 passed, each writing a file of its own in server/, '
        'and S84 queued,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              committed: {'server/README.md': 'Server\n'},
              passed: {
                'S80': _writing('S80'),
                'S81': _writing('S81'),
                'S83': _writing('S83'),
              },
            );
            final world = lands.pool.world;
            await world.passedWith(
              lands.pool.coordinator,
              lands.pool.implementer,
              lands.pool.reviewer,
              'S82',
              await world.patchWriting(
                lands.pool.coordinator,
                _writing('S82'),
                over: _writing('S81'),
              ),
              over: 'S81',
            );
            await world.units.add(
              lands.pool.coordinator.token,
              member: world.memberNameOf(lands.pool.implementer),
              brief: briefOf('S84', 'Adds S84'),
              afterLand: 'S80',
            );
          });

          group(
            'when you read a line of S80, S83 joined by hand, a commit of no unit, and S84 with --dry, S83 read by server-reviewer and S81 too, no message given,',
            () {
              late String printed;
              late String line;
              late List<(String, bool)> queue;
              late List<List<String>> asked;

              setUpAll(() async {
                final laid = await LaidLine.on(
                  lands.pool.world,
                  lands.pool.repository,
                );
                await laid.commit('S80: Adds it', _writing('S80'));
                final joined = await laid.patchIdOf(
                  await laid.commit('S83: Adds it', {
                    'server/s83.txt': 'S83, beside S80\n',
                  }),
                );
                await laid.commit('A last touch', {
                  'server/more.txt': 'More\n',
                });
                line = await laid.commit('S84: Adds it', _writing('S84'));
                printed = await lands.landLine(
                  laid,
                  messages: const {},
                  reads:
                      '# who read what\n'
                      'S83 $joined server-reviewer the two side by side\n'
                      'S81 ${'0' * 40} server-reviewer\n',
                  dry: true,
                );
                queue = lands.pool.queue();
                asked = [
                  for (final call in lands.gh.calls)
                    if (call.first == 'pr') call,
                ];
              });

              test(
                'then it says how many are ready, each thing that lacks, the unit read that isn\'t in it, and those ready.',
                () {
                  expect(printed.split('\n'), [
                    '4 commits from ${lands.pool.before.substring(0, 7)} to '
                        '${line.substring(0, 7)} · 2 ready, 2 not',
                    'no message is given: one for each unit, a line each, as '
                        'S80 feat: Add it',
                    startsWith('A names no unit of your team, as '),
                    startsWith(
                      'S84 is queued, after S80\'s land, not passed, and no '
                      'reviewer of its team read it by mail: its patch in the '
                      'line is ',
                    ),
                    'read, and not in the line: S81',
                    'as passed: S80',
                    'joined by hand, read: S83 (server-reviewer)',
                  ]);
                },
              );

              test('then nothing is queued, and GitHub is asked nothing.', () {
                expect(queue, isEmpty);
                expect(asked, isEmpty);
              });
            },
          );

          test(
            'when you land a line laid on main\'s commit before its tip, '
            'then it\'s refused, saying where it stands and where main is.',
            () async {
              final line = await LaidLine.on(
                lands.pool.world,
                lands.pool.repository,
              );
              final before = await line.commitAt('HEAD^');
              await line.backTo(before);
              await line.commit('S80: Adds it', _writing('S80'));

              final refused = await _refusal(lands, line, ['S80']);

              expect(
                refused,
                'nothing lands, as the line isn\'t ready:\n'
                'the line stands on ${before.substring(0, 7)}, and main is at '
                '${lands.pool.before.substring(0, 7)} on its remote: lay it '
                'again on main',
              );
            },
          );

          test(
            'when you land a line with S80 in it twice, '
            'then it\'s refused, naming its second commit.',
            () async {
              final line = await LaidLine.on(
                lands.pool.world,
                lands.pool.repository,
              );
              await line.commit('S80: Adds it', _writing('S80'));
              final second = await line.commit('S80: Adds more', {
                'server/more.txt': 'More\n',
              });

              final refused = await _refusal(lands, line, ['S80']);

              expect(
                refused,
                contains(
                  '\nS80 is there twice, as ${second.substring(0, 7)} too',
                ),
              );
            },
          );

          test(
            'when you land a line of S82 without S81, which it\'s built over, '
            'then it\'s refused, naming S81.',
            () async {
              final line = await LaidLine.on(
                lands.pool.world,
                lands.pool.repository,
              );
              await line.commit('S82: Adds it', _writing('S82'));

              final refused = await _refusal(lands, line, ['S82']);

              expect(
                refused,
                'nothing lands, as the line isn\'t ready:\n'
                'S82 needs S81, neither on main nor below it in the line',
              );
            },
          );

          test(
            'when you land a line of S80 and S83 with S80\'s message alone, '
            'then it\'s refused, asking S83\'s.',
            () async {
              final line = await LaidLine.on(
                lands.pool.world,
                lands.pool.repository,
              );
              await line.commit('S80: Adds it', _writing('S80'));
              await line.commit('S83: Adds it', _writing('S83'));

              final refused = await _refusal(lands, line, ['S80']);

              expect(
                refused,
                'nothing lands, as the line isn\'t ready:\n'
                'S83 has no message: a line of its own, as S83 feat: Add it',
              );
            },
          );

          test(
            'when you land a line of S80 whose commit isn\'t its patch, read by server-reviewer as it stood before, '
            'then it\'s refused, giving its patch\'s id there and the one read.',
            () async {
              final line = await LaidLine.on(
                lands.pool.world,
                lands.pool.repository,
              );
              final id = await line.patchIdOf(
                await line.commit('S80: Adds it', {
                  'server/s80.txt': 'S80, otherwise\n',
                }),
              );

              final refused = await _refusal(lands, line, [
                'S80',
              ], reads: 'S80 ${'a' * 40} server-reviewer');

              expect(
                refused,
                'nothing lands, as the line isn\'t ready:\n'
                'S80 isn\'t as it passed, and nobody read it so: its patch in '
                'the line is $id, where ${'a' * 12} was read',
              );
            },
          );

          test(
            'when you land a line of S84, not passed, read by its own implementer, '
            'then it\'s refused, as no reviewer of the team read it.',
            () async {
              final line = await LaidLine.on(
                lands.pool.world,
                lands.pool.repository,
              );
              await line.commit('S80: Adds it', _writing('S80'));
              final id = await line.patchIdOf(
                await line.commit('S84: Adds it', _writing('S84')),
              );

              final refused = await _refusal(lands, line, [
                'S80',
                'S84',
              ], reads: 'S84 $id server-implementer');

              expect(
                refused,
                'nothing lands, as the line isn\'t ready:\n'
                'S84 is queued, after S80\'s land, not passed, and no reviewer '
                'of its team read it by mail: its patch in the line is $id, '
                'where ${id.substring(0, 12)} was read',
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80 passed, and someone else\'s commit on the remote\'s main, which main here hasn\'t yet,',
        () {
          late PullLands lands;
          late String theirs;

          setUp(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {'S80': _writing('S80')},
            );
            theirs = await lands.theirCommit(
              'docs: Theirs',
              path: 'theirs.txt',
              text: 'Theirs\n',
            );
            await lands.theyPush(theirs);
          });

          test(
            'when you read a line of S80 laid on main here with --dry, '
            'then it says where main is on its remote, and to lay it again.',
            () async {
              final line = await LaidLine.on(
                lands.pool.world,
                lands.pool.repository,
              );
              await line.commit('S80: Adds it', _writing('S80'));

              final printed = await lands.landLine(
                line,
                messages: {'S80': 'feat: Add S80'},
                dry: true,
              );

              expect(
                printed.split('\n')[1],
                'the line stands on ${lands.pool.before.substring(0, 7)}, and '
                'main is at ${theirs.substring(0, 7)} on its remote: lay it '
                'again on main',
              );
            },
          );

          test(
            'when you land a line of S80 laid on that commit, '
            'then its pull request opens, and main here is at that commit too.',
            () async {
              final line = await LaidLine.on(
                lands.pool.world,
                lands.pool.repository,
              );
              await line.ontoMainOf(lands.remote);
              await line.commit('S80: Adds it', _writing('S80'));

              await lands.landLine(line, messages: {'S80': 'feat: Add S80'});

              expect(lands.gh.pull(1).state, 'OPEN');
              expect(
                await lands.pool.world.git(lands.pool.repository, [
                  'rev-parse',
                  'main',
                ]),
                theirs,
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, with a test pinned to docks/p1 A, '
        'and S80 queued, never handed in, laid as a line on main with that test changed,',
        () {
          late PullLands lands;
          late LaidLine line;
          late String read;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              committed: {'server/test/dock_test.dart': _dockTest('opens')},
              passed: const {},
            );
            final world = lands.pool.world;
            await world.units.add(
              lands.pool.coordinator.token,
              member: world.memberNameOf(lands.pool.implementer),
              brief: briefOf('S80', 'Adds S80'),
            );
            line = await LaidLine.on(world, lands.pool.repository);
            read = await line.patchIdOf(
              await line.commit('S80: Closes it', {
                'server/test/dock_test.dart': _dockTest('closes'),
              }),
            );
          });

          test(
            'when you land it, S80 read by mail by server-reviewer, who names no decision, '
            'then it\'s refused, naming the test, as any unit is.',
            () async {
              final refused = await _refusal(lands, line, [
                'S80',
              ], reads: 'S80 $read server-reviewer\n');

              expect(
                refused,
                'nothing lands, as the line isn\'t ready:\n'
                'S80 changes tests pinned to decisions, and its done\'s '
                'Changes: names no decision that changed their rule, nor does '
                'who read it, after their name in --read\'s file:\n'
                'server/test/dock_test.dart changes "Given a dock, when it\'s '
                'night, then it says so (docks/p1 A).", pinned to docks/p1',
              );
            },
          );

          test(
            'when you read it with --dry, S80 read by mail by server-reviewer, who names docks/p2 B as what changed its rule, '
            'then it\'s ready.',
            () async {
              final printed = await lands.landLine(
                line,
                messages: {'S80': 'feat: Close it'},
                reads: 'S80 $read server-reviewer Changes: docks/p2 B\n',
                dry: true,
              );

              expect(printed.split('\n').skip(1), [
                'read by mail: S80 (server-reviewer)',
              ]);
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80, never handed in, passed to go in with the seventh part and laid as a line on main,',
        () {
          late PullLands lands;
          late LaidLine line;
          late String id;

          setUp(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: const {},
            );
            final world = lands.pool.world;
            await world.units.add(
              lands.pool.coordinator.token,
              member: world.memberNameOf(lands.pool.implementer),
              brief: briefOf('S80', 'Adds S80'),
            );
            await world.units.passIn(
              lands.pool.coordinator.token,
              ['S80'],
              goesInWith: 'the seventh part',
              reader: 'server-reviewer',
            );
            line = await LaidLine.on(world, lands.pool.repository);
            id = await line.patchIdOf(
              await line.commit('S80: Adds it', _writing('S80')),
            );
          });

          test(
            'when you land it, and name nobody who read it there, '
            "then it's refused, naming the patch to read (S1031).",
            () async {
              final refused = await _refusal(lands, line, ['S80']);

              expect(
                refused,
                'nothing lands, as the line isn\'t ready:\n'
                'S80 goes in with the seventh part, and no reviewer of its '
                'team read it by mail: its patch in the line is $id',
              );
            },
          );

          test(
            'when you land it, S80 read by mail by server-reviewer, and give S80 back while its checks run, '
            "then it's refused, as the line would land it still (S1031).",
            () async {
              await lands.landLine(
                line,
                messages: {'S80': 'feat: Add S80'},
                reads: 'S80 $id server-reviewer\n',
              );

              final refused = await failureOf(
                () => lands.pool.world.units.release(
                  lands.pool.coordinator.token,
                  ['S80'],
                  ruling: 'The gate sticks at low water.',
                ),
              );

              expect(
                refused,
                agentError(
                  AgentErrorKind.invalid,
                  'S80 is queued to land: take its land out of the queue '
                  'first, ruddr unit move S80 --out',
                ),
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, whose GitHub merges no pull request with its commits kept, '
        'and S80 passed and laid as a line on main,',
        () {
          late PullLands lands;
          late LaidLine line;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {'S80': _writing('S80')},
            );
            await lands.gh.keepsNoCommits();
            line = await LaidLine.on(lands.pool.world, lands.pool.repository);
            await line.commit('S80: Adds it', _writing('S80'));
          });

          test(
            'when you land it, '
            'then it\'s refused, naming the setting.',
            () async {
              final refused = await _refusal(lands, line, ['S80']);

              expect(
                refused,
                'GitHub merges no pull request there with its commits kept: '
                'its setting allow_rebase_merge is off',
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80 and S81 passed, a line of S80 landing, its pull request open,',
        () {
          late PullLands lands;

          setUp(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {'S80': _writing('S80'), 'S81': _writing('S81')},
            );
            final line = await LaidLine.on(
              lands.pool.world,
              lands.pool.repository,
            );
            await line.commit('S80: Adds it', _writing('S80'));
            await lands.landLine(line, messages: {'S80': 'feat: Add S80'});
          });

          test(
            'when you land a line of S81 on main too, '
            'then it\'s refused, as main moves once the first lands.',
            () async {
              final line = await LaidLine.on(
                lands.pool.world,
                lands.pool.repository,
              );
              await line.commit('S81: Adds it', _writing('S81'));

              final refused = await _refusal(lands, line, ['S81']);

              expect(
                refused,
                'the line of 1 unit lands on main already: a line lands on '
                'the tip it was laid on, so lay this one on it once it landed',
              );
            },
          );

          test(
            'when you take S80 out of the queue, '
            'then its line leaves it, its pull request closed.',
            () async {
              final printed = await lands.pool.world.units.move(
                lands.pool.coordinator.token,
                'S80',
                out: true,
              );

              expect(
                printed,
                '1 unit · out of the land queue, its pull request closed',
              );
              expect(lands.gh.pull(1).state, 'CLOSED');
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// A project app that lands on main, pushed to its remote.
const _onMain = '''
projects:
  app:
    branch: main
    push: [main]
''';

/// What unit [name] writes: a file of its own in server/.
Map<String, String> _writing(String name) => {
  'server/${name.toLowerCase()}.txt': '$name\n',
};

/// A test of a dock that [does] at night, pinned to docks/p1 A.
String _dockTest(String does) =>
    '''
import 'package:test/test.dart';

void main() {
  test("Given a dock, when it's night, then it says so (docks/p1 A).", () {
    expect('$does', isNotEmpty);
  });
}
''';

/// What landing [line] with a message for each of [units] is refused with,
/// [reads] the text of `--read`'s file (mechanics only).
Future<String?> _refusal(
  PullLands lands,
  LaidLine line,
  List<String> units, {
  String? reads,
}) => lands
    .landLine(
      line,
      messages: {for (final name in units) name: 'feat: Add $name'},
      reads: reads,
    )
    .then<String?>(
      (_) => null,
      onError: (Object error) => (error as AgentException).message,
    );
