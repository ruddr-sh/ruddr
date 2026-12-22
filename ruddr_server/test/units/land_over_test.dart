import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A unit another is built over lands with it, or alone once you say it
/// stands on its own (L276): `ruddr unit land` refuses the base alone
/// while the unit over it isn't landed or dropped, naming it, as it
/// refuses the unit over without its base; `--alone` takes it, through
/// the units endpoint as the CLI calls it too (L318).
void main() {
  withServerpod(
    'Lands of a unit another is built over',
    (sessionBuilder, endpoints) {
      group(
        'Given a team whose project app lands on main by pull request, prs: true, S80 passed, writing app/s80.txt, and S81, writing app/s81.txt, built over S80 and passed,',
        () {
          late _Pair pair;

          setUpAll(() async {
            pair = await _Pair.start(
              sessionBuilder,
              base: ('S80', 'app/s80.txt'),
              over: ('S81', 'app/s81.txt'),
              prs: true,
            );
          });

          test(
            'when you land S80 and S81 in one call, then the land is refused, naming S80 to land first, with --alone, as S81 is built over it (go-to-market/p2 A).',
            () async {
              final refused = await _refusal(
                pair.world.units.land(
                  pair.coordinator.token,
                  ['S80', 'S81'],
                  message: 'feat: Add S80\nfeat: Add S81',
                ),
              );

              expect(
                refused,
                'S80 and S81 land by pull request, as prs: true says, a unit '
                'at a time: land S80 first, with --alone, as S81 is built over '
                'it',
              );
            },
          );

          test(
            'when you land S80 and S81 in one call with --pr, then the land is refused as without it, naming S80 to land first, with --alone (go-to-market/p2 A).',
            () async {
              final refused = await _refusal(
                pair.world.units.land(
                  pair.coordinator.token,
                  ['S80', 'S81'],
                  message: 'feat: Add S80\nfeat: Add S81',
                  pr: true,
                ),
              );

              expect(
                refused,
                'S80 and S81 land by pull request, as prs: true says, a unit '
                'at a time: land S80 first, with --alone, as S81 is built over '
                'it',
              );
            },
          );

          test(
            'when you land S81 alone, then the land is refused, naming S80 to land first, with --alone, never the two together (go-to-market/p2 A).',
            () async {
              final refused = await _refusal(
                pair.world.units.land(pair.coordinator.token, [
                  'S81',
                ], message: 'feat: Add S81'),
              );

              expect(
                refused,
                'S81 lands by pull request, as prs: true says, a unit at a '
                'time: land S80 first, with --alone, as S81 is built over it',
              );
            },
          );

          test(
            'when you land S80 with no --alone, then the land is refused, naming S80 to land first, with --alone, never the two together (go-to-market/p2 A).',
            () async {
              final refused = await _refusal(
                pair.world.units.land(pair.coordinator.token, [
                  'S80',
                ], message: 'feat: Add S80'),
              );

              expect(
                refused,
                'S80 lands by pull request, as prs: true says, a unit at a '
                'time: land S80 first, with --alone, as S81 is built over it',
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main by pull request, prs: true, S80 passed, writing app/s80.txt, then S82, writing app/s82.txt, standing alone, '
        'and S81, writing app/s81.txt, built over S80 and passed,',
        () {
          late _Pair pair;

          setUpAll(() async {
            pair = await _Pair.start(
              sessionBuilder,
              base: ('S80', 'app/s80.txt'),
              beside: ('S82', 'app/s82.txt'),
              over: ('S81', 'app/s81.txt'),
              prs: true,
            );
          });

          test(
            'when you land S80 and S82 in one call with --alone, then the land is refused, naming S80 to land first, with --alone still, as S81, left out, is built over it (go-to-market/p2 A).',
            () async {
              final refused = await _refusal(
                pair.world.units.land(
                  pair.coordinator.token,
                  ['S80', 'S82'],
                  message: 'feat: Add S80\nfeat: Add S82',
                  alone: true,
                ),
              );

              expect(
                refused,
                'S80 and S82 land by pull request, as prs: true says, a unit '
                'at a time: land S80 first, with --alone, as S81 is built over '
                'it',
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, S80 passed, writing app/s80.txt, and S81, writing app/s81.txt, built over S80 and passed,',
        () {
          late _Pair pair;

          setUpAll(() async {
            pair = await _Pair.start(
              sessionBuilder,
              base: ('S80', 'app/s80.txt'),
              over: ('S81', 'app/s81.txt'),
            );
          });

          test(
            'when you land S80 alone, then the land is refused, naming S81 and how to land them.',
            () async {
              final refused = await _refusal(
                pair.world.units.land(pair.coordinator.token, [
                  'S80',
                ], message: 'feat: Add S80'),
              );

              expect(
                refused,
                'S81 is built over S80: land them together, ruddr unit land '
                'S80 S81, or pass --alone if S80 stands without it',
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, S80 passed, writing app/s80.txt, and S81, writing app/s81.txt, built over S80 and passed,',
        () {
          late _Pair pair;

          setUpAll(() async {
            pair = await _Pair.start(
              sessionBuilder,
              base: ('S80', 'app/s80.txt'),
              over: ('S81', 'app/s81.txt'),
            );
          });

          group('when you land S80 with --alone, and its land ends,', () {
            late String line;
            late List<String> landed;
            late UnitStatus s81;

            setUpAll(() async {
              line = await pair.world.units.land(
                pair.coordinator.token,
                ['S80'],
                message: 'feat: Add S80',
                alone: true,
              );
              await pair.world.units.lands;
              landed = await pair.landed();
              s81 = (await pair.world.unitOf(pair.coordinator, 'S81')).status;
            });

            test('then its call printed that S80 lands now.', () {
              expect(line, 'S80 · landing on main now');
            });

            test('then main holds S80 alone, and S81 is passed still.', () {
              expect(landed, ['feat: Add S80']);
              expect(s81, UnitStatus.passed);
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, S80 passed, writing app/s80.txt, and S81, writing app/s81.txt, built over S80 and passed,',
        () {
          late _Pair pair;

          setUpAll(() async {
            pair = await _Pair.start(
              sessionBuilder,
              base: ('S80', 'app/s80.txt'),
              over: ('S81', 'app/s81.txt'),
            );
          });

          group(
            'when you land S80 and S81 in one call, and its land ends,',
            () {
              late String line;
              late List<String> landed;

              setUpAll(() async {
                line = await pair.world.units.land(
                  pair.coordinator.token,
                  ['S80', 'S81'],
                  message: 'feat: Add S80\nfeat: Add S81',
                );
                await pair.world.units.lands;
                landed = await pair.landed();
              });

              test('then its call printed that both land now.', () {
                expect(line, 'S80 and S81 · landing on main now');
              });

              test('then main holds S80, then S81.', () {
                expect(landed, ['feat: Add S80', 'feat: Add S81']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, S80 passed, writing app/s80.txt, and S81, writing app/s81.txt, built over S80 and sent back to its member with the findings "fix: Name it.",',
        () {
          late _Pair pair;

          setUpAll(() async {
            pair = await _Pair.start(
              sessionBuilder,
              base: ('S80', 'app/s80.txt'),
              over: ('S81', 'app/s81.txt'),
              overFindings: 'fix: Name it.',
            );
            RuddrServices.units = pair.world.units;
            addTearDown(() => RuddrServices.units = null);
          });

          test(
            'when you land S80 through the units endpoint, then the land is refused, naming S81 and how to land them.',
            () async {
              final refused = await _refusal(
                endpoints.units.land(
                  sessionBuilder,
                  pair.coordinator.token,
                  ['S80'],
                  'feat: Add S80',
                ),
              );

              expect(
                refused,
                'S81 is built over S80: land them together, ruddr unit land '
                'S80 S81, or pass --alone if S80 stands without it',
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, S80 passed, writing app/s80.txt, and S81, writing app/s81.txt, built over S80 and sent back to its member with the findings "fix: Name it.",',
        () {
          late _Pair pair;

          setUpAll(() async {
            pair = await _Pair.start(
              sessionBuilder,
              base: ('S80', 'app/s80.txt'),
              over: ('S81', 'app/s81.txt'),
              overFindings: 'fix: Name it.',
            );
            RuddrServices.units = pair.world.units;
            addTearDown(() => RuddrServices.units = null);
          });

          group(
            'when you land S80 through the units endpoint with --alone, and its land ends,',
            () {
              late String line;
              late List<String> landed;
              late UnitStatus s81;

              setUpAll(() async {
                line = await endpoints.units.land(
                  sessionBuilder,
                  pair.coordinator.token,
                  ['S80'],
                  'feat: Add S80',
                  alone: true,
                );
                await pair.world.units.lands;
                landed = await pair.landed();
                s81 = (await pair.world.unitOf(
                  pair.coordinator,
                  'S81',
                )).status;
              });

              test('then its call printed that S80 lands now.', () {
                expect(line, 'S80 · landing on main now');
              });

              test(
                'then main holds S80 alone, and S81 is with its member still.',
                () {
                  expect(landed, ['feat: Add S80']);
                  expect(s81, UnitStatus.fixing);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, S80 passed, writing app/s80.txt, and S81, writing app/s81.txt, built over S80 and sent back to its member with the findings "fix: Name it.",',
        () {
          late _Pair pair;

          setUpAll(() async {
            pair = await _Pair.start(
              sessionBuilder,
              base: ('S80', 'app/s80.txt'),
              over: ('S81', 'app/s81.txt'),
              overFindings: 'fix: Name it.',
            );
            RuddrServices.units = pair.world.units;
            addTearDown(() => RuddrServices.units = null);
          });

          group(
            'when you land S80 through the units endpoint with --alone, and its land ends,',
            () {
              late List<String> landed;

              setUpAll(() async {
                await endpoints.units.land(
                  sessionBuilder,
                  pair.coordinator.token,
                  ['S80'],
                  'feat: Add S80',
                  alone: true,
                );
                await pair.world.units.lands;
                landed = await pair.landed();
              });

              test('then main holds S80 alone.', () {
                expect(landed, ['feat: Add S80']);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// What [call] was refused with, as its [AgentException]'s message; null
/// when it wasn't refused (mechanics only).
Future<String?> _refusal(Future<String> call) async {
  try {
    await call;
    return null;
  } on AgentException catch (error) {
    return error.message;
  }
}

/// A team of [quietTeam], with its implementer and its reviewer, whose
/// project app lands on main, by pull request with [prs], its check
/// passing, with [base] passed, then [beside], standing alone, passed when
/// given, and [over] built over [base] and passed, or sent back to its member with
/// [overFindings] when they're given, each by its name, writing the file
/// it names (mechanics only).
final class _Pair {
  _Pair._(this.world, this.coordinator, this.repository, this.before);

  final UnitWorld world;
  final Teammate coordinator;
  final String repository;

  /// main's commit before any land.
  final String before;

  static Future<_Pair> start(
    TestSessionBuilder sessionBuilder, {
    required (String, String) base,
    required (String, String) over,
    (String, String)? beside,
    String? overFindings,
    bool prs = false,
  }) async {
    final world = await UnitWorld.start(sessionBuilder, team: quietTeam);
    final coordinator = await world.coordinator();
    final implementer = await world.member(
      coordinator,
      'implementer',
      name: 'server-implementer',
    );
    final reviewer = await world.member(
      coordinator,
      'reviewer',
      name: 'server-reviewer',
    );
    await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
${prs ? '    prs: true\n' : ''}''');
    final repository = world.repositoryOf(coordinator);
    final before = await world.git(repository, ['rev-parse', 'main']);
    final (baseName, baseFile) = base;
    await world.passedWith(
      coordinator,
      implementer,
      reviewer,
      baseName,
      await world.patchWriting(coordinator, {baseFile: '$baseName\n'}),
    );
    if (beside case (final name, final file)?) {
      await world.passedWith(
        coordinator,
        implementer,
        reviewer,
        name,
        await world.patchWriting(coordinator, {file: '$name\n'}),
      );
    }
    final (overName, overFile) = over;
    await world.units.add(
      coordinator.token,
      member: 'server-implementer',
      brief: briefOf(overName, 'Built over'),
      over: baseName,
    );
    await world.watchWith(implementer, 'unit $overName is yours');
    await world.units.done(
      implementer.token,
      overName,
      await world.patchWriting(coordinator, {overFile: '$overName\n'}),
      '',
    );
    await world.endTurn(implementer);
    await world.watchWith(reviewer, 'unit $overName to review, round 1');
    if (overFindings == null) {
      await world.units.pass(reviewer.token, overName);
      await world.endTurn(reviewer);
    } else {
      await world.units.findings(reviewer.token, overName, overFindings);
      await world.endTurn(reviewer);
      await world.watchWith(implementer, 'unit $overName findings, round 1');
    }
    return _Pair._(world, coordinator, repository, before);
  }

  /// The subjects of main's commits since [before], the first first.
  Future<List<String>> landed() async => (await world.git(repository, [
    'log',
    '--reverse',
    '--format=%s',
    '$before..main',
  ])).split('\n');
}
