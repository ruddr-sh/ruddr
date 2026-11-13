import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

/// The element your notes pin to: the Decisions page's rule 7.
const rule7 =
    "Try it opens that option over the window, at the bar's state, screen "
    'and theme, and leaves the App tab as it was.';

/// Your notes on a page reach its chat's agent once (decisions.md, A page
/// in the app; S52), as your notes on its decisions do: through the one
/// watch, `ruddr note wait` or `ruddr decision watch`, else typed in.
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
        await writeIn(repository, 'design/index.html', '<p>Drawn</p>');
        await world.pages.open(
          caller.token,
          file: '$repository/design/index.html',
          topic: 'design',
        );
        return (await world.pageRowsOf(caller)).single.id!;
      }

      group(
        'Given the page on "design" open as v1 by its coordinator, its notes at once, whose watches hold no time,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              hold: Duration.zero,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(world, repository, coordinator);
            await world.pages.setNotes(pageId, PageNotes.atOnce);
          });

          group(
            'when you note "Too hard for real projects?" on rule 7, "#rules > li:nth-of-type(7)" in "#d-card", and its agent watches twice,',
            () {
              late String first;
              late String second;

              setUp(() async {
                await world.pages.note(
                  pageId,
                  version: 1,
                  path: '#rules > li:nth-of-type(7)',
                  element: rule7,
                  address: '#d-card',
                  text: 'Too hard for real projects?',
                );
                first = await world.decisions.nextNotes(coordinator.token);
                second = await world.decisions.nextNotes(coordinator.token);
              });

              test(
                'then the first watch gives the note, its element\'s text cut at 60 characters.',
                () {
                  expect(
                    first,
                    'design page note n1 on #rules > li:nth-of-type(7) '
                    '“Try it opens that option over the window, at the bar\'s '
                    'stat…” in #d-card · “Too hard for real projects?”',
                  );
                },
              );

              test('then the second watch gives nothing.', () {
                expect(second, '');
              });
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
              await world.decisions.nextNotes(coordinator.token);
            });

            test(
              'when you write "And the App tab?" in n1 and its agent watches, '
              'then the watch gives the write.',
              () async {
                await world.pages.write(pageId, 'n1', 'And the App tab?');
                final watched = await world.decisions.nextNotes(
                  coordinator.token,
                );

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
              'when you answer p1 with A, add a page note, and its agent watches once,',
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
                  watched = (await world.decisions.nextNotes(
                    coordinator.token,
                  )).split('\n');
                });

                test('then the one watch gives both, oldest first.', () {
                  expect(watched, [
                    'design/p1 answer n1: A',
                    'design page note n1 on #rules > li:nth-of-type(7) “Rule 7” · “Too hard?”',
                  ]);
                });
              },
            );
          });
        },
      );

      group(
        'Given the page on "design" published as v2 by its coordinator, its notes at once, whose watches hold no time,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              hold: Duration.zero,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(world, repository, coordinator);
            await world.pages.setNotes(pageId, PageNotes.atOnce);
            await world.pages.publish(coordinator.token, topic: 'design');
          });

          test(
            'when you note on v1 and its agent watches, '
            'then the watch says you saw v1.',
            () async {
              await world.pages.note(
                pageId,
                version: 1,
                path: '#rules',
                element: 'Rules',
                text: 'Fewer?',
              );

              expect(
                await world.decisions.nextNotes(coordinator.token),
                'design page note n1 on #rules “Rules” at v1 · “Fewer?”',
              );
            },
          );
        },
      );

      group(
        'Given the page on "design" open by its coordinator, its notes at once, typed in with no watch,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              hold: Duration.zero,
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
              await world.pages.watch().firstWhere(
                (event) => [
                  ...?event.pages,
                  ?event.page,
                ].any((page) => page.id == pageId && page.watchedUpTo == 1),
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
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
