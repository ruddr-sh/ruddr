import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A drop of a unit that others not landed yet name in their `Leaves:`
/// (S721): it's refused with their lines until the coordinator says what
/// becomes of what was left to it, `--to` a unit that takes it over or
/// `--unbuilt`. Either is written into those lines, so those units land with
/// no new round.
void main() {
  withServerpod(
    'A drop of a unit that others leave work to',
    (sessionBuilder, _) {
      /// A team whose project app lands on main, its check passing, S81 and
      /// S82 held, S79 landed and S78 dropped in server-implementer's queue,
      /// and S80 with its reviewer, its done's note [note].
      Future<_Team> teamWith({required String note}) async {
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
        await File(world.teamYaml).writeAsString(
          "$quietTeam\nprojects:\n  app:\n    branch: main\n    check: 'true'\n",
        );
        for (final (name, title, hold) in [
          ('S80', 'The desktop half', false),
          ('S81', "The phone's half", true),
          ('S82', 'The whole phone', true),
          ('S79', 'Built before', true),
          ('S78', 'Never built', true),
        ]) {
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf(name, title),
            hold: hold,
          );
        }
        await world.units.landed(coordinator.chatId, ['S79']);
        await world.units.drop(coordinator.token, 'S78');
        await world.watchWith(reviewer, 'S79 landed');
        await world.endTurn(reviewer);
        await world.watchWith(implementer, 'unit S80 is yours');
        await world.units.done(
          implementer.token,
          'S80',
          await world.patchWriting(coordinator, {'s80.txt': 'S80\n'}),
          note,
        );
        await world.endTurn(implementer);
        await world.watchWith(reviewer, 'unit S80 to review, round 1');
        return (
          world: world,
          coordinator: coordinator,
          implementer: implementer,
          reviewer: reviewer,
        );
      }

      group(
        "Given S80 in its review's round 1, its done saying Leaves: the phone's half, S81, S81 and S82 held, S79 landed and S78 dropped,",
        () {
          late _Team team;

          setUp(() async {
            team = await teamWith(
              note: "Leaves: the phone's half, S81",
            );
          });

          test(
            "when you drop S81, "
            "then it's refused with S80's line and how to go on, and S81 stays held.",
            () async {
              final refused = await _refusalOf(_drop(team, 'S81'));
              final unit = await team.world.unitOf(team.coordinator, 'S81');

              expect(
                (refused, unit.status),
                (
                  'S81 isn\'t dropped, as it\'s to take what others leave:\n'
                      'S80 leaves "the phone\'s half, S81"\n'
                      'say what becomes of it: ruddr unit drop S81 --to '
                      '<unit>, which takes it over, or --unbuilt, as it '
                      'won\'t be built',
                  UnitStatus.held,
                ),
              );
            },
          );

          test(
            'when you drop S81 to S82, its reviewer passes S80 and you land it, '
            "then S80 lands on round 1, its Leaves: naming S82 beside S81.",
            () async {
              final dropped = await _drop(team, 'S81', to: 'S82');
              final shown = await _shown(team, 'S80');
              await _passes(team);
              await _lands(team);

              expect(
                dropped,
                'S81 · dropped\nwhat S80 leaves to it goes to S82',
              );
              expect(
                await _landed(team),
                (UnitStatus.landed, 1),
              );
              expect(
                shown,
                contains(
                  "Leaves: the phone's half, S81 (dropped, now S82)\n",
                ),
              );
            },
          );

          test(
            'when you drop S81 as unbuilt, its reviewer passes S80 and you land it, '
            "then S80 lands on round 1, its Leaves: saying S81 won't be built.",
            () async {
              final dropped = await _drop(team, 'S81', unbuilt: true);
              final shown = await _shown(team, 'S80');
              await _passes(team);
              await _lands(team);

              expect(
                dropped,
                "S81 · dropped\nwhat S80 leaves to it won't be built",
              );
              expect(
                await _landed(team),
                (UnitStatus.landed, 1),
              );
              expect(
                shown,
                contains(
                  "Leaves: the phone's half, S81 (dropped, won't be built)\n",
                ),
              );
            },
          );

          test(
            'when you drop S81 to S79, which landed, '
            'then S81 is dropped, as S79 took the phone\'s half.',
            () async {
              expect(
                await _drop(team, 'S81', to: 'S79'),
                'S81 · dropped\nwhat S80 leaves to it goes to S79',
              );
            },
          );

          test(
            'when you drop S81 to S78, which is dropped, '
            "then it's refused, and S81 stays held.",
            () async {
              final refused = await _refusalOf(_drop(team, 'S81', to: 'S78'));
              final unit = await team.world.unitOf(team.coordinator, 'S81');

              expect(
                (refused, unit.status),
                (
                  'S78 can\'t take over what\'s left to S81: it\'s dropped '
                      'itself',
                  UnitStatus.held,
                ),
              );
            },
          );

          test(
            'when you drop S81 to S80, which leaves it, '
            "then it's refused.",
            () async {
              expect(
                await _refusalOf(_drop(team, 'S81', to: 'S80')),
                'S80 can\'t take over what\'s left to S81: it\'s what leaves '
                'it',
              );
            },
          );

          test(
            'when you drop S81 to itself, '
            "then it's refused.",
            () async {
              expect(
                await _refusalOf(_drop(team, 'S81', to: 'S81')),
                'S81 can\'t take over what\'s left to S81: it\'s the one you '
                'drop',
              );
            },
          );

          test(
            "when you drop S81 to S99, which the team hasn't, "
            "then it's refused, and S81 stays held.",
            () async {
              final refused = await _refusalOf(_drop(team, 'S81', to: 'S99'));
              final unit = await team.world.unitOf(team.coordinator, 'S81');

              expect(
                (refused, unit.status),
                ('no unit S99 in your team', UnitStatus.held),
              );
            },
          );

          test(
            'when you drop S81 to S82, and then S82, '
            "then S82's is refused with S80's line as it reads since.",
            () async {
              await _drop(team, 'S81', to: 'S82');

              expect(
                await _refusalOf(_drop(team, 'S82')),
                contains(
                  '\nS80 leaves "the phone\'s half, S81 (dropped, now S82)"\n',
                ),
              );
            },
          );

          test(
            'when you drop S82, which no unit names, '
            "then it's dropped at once.",
            () async {
              expect(await _drop(team, 'S82'), 'S82 · dropped');
            },
          );
        },
      );

      group(
        'Given S80 passed, its done saying Leaves: none, and its pass Leaves: the edge on a slow disk, S81,',
        () {
          late _Team team;

          setUp(() async {
            team = await teamWith(note: 'Leaves: none');
            await _passes(team, note: 'Leaves: the edge on a slow disk, S81');
          });

          test(
            "when you drop S81, "
            "then it's refused with the pass's line.",
            () async {
              expect(
                await _refusalOf(_drop(team, 'S81')),
                contains('\nS80 leaves "the edge on a slow disk, S81"\n'),
              );
            },
          );

          test(
            'when you pass S80 to go in with the seventh part and drop S81, '
            "then it's refused with the first pass's line still (S1031).",
            () async {
              await team.world.units.passIn(
                team.coordinator.token,
                ['S80'],
                goesInWith: 'the seventh part',
                reader: 'server-reviewer',
              );

              expect(
                await _refusalOf(_drop(team, 'S81')),
                contains('\nS80 leaves "the edge on a slow disk, S81"\n'),
              );
            },
          );

          test(
            'when you drop S81 as unbuilt and land S80, '
            'then S80 lands on round 1.',
            () async {
              await _drop(team, 'S81', unbuilt: true);
              await _lands(team);

              expect(
                await _landed(team),
                (UnitStatus.landed, 1),
              );
            },
          );
        },
      );

      group(
        "Given S80 in review, its done saying Leaves: the phone's half, S81, and S83 at your gate, its done saying Leaves: the tablet's half, S81,",
        () {
          late _Team team;

          setUp(() async {
            team = await teamWith(note: "Leaves: the phone's half, S81");
            final (:world, :coordinator, implementer: _, reviewer: _) = team;
            final light = await world.member(
              coordinator,
              'implementer',
              name: 'light-implementer',
            );
            await world.units.add(
              coordinator.token,
              member: 'light-implementer',
              brief: briefOf('S83', "The tablet's words"),
            );
            await world.watchWith(light, 'unit S83 is yours');
            await world.units.done(
              light.token,
              'S83',
              await world.patchWriting(coordinator, {'s83.txt': 'S83\n'}),
              "Leaves: the tablet's half, S81",
            );
          });

          test(
            'when you drop S81, '
            "then it's refused with both their lines.",
            () async {
              expect(
                await _refusalOf(_drop(team, 'S81')),
                contains(
                  '\nS80 leaves "the phone\'s half, S81"\n'
                  'S83 leaves "the tablet\'s half, S81"\n',
                ),
              );
            },
          );

          test(
            'when you drop S81 to S82, '
            'then both their Leaves: name S82 beside S81.',
            () async {
              final dropped = await _drop(team, 'S81', to: 'S82');

              expect(
                [
                  dropped,
                  await _shown(team, 'S80'),
                  await _shown(team, 'S83'),
                ],
                [
                  'S81 · dropped\nwhat S80 and S83 leave to it goes to S82',
                  contains("the phone's half, S81 (dropped, now S82)\n"),
                  contains("the tablet's half, S81 (dropped, now S82)\n"),
                ],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

typedef _Team = ({
  UnitWorld world,
  Teammate coordinator,
  Teammate implementer,
  Teammate reviewer,
});

/// The coordinator's drop of [unit]; returns its line.
Future<String> _drop(
  _Team team,
  String unit, {
  String? to,
  bool unbuilt = false,
}) => team.world.units.drop(
  team.coordinator.token,
  unit,
  to: to,
  unbuilt: unbuilt,
);

/// Has server-reviewer pass S80 with [note], and rest (mechanics only).
Future<void> _passes(_Team team, {String note = ''}) async {
  await team.world.units.pass(team.reviewer.token, 'S80', note: note);
  await team.world.endTurn(team.reviewer);
}

/// Has the coordinator land S80, and waits till its land ended.
Future<void> _lands(_Team team) async {
  await team.world.units.land(team.coordinator.token, [
    'S80',
  ], message: 'feat: The desktop half');
  await team.world.units.lands;
}

/// S80's status and its rounds so far.
Future<(UnitStatus, int)> _landed(_Team team) async {
  final unit = await team.world.unitOf(team.coordinator, 'S80');
  return (unit.status, unit.round);
}

/// [unit] as `ruddr unit show` prints it to the coordinator.
Future<String> _shown(_Team team, String unit) =>
    team.world.units.show(team.coordinator.token, unit);

/// The words [dropping] is refused with; null for one that isn't.
Future<String?> _refusalOf(Future<String> dropping) async {
  try {
    await dropping;
    return null;
  } on AgentException catch (error) {
    return error.message;
  }
}
