import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A page's last land calls for its drawings' audit (S373; checks.md,
/// check 4): once every unit of the team whose brief names one of a page's
/// settled decisions, by its code, has landed, a dropped one aside, the
/// land of the last tells the coordinator, once, that the page's drawings
/// wait for their audit. A decision still open holds nothing back, as one
/// settled in another project or one of the page's topic not on the page,
/// and a page its agent dropped waits for no audit.
void main() {
  withServerpod(
    "A page's last land",
    (sessionBuilder, _) {
      group(
        "Given a coordinator's page misses, design/misses.html, with misses/p1 settled on A and misses/p2 open, misses/p3 settled on A off the page, misses/p2 settled on another project's page misses, and its page old dropped, with old/p1 settled on A, "
        'and S80 and S81 passed, each brief naming (misses/p1 A), S82 passed naming (old/p1 A), S83 dropped naming (misses/p1 A), S84 held naming (misses/p2 B) and S85 held naming (misses/p3 A), '
        'and its team, whose project app lands on main, its check passing,',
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
            final reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await File(world.teamYaml).writeAsString(
              "$quietTeam\nprojects:\n  app:\n    branch: main\n    check: 'true'\n",
            );
            final repository = world.repositoryOf(coordinator);
            await Directory('$repository/design').create();
            await File(
              '$repository/design/misses.html',
            ).writeAsString('<title>Misses</title><p id="checks">Checks</p>\n');
            await world.decisions.pages.open(
              coordinator.token,
              file: '$repository/design/misses.html',
              topic: 'misses',
            );
            await world.decisions.open(
              coordinator.token,
              topic: 'misses',
              pageOn: '#checks',
              kind: DecisionKind.one,
              waits: true,
              markdown:
                  '# Which checks catch a miss?\n'
                  'Ruddr checks what it can.\n'
                  '## A. All of them {rec}\n'
                  'Each in its place.\n'
                  '## B. None\n'
                  'The owner checks.',
            );
            await world.decisions.open(
              coordinator.token,
              topic: 'misses',
              pageOn: '#checks',
              kind: DecisionKind.one,
              waits: true,
              markdown:
                  '# Who audits the drawings?\n'
                  'Once their units land.\n'
                  '## A. The navigator {rec}\n'
                  'Against the captures.\n'
                  '## B. The coordinator\n'
                  'By eye.',
            );
            await world.decisions.open(
              coordinator.token,
              topic: 'misses',
              kind: DecisionKind.one,
              waits: true,
              markdown:
                  '# Which reminder goes out?\n'
                  'Not on the page.\n'
                  '## A. Daily {rec}\n'
                  'Each morning.\n'
                  '## B. Weekly\n'
                  'On Mondays.',
            );
            final projectId = world.chats.agents
                .chat(coordinator.chatId)!
                .projectId!;
            for (final code in ['misses/p1', 'misses/p3']) {
              await world.decisions.answer(
                world.decisions.decisionIn(projectId, code)!.id!,
                version: 1,
                options: ['A'],
              );
              await world.decisions.settle(coordinator.token, code, ['A']);
            }
            await File(
              '$repository/design/old.html',
            ).writeAsString('<title>Old</title><p id="checks">Checks</p>\n');
            await world.decisions.pages.open(
              coordinator.token,
              file: '$repository/design/old.html',
              topic: 'old',
            );
            await world.decisions.open(
              coordinator.token,
              topic: 'old',
              pageOn: '#checks',
              kind: DecisionKind.one,
              waits: true,
              markdown:
                  '# Keep the old page?\n'
                  'It drew the first checks.\n'
                  '## A. Drop it {rec}\n'
                  'Its rules moved.\n'
                  '## B. Keep it\n'
                  'As it is.',
            );
            await world.decisions.answer(
              world.decisions.decisionIn(projectId, 'old/p1')!.id!,
              version: 1,
              options: ['A'],
            );
            await world.decisions.settle(coordinator.token, 'old/p1', ['A']);
            await world.decisions.pages.drop(coordinator.token, topic: 'old');
            final elsewhere = await world.coordinator();
            final elsewhereRepository = world.repositoryOf(elsewhere);
            await Directory('$elsewhereRepository/design').create();
            await File(
              '$elsewhereRepository/design/misses.html',
            ).writeAsString('<title>Misses</title><p id="checks">Checks</p>\n');
            await world.decisions.pages.open(
              elsewhere.token,
              file: '$elsewhereRepository/design/misses.html',
              topic: 'misses',
            );
            for (final question in ['Which checks?', 'Who audits?']) {
              await world.decisions.open(
                elsewhere.token,
                topic: 'misses',
                pageOn: '#checks',
                kind: DecisionKind.one,
                waits: true,
                markdown:
                    '# $question\n'
                    'In another project.\n'
                    '## A. One {rec}\n'
                    'The first.\n'
                    '## B. Two\n'
                    'The second.',
              );
            }
            final elsewhereId = world.chats.agents
                .chat(elsewhere.chatId)!
                .projectId!;
            await world.decisions.answer(
              world.decisions.decisionIn(elsewhereId, 'misses/p2')!.id!,
              version: 1,
              options: ['A'],
            );
            await world.decisions.settle(elsewhere.token, 'misses/p2', ['A']);
            for (final (name, file, body) in [
              ('S80', 's80.txt', 'Its first check (misses/p1 A).'),
              ('S81', 's81.txt', 'Its second check (misses/p1 A).'),
              ('S82', 's82.txt', 'Its old check (old/p1 A).'),
            ]) {
              await world.passedWith(
                coordinator,
                implementer,
                reviewer,
                name,
                await world.patchWriting(coordinator, {file: '$name\n'}),
                brief: briefOf(name, 'Reviewed', body: body),
              );
            }
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf(
                'S83',
                'Dropped',
                body: 'Its third check (misses/p1 A).',
              ),
              hold: true,
            );
            await world.units.drop(coordinator.token, 'S83');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S84', 'Held', body: 'Its audit (misses/p2 B).'),
              hold: true,
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf(
                'S85',
                'Held',
                body: 'Its reminder (misses/p3 A).',
              ),
              hold: true,
            );
          });

          group(
            'when you land S80, S81 and S82 in order, waiting for each land to finish,',
            () {
              late List<List<String>> told;

              setUpAll(() async {
                told = [];
                for (final name in ['S80', 'S81', 'S82']) {
                  await world.units.land(coordinator.token, [
                    name,
                  ], message: 'feat: Add $name');
                  await world.units.lands;
                  told.add([
                    for (final line in await world.wakesOf(coordinator))
                      if (line.startsWith('page ')) line,
                  ]);
                }
              });

              test("then S80's land tells nothing of the page.", () {
                expect(told[0], isEmpty);
              });

              test(
                "then S81's land tells, once, that page misses's drawings wait for their audit, S81 the last unit building misses/p1.",
                () {
                  expect(told[1], [
                    "page misses's units have all landed, S81 the last, "
                        'building misses/p1: its drawings wait for their '
                        'audit, each chosen state against its capture · '
                        'design/misses.html',
                  ]);
                },
              );

              test(
                "then S82's land, its brief naming a decision of the page dropped, tells nothing more.",
                () {
                  expect(told[2], told[1]);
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
