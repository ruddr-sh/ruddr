import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/decision_world.dart';
import '../support/sessions.dart';

/// The app's Find and a chat in no project (S355; agents.md, Chats with no
/// project): such a chat's decisions are its own, in its chat's doors and
/// Needs you, so Find in every project never shows them, and a chat's
/// Decisions find where its chat's are kept, its project's or, for a chat
/// in no project, its own. The chats and the questions are made up.
void main() {
  withServerpod(
    'Finding decisions and a chat in no project',
    (sessionBuilder, endpoints) {
      group(
        'Given a server holding the chat demo in a project of its own, whose agent asked "Which color?" on misc, '
        'and the chat Porto in no project, whose agent asked "Which color for Porto?" on misc,',
        () {
          late DecisionWorld world;
          late Teammate demo;
          late Teammate porto;

          /// The questions of what [found] holds, in its order.
          List<String?> questionsOf(List<DecisionMatch> found) => [
            for (final match in found)
              world.decisions.rowOf(match.decisionId)?.question,
          ];

          setUpAll(() async {
            final home = (await scratchFolder()).path;
            world = await DecisionWorld.start(sessionBuilder, home: home);
            RuddrServices.decisions = world.decisions;
            addTearDown(() => RuddrServices.decisions = null);
            demo = await world.coordinatorOf('demo');
            porto = await world.coordinatorInNoProject();
            for (final (chat, markdown) in [
              (demo, '# Which color?\n## A. Blue {rec}\n## B. Green'),
              (
                porto,
                '# Which color for Porto?\n## A. Azulejo {rec}\n## B. Port',
              ),
            ]) {
              await world.decisions.open(
                chat.token,
                topic: 'misc',
                kind: DecisionKind.one,
                waits: true,
                markdown: markdown,
              );
            }
          });

          test(
            'when the app finds "color" in every project, '
            'then it finds demo\'s "Which color?" alone.',
            () async {
              final found = await endpoints.decisions.search(
                asOwner(sessionBuilder),
                'color',
              );

              expect(questionsOf(found), ['Which color?']);
            },
          );

          test(
            'when the app finds "color" in Porto\'s Decisions, '
            'then it finds Porto\'s "Which color for Porto?" alone.',
            () async {
              final found = await endpoints.decisions.search(
                asOwner(sessionBuilder),
                'color',
                chatId: porto.chatId,
              );

              expect(questionsOf(found), ['Which color for Porto?']);
            },
          );

          test(
            'when the app finds "color" in demo\'s Decisions, '
            'then it finds demo\'s "Which color?" alone.',
            () async {
              final found = await endpoints.decisions.search(
                asOwner(sessionBuilder),
                'color',
                chatId: demo.chatId,
              );

              expect(questionsOf(found), ['Which color?']);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
