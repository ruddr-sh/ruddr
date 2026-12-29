import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/project_screen.dart';
import 'package:ruddr_flutter/src/phone/push.dart' show pushProvider;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/mentions.dart' show MentionChip;
import 'package:ruddr_flutter/src/shell/message_images.dart' show WholeImage;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PagePhoneBar;
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadView;
import 'package:ruddr_flutter/src/widgets/head_link.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuPanel;

import '../support/app.dart';
import '../support/calls.dart';
import '../support/chat_menu.dart' show headerMenu;
import '../support/decision_fixtures.dart';
import '../support/files_fixtures.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/semantics.dart';
import '../support/way_back.dart';
import '../support/work_fixtures.dart' show CodeWork;
import 'phone_line_test.dart'
    show naming, startOnTwoThatNameEachOther, tapItsMention, whereItWasAsked;
import 'way_back_test.dart' show pickInKestrel;

// Back and ← act on the screen that shows, never on one still sliding out
// over it: each press goes back one, however fast they come, and the app
// leaves from Home alone (A563; navigation.md, *One history holds where you
// came from*). An iPhone's ← is in quick_backs_iphone_test.dart.

/// How far apart two quick presses are: the screen the first took off still
/// slides out as the second comes.
const quick = Duration(milliseconds: 120);

/// Presses Android's Back twice before the app draws a frame.
Future<void> backTwiceAtOnce(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.binding.handlePopRoute();
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group('Given Retry fix open from Search on the phone, Search from Home,', () {
    Future<void> start(WidgetTester tester) async {
      await startOnTwoThatNameEachOther(tester);
      await showChat(tester, ChatState.search.id);
      await tapItsMention(tester);
    }

    testWidgets('when Back is pressed twice, 120 ms apart, '
        'then Home shows, and the app is still open.', (tester) async {
      final left = hearLeaving(tester);
      await start(tester);

      await backsInARow(tester, 2, apart: quick);

      expect(
        (shows: phoneShows(tester), left: left.length),
        (shows: 'Home', left: 0),
      );
    });

    testWidgets('when Back is pressed twice before the next frame, '
        'then Home shows, and the app is still open.', (tester) async {
      final left = hearLeaving(tester);
      await start(tester);

      await backTwiceAtOnce(tester);

      expect(
        (shows: phoneShows(tester), left: left.length),
        (shows: 'Home', left: 0),
      );
    });

    testWidgets('when Back is pressed three times, 120 ms apart, '
        'then the app leaves, once, from Home.', (tester) async {
      final left = hearLeaving(tester);
      await start(tester);

      await backsInARow(tester, 3, apart: quick);

      expect(
        (shows: phoneShows(tester), left: left.length),
        (shows: 'Home', left: 1),
      );
    });

    testWidgets('when ← is tapped twice, 120 ms apart, '
        'then Home shows.', (tester) async {
      await start(tester);

      await arrowsInARow(tester, 2, apart: quick);

      expect(phoneShows(tester), 'Home');
    });

    testWidgets(
      'when Back is pressed twice, 120 ms apart, '
      'then Retry fix goes on sliding out over Search, which slides out too.',
      (tester) async {
        await start(tester);

        await tester.binding.handlePopRoute();
        await passFrames(tester, quick);
        await tester.binding.handlePopRoute();
        await passFrames(tester, const Duration(milliseconds: 32));

        // The last in the stack is drawn over the rest.
        final sliding = tester.widgetList<ChatScreen>(find.byType(ChatScreen));
        expect(
          [
            for (final screen in sliding)
              (
                chat: screen.chat,
                slides: tester.getTopLeft(find.byWidget(screen)).dx > 0,
              ),
          ],
          [
            (chat: ChatState.search.id, slides: true),
            (chat: ChatState.retryFix.id, slides: true),
          ],
        );
      },
    );
  });

  testWidgets(
    'Given Design pages open from Retry fix, itself open from Search, on the phone, '
    'when Back is pressed three times, 120 ms apart, '
    'then Home shows, and the app is still open.',
    (tester) async {
      final left = hearLeaving(tester);
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.chats,
          threads: naming({
            ChatState.search.id: 'Retry fix',
            ChatState.retryFix.id: 'Design pages',
          }),
        ),
      );
      await showChat(tester, ChatState.search.id);
      await tapItsMention(tester);
      await tapItsMention(tester);

      await backsInARow(tester, 3, apart: quick);

      expect(
        (shows: phoneShows(tester), left: left.length),
        (shows: 'Home', left: 0),
      );
    },
  );

  testWidgets("Given Search open on the phone, naming Retry fix, "
      "when Retry fix's chip is tapped, and Back pressed 120 ms later, as it slides in, "
      'then Search shows.', (tester) async {
    await startOnTwoThatNameEachOther(tester);
    await showChat(tester, ChatState.search.id);

    await tester.tap(find.byType(MentionChip).hitTestable());
    await passFrames(tester, quick);
    await tester.binding.handlePopRoute();
    await letPageSettle(tester);

    expect(phoneShows(tester), 'Search');
  });

  group(
    "Given P8 open from kestrel's Decisions, and Design pages over it from its title, where it was asked,",
    () {
      Future<void> start(WidgetTester tester) async {
        await pickInKestrel(tester, DecisionsPage.backend(), 'P8');
        await tapAndSettle(tester, whereItWasAsked);
      }

      testWidgets('when Back is pressed twice, 120 ms apart, '
          "then kestrel's Decisions show, past P8.", (tester) async {
        await start(tester);

        await backsInARow(tester, 2, apart: quick);

        expect(phoneShows(tester), "kestrel's Decisions");
      });

      testWidgets(
        'when Back is pressed twice, 120 ms apart, '
        "then kestrel's Decisions are in sight while the chat still slides out.",
        (tester) async {
          await start(tester);

          await tester.binding.handlePopRoute();
          await passFrames(tester, quick);
          await tester.binding.handlePopRoute();
          await passFrames(tester, const Duration(milliseconds: 32));

          expect(find.byType(ChatScreen), findsOneWidget);
          expect(find.byType(ProjectScreen), findsOneWidget);
        },
      );

      testWidgets('when Back is pressed three times, 120 ms apart, '
          'then Home shows.', (tester) async {
        await start(tester);

        await backsInARow(tester, 3, apart: quick);

        expect(phoneShows(tester), 'Home');
      });

      testWidgets("when the chat's ← is tapped, and P8's 120 ms later, "
          "then kestrel's Decisions show.", (tester) async {
        await start(tester);

        await arrowsInARow(tester, 2, apart: quick);

        expect(phoneShows(tester), "kestrel's Decisions");
      });
    },
  );

  group(
    "Given the decisions page open from Design pages' chat, and the chat over it from the page's title,",
    () {
      Future<void> start(WidgetTester tester) async {
        await startPhoneWithPage(tester, PagesPage.backend(), FakePageWeb());
        await showChat(tester, PagesPage.chat.id);
        await tapAndSettle(tester, find.text('Open page'));
        await tapAndSettle(
          tester,
          find.descendant(
            of: find.byType(PagePhoneBar),
            matching: find.textContaining('Decisions page', findRichText: true),
          ),
        );
      }

      testWidgets('when Back is pressed twice, 120 ms apart, '
          'then Home shows, past the page, and the app is still open.', (
        tester,
      ) async {
        final left = hearLeaving(tester);
        await start(tester);

        await backsInARow(tester, 2, apart: quick);

        expect(
          (shows: phoneShows(tester), left: left.length),
          (shows: 'Home', left: 0),
        );
      });

      testWidgets("when the chat's ← is tapped, and the page's 120 ms later, "
          'then Home shows, and the app is still open.', (tester) async {
        final left = hearLeaving(tester);
        await start(tester);

        await arrowsInARow(tester, 2, apart: quick);

        expect(
          (shows: phoneShows(tester), left: left.length),
          (shows: 'Home', left: 0),
        );
      });
    },
  );

  /// Search open from Home on [backend], [opens] opened over it, then its
  /// reviewer's chat over both, from the notification that it finished.
  Future<void> startUnderItsReviewer(
    WidgetTester tester,
    FakeBackend backend, {
    required Finder opens,
  }) async {
    final push = FakePush(first: 'fcm-1');
    setPhoneDrawingSize(tester);
    await pumpApp(
      tester,
      backend: backend,
      overrides: [pushProvider.overrideWithValue(push)],
    );
    await showChat(tester, ChatState.search.id);
    await tapAndSettle(tester, opens);
    push.tap(CallItem(CallType.finished, TeamState.reviewer.id));
    await letPageSettle(tester);
  }

  group(
    "Given Search open on the phone, its ⋮ up in a sheet, and its reviewer's chat over both, from the notification that it finished,",
    () {
      testWidgets('when Back is pressed twice, 120 ms apart, '
          'then the sheet has closed over Search, and the app is still open.', (
        tester,
      ) async {
        final left = hearLeaving(tester);
        await startUnderItsReviewer(
          tester,
          FakeBackend(chats: TeamState.atRest),
          opens: headerMenu,
        );
        // Out of sight under the chat, it still stands.
        final menu = find.byType(MenuPanel, skipOffstage: false);
        final under = menu.evaluate().length;

        await backsInARow(tester, 2, apart: quick);

        expect(
          (
            under: under,
            sheets: menu.evaluate().length,
            shows: phoneShows(tester),
            left: left.length,
          ),
          (under: 1, sheets: 0, shows: 'Search', left: 0),
        );
      });

      testWidgets('when Back is pressed three times, 120 ms apart, '
          'then Home shows, and the app is still open.', (tester) async {
        final left = hearLeaving(tester);
        await startUnderItsReviewer(
          tester,
          FakeBackend(chats: TeamState.atRest),
          opens: headerMenu,
        );

        await backsInARow(tester, 3, apart: quick);

        expect(
          (shows: phoneShows(tester), left: left.length),
          (shows: 'Home', left: 0),
        );
      });
    },
  );

  testWidgets(
    "Given a screenshot of Search's opened whole on the phone, and its reviewer's chat over it, from the notification that it finished, "
    'when Back is pressed twice, 120 ms apart, '
    'then the screenshot has closed over Search, and the app is still open.',
    (tester) async {
      final left = hearLeaving(tester);
      final screen = searchScreen(width: 640, height: 400);
      await startUnderItsReviewer(
        tester,
        FakeBackend(
          chats: TeamState.atRest,
          threads: {ChatState.search.id: ChatState.searchThreadWithShot},
          images: {(ChatState.search.id, ChatState.searchShotId): screen},
        ),
        opens: imageOf(screen, within: find.byType(ThreadView)),
      );

      await backsInARow(tester, 2, apart: quick);

      expect(
        (
          whole: find.byType(WholeImage).evaluate().length,
          shows: phoneShows(tester),
          left: left.length,
        ),
        (whole: 0, shows: 'Search', left: 0),
      );
    },
  );

  testWidgets(
    "Given a file open from a thread's lines in Design pages' Threads, over its chat, "
    'when Back is pressed three times, 120 ms apart, '
    'then Home shows, past the Threads and the chat.',
    (tester) async {
      await showHome(
        tester,
        CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
          notes: [CodeFiles.macNote],
        ),
      );
      await showChat(tester, CodeFiles.macNote.chat);
      await goThrough(tester, PanelKind.threads);
      await tapAndSettle(
        tester,
        find.byWidgetPredicate(
          (widget) =>
              widget is HeadLink &&
              widget.label == 'Open ${CodeFiles.socketPath}:7-13 in Files',
        ),
      );

      await backsInARow(tester, 3, apart: quick);

      expect(phoneShows(tester), 'Home');
    },
  );
}
