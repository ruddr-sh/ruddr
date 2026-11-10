import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

/// What you've seen of a page (decisions.md, One version per round; S52):
/// its agent's reply in a note's thread marks the page for you, and the
/// app's Seen keeps the newest version you looked at, on every device,
/// never moved back, the outlines showing what changed since it.
void main() {
  withServerpod('What you\'ve seen of a page', (sessionBuilder, _) {
    group(
      'Given the page on "design" with your note n1, published to v3,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;
        late int pageId;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(repository, 'design/index.html', '<p>Drawn</p>');
          await world.pages.open(
            coordinator.token,
            file: '$repository/design/index.html',
            topic: 'design',
          );
          pageId = (await world.pageRowsOf(coordinator)).single.id!;
          await world.pages.note(
            pageId,
            version: 1,
            path: '#rules',
            element: 'Rules',
            text: 'Too hard?',
          );
          await world.pages.publish(coordinator.token, topic: 'design');
          await world.pages.publish(coordinator.token, topic: 'design');
        });

        group('when its agent replies "Fair." in n1\'s thread,', () {
          late String line;
          late Page row;

          setUp(() async {
            line = await world.pages.reply(
              coordinator.token,
              'design/n1',
              'Fair.',
            );
            row = (await world.pageRowsOf(coordinator)).single;
          });

          test('then it prints the reply\'s id.', () {
            expect(line, 'design/n2');
          });

          test('then the page is marked for you.', () {
            expect(row.replyUnseen, isTrue);
          });
        });

        test(
          'when its agent replies in n1\'s thread and the app says you saw v2, '
          'then its row keeps v2, the reply no longer marked.',
          () async {
            await world.pages.reply(coordinator.token, 'design/n1', 'Fair.');
            await world.pages.seen(pageId, version: 2);

            final row = (await world.pageRowsOf(coordinator)).single;
            expect((row.seenVersion, row.replyUnseen), (2, false));
          },
        );

        test(
          'when the app says you saw v3 and later v1, '
          'then its row keeps v3.',
          () async {
            await world.pages.seen(pageId, version: 3);
            await world.pages.seen(pageId, version: 1);

            expect((await world.pageRowsOf(coordinator)).single.seenVersion, 3);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
