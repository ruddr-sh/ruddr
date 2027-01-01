import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/demo/demo_script.dart';
import 'package:ruddr_flutter/src/demo/demo_work.dart';
import 'package:ruddr_flutter/src/demo/demo_world.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/phone/app_bar.dart' show PhoneAppBar;
import 'package:ruddr_flutter/src/phone/chat_screen.dart' show ChatScreen;
import 'package:ruddr_flutter/src/phone/code_screen.dart' show ChatCodeScreen;
import 'package:ruddr_flutter/src/phone/home.dart' show Home;
import 'package:ruddr_flutter/src/phone/page_screen.dart'
    show DecisionsScreen, PagesScreen;
import 'package:ruddr_flutter/src/phone/project_screen.dart' show ProjectScreen;
import 'package:ruddr_flutter/src/shell/chat_find_view.dart' show ChatFoundList;
import 'package:ruddr_flutter/src/shell/chat_menu.dart' show ArchivedFoot;
import 'package:ruddr_flutter/src/shell/chat_pages.dart' show ChatPagesList;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/project_decisions.dart'
    show ChatDecisions, ProjectDecisions;
import 'package:ruddr_flutter/src/shell/project_work.dart' show WorkRowTile;
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/shell/review_state.dart'
    show ReviewUnitShows, reviewPlaceProvider;
import 'package:ruddr_flutter/src/shell/state_today.dart' show TodayWork;

import '../shell/project_code_test.dart' show workRow;
import '../shell/projects_rail_test.dart' show viewLink;
import '../support/app.dart';
import '../support/calls.dart' show containerOf, onToast;
import '../support/chat_find.dart' show lookInChat;
import '../support/chat_menu.dart' show chooseInChatMenu;
import '../support/decisions_view.dart' show findField, marksIn;
import '../support/demo.dart';
import '../support/files_fixtures.dart' show filesRows;
import '../support/messages_find.dart' show messageChats;
import '../support/pages.dart' show doorTo, letPageSettle;
import '../support/projects_away.dart' show chooseInProjectMenu, reopenInHead;
import '../support/reviews.dart'
    show
        inReview,
        inReviewList,
        phoneText,
        pressReviewKey,
        reviewListed,
        theReview;
import '../support/semantics.dart';
import '../support/state_strip.dart'
    show barOf, onCard, openState, tapAndLetEnd;
import '../support/templates.dart' show buttonSaying;
import 'demo_answers_test.dart'
    show answerReleaseNotesA, letBeatsPass, startThreadFromItsMenu;
import 'demo_world_test.dart' show onChat, showDemo;
import 'home_find_test.dart' show findOf, homeGlass;
import 'project_rename_test.dart' show screenMore;
import 'projects_test.dart' show homeChats, tapAndSettle;

// Every press on the phone's demo gets its answer (A651; phone.md, *A
// demo*): each door of each chat and each view of each project, none blank
// and none waiting for good; and what an agent has for you while you're
// elsewhere shows in Ruddr's own toast.

/// Taps the open chat's door to [kind], and waits out what it moves.
Future<void> tapDoor(WidgetTester tester, PanelKind kind) async {
  await tester.tap(doorTo(kind).hitTestable());
  await letPageSettle(tester);
}

/// Goes back as the system's Back does, until the open chat stands with
/// nothing over it.
Future<void> backOnTheChat(WidgetTester tester) async {
  for (var press = 0; press < 5; press++) {
    if (find.byType(ChatScreen).hitTestable().evaluate().isNotEmpty) return;
    await tester.binding.handlePopRoute();
    await letPageSettle(tester);
  }
}

/// The doors each of the demo's chats opens with, but its archived one's, by
/// their names: a walk goes through every one, and finds no other.
const chatDoors = <String, (ChatId, List<PanelKind>)>{
  'Map tiles': (DemoWorld.mapTilesId, [PanelKind.code]),
  'Docs pass': (DemoWorld.docsPassId, []),
  'Release notes': (DemoWorld.releaseNotesId, [PanelKind.decisions]),
  'Onboarding': (DemoWorld.onboardingId, [PanelKind.pages, PanelKind.code]),
  'Search': (DemoWorld.searchId, [PanelKind.decisions, PanelKind.code]),
  'Pricing table': (DemoWorld.pricingTableId, [PanelKind.code]),
  'implementer': (DemoWorld.implementerId, []),
  'reviewer': (DemoWorld.reviewerId, []),
};

/// The doors the open chat shows, in their order.
List<PanelKind> get doorsShown => [
  for (final kind in PanelKind.doors)
    if (doorTo(kind).hitTestable().evaluate().isNotEmpty) kind,
];

/// The screen a chat's door to [kind] opens on the phone.
Finder screenOf(PanelKind kind) => find.byType(switch (kind) {
  PanelKind.pages => PagesScreen,
  PanelKind.decisions => DecisionsScreen,
  PanelKind.code => ChatCodeScreen,
  _ => throw ArgumentError.value(kind, 'kind', 'no chat of the demo opens it'),
});

/// What the demo's world has in each list a chat's door opens, by the chat's
/// name: its one page or decision, which the list must name.
const listedIn = {
  ('Release notes', PanelKind.decisions):
      'How should the 2.4 notes be laid out?',
  ('Onboarding', PanelKind.pages): 'Welcome to atlas',
  // Settled, so under its topic, which a tap opens.
  ('Search', PanelKind.decisions): 'Search',
};

/// [words] where they stand in the list of a chat's pages or decisions, under
/// its bar.
Finder inList(String words) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is ChatPagesList || widget is ChatDecisions,
  ),
  matching: find.textContaining(words, findRichText: true),
);

/// How tall the bar over [screen] stands: what's read from under it is a list
/// with little in it.
double barOver(WidgetTester tester, Finder screen) =>
    PhoneAppBar.heightOf(tester.element(screen));

void main() {
  readsSemantics();

  group('Given the demo opened at 14:31 on 21 December 2026, on the phone,', () {
    final at = DateTime(2026, 12, 21, 14, 31);

    testWidgets('when tile tests is looked for in Map tiles, '
        'then the message that says it is listed.', (tester) async {
      await showDemo(tester, at: at, brightness: Brightness.light);
      await showChat(tester, DemoWorld.mapTilesId);
      await chooseInChatMenu(tester, 'Find in this chat');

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

    testWidgets("when tile tests is looked for in Home's Find, "
        'then Map tiles stands under Messages, with what it said.', (
      tester,
    ) async {
      await showDemo(tester, at: at, brightness: Brightness.light);
      await tester.tap(homeGlass);
      await letPageSettle(tester);

      await tester.enterText(
        find.descendant(of: findOf(Home), matching: find.byType(EditableText)),
        'tile tests',
      );
      await letPageSettle(tester);

      expect(messageChats(tester), ['Map tiles']);
    });

    testWidgets("when 2.4 is looked for in tide's Decisions, "
        "then the layout's question is listed, 2.4 marked in it.", (
      tester,
    ) async {
      await showDemo(tester, at: at, brightness: Brightness.light);
      await showProject(tester, DemoWorld.tide.id, page: ProjectPage.decisions);
      await letPageSettle(tester);

      await tester.enterText(findField, '2.4');
      await letPageSettle(tester);

      expect(marksIn(tester, find.byType(ProjectDecisions)), ['2.4']);
    });

    testWidgets(
      'when a thread is started in Search from its menu, and two beats pass, '
      'then its agent answers in the thread.',
      (tester) async {
        await showDemo(tester, at: at, brightness: Brightness.light);
        await showChat(tester, DemoWorld.searchId);

        await startThreadFromItsMenu(tester, 'Does the order matter?');
        await letBeatsPass(tester, 2);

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

    testWidgets("when Search's Code is tapped, "
        'then its work stands there, to open its review.', (tester) async {
      await showDemo(tester, at: at, brightness: Brightness.light);
      await showChat(tester, DemoWorld.searchId);

      await tapDoor(tester, PanelKind.code);

      expect(find.byType(WorkRowTile).hitTestable(), findsOneWidget);
    });

    testWidgets("when Search's Code is tapped, then Files, "
        "then harbor's files are listed.", (tester) async {
      await showDemo(tester, at: at, brightness: Brightness.light);
      await showChat(tester, DemoWorld.searchId);
      await tapDoor(tester, PanelKind.code);

      await tester.tap(find.text('Files').hitTestable());
      await letPageSettle(tester);

      expect(
        filesRows(tester),
        unorderedEquals(['docs', 'src', 'test', 'README.md', 'package.json']),
      );
    });

    testWidgets("when Search's review opens, then Commits and History, "
        "then the commit's three files stay listed.", (tester) async {
      await showDemo(tester, at: at, brightness: Brightness.light);
      await showChat(tester, DemoWorld.searchId);
      await tester.tap(find.text('Open review'));
      await letPageSettle(tester);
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
    });

    testWidgets(
      "when Map tiles' row is tapped in atlas's Work, no review of it opened yet, "
      'then its review comes, with the file it changed.',
      (tester) async {
        await showDemo(tester, at: at, brightness: Brightness.light);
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
      "when Onboarding's row is tapped in atlas's Work, no review of it opened yet, "
      "then its team's review comes on its units, Sample layers in review.",
      (tester) async {
        await showDemo(tester, at: at, brightness: Brightness.light);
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
      "when the bar of Sample layers' review is tapped on Onboarding's State, and Review on its card, "
      "then the team's review comes on A2, its code in it.",
      (tester) async {
        await showDemo(tester, at: at, brightness: Brightness.light);
        await showChat(tester, DemoWorld.onboardingId);
        await openState(tester);
        await tapAndLetEnd(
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
            line: phoneText(
              'export const samples = [roads, rivers, towns];',
            ).evaluate().length,
          ),
          (shows: const ReviewUnitShows('A2'), line: 1),
        );
      },
    );

    testWidgets(
      "when Release notes' decision is answered A, it settles, and Go on. is sent, "
      'then its agent answers that the notes are written as the one list you picked.',
      (tester) async {
        await showDemo(tester, at: at, brightness: Brightness.light);
        await showChat(tester, DemoWorld.releaseNotesId);
        await answerReleaseNotesA(tester);
        await letBeatsPass(tester, 4);

        await sendFromComposer(tester, 'Go on.');
        await letBeatsPass(tester, 5);

        expect(onChat('as the one list you picked'), 1);
      },
    );

    testWidgets(
      'when Is it fast? is sent to Search, Back goes to Home, and its agent answers, '
      'then a toast names Search, with its answer.',
      (tester) async {
        await showDemo(tester, at: at, brightness: Brightness.light);
        await showChat(tester, DemoWorld.searchId);
        await sendFromComposer(tester, 'Is it fast?');

        await tester.binding.handlePopRoute();
        await letBeatsPass(tester, 4);

        expect(
          (
            left: find.byType(ChatScreen).hitTestable().evaluate().isEmpty,
            toast: onToast(
              find.textContaining(
                DemoScript.sends[DemoWorld.searchId]!.reply,
                findRichText: true,
              ),
            ).evaluate().length,
          ),
          (left: true, toast: 1),
        );
      },
    );

    testWidgets("when tide's chats are shown, "
        'then one stands in Archived.', (tester) async {
      await showDemo(tester, at: at, brightness: Brightness.light);

      await showProject(tester, DemoWorld.tide.id);

      expect(
        tester
            .widgetList<ArchivedFoot>(find.byType(ArchivedFoot).hitTestable())
            .map((foot) => foot.count),
        [1],
      );
    });

    testWidgets('when every door of every chat is opened, '
        'then none is blank, and none waits for good.', (tester) async {
      await showDemo(tester, at: at, brightness: Brightness.light);

      final wrong = <String, String>{};
      for (final MapEntry(key: name, value: (chat, doors))
          in chatDoors.entries) {
        for (final kind in doors) {
          await showChat(tester, chat);
          await backOnTheChat(tester);
          // Its first door opens in once what's behind it is told.
          await letPageSettle(tester);
          await tapDoor(tester, kind);
          final lists = listedIn[(name, kind)];
          final said = await wrongWith(
            tester,
            screenOf(kind),
            head: lists == null ? null : barOver(tester, screenOf(kind)),
          );
          if (said != null) {
            wrong['$name: ${kind.label}'] = said;
          } else if (lists != null &&
              inList(lists).hitTestable().evaluate().isEmpty) {
            wrong['$name: ${kind.label}'] = 'without $lists';
          }
        }
      }

      expect(wrong, <String, String>{});
    });

    testWidgets(
      'when every chat is opened, '
      'then each has the doors its world holds something for, and no other.',
      (tester) async {
        await showDemo(tester, at: at, brightness: Brightness.light);

        final shown = <String, List<PanelKind>>{};
        for (final MapEntry(key: name, value: (chat, _)) in chatDoors.entries) {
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

    testWidgets("when Delete is tapped in the question of atlas's Delete…, "
        'then Home shows, atlas and its chats gone from it.', (tester) async {
      await showDemo(tester, at: at, brightness: Brightness.light);
      await showProject(tester, DemoWorld.atlas.id);
      await tapAndSettle(tester, screenMore);
      await chooseInProjectMenu(tester, 'Delete…');
      final asked = find
          .textContaining('Ruddr forgets the project: its 2 chats')
          .evaluate()
          .length;

      await tester.tap(buttonSaying('Delete').last);
      await letPageSettle(tester);
      final screens = find.byType(ProjectScreen).evaluate().length;
      await tapAndSettle(tester, viewLink('Chats'));

      expect(
        {
          'asked': asked,
          'screens': screens,
          'chats': {...homeChats(tester)},
        },
        {
          'asked': 1,
          'screens': 0,
          'chats': {'Docs pass', 'Release notes', 'Search', 'Pricing table'},
        },
      );
    });

    testWidgets("when Archive is tapped in harbor's ⋮, "
        "then its chats have left Home's, and its Overview offers Reopen.", (
      tester,
    ) async {
      await showDemo(tester, at: at, brightness: Brightness.light);
      await showProject(tester, DemoWorld.harbor.id);
      await tapAndSettle(tester, screenMore);

      await chooseInProjectMenu(tester, 'Archive');
      final reopen = reopenInHead.evaluate().length;
      await tester.binding.handlePopRoute();
      await letPageSettle(tester);
      await tapAndSettle(tester, viewLink('Chats'));

      expect(
        (
          reopen: reopen,
          left: homeChats(
            tester,
          ).toSet().intersection({'Docs pass', 'Search'}).length,
        ),
        (reopen: 1, left: 0),
      );
    });

    testWidgets(
      "when harbor is archived from its ⋮ and Reopen tapped, and Is it fast? is sent to Search, "
      'then its agent answers.',
      (tester) async {
        await showDemo(tester, at: at, brightness: Brightness.light);
        await showProject(tester, DemoWorld.harbor.id);
        await tapAndSettle(tester, screenMore);
        await chooseInProjectMenu(tester, 'Archive');
        await tapAndSettle(tester, reopenInHead);

        await showChat(tester, DemoWorld.searchId);
        await sendFromComposer(tester, 'Is it fast?');
        await letBeatsPass(tester, 5);

        expect(onChat(DemoScript.sends[DemoWorld.searchId]!.reply), 1);
      },
    );

    testWidgets('when every view of every project is opened, and its Files, '
        'then none is blank, and none waits for good.', (tester) async {
      await showDemo(tester, at: at, brightness: Brightness.light);

      final wrong = <String, String>{};
      Future<void> look(String place, {double? head}) async {
        if (await wrongWith(tester, find.byType(ProjectScreen), head: head)
            case final said?) {
          wrong[place] = said;
        }
      }

      for (final project in DemoWorld.projects) {
        for (final page in ProjectPage.values) {
          // Its projects are on no GitHub, so neither has a door.
          if (page == ProjectPage.issues || page == ProjectPage.pullRequests) {
            continue;
          }
          await showProject(tester, project.id, page: page);
          await letPageSettle(tester);
          await look(
            '${project.name}: ${page.name}',
            // One page or one decision fills little of its list.
            head: page == ProjectPage.pages || page == ProjectPage.decisions
                ? barOver(tester, find.byType(ProjectScreen))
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
  });
}
