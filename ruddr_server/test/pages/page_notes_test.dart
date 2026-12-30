import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart' show untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

/// The element your notes pin to: the Decisions page's rule 7.
const rule7 =
    "Try it opens that option over the window, at the bar's state, screen "
    'and theme, and leaves the App tab as it was.';

/// Your notes on a page reach its chat's agent once (decisions.md, A page
/// in the app; S52), as your notes on its decisions do: typed in, as lines
/// of a `<ruddr-watch>` message (S157).
void main() {
  withServerpod(
    'Your notes on a page reach its agent',
    (sessionBuilder, _) {
      /// Opens design/index.html as [caller]'s page on "design", and returns
      /// its row's id.
      Future<int> openPage(
        DecisionWorld world,
        String repository,
        Teammate caller,
      ) async {
        await writeIn(
          repository,
          'design/index.html',
          '<section id="d" data-states="card"><p>Drawn</p></section>',
        );
        await world.pages.open(
          caller.token,
          file: '$repository/design/index.html',
          topic: 'design',
        );
        return (await world.pageRowsOf(caller)).single.id!;
      }

      group(
        'Given the page on "design" open as v1 by its coordinator, its notes at once,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(world, repository, coordinator);
            await world.pages.setNotes(pageId, PageNotes.atOnce);
          });

          group(
            'when you note "Too hard for real projects?" on rule 7, "#rules > li:nth-of-type(7)" in "#d-card",',
            () {
              late String first;

              setUp(() async {
                await world.pages.note(
                  pageId,
                  version: 1,
                  path: '#rules > li:nth-of-type(7)',
                  element: rule7,
                  address: '#d-card',
                  text: 'Too hard for real projects?',
                );
                first = await world.nextWatch(coordinator);
              });

              test(
                'then its agent is typed the note, its element\'s text cut at 60 characters.',
                () {
                  expect(
                    first,
                    'design page note n1 on #rules > li:nth-of-type(7) '
                    '“Try it opens that option over the window, at the bar\'s '
                    'stat…” in #d-card · “Too hard for real projects?”',
                  );
                },
              );
            },
          );

          group('and note n1 on rule 7 already given to its agent,', () {
            setUp(() async {
              await world.pages.note(
                pageId,
                version: 1,
                path: '#rules > li:nth-of-type(7)',
                element: rule7,
                text: 'Too hard?',
              );
              await world.nextWatch(coordinator);
            });

            test(
              'when you write "And the App tab?" in n1, '
              'then its agent is typed the write.',
              () async {
                await world.pages.write(pageId, 'n1', 'And the App tab?');
                final watched = await world.nextWatch(coordinator);

                expect(
                  watched,
                  'design page note n2 in n1 · “And the App tab?”',
                );
              },
            );
          });

          group('and design/p1 waiting for your answer,', () {
            late int decisionId;

            setUp(() async {
              await world.decisions.open(
                coordinator.token,
                topic: 'design',
                kind: DecisionKind.one,
                waits: true,
                markdown:
                    '# Where does Try it open?\n## A. An overlay\n## B. The App tab',
                pageAt: '#d-card',
              );
              decisionId = (await world.rowsOf(coordinator)).single.id!;
            });

            group(
              'when you answer p1 with A, and add a page note,',
              () {
                late List<String> watched;

                setUp(() async {
                  await world.decisions.answer(
                    decisionId,
                    version: 1,
                    options: ['A'],
                  );
                  await world.pages.note(
                    pageId,
                    version: 1,
                    path: '#rules > li:nth-of-type(7)',
                    element: 'Rule 7',
                    text: 'Too hard?',
                  );
                  watched = await world.nextWatchLines(coordinator, 2);
                });

                test('then its agent is typed both, oldest first.', () {
                  expect(watched, [
                    'design/p1 answer n1: A · ruddr decision settle design/p1 A',
                    'design page note n1 on #rules > li:nth-of-type(7) “Rule 7” · “Too hard?”',
                  ]);
                });
              },
            );
          });
        },
      );

      group(
        'Given the page on "design" published as v2 by its coordinator, its notes at once,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(world, repository, coordinator);
            await world.pages.setNotes(pageId, PageNotes.atOnce);
            await world.pages.publish(coordinator.token, topic: 'design');
          });

          test(
            'when you note on v1, '
            'then its agent is typed that you saw v1.',
            () async {
              await world.pages.note(
                pageId,
                version: 1,
                path: '#rules',
                element: 'Rules',
                text: 'Fewer?',
              );

              expect(
                await world.nextWatch(coordinator),
                'design page note n1 on #rules “Rules” at v1 · “Fewer?”',
              );
            },
          );
        },
      );

      group(
        'Given the page on "design" open by its coordinator, its notes at once, typed in,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(world, repository, coordinator);
            await world.pages.setNotes(pageId, PageNotes.atOnce);
          });

          group('when you note "Too hard?" on #rules,', () {
            late List<String> typed;
            late Page row;

            setUpAll(() async {
              await world.pages.note(
                pageId,
                version: 1,
                path: '#rules',
                element: 'Rules',
                text: 'Too hard?',
              );
              await untilDone(
                world.pages.watch().firstWhere(
                  (event) => [
                    ...?event.pages,
                    ?event.page,
                  ].any((page) => page.id == pageId && page.watchedUpTo == 1),
                ),
                'the note given to its agent',
              );
              typed = world.typedInto(coordinator.agent.id);
              row = (await world.pageRowsOf(coordinator)).single;
            });

            test(
              'then its agent is typed the line a watch prints, in a ruddr-watch block.',
              () {
                expect(typed, [
                  '<ruddr-watch>\n'
                      'design page note n1 on #rules “Rules” · “Too hard?”\n'
                      '</ruddr-watch>',
                ]);
              },
            );

            test('then its row keeps that its agent was given n1.', () {
              expect(row.watchedUpTo, 1);
            });
          });
        },
      );

      group(
        'Given the page on "design" open by its coordinator, its notes at once, and your note "Too hard?" on #rules typed into its agent,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(world, repository, coordinator);
            await world.pages.setNotes(pageId, PageNotes.atOnce);
            await world.pages.note(
              pageId,
              version: 1,
              path: '#rules',
              element: 'Rules',
              text: 'Too hard?',
            );
            await world.nextWatch(coordinator);
          });

          test(
            'when the server starts again, and you note "Fewer?" on #rules, '
            'then what is typed into its agent next is that note alone (S909).',
            () async {
              await world.restart();
              await world.pages.note(
                pageId,
                version: 1,
                path: '#rules',
                element: 'Rules',
                text: 'Fewer?',
              );

              final next = await world.nextWatch(coordinator);

              expect(next, 'design page note n2 on #rules “Rules” · “Fewer?”');
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
