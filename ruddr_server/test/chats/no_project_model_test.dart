import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/model_world.dart';

/// A chat in no project opens decisions, pages and its state as any chat
/// does (S355; agents.md, Chats with no project), kept in a place of its
/// own: its chat's model holds them, as its doors draw them, and the
/// decisions' and pages' watches tell them in its chat, as Needs you reads
/// them; Projects lists the projects it had; and once the server starts
/// again, the chat still in no project, its model and its agent find them
/// as they were. The chats, the page and the question are made up.
void main() {
  withServerpod(
    'A chat in no project\'s records',
    (sessionBuilder, _) {
      /// The ids of the projects Projects lists now.
      Future<List<int>> projectIds(ModelWorld world) async => [
        for (final project in await world.world.projects.list()) project.id,
      ];

      group(
        'Given a server holding the chat demo in a project of its own, '
        'and the chat Porto in no project, whose agent opened its page plan, asked "Which day?" on it, '
        'and set its feature trip at "Booked", waiting on that question,',
        () {
          late ModelWorld world;
          late Teammate porto;
          late List<int> projectsBefore;

          setUpAll(() async {
            final home = (await scratchFolder()).path;
            world = await ModelWorld.start(sessionBuilder, home: home);
            await world.world.coordinatorOf('demo');
            projectsBefore = await projectIds(world);
            porto = await world.world.coordinatorInNoProject();
            final folder = world.chats.agents.chat(porto.chatId)!.cwd;
            await File('$folder/plan.html').writeAsString('<p>plan</p>');
            await world.world.decisions.pages.open(
              porto.token,
              file: '$folder/plan.html',
              topic: 'plan',
            );
            await world.world.decisions.open(
              porto.token,
              topic: 'plan',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Which day?\n## A. Monday {rec}\n## B. Tuesday',
              pageOn: '#days',
            );
            await world.state.item(
              porto.token,
              'trip',
              kind: StateItemKind.feature,
              title: 'The trip',
              waits: 'plan/p1',
              markdown: 'Booked',
            );
          });

          group('when a device opens its stream,', () {
            late ChatModel model;
            late List<Decision> decisions;
            late List<Page> pages;
            late List<int> projectsAfter;

            setUpAll(() async {
              model = await world.watch().modelOf(porto.chatId);
              decisions = (await untilDone(
                world.world.decisions.watch().first,
                'the decisions read',
              )).decisions!;
              pages = (await untilDone(
                world.world.decisions.pages.watch().first,
                'the pages read',
              )).pages!;
              projectsAfter = await projectIds(world);
            });

            test(
              'then Porto\'s model holds its page plan, asking "Which day?".',
              () {
                final plan = model.pages.single;

                expect(
                  [
                    plan.page.topic,
                    [
                      for (final id in plan.questions)
                        model.decisions
                            .singleWhere((held) => held.decision.id == id)
                            .decision
                            .question,
                    ],
                  ],
                  [
                    'plan',
                    ['Which day?'],
                  ],
                );
              },
            );

            test(
              'then it holds its feature trip at "Booked", waiting on "Which day?".',
              () {
                final trip = model.state.blocks.single;

                expect(
                  [
                    trip.block,
                    [for (final line in trip.lines) line.text],
                    trip.waits?.question,
                  ],
                  [
                    'trip',
                    ['Booked'],
                    'Which day?',
                  ],
                );
              },
            );

            test(
              'then the decisions tell "Which day?" waiting on you in Porto\'s chat, as the question of its page plan, '
              'and the pages tell plan in Porto\'s chat.',
              () {
                final day = decisions.singleWhere(
                  (row) => row.question == 'Which day?',
                );
                final plan = pages.singleWhere(
                  (row) => row.chatId == porto.chatId,
                );

                expect(
                  [
                    day.chatId,
                    day.waitsOn,
                    plan.chatId,
                    (plan.projectId, plan.topic) == (day.projectId, day.topic),
                  ],
                  [porto.chatId, DecisionWaitsOn.you, porto.chatId, true],
                );
              },
            );

            test(
              'then Projects lists the projects it listed before Porto.',
              () {
                expect(projectsAfter, projectsBefore);
              },
            );
          });
        },
      );

      group(
        'Given a server holding the chat Porto in no project, whose agent opened its page plan, asked "Which day?" on it, '
        'and set its feature trip at "Booked", '
        'and a device that opened its stream,',
        () {
          late ModelWorld first;
          late Teammate porto;
          late ChatModel before;

          setUpAll(() async {
            final home = (await scratchFolder()).path;
            first = await ModelWorld.start(sessionBuilder, home: home);
            porto = await first.world.coordinatorInNoProject();
            final folder = first.chats.agents.chat(porto.chatId)!.cwd;
            await File('$folder/plan.html').writeAsString('<p>plan</p>');
            await first.world.decisions.pages.open(
              porto.token,
              file: '$folder/plan.html',
              topic: 'plan',
            );
            await first.world.decisions.open(
              porto.token,
              topic: 'plan',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Which day?\n## A. Monday {rec}\n## B. Tuesday',
              pageOn: '#days',
            );
            await first.state.item(
              porto.token,
              'trip',
              kind: StateItemKind.feature,
              title: 'The trip',
              markdown: 'Booked',
            );
            before = await first.watch().modelOf(porto.chatId);
          });

          group(
            'when the server starts again on the same hc, rows, data and home, '
            'and a device opens its stream, '
            'and Porto\'s agent shows plan/p1, sets trip at "Arrived" and publishes plan,',
            () {
              late ModelWorld again;
              late ChatModel after;
              late String shown;
              late String moved;
              late String published;

              setUpAll(() async {
                await first.close();
                again = await ModelWorld.start(sessionBuilder, after: first);
                after = await again.watch().modelOf(porto.chatId);
                shown = await again.world.decisions.show(
                  porto.token,
                  'plan/p1',
                );
                moved = await again.state.item(
                  porto.token,
                  'trip',
                  markdown: 'Arrived',
                );
                published = await again.world.decisions.pages.publish(
                  porto.token,
                  topic: 'plan',
                );
              });

              test('then Porto is still in no project.', () {
                expect(
                  again.chats.agents.chat(porto.chatId)!.projectId,
                  isNull,
                );
              });

              test(
                'then the device\'s model of Porto is the one told before.',
                () {
                  expect(
                    jsonEncode(after.toJson()),
                    jsonEncode(before.toJson()),
                  );
                },
              );

              test(
                'then its agent finds "Which day?" as plan/p1, trip at its second version, and plan at its second, with that question.',
                () {
                  expect(
                    [shown.split('\n').take(2).toList(), moved, published],
                    [
                      ['plan/p1 · waiting · on the owner · v1', '# Which day?'],
                      'trip · v2',
                      'plan · v2 · opened p1',
                    ],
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
