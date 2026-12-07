import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A member's lane and reviewer from its role (agents-cli/p1 2; SPEC §19,
/// Units, and §20; design page 46, `team`): its role's file says them as
/// `lane:` and `reviewer:`, and its line in `team.yaml` overrides either;
/// `ruddr team check`, after an edit of either, prints each member's with
/// where they come from, and refuses, naming each file it can't read; and
/// `ruddr agent ls` names each member's role file.

/// Our lanes, the light one the coordinator's gate, with no compaction and
/// no stall, and the members' lines [members], `team.yaml`'s.
String teamWith(String members) =>
    '''
lanes:
  light: { review: coordinator }
  standard: { review: reviewer }
members:
$members
compact:
  reviewer: never
  implementer: never
stall: never
''';

void main() {
  withServerpod(
    'A member\'s lane and reviewer from its role',
    (
      sessionBuilder,
      _,
    ) {
      group(
        'Given a coordinator whose implementer role names the standard lane and the server-reviewer, '
        'and whose team.yaml gives its light-implementer the light lane and its app-implementer the app-reviewer,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              roleKeys: {
                'implementer': 'lane: standard\nreviewer: server-reviewer\n',
              },
              team: teamWith('''
  light-implementer: { lane: light }
  app-implementer: { reviewer: app-reviewer }'''),
            );
            coordinator = await world.coordinator();
            for (final (role, name) in [
              ('implementer', 'server-implementer'),
              ('implementer', 'light-implementer'),
              ('implementer', 'app-implementer'),
              ('reviewer', 'server-reviewer'),
              ('reviewer', 'app-reviewer'),
            ]) {
              await world.member(coordinator, role, name: name);
            }
          });

          test(
            'when it adds S79 for its server-implementer, which team.yaml names no line for, '
            'then S79 is in the standard lane, reviewed by the server-reviewer, as its role says.',
            () async {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf('S79', 'From its role'),
              );

              final unit = await world.unitOf(coordinator, 'S79');
              expect(
                (unit.lane, unit.reviewer),
                ('standard', 'server-reviewer'),
              );
            },
          );

          test(
            'when it adds S80 for its light-implementer, '
            'then S80 is in the light lane, at the coordinator\'s gate, as team.yaml overrides.',
            () async {
              await world.units.add(
                coordinator.token,
                member: 'light-implementer',
                brief: briefOf('S80', 'Overridden'),
              );

              final unit = await world.unitOf(coordinator, 'S80');
              expect((unit.lane, unit.reviewer), ('light', null));
            },
          );

          test(
            'when it adds S81 for its app-implementer, '
            'then S81 is in its role\'s standard lane, reviewed by the app-reviewer, as team.yaml overrides.',
            () async {
              await world.units.add(
                coordinator.token,
                member: 'app-implementer',
                brief: briefOf('S81', 'Its reviewer overridden'),
              );

              final unit = await world.unitOf(coordinator, 'S81');
              expect(
                (unit.lane, unit.reviewer),
                ('standard', 'app-reviewer'),
              );
            },
          );

          test(
            'when it checks its team, '
            'then it prints what it read, '
            'and each member\'s lane and reviewer with where they come from, a line each.',
            () async {
              final printed = await world.units.checkTeam(coordinator.token);

              expect(
                printed,
                'read team.yaml and 2 roles\n'
                'server-implementer   standard · reviewed by server-reviewer   from its role\n'
                'light-implementer    light · your gate                        team.yaml overrides\n'
                'app-implementer      standard · reviewed by app-reviewer      team.yaml overrides\n'
                'server-reviewer      standard · no reviewer                   the fallback\n'
                'app-reviewer         standard · no reviewer                   the fallback',
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose server-implementer runs in its implementer role, which names the standard lane and the server-reviewer,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUp(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              roleKeys: {
                'implementer': 'lane: standard\nreviewer: server-reviewer\n',
              },
              team: teamWith('  light-implementer: { lane: light }'),
            );
            coordinator = await world.coordinator();
            await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
          });

          test(
            'when team.yaml is edited to give it the light lane and the coordinator checks its team, '
            'then its line says the light lane, at its gate, as team.yaml overrides.',
            () async {
              await File(world.teamYaml).writeAsString(
                teamWith('  server-implementer: { lane: light }'),
              );

              final printed = await world.units.checkTeam(coordinator.token);

              expect(
                printed,
                'read team.yaml and 2 roles\n'
                'server-implementer   light · your gate   team.yaml overrides',
              );
            },
          );

          test(
            'when team.yaml is edited to hold a line that isn\'t YAML, its role to name the lane fast, and the coordinator checks its team, '
            'then the check is refused, naming each file and why.',
            () async {
              await File(world.teamYaml).writeAsString(
                '${teamWith('  light-implementer: { lane: light }')}oops: [\n',
              );
              await File('${world.roles}/implementer.md').writeAsString(
                '---\nagent: claude\nlane: fast\n---\nYou are the implementer.\n',
              );

              final failure = await failureOf(
                () => world.units.checkTeam(coordinator.token),
              );

              expect(
                failure,
                isA<AgentException>()
                    .having(
                      (error) => error.kind,
                      'kind',
                      AgentErrorKind.invalid,
                    )
                    .having(
                      (error) => error.message.split('\n'),
                      'lines',
                      [
                        startsWith('team.yaml: line '),
                        'roles/implementer.md: lane fast is none of light, '
                            'standard',
                      ],
                    ),
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose project has its own implementer role, two lines apart from yours, naming the light lane and the server-reviewer, '
        'and whose server-implementer runs in it and server-reviewer in your reviewer role,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              team: teamWith('  app-implementer: { lane: light }'),
            );
            coordinator = await world.coordinator();
            final own = Directory(
              '${coordinator.agent.cwd}/.agents/roles',
            )..createSync(recursive: true);
            File('${own.path}/implementer.md').writeAsStringSync(
              '---\nagent: claude\nlane: light\nreviewer: server-reviewer\n---\n'
              'You are the implementer.\n',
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
          });

          test(
            'when it checks its team, '
            'then its server-implementer\'s line takes the project\'s role, '
            'and a last line says yours and the project\'s differ by two lines.',
            () async {
              final printed = await world.units.checkTeam(coordinator.token);

              expect(
                printed,
                'read team.yaml and 3 roles\n'
                'server-implementer   light · your gate        from its role\n'
                'server-reviewer      standard · no reviewer   the fallback\n'
                'implementer.md       yours and the project\'s differ: 2 lines',
              );
            },
          );

          test(
            'when it lists its team, '
            'then each member names the role file it reads, the project\'s or yours.',
            () async {
              final team = await world.chats.team.list(coordinator.token);

              expect(
                [for (final member in team) (member.name, member.roleFile)],
                [
                  ('server-implementer', '.agents/roles/implementer.md'),
                  ('server-reviewer', 'roles/reviewer.md'),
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
