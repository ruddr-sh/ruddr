import 'dart:io';

import 'package:ruddr_server/src/chats/pauses.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/agent_keeps.dart';
import 'package:ruddr_server/src/projects/project_renames.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A project's land after its rename (S129; agents.md, Rename): the team's
/// settings name each project's land by the project's name, the folder's,
/// and the rename carries its entry there to the new name, so its units
/// land as they did, with nothing for you to mend. A rename called while
/// a land runs says it waits for that land, then for the next queued
/// behind it, until none runs and the folder moves (L199).
void main() {
  withServerpod(
    'A land after its project\'s rename',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, its coordinator and members paused, and S80 passed in round 1,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late ProjectRenames renames;
          late int projectId;
          late String parent;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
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
            await File(
              world.teamYaml,
            ).writeAsString(
              '$quietTeam\nprojects:\n  app:\n    branch: main\n',
            );
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S80',
              round: 1,
            );
            await world.units.pass(reviewer.token, 'S80');
            for (final teammate in [coordinator, implementer, reviewer]) {
              await world.chats.pause(
                teammate.chatId,
                session: 'session-${teammate.chatId}',
              );
            }
            final projects = ProjectService(
              withSession: world.chats.withSession,
            );
            await projects.start();
            projectId = world.chats.agents.chat(coordinator.chatId)!.projectId!;
            final folder = (await projects.project(projectId)).folder;
            parent = folder.substring(0, folder.lastIndexOf('/'));
            final pauses = Pauses(
              agents: world.chats.agents,
              list: world.chats.list,
              compactor: world.compactor,
              team: world.chats.team,
            );
            addTearDown(pauses.close);
            renames = ProjectRenames(
              projects: projects,
              agents: world.chats.agents,
              pauses: pauses,
              keeps: AgentKeeps(),
              teamSettings: world.teamYaml,
            );
          });

          group(
            'when you rename the project to ruddlet, resume its coordinator, and it lands S80,',
            () {
              late String line;
              late String subject;

              setUpAll(() async {
                await renames.rename(projectId, 'ruddlet');
                await world.chats.agents.resume(coordinator.chatId);
                line = await world.units.land(
                  tokenOf(world.chats.core, coordinator.chatId),
                  ['S80'],
                  message: 'feat: Add S80',
                );
                await world.units.lands;
                subject = await world.git('$parent/ruddlet', [
                  'log',
                  '-1',
                  '--format=%s',
                  'main',
                ]);
              });

              test('then the land goes on, on main.', () {
                expect(line, 'S80 · landing on main now');
              });

              test('then main in ruddlet holds S80\'s commit.', () {
                expect(subject, 'feat: Add S80');
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, checked by a command that waits for a gate, '
        'S80 passed writing a.txt and S81 passed writing b.txt, their lands called in that order, '
        'S80\'s check waiting at the gate, and its coordinator and members paused,',
        () {
          late UnitWorld world;
          late ProjectService projects;
          late ProjectRenames renames;
          late int projectId;
          late String parent;
          late String folder;
          late String scripts;
          late List<ProjectEvent> events;

          /// How many land checks have reached the gate.
          int started() {
            final file = File('$scripts/started');
            return file.existsSync() ? file.readAsLinesSync().length : 0;
          }

          /// Project [projectId]'s latest change the stream told; null
          /// before its first.
          ProjectView? latest() => events
              .lastWhere(
                (event) => event.project?.id == projectId,
                orElse: () => ProjectEvent(kind: ProjectEventKind.changed),
              )
              .project;

          /// What project [projectId]'s latest view says its rename waits
          /// for: its kind, then its units.
          List<Object>? waitsFor() {
            final waits = latest()?.renaming?.waitsFor;
            return waits == null ? null : [waits.kind, waits.units];
          }

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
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
            scripts = await scratchFolder('land');
            final gate = await Process.run('mkfifo', ['$scripts/gate']);
            if (gate.exitCode != 0) throw StateError('${gate.stderr}');
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    check: echo started >> $scripts/started; read go < $scripts/gate
''');
            for (final (unit, title) in [
              ('S80', 'Write a'),
              ('S81', 'Write b'),
            ]) {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf(unit, title),
              );
            }
            for (final (unit, file) in [('S80', 'a.txt'), ('S81', 'b.txt')]) {
              await world.watchWith(implementer, 'unit $unit is yours');
              await world.units.done(
                implementer.token,
                unit,
                await world.patchWriting(coordinator, {file: '$unit\n'}),
                '',
              );
              await world.endTurn(implementer);
              await world.watchWith(reviewer, 'unit $unit to review, round 1');
              await world.units.pass(reviewer.token, unit);
              await world.endTurn(reviewer);
            }
            for (final unit in ['S80', 'S81']) {
              await world.units.land(coordinator.token, [
                unit,
              ], message: 'feat: Add $unit');
            }
            await until(() => started() == 1, what: 'S80\'s check at the gate');
            for (final teammate in [coordinator, implementer, reviewer]) {
              await world.chats.pause(
                teammate.chatId,
                session: 'session-${teammate.chatId}',
              );
            }
            projects = ProjectService(withSession: world.chats.withSession);
            await projects.start();
            projectId = world.chats.agents.chat(coordinator.chatId)!.projectId!;
            folder = (await projects.project(projectId)).folder;
            parent = folder.substring(0, folder.lastIndexOf('/'));
            events = [];
            final told = projects.watch().listen(events.add);
            addTearDown(told.cancel);
            await until(
              () => events.isNotEmpty,
              what: 'the projects\' snapshot',
            );
            final pauses = Pauses(
              agents: world.chats.agents,
              list: world.chats.list,
              compactor: world.compactor,
              team: world.chats.team,
            );
            addTearDown(pauses.close);
            renames = ProjectRenames(
              projects: projects,
              agents: world.chats.agents,
              pauses: pauses,
              keeps: AgentKeeps(),
              teamSettings: world.teamYaml,
            );
          });

          group(
            'when you rename the project to ruddlet, then S80\'s check goes through the gate, and then S81\'s,',
            () {
              late List<Object>? first;
              late List<Object>? second;
              late String folderMeanwhile;
              late ProjectView answer;
              late ProjectRenaming? after;

              setUpAll(() async {
                final renaming = renames.rename(projectId, 'ruddlet');
                await until(
                  () => waitsFor() != null,
                  what: 'the rename\'s wait',
                );
                first = waitsFor();
                await File('$scripts/gate').writeAsString('go\n');
                await until(
                  () =>
                      latest()?.renaming?.waitsFor?.units.contains('S81') ??
                      false,
                  what: 'the rename to wait for S81\'s land',
                );
                second = waitsFor();
                folderMeanwhile = (await projects.project(projectId)).folder;
                await until(
                  () => started() == 2,
                  what: 'S81\'s check at the gate',
                );
                await File('$scripts/gate').writeAsString('go\n');
                answer = await renaming;
                await world.units.lands;
                await until(
                  () => latest()?.renaming == null,
                  what: 'the project\'s view clearing its renaming',
                );
                after = latest()?.renaming;
              });

              test(
                'then while S80\'s check waits, the project\'s view says its rename waits for S80\'s land.',
                () {
                  expect(first, [
                    FolderWorkKind.land,
                    ['S80'],
                  ]);
                },
              );

              test(
                'then once S80\'s land ends, the view says it waits for S81\'s, queued behind it, and the folder hasn\'t moved.',
                () {
                  expect(
                    [second, folderMeanwhile],
                    [
                      [
                        FolderWorkKind.land,
                        ['S81'],
                      ],
                      folder,
                    ],
                  );
                },
              );

              test(
                'then once no land runs, the folder moves to ruddlet and the view\'s renaming clears.',
                () {
                  expect((answer.folder, after), ('$parent/ruddlet', null));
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
