import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/phone/home.dart' show Home;
import 'package:ruddr_flutter/src/shell/chat_area.dart' show ChatArea;
import 'package:ruddr_flutter/src/shell/decision_view.dart' show DecisionPane;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PagePane;
import 'package:ruddr_flutter/src/shell/page_web.dart' show PageAt;
import 'package:ruddr_flutter/src/shell/pc_presence.dart'
    show pcPresenceProvider;
import 'package:ruddr_flutter/src/shell/project_decisions.dart'
    show ProjectDecisions;
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/shell/reopen.dart' show ReopenButton;
import 'package:ruddr_flutter/src/shell/side_panel.dart' show SidePanelView;
import 'package:ruddr_flutter/src/shell/system_notifications.dart'
    show systemNotificationsProvider;

import '../support/app.dart';
import '../support/calls.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/handed_view.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show setPhoneDrawingSize;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/wait_faces.dart' show faceRead;
import 'reopen_view_test.dart' show closePage;

// Ruddr opens where you left it (A490; opens-on/p1 A; page 121, *What Ruddr
// opens on*): the chat or the project's view, the rail's own view and each
// side panel, however the last window ended, by you, a restart or a power
// cut. A chat gone or archived meanwhile isn't opened, and what came
// meanwhile stays new until you're in front of it. The phone opens on its
// list.

/// Each computer Ruddr runs on.
final computers = TargetPlatformVariant.desktop();

/// The words the chat area draws of [chat]'s name, in its head.
Finder headOf(Chat chat) => inChatArea(chat.name);

/// The decision the side panel shows, by its pane; null for none.
Object? decisionShown(WidgetTester tester) =>
    tester.widgetList<DecisionPane>(find.byType(DecisionPane)).firstOrNull?.id;

/// The page the side panel shows, by its pane; null for none.
Object? pageShown(WidgetTester tester) =>
    tester.widgetList<PagePane>(find.byType(PagePane)).firstOrNull?.page;

/// [chats] with chat [id] archived.
List<Chat> withArchived(List<Chat> chats, ChatId id) => [
  for (final chat in chats)
    chat.id == id ? chat.copyWith(archivedAt: DateTime(2026, 11, 6, 15)) : chat,
];

void main() {
  readsSemantics();

  final designPages = DecisionsPage.designPages;
  final search = ChatState.search;

  group('Given Design pages open with P8 beside it,', () {
    late FakeBackend backend;
    late FakeHandedView kept;

    setUp(() {
      backend = KestrelPages.backend();
      kept = FakeHandedView();
    });

    Future<void> standAtP8(WidgetTester tester) async {
      await startRuddr(tester, backend, kept: kept);
      await showChat(tester, designPages.id);
      openDecision(tester, DecisionsPage.p8.id);
      await letPageSettle(tester);
    }

    testWidgets('when Ruddr is closed after a rest and started again, '
        'then Design pages opens with P8 beside it.', (tester) async {
      await standAtP8(tester);

      await letItRest(tester);
      await closeRuddr(tester);
      await startRuddr(tester, backend, kept: kept);

      expect(headOf(designPages), findsOneWidget);
      expect(decisionShown(tester), DecisionsPage.p8.id);
    }, variant: computers);

    testWidgets(
      'when Search is opened, Ruddr is closed a frame later, and Ruddr is started again, '
      'then Search opens.',
      (tester) async {
        await standAtP8(tester);
        await letItRest(tester);

        openChat(tester, search.id);
        await tester.pump();
        await closeRuddr(tester);
        await startRuddr(tester, backend, kept: kept);

        expect(headOf(search), findsOneWidget);
        expect(headOf(designPages), findsNothing);
      },
      variant: computers,
    );

    testWidgets(
      'when it rests, the power goes with no goodbye, and Ruddr is started again, '
      'then Design pages opens with P8 beside it.',
      (tester) async {
        await standAtP8(tester);

        await letItRest(tester);
        await startRuddr(tester, backend, kept: kept);

        expect(headOf(designPages), findsOneWidget);
        expect(decisionShown(tester), DecisionsPage.p8.id);
      },
      variant: computers,
    );

    testWidgets(
      'when Ruddr is closed, Design pages archived meanwhile, and Ruddr is started again, '
      'then the window says to choose a chat, with no panel beside it (L620).',
      (tester) async {
        await standAtP8(tester);

        await closeRuddr(tester);
        backend.chats = withArchived(backend.chats, designPages.id);
        await startRuddr(tester, backend, kept: kept);

        expect(headOf(designPages), findsNothing);
        expect(faceRead(tester, find.byType(ChatArea)), [
          'Choose a chat, or start a new one.',
        ]);
        expect(find.byType(SidePanelView), findsNothing);
      },
    );

    testWidgets(
      'when Ruddr is closed, Design pages deleted meanwhile, and Ruddr is started again, '
      'then the window says to choose a chat, with no panel beside it (L620).',
      (tester) async {
        await standAtP8(tester);

        await closeRuddr(tester);
        backend.chats = [
          for (final chat in backend.chats)
            if (chat.id != designPages.id) chat,
        ];
        await startRuddr(tester, backend, kept: kept);

        expect(headOf(designPages), findsNothing);
        expect(faceRead(tester, find.byType(ChatArea)), [
          'Choose a chat, or start a new one.',
        ]);
        expect(find.byType(SidePanelView), findsNothing);
      },
    );

    testWidgets(
      'when Search is opened with its own decision beside it, Ruddr is closed and started again, and Design pages is clicked, '
      'then P8 stands beside it as it was left.',
      (tester) async {
        await standAtP8(tester);
        await showChat(tester, search.id);
        openDecision(tester, DecisionsPage.search.id);
        await letPageSettle(tester);
        await closeRuddr(tester);
        await startRuddr(tester, backend, kept: kept);
        final opened = (
          search: headOf(search).evaluate().length,
          decision: decisionShown(tester),
        );

        await showChat(tester, designPages.id);
        await letPageSettle(tester);

        expect(opened, (search: 1, decision: DecisionsPage.search.id));
        expect(decisionShown(tester), DecisionsPage.p8.id);
      },
    );
  });

  testWidgets('Given an archived chat you were reading, '
      'when Ruddr is closed and started again, '
      'then it opens again, archived as it was.', (tester) async {
    final backend = KestrelPages.backend();
    backend.chats = withArchived(backend.chats, search.id);
    final kept = FakeHandedView();
    await startRuddr(tester, backend, kept: kept);
    await showChat(tester, search.id);

    await closeRuddr(tester);
    await startRuddr(tester, backend, kept: kept);

    expect(headOf(search), findsOneWidget);
  });

  group('Given the decisions page docked beside Design pages, at its top,', () {
    late FakeBackend backend;
    late FakeHandedView kept;
    late FakePageWeb web;

    setUp(() {
      backend = KestrelPages.backend();
      kept = FakeHandedView();
      web = FakePageWeb();
    });

    Future<void> standAtThePage(WidgetTester tester) async {
      await startRuddr(tester, backend, kept: kept, web: web);
      await showChat(tester, designPages.id);
      await openPageIn(tester);
      await letItRest(tester);
    }

    testWidgets(
      'when it goes on to its Try it state, 340 px down, rests there, the power goes, and Ruddr is started again, '
      'then the page opens at its Try it state, 340 px down.',
      (tester) async {
        final started = FakePageWeb();
        await standAtThePage(tester);

        web.shown
          ..y = 340
          ..tell(const PageAt(address: '#d-tryit', name: 'Try it'))
          ..tellPlaces();
        await tester.pump();
        await letItRest(tester);
        await startRuddr(tester, backend, kept: kept, web: started);

        expect(started.shown.loads, [
          Uri.parse('http://page.test/p1/v2/${PagesPage.file}#d-tryit'),
        ]);
        expect(started.shown.scrolledTo, [340]);
      },
    );

    testWidgets('when it scrolls ten times without resting, then rests, '
        'then its place is written once, as it rests.', (tester) async {
      await standAtThePage(tester);
      final before = kept.writes;

      for (var notch = 0; notch < 10; notch++) {
        web.shown.scrollBy(40);
        await tester.pump(const Duration(milliseconds: 16));
      }
      final scrolling = kept.writes;
      await letItRest(tester);

      expect(scrolling, before);
      expect(kept.writes, before + 1);
    });

    testWidgets(
      'when Ruddr is closed, the page closed meanwhile, and Ruddr is started again, '
      "then Design pages' pages are listed in the page's place, as with a Reopen (L62).",
      (tester) async {
        await standAtThePage(tester);

        await closeRuddr(tester);
        closePage(backend, PagesPage.id);
        await startRuddr(tester, backend, kept: kept);

        expect(pagesList, findsOneWidget);
        expect(find.byType(PagePane), findsNothing);
      },
    );
  });

  testWidgets(
    "Given Design pages' review docked beside it, "
    'when Ruddr is closed, the review gone meanwhile, and Ruddr is started again, '
    "then the panel holds Design pages' work in the review's place.",
    (tester) async {
      final backend = ReviewPage.backend();
      final kept = FakeHandedView();
      await startRuddr(tester, backend, kept: kept);
      await showChat(tester, ReviewPage.chat.id);
      await openReviewDocked(tester);

      await closeRuddr(tester);
      closePage(backend, ReviewPage.id);
      await startRuddr(tester, backend, kept: kept);

      final panel = containerOf(tester).read(sidePanelProvider);
      expect(theReview, findsNothing);
      expect(panel.codeShown, ReviewPage.chat.id);
    },
  );

  testWidgets(
    "Given Projects on kestrel's Decisions, P8 beside them, "
    'when Ruddr is closed and started again, '
    "then the rail is in Projects, on kestrel's Decisions with P8 beside them.",
    (tester) async {
      final backend = KestrelPages.backend();
      final kept = FakeHandedView();
      await startRuddr(tester, backend, kept: kept);
      await showProject(
        tester,
        Projects.kestrel.id,
        page: ProjectPage.decisions,
      );
      openDecision(tester, DecisionsPage.p8.id);
      await letPageSettle(tester);

      await closeRuddr(tester);
      await startRuddr(tester, backend, kept: kept);

      expect(containerOf(tester).read(railProvider).view, RailView.projects);
      expect(find.byType(ProjectDecisions), findsOneWidget);
      expect(decisionShown(tester), DecisionsPage.p8.id);
    },
  );

  group(
    'Given Design pages left open with P8 beside it, and a server still coming up,',
    () {
      late FakeHandedView kept;

      /// As the window kept it, or an older version's Reopen.
      final left = [
        '--chat=${designPages.id.value}',
        '--panel=decisions',
        '--decision=${DecisionsPage.p8.id.value}',
      ];

      setUp(() => kept = FakeHandedView(left));

      /// The server, made in the test, whose clock its answer goes by.
      SlowServer comingUp() => SlowServer(
        chats: DecisionsPage.chats,
        projects: Projects.all,
        decisions: DecisionsPage.decisions,
        decisionViews: DecisionsPage.views,
      );

      testWidgets('when Ruddr starts, '
          "then the chat's side is empty, with no panel beside it.", (
        tester,
      ) async {
        await startRuddr(tester, comingUp(), kept: kept);

        expect(headOf(designPages), findsNothing);
        expect(faceRead(tester, find.byType(ChatArea)), isEmpty);
        expect(find.byType(SidePanelView), findsNothing);
      });

      testWidgets('when Ruddr starts and the server answers 20 s later, '
          'then Design pages comes in with P8 beside it.', (tester) async {
        final server = comingUp();
        await startRuddr(tester, server, kept: kept);

        await tester.pump(const Duration(seconds: 20));
        server.comesUp();
        await readDecisions(tester);
        await letPageSettle(tester);

        expect(headOf(designPages), findsOneWidget);
        expect(decisionShown(tester), DecisionsPage.p8.id);
      });

      testWidgets('when Ruddr is closed before the server answers, '
          'then what was left open stays kept.', (tester) async {
        await startRuddr(tester, comingUp(), kept: kept);

        await letItRest(tester);
        await closeRuddr(tester);

        expect(kept.kept, left);
      });

      testWidgets(
        "and Search's own decision left beside it, and a newer Ruddr installed, "
        'when Reopen is clicked before the server answers, '
        'then the next window is handed all that was left, which stays kept.',
        (tester) async {
          final both = [
            ...left,
            '--panel@${search.id.value}=decisions',
            '--decision@${search.id.value}=${DecisionsPage.search.id.value}',
          ];
          final kept = FakeHandedView(both);
          final install = FakeInstall(build: 'b2');
          await startRuddr(
            tester,
            comingUp(),
            kept: kept,
            overrides: runningBuild('b1', install: install),
          );

          await tester.tap(find.byType(ReopenButton));
          await letPageSettle(tester);

          expect(install.starts, [both]);
          expect(kept.kept, both);
        },
      );
    },
  );

  group(
    'Given Search left open, its agent answering you after Ruddr closed,',
    () {
      late FakeBackend backend;
      late FakeHandedView kept;

      setUp(() {
        backend = KestrelPages.backend();
        kept = FakeHandedView(['--chat=${search.id.value}']);
      });

      testWidgets(
        "when Ruddr starts with nobody at the PC, "
        'then Search opens, and the server hears nothing of it seen (A450).',
        (tester) async {
          await startRuddr(
            tester,
            backend,
            kept: kept,
            frame: FakeFrame(focused: false),
            overrides: [
              pcPresenceProvider.overrideWithValue(FakePresence()),
              systemNotificationsProvider.overrideWithValue(
                FakeNotifications(),
              ),
            ],
          );

          expect(headOf(search), findsOneWidget);
          expect(backend.seenChats, isEmpty);
        },
      );
    },
  );

  testWidgets('Given a phone, '
      'when Ruddr starts, '
      'then it opens on its list, with no chat open.', (tester) async {
    setPhoneDrawingSize(tester);

    await pumpApp(tester, backend: KestrelPages.backend());
    await readDecisions(tester);

    expect(find.byType(Home), findsOneWidget);
    expect(containerOf(tester).read(openChatIdProvider), isNull);
  });
}
