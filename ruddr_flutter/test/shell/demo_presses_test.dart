import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/demo/demo_backend.dart';
import 'package:ruddr_flutter/src/demo/demo_script.dart';
import 'package:ruddr_flutter/src/demo/demo_work.dart';
import 'package:ruddr_flutter/src/demo/demo_world.dart';
import 'package:ruddr_flutter/src/shell/chat_find_view.dart' show ChatFoundList;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/project_decisions.dart'
    show ProjectDecisions;
import 'package:ruddr_flutter/src/shell/project_view.dart' show ProjectPageView;
import 'package:ruddr_flutter/src/shell/project_work.dart' show WorkRowTile;
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/shell/review_state.dart'
    show ReviewUnitShows, reviewPlaceProvider;
import 'package:ruddr_flutter/src/shell/side_panel.dart' show SidePanelView;
import 'package:ruddr_flutter/src/shell/state_today.dart' show TodayWork;

import '../phone/demo_answers_test.dart' show startThreadFromItsMenu;
import '../phone/demo_presses_test.dart' show chatDoors, doorsShown;
import '../support/app.dart';
import '../support/calls.dart' show containerOf, onToast;
import '../support/chat_find.dart' show lookInChat;
import '../support/chat_menu.dart' show inDeleteSheet, rightClick;
import '../support/decisions_view.dart' show findField, marksIn;
import '../support/demo.dart';
import '../support/files_fixtures.dart' show filesRows;
import '../support/keys.dart' show pressKey;
import '../support/messages_find.dart' show messageChats;
import '../support/pages.dart' show doorTo, letPageSettle, openPageExpanded;
import '../support/projects_away.dart' show chooseInProjectMenu, reopenInHead;
import '../support/rail_find.dart' show pressRailGlass, railFind;
import '../support/reviews.dart'
    show
        codeTextOf,
        inReview,
        inReviewList,
        pressReviewKey,
        reviewListed,
        theReview;
import '../support/semantics.dart';
import '../support/state_strip.dart' show barOf, onCard, openState, restMouseOn;
import '../support/templates.dart' show buttonSaying;
import 'project_code_test.dart' show workRow;
import 'projects_rail_test.dart' show footNames, footRow, railChats, showView;

// Every press in the desktop's demo gets its answer (A651; phone.md, *A
// demo*; startup.md), as on the phone: each door of each chat and each view
// of each project, none blank and none waiting for good.

/// Lets [count] of the demo's beats pass, and what they bring draw.
Future<void> letBeats(WidgetTester tester, int count) async {
  for (var beat = 0; beat < count; beat++) {
    await tester.pump(DemoBackend.beat);
  }
  await letPageSettle(tester);
}

/// Chooses [item] in the menu a right-click on the row of the project named
/// [name] opens, every project at the rail's foot.
Future<void> chooseOnRow(WidgetTester tester, String name, String item) async {
  await showView(tester, 'Projects');
  if (footNames(tester).length == 1) {
    await tester.tap(footRow(footNames(tester).single));
    await letPageSettle(tester);
  }
  await rightClick(tester, footRow(name));
  await letPageSettle(tester);
  await chooseInProjectMenu(tester, item);
}

void main() {
  readsSemantics();

  group(
    'Given the demo opened at 14:31 on 21 December 2026, in the desktop window,',
    () {
      final at = DateTime(2026, 12, 21, 14, 31);

      testWidgets("when Delete is clicked in the question of atlas's Delete…, "
          'then atlas has left the rail, and its chats Chats.', (tester) async {
        await showDemoOnDesktop(tester, at: at);
        await chooseOnRow(tester, 'atlas', 'Delete…');

        await tester.tap(inDeleteSheet(buttonSaying('Delete')));
        await letPageSettle(tester);
        final named = footNames(tester).contains('atlas');
        await showView(tester, 'Chats');

        expect(
          {
            'named': named,
            'chats': {...railChats(tester)},
          },
          {
            'named': false,
            'chats': {'Docs pass', 'Release notes', 'Search', 'Pricing table'},
          },
        );
      });

      testWidgets(
        "when harbor is archived from its row's menu and reopened from its Overview's head, "
        'then it is back in the rail, and Docs pass and Search in Chats.',
        (tester) async {
          await showDemoOnDesktop(tester, at: at);
          await showProject(tester, DemoWorld.harbor.id);
          await chooseOnRow(tester, 'harbor', 'Archive');
          final away = !footNames(tester).contains('harbor');

          await tester.tap(reopenInHead);
          await letPageSettle(tester);
          final back = footNames(tester).contains('harbor');
          await showView(tester, 'Chats');

          expect(
            (
              away: away,
              back: back,
              chats: railChats(
                tester,
              ).toSet().intersection({'Docs pass', 'Search'}).length,
            ),
            (away: true, back: true, chats: 2),
          );
        },
      );

      testWidgets('when tile tests is looked for in Map tiles, '
          'then the message that says it is listed.', (tester) async {
        await showDemoOnDesktop(tester, at: at);
        await showChat(tester, DemoWorld.mapTilesId);
        await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
        await letPageSettle(tester);

        await lookInChat(tester, 'tile tests');
        await letPageSettle(tester);

        expect(
          find.descendant(
            of: find.byType(ChatFoundList),
            matching: find.textContaining(
              'the tile tests will tell',
              findRichText: true,
            ),
          ),
          findsOneWidget,
        );
      });

      testWidgets("when tile tests is looked for in the rail's Find, "
          'then Map tiles stands under Messages, with what it said.', (
        tester,
      ) async {
        await showDemoOnDesktop(tester, at: at);
        await pressRailGlass(tester);
        await letPageSettle(tester);

        await tester.enterText(
          find.descendant(of: railFind, matching: find.byType(EditableText)),
          'tile tests',
        );
        await letPageSettle(tester);

        expect(messageChats(tester), ['Map tiles']);
      });

      testWidgets("when 2.4 is looked for in tide's Decisions, "
          "then the layout's question is listed, 2.4 marked in it.", (
        tester,
      ) async {
        await showDemoOnDesktop(tester, at: at);
        await showProject(
          tester,
          DemoWorld.tide.id,
          page: ProjectPage.decisions,
        );
        await letPageSettle(tester);

        await tester.enterText(findField, '2.4');
        await letPageSettle(tester);

        expect(marksIn(tester, find.byType(ProjectDecisions)), ['2.4']);
      });

      testWidgets(
        'when a thread is started in Search from its menu, and two beats pass, '
        'then its agent answers in the thread.',
        (tester) async {
          await showDemoOnDesktop(tester, at: at);
          await showChat(tester, DemoWorld.searchId);

          await startThreadFromItsMenu(tester, 'Does the order matter?');
          await letBeats(tester, 2);

          expect(
            find
                .textContaining(
                  'a word matches wherever it stands',
                  findRichText: true,
                )
                .hitTestable(),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when Search's review opens over the window, then Commits and History, "
        "then the commit's three files stay listed.",
        (tester) async {
          await showDemoOnDesktop(tester, at: at);
          await showChat(tester, DemoWorld.searchId);
          await openPageExpanded(tester, id: DemoWorld.searchReviewId);
          await pressReviewKey(tester, 'Commits');

          await tester.tap(inReviewList(find.text('History')));
          await letPageSettle(tester);
          await letPageSettle(tester);

          expect(
            [
              for (final name in ['match.ts', 'words.ts', 'match.test.ts'])
                find
                    .textContaining(name, findRichText: true)
                    .hitTestable()
                    .evaluate()
                    .isNotEmpty,
            ],
            [true, true, true],
          );
        },
      );

      testWidgets(
        "when Map tiles' row is clicked in atlas's Work, no review of it opened yet, "
        'then its review comes, with the file it changed.',
        (tester) async {
          await showDemoOnDesktop(tester, at: at);
          await showProject(tester, DemoWorld.atlas.id, page: ProjectPage.code);
          await letPageSettle(tester);

          await tester.tap(workRow('Map tiles'));
          await letPageSettle(tester);

          expect(
            (
              wrong: await wrongWith(tester, theReview),
              file: inReview(
                find.textContaining('cache.ts', findRichText: true),
              ).evaluate().isNotEmpty,
            ),
            (wrong: null, file: true),
          );
        },
      );

      testWidgets(
        "when Onboarding's row is clicked in atlas's Work, no review of it opened yet, "
        "then its team's review comes on its units, Sample layers in review.",
        (tester) async {
          await showDemoOnDesktop(tester, at: at);
          await showProject(tester, DemoWorld.atlas.id, page: ProjectPage.code);
          await letPageSettle(tester);

          await tester.tap(workRow('Onboarding'));
          await letPageSettle(tester);

          expect(
            reviewListed(tester),
            containsAllInOrder([startsWith('Units'), 'A2 Sample layers']),
          );
        },
      );

      testWidgets(
        "when the mouse rests on the bar of Sample layers' review on Onboarding's State, and Review on its card is clicked, "
        "then the team's review opens on A2, its code in it.",
        (tester) async {
          await showDemoOnDesktop(tester, at: at);
          await showChat(tester, DemoWorld.onboardingId);
          await openState(tester);
          await restMouseOn(
            tester,
            barOf('Sample layers', TodayWork.review).last,
          );

          await tester.tap(onCard(find.text('Review')));
          await letPageSettle(tester);

          expect(
            (
              shows: containerOf(
                tester,
              ).read(reviewPlaceProvider(DemoWork.teamReviewId)).shows,
              line: codeTextOf(
                'export const samples = [roads, rivers, towns];',
              ).evaluate().length,
            ),
            (shows: const ReviewUnitShows('A2'), line: 1),
          );
        },
      );

      testWidgets("when Search's Code is clicked, "
          'then its work stands there, to open its review.', (tester) async {
        await showDemoOnDesktop(tester, at: at);
        await showChat(tester, DemoWorld.searchId);

        await tester.tap(doorTo(PanelKind.code));
        await letPageSettle(tester);

        expect(
          find.descendant(
            of: find.byType(SidePanelView),
            matching: find.byType(WorkRowTile),
          ),
          findsOneWidget,
        );
      });

      testWidgets("when atlas's Code shows its Files, "
          'then its files are listed.', (tester) async {
        await showDemoOnDesktop(tester, at: at);
        await showProject(tester, DemoWorld.atlas.id, page: ProjectPage.code);
        await letPageSettle(tester);

        await tester.tap(find.text('Files').hitTestable());
        await letPageSettle(tester);

        expect(
          filesRows(tester),
          unorderedEquals(['docs', 'src', 'test', 'README.md', 'package.json']),
        );
      });

      testWidgets(
        'when Is it fast? is sent to Search, Map tiles is opened, and its agent answers, '
        'then a toast shows its answer.',
        (tester) async {
          await showDemoOnDesktop(tester, at: at);
          await showChat(tester, DemoWorld.searchId);
          await sendFromComposer(tester, 'Is it fast?');

          await showChat(tester, DemoWorld.mapTilesId);
          await letBeats(tester, 4);

          expect(
            onToast(
              find.textContaining(
                DemoScript.sends[DemoWorld.searchId]!.reply,
                findRichText: true,
              ),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets('when every door of every chat is opened, '
          'then none is blank, and none waits for good.', (tester) async {
        await showDemoOnDesktop(tester, at: at);

        final wrong = <String, String>{};
        for (final MapEntry(key: name, value: (chat, doors))
            in chatDoors.entries) {
          for (final kind in doors) {
            await showChat(tester, chat);
            await tester.tap(doorTo(kind).hitTestable());
            await letPageSettle(tester);
            // A door clicked while its panel shows closes it: opened again.
            if (find.byType(SidePanelView).evaluate().isEmpty) {
              await tester.tap(doorTo(kind).hitTestable());
              await letPageSettle(tester);
            }
            if (await wrongWith(tester, find.byType(SidePanelView))
                case final said?) {
              wrong['$name: ${kind.label}'] = said;
            }
          }
        }

        expect(wrong, <String, String>{});
      });

      testWidgets(
        'when every chat is opened, '
        'then each has the doors its world holds something for, and no other.',
        (tester) async {
          await showDemoOnDesktop(tester, at: at);

          final shown = <String, List<PanelKind>>{};
          for (final MapEntry(key: name, value: (chat, _))
              in chatDoors.entries) {
            await showChat(tester, chat);
            await letPageSettle(tester);
            shown[name] = doorsShown;
          }

          expect(shown, {
            for (final MapEntry(key: name, value: (_, doors))
                in chatDoors.entries)
              name: doors,
          });
        },
      );

      testWidgets('when every view of every project is opened, and its Files, '
          'then none is blank, and none waits for good.', (tester) async {
        await showDemoOnDesktop(tester, at: at);

        final wrong = <String, String>{};
        Future<void> look(String place, {double? head}) async {
          if (await wrongWith(tester, find.byType(ProjectPageView), head: head)
              case final said?) {
            wrong[place] = said;
          }
        }

        for (final project in DemoWorld.projects) {
          for (final page in ProjectPage.values) {
            // Its projects are on no GitHub, so neither has a door.
            if (page == ProjectPage.issues ||
                page == ProjectPage.pullRequests) {
              continue;
            }
            await showProject(tester, project.id, page: page);
            await letPageSettle(tester);
            await look(
              '${project.name}: ${page.name}',
              // Two chats fill little of a project's Overview.
              head: page == ProjectPage.overview
                  ? ProjectPageView.header
                  : null,
            );
            if (page != ProjectPage.code) continue;
            await tester.tap(find.text('Files').hitTestable());
            await letPageSettle(tester);
            await look('${project.name}: Files');
          }
        }

        expect(wrong, <String, String>{});
      });
    },
  );
}
