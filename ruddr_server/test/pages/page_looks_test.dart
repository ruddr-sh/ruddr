import 'package:ruddr_client/standing.dart';
import 'package:ruddr_server/src/decisions/held_page.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../decisions/support/looked_rows.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

/// A page's card, as a chat's model and its project's Pages hold it, looks
/// at that page's own questions alone (S859), and a project's Pages at its
/// own pages: each model makes a card for each page its chat holds, and the
/// decisions and pages only grow.
void main() {
  withServerpod(
    'A page\'s card among a project\'s decisions',
    (
      sessionBuilder,
      _,
    ) {
      group(
        'Given the page on "design" asking "Which tab?" and "Which head?", design/p3 asked on no page, and ten decisions on topics of their own,',
        () {
          late DecisionWorld world;
          late LookedRows<Decision> rows;
          late int pageId;

          /// Asks [question] on [topic], on its page when it's given where
          /// ([pageAt]) (mechanics only).
          Future<void> ask(
            Teammate caller,
            String topic,
            String question, {
            String? pageAt,
          }) => world.decisions.open(
            caller.token,
            topic: topic,
            kind: DecisionKind.one,
            waits: true,
            markdown: '# $question\n## A. The first {rec}\n## B. The other',
            pageAt: pageAt,
          );

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              held: () => rows = LookedRows.decisions(),
            );
            final repository = await gitRepository(name: 'app');
            final coordinator = await world.coordinatorInRepository(repository);
            await writeIn(
              repository,
              'design/index.html',
              '<section id="d" data-states="card"><p>Drawn</p></section>',
            );
            await world.pages.open(
              coordinator.token,
              file: '$repository/design/index.html',
              topic: 'design',
            );
            pageId = (await world.pageRowsOf(coordinator)).single.id!;
            await ask(coordinator, 'design', 'Which tab?', pageAt: '#d-card');
            await ask(coordinator, 'design', 'Which head?', pageAt: '#d-card');
            await ask(coordinator, 'design', 'Which font?');
            for (var n = 1; n <= 10; n++) {
              await ask(coordinator, 'other-$n', 'Which one?');
            }
          });

          group('when a chat\'s model asks for its card,', () {
            late HeldPage card;
            late Set<String> looked;

            setUpAll(() async {
              rows.looked.clear();
              card = (await world.pages.standing(pageId))!;
              looked = {...rows.looked};
            });

            test(
              'then it holds the two asked on it, in their order.',
              () async {
                final asked = [
                  for (final id in card.questions)
                    world.decisions.rowOf(id)!.question,
                ];

                expect(asked, ['Which tab?', 'Which head?']);
              },
            );

            test('then only its topic\'s decisions were looked at.', () {
              expect(looked, {'design/p1', 'design/p2', 'design/p3'});
            });
          });

          group('when a list of the project\'s asks how it stands,', () {
            late PageStanding standing;
            late Set<String> looked;

            setUpAll(() async {
              rows.looked.clear();
              standing = (await world.pages.standsOf(pageId))!;
              looked = {...rows.looked};
            });

            test('then it counts the two asked on it as waiting on you.', () {
              expect(standing.questions, 2);
            });

            test('then only its topic\'s decisions were looked at.', () {
              expect(looked, {'design/p1', 'design/p2', 'design/p3'});
            });
          });
        },
      );

      group(
        'Given the page on "design" in the project app, and three pages in another project,',
        () {
          late DecisionWorld world;
          late LookedRows<Page> rows;
          late int projectId;

          /// Opens a page on [topic] as [caller]'s, its file in
          /// [repository] (mechanics only).
          Future<void> openPage(
            Teammate caller,
            String repository,
            String topic,
          ) async {
            await writeIn(repository, '$topic/index.html', '<p>$topic</p>');
            await world.pages.open(
              caller.token,
              file: '$repository/$topic/index.html',
              topic: topic,
            );
          }

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              heldPages: () => rows = LookedRows.pages(),
            );
            final app = await gitRepository(name: 'app');
            final site = await gitRepository(name: 'site');
            final inApp = await world.coordinatorInRepository(app);
            final inSite = await world.coordinatorInRepository(site);
            projectId = world.projectOf(inApp);
            await openPage(inApp, app, 'design');
            for (final topic in ['home', 'prices', 'help']) {
              await openPage(inSite, site, topic);
            }
          });

          group('when app\'s kept list is first read,', () {
            late List<String> listed;
            late Set<String> looked;

            setUpAll(() async {
              rows.looked.clear();
              await world.decisions.projectPages.read(projectId);
              looked = {...rows.looked};
              listed = [
                for (final page in world.decisions.projectPages.pagesOf(
                  projectId,
                ))
                  page.page.topic,
              ];
            });

            test('then it holds its page.', () {
              expect(listed, ['design']);
            });

            test('then none of the other project\'s was looked at.', () {
              expect(looked, {'design'});
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
