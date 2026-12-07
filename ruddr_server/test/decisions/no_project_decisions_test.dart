import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/decision_world.dart';

/// A chat in no project's decisions (S355; agents.md, Chats with no
/// project): its topics and codes are its own, never meeting another
/// chat's or a project's, and what needs a project's repository, a review
/// or a commit linked, is refused in words that say why. The chats and the
/// questions are made up.
void main() {
  withServerpod(
    'A chat in no project\'s decisions',
    (sessionBuilder, _) {
      group(
        'Given a server holding the chat demo in a project of its own, whose agent asked "Which demo?" on misc, '
        'and the chats Porto and Lisbon in no project,',
        () {
          late DecisionWorld world;
          late Teammate demo;
          late Teammate porto;
          late Teammate lisbon;

          setUpAll(() async {
            final home = (await scratchFolder()).path;
            world = await DecisionWorld.start(sessionBuilder, home: home);
            demo = await world.coordinatorOf('demo');
            await world.decisions.open(
              demo.token,
              topic: 'misc',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Which demo?\n## A. Short {rec}\n## B. Long',
            );
            porto = await world.coordinatorInNoProject();
            lisbon = await world.coordinatorInNoProject();
          });

          group(
            'when Porto\'s agent asks "Which day?" on misc, '
            'and Lisbon\'s asks "Which tram?" on misc, '
            'and each agent shows misc/p1,',
            () {
              late List<String> opened;
              late Map<String, List<String>> shown;

              setUpAll(() async {
                opened = [
                  await world.decisions.open(
                    porto.token,
                    topic: 'misc',
                    kind: DecisionKind.one,
                    waits: true,
                    markdown: '# Which day?\n## A. Monday {rec}\n## B. Tuesday',
                  ),
                  await world.decisions.open(
                    lisbon.token,
                    topic: 'misc',
                    kind: DecisionKind.one,
                    waits: true,
                    markdown: '# Which tram?\n## A. 28 {rec}\n## B. 15',
                  ),
                ];
                shown = {
                  for (final (name, chat) in [
                    ('demo', demo),
                    ('Porto', porto),
                    ('Lisbon', lisbon),
                  ])
                    name: (await world.decisions.show(
                      chat.token,
                      'misc/p1',
                    )).split('\n').take(2).toList(),
                };
              });

              test('then each opens misc/p1, its first in misc.', () {
                expect(opened, [
                  'misc/p1 · waiting · v1',
                  'misc/p1 · waiting · v1',
                ]);
              });

              test(
                'then each agent\'s misc/p1 is its own chat\'s question.',
                () {
                  expect(shown, {
                    'demo': [
                      'misc/p1 · waiting · on the owner · v1',
                      '# Which demo?',
                    ],
                    'Porto': [
                      'misc/p1 · waiting · on the owner · v1',
                      '# Which day?',
                    ],
                    'Lisbon': [
                      'misc/p1 · waiting · on the owner · v1',
                      '# Which tram?',
                    ],
                  });
                },
              );
            },
          );
        },
      );

      group(
        'Given a server holding the chat Porto in no project, whose agent asked "Which day?" on misc,',
        () {
          late DecisionWorld world;
          late Teammate porto;

          setUpAll(() async {
            final home = (await scratchFolder()).path;
            world = await DecisionWorld.start(sessionBuilder, home: home);
            porto = await world.coordinatorInNoProject();
            await world.decisions.open(
              porto.token,
              topic: 'misc',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Which day?\n## A. Monday {rec}\n## B. Tuesday',
            );
          });

          test(
            'when its agent opens a review of its work, '
            'then it\'s refused, saying a review reads a project\'s repository.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.reviews.openFor(porto.token, null),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'your chat is in no project: a review reads a project\'s '
                  'repository, and its folder is in none',
                ),
              );
            },
          );

          test(
            'when you open a review of its work from its menu, '
            'then it\'s refused, saying a review reads a project\'s repository.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.reviews.openForChat(porto.chatId),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'chat ${porto.chatId} is in no project: a review reads a '
                  'project\'s repository, and its folder is in none',
                ),
              );
            },
          );

          test(
            'when its agent links a commit to misc/p1, '
            'then it\'s refused, saying no repository holds its commits.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.link(porto.token, 'misc/p1', [
                  'abc1234',
                ]),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'your chat is in no project: no repository holds the '
                  'commits to link',
                ),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
