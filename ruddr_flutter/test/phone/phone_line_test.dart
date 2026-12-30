import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/phone/push.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/mentions.dart' show MentionChip;
import 'package:ruddr_flutter/src/shell/news.dart' show chatsOnScreenProvider;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PagePhoneBar;
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/widgets/head_link.dart';

import '../support/app.dart';
import '../support/builds.dart';
import '../support/calls.dart';
import '../support/captures.dart' show desktopDrawing;
import '../support/decision_fixtures.dart';
import '../support/files_fixtures.dart';
import '../support/fixtures.dart';
import '../support/issues.dart';
import '../support/motion.dart' show motionLimit;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';
import '../support/phone_issues.dart'
    show openLocalDatabaseOnPhone, startOnIssuesPhone;
import '../support/pull_asks.dart' show HarborAsk;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/way_back.dart';
import '../support/work_fixtures.dart' show CodeWork, startOnKestrelPhone;
import 'navigation_boundary_test.dart' show backGesture;
import 'tablet_test.dart' show folded, unfolded;

// The phone's line, beyond the ways back it holds (way_back_test.dart; A521):
// what opened again does to it, what has gone, a window that changes its
// frame, Android's back gesture, and what stands under the screen that shows.

/// An agent's message in [chat] that names @[name], so that a tap on its chip
/// opens that chat.
Map<ChatId, List<ThreadItem>> naming(Map<ChatId, String> names) => {
  for (final MapEntry(key: chat, value: name) in names.entries)
    chat: [
      AgentMessage(
        id: 'names-${chat.value}',
        at: DateTime(2026, 11, 6, 14, 30),
        text: '@$name has one waiting for your OK.',
      ),
    ],
};

/// Taps the @chat in the thread that shows, and waits out what that moves.
Future<void> tapItsMention(WidgetTester tester) async {
  await tester.tap(find.byType(MentionChip).hitTestable());
  await letPageSettle(tester);
}

/// Search's chat and Retry fix's, each naming the other, on Home: on the
/// phone, or, with [onPhone] false, in a desktop's window as narrow.
Future<FakeBackend> startOnTwoThatNameEachOther(
  WidgetTester tester, {
  bool onPhone = true,
}) async {
  final backend = FakeBackend(
    chats: ChatState.chats,
    threads: naming({
      ChatState.search.id: 'Retry fix',
      ChatState.retryFix.id: 'Search',
    }),
  );
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend, onPhone: onPhone);
  return backend;
}

/// How far [screen] stands from the left edge, frame by frame, from the one
/// after a tap until all it moved rests.
Future<List<double>> comingIn(WidgetTester tester, Finder screen) async {
  final lefts = <double>[];
  await tester.pump();
  for (
    var moved = Duration.zero;
    moved <= motionLimit;
    moved += const Duration(milliseconds: 20)
  ) {
    await tester.pump(const Duration(milliseconds: 20));
    lefts.add(tester.getTopLeft(screen).dx);
  }
  return lefts;
}

/// Whether [lefts] go from off the screen's right side to its left edge,
/// never back.
bool slidesIn(List<double> lefts) =>
    lefts.first > phoneDrawing.width / 2 &&
    lefts.last == 0 &&
    [
      for (var at = 1; at < lefts.length; at++) lefts[at] <= lefts[at - 1],
    ].every((closer) => closer);

/// Where a decision's title goes back to, in its head.
final whereItWasAsked = find.byWidgetPredicate(
  (widget) => widget is HeadLink && widget.label == 'Where it was asked',
);

/// P13 with a link in its context.
FakeBackend withALinkInP13() {
  final view = PhoneDecisionPage.p13View;
  return PhoneDecisionPage.backend(
    views: {
      PhoneDecisionPage.p13.id: DecisionView(
        version: view.version,
        captures: view.captures,
        thread: view.thread,
        blocks: [
          for (final block in view.blocks)
            block.id == 'ctx'
                ? const DecisionBlock(
                    id: 'ctx',
                    text: 'As [the spec](https://example.com/spec) says.',
                  )
                : block,
        ],
      ),
    },
    threads: {
      DecisionsPage.designPages.id: PhoneDecisionPage.designPagesThread,
    },
  );
}

/// The review's ←, in its app bar.
Finder get reviewBack => find
    .descendant(
      of: find.byType(PhoneAppBar),
      matching: find.bySemanticsLabel('Back'),
    )
    .hitTestable();

/// Whether Home shows its Projects.
bool projectsShow(WidgetTester tester) =>
    containerOf(tester).read(railProvider).view == RailView.projects;

/// Whether the review's list shows, its Commits in reach of a tap.
bool listShows() =>
    inReviewList(find.text('Commits')).hitTestable().evaluate().isNotEmpty;

void main() {
  readsSemantics();

  testWidgets(
    "Given P13 open from its card in Design pages' chat, a link in its context, "
    'when the link is tapped and Back pressed until Home, '
    'then its site opens over P13, and you go back to P13, then the chat.',
    (tester) async {
      await startPhoneWithPage(tester, withALinkInP13(), siteWeb());
      await showChat(tester, DecisionsPage.designPages.id);
      await tapAndSettle(tester, find.text('Open decision'));
      await tester.tapOnText(find.textRange.ofSubstring('the spec'));
      await letPageSettle(tester);

      final way = await backToHome(tester);

      expect(way, ['https://example.com/spec', 'P13', 'Design pages', 'Home']);
    },
  );

  testWidgets(
    'Given Search and Retry fix, each naming the other, Search open from Home, '
    "when Retry fix's chip is tapped, then Search's in it, and Back pressed until Home, "
    'then Search shows once, over Retry fix.',
    (tester) async {
      await startOnTwoThatNameEachOther(tester);
      await showChat(tester, ChatState.search.id);
      await tapItsMention(tester);
      await tapItsMention(tester);

      final way = await backToHome(tester);

      expect(way, ['Search', 'Retry fix', 'Home']);
    },
  );

  testWidgets(
    'Given Search and Retry fix, each naming the other, Retry fix open from Search, '
    "when Search's chip is tapped in it, "
    'then Search slides in over it, as a chat never opened does.',
    (tester) async {
      await startOnTwoThatNameEachOther(tester);
      await showChat(tester, ChatState.search.id);
      await tapItsMention(tester);

      await tester.tap(find.byType(MentionChip).hitTestable());
      final lefts = await comingIn(
        tester,
        find.byWidgetPredicate(
          (widget) =>
              widget is ChatScreen && widget.chat == ChatState.search.id,
        ),
      );

      expect(slidesIn(lefts), isTrue, reason: '$lefts');
    },
  );

  testWidgets("Given P8 open over Design pages' chat, "
      'when its title is tapped, where it was asked, '
      'then the chat slides in over it.', (tester) async {
    await showHome(tester, DecisionsPage.backend());
    await showChat(tester, DecisionsPage.designPages.id);
    await openPhoneDecision(tester, DecisionsPage.p8.id);

    await tester.tap(whereItWasAsked);
    final lefts = await comingIn(tester, find.byType(ChatScreen));

    expect(slidesIn(lefts), isTrue, reason: '$lefts');
  });

  testWidgets(
    "Given Design pages' chat open from P8's title, P8 under it, P8's card in the chat, "
    'when its Open decision is tapped, '
    'then P8 slides in over the chat.',
    (tester) async {
      await showHome(
        tester,
        DecisionsPage.backend(
          threads: {
            DecisionsPage.designPages.id: [DecisionsPage.p8Card],
          },
        ),
      );
      await showChat(tester, DecisionsPage.designPages.id);
      await tapAndSettle(tester, find.text('Open decision'));
      await tapAndSettle(tester, whereItWasAsked);

      await tester.tap(find.text('Open decision').hitTestable());
      final lefts = await comingIn(tester, find.byType(DecisionScreen));

      expect(slidesIn(lefts), isTrue, reason: '$lefts');
    },
  );

  testWidgets(
    "Given #6150 open in harbor's Issues on the phone, "
    "when a call for Release notes is tapped, Back pressed until Home, harbor's Issues opened from there, and Back pressed again, "
    'then #6150 shows as you left it, and you go back to the list first.',
    (tester) async {
      await openLocalDatabaseOnPhone(tester, HarborIssues.backend());
      await showOverChat(tester, null, HarborAsk.releaseNotes.id);
      await backToHome(tester);
      await showProject(tester, MadeUp.harbor.id, page: ProjectPage.issues);
      await letPageSettle(tester);

      final way = await backToHome(tester);

      expect(way, ['#6150', "harbor's Issues", 'Home']);
    },
  );

  testWidgets(
    "Given socket_path.dart open in kestrel's Files on the phone, "
    "when a call for Design pages is tapped, Back pressed until Home, kestrel's Code opened from there, and Back pressed again, "
    'then the file shows as you left it, and you go back to its tree first.',
    (tester) async {
      await startOnKestrelPhone(
        tester,
        CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
        ),
      );
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.code);
      await showFiles(tester);
      await openFileInFiles(tester, CodeFiles.socketPath);
      await showOverChat(tester, null, CodeWork.designPages.id);
      await backToHome(tester);
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.code);
      await letPageSettle(tester);

      final way = await backToHome(tester);

      expect(way, [CodeFiles.socketPath, "kestrel's Files", 'Home']);
    },
  );

  testWidgets(
    "Given Design pages' chat on the phone, a thread of its own in it, "
    'when its Threads open over it, '
    'then the chat counts as on screen no more, for its news and its calls (A674).',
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

      expect(
        containerOf(tester).read(chatsOnScreenProvider),
        isNot(contains(CodeFiles.macNote.chat)),
      );
    },
  );

  testWidgets('Given Retry fix open from Search, '
      'when Search is deleted and Back pressed, '
      'then you go to Home, past Search.', (tester) async {
    final backend = await startOnTwoThatNameEachOther(tester);
    await showChat(tester, ChatState.search.id);
    await tapItsMention(tester);
    await backend.deleteChat(ChatState.search.id);
    await letPageSettle(tester);

    final way = await backToHome(tester);

    expect(way, ['Retry fix', 'Home']);
  });

  testWidgets('Given Retry fix open from Search, '
      'when Retry fix is deleted, '
      'then Search shows, where you opened it from.', (tester) async {
    final backend = await startOnTwoThatNameEachOther(tester);
    await showChat(tester, ChatState.search.id);
    await tapItsMention(tester);

    await backend.deleteChat(ChatState.retryFix.id);
    await letPageSettle(tester);

    expect(phoneShows(tester), 'Search');
  });

  testWidgets(
    "Given the decisions page's title tapped in its bar, which leads to its card in Design pages' chat, "
    'when its agent drops the page and Back is pressed until Home, '
    'then you go back past the page to the chat it was opened from, then Home.',
    (tester) async {
      final backend = PagesPage.backend();
      await startPhoneWithPage(tester, backend, FakePageWeb());
      await showChat(tester, PagesPage.chat.id);
      await tapAndSettle(tester, find.text('Open page'));
      await tapAndSettle(
        tester,
        find.descendant(
          of: find.byType(PagePhoneBar),
          matching: find.textContaining('Decisions page', findRichText: true),
        ),
      );
      final before = phoneShows(tester);
      backend.agentPages = [
        for (final page in backend.agentPages)
          if (page.id != PagesPage.id) page,
      ];
      await letPageSettle(tester);

      final way = await backToHome(tester);

      expect(
        (before: before, way: way.join(', ')),
        (before: 'Design pages', way: 'Design pages, Home'),
      );
    },
  );

  testWidgets("Given P13 open over Design pages' chat, opened from Search, "
      'when Design pages is deleted, '
      'then Search shows, where you opened it from.', (tester) async {
    final backend = PhoneDecisionPage.backend(
      threads: naming({ChatState.search.id: 'Design pages'}),
    );
    await showHome(tester, backend);
    await showChat(tester, ChatState.search.id);
    await tapItsMention(tester);
    await openPhoneDecision(tester, PhoneDecisionPage.p13.id);

    await backend.deleteChat(DecisionsPage.designPages.id);
    await letPageSettle(tester);

    expect(phoneShows(tester), 'Search');
  });

  testWidgets("Given Search's chat open, "
      "when a call for P13 is tapped and Back pressed until Home, "
      "then you go to P13's chat, then Home, never Search.", (tester) async {
    await showHome(tester, PhoneDecisionPage.backend());
    await showChat(tester, ChatState.search.id);
    await showOverChat(
      tester,
      PhoneDecisionPage.p13.id,
      DecisionsPage.designPages.id,
    );

    final way = await backToHome(tester);

    expect(way, ['P13', 'Design pages', 'Home']);
  });

  testWidgets(
    "Given P13 beside Design pages' chat in a desktop's window, "
    "when the window narrows to the phone's frame and Back is pressed until Home, "
    'then P13 is its screen, and you go back to the chat first.',
    (tester) async {
      setWindowSize(tester, desktopDrawing);
      await pumpApp(tester, backend: PhoneDecisionPage.backend());
      await showChat(tester, DecisionsPage.designPages.id);
      await openPhoneDecision(tester, PhoneDecisionPage.p13.id);
      setWindowSize(tester, phoneDrawing);
      await letPageSettle(tester);

      final way = await backToHome(tester);

      expect(way, ['P13', 'Design pages', 'Home']);
    },
  );

  testWidgets(
    "Given Retry fix open from Search in a desktop's window as narrow as the phone, "
    "when the window takes the desktop's frame, then the phone's again, and Back is pressed until Home, "
    'then you go from Retry fix to Home, the way there forgotten.',
    (tester) async {
      await startOnTwoThatNameEachOther(tester, onPhone: false);
      await showChat(tester, ChatState.search.id);
      await tapItsMention(tester);
      setWindowSize(tester, desktopDrawing);
      await letPageSettle(tester);
      setWindowSize(tester, phoneDrawing);
      await letPageSettle(tester);

      final way = await backToHome(tester);

      expect(way, ['Retry fix', 'Home']);
    },
  );

  group('Given Retry fix open from Search on the phone,', () {
    Future<void> start(WidgetTester tester) async {
      await startOnTwoThatNameEachOther(tester);
      await showChat(tester, ChatState.search.id);
      await tapItsMention(tester);
    }

    testWidgets('when the phone turns sideways and Back is pressed until Home, '
        'then you still go back to Search first.', (tester) async {
      await start(tester);
      setWindowSize(tester, phoneSideways);
      await letPageSettle(tester);

      final way = await backToHome(tester);

      expect(way, ['Retry fix', 'Search', 'Home']);
    });

    testWidgets('when the keyboard rises and Back is pressed until Home, '
        'then you still go back to Search first.', (tester) async {
      await start(tester);
      await raiseKeyboard(tester, 336);
      await letPageSettle(tester);

      final way = await backToHome(tester);

      expect(way, ['Retry fix', 'Search', 'Home']);
    });

    testWidgets(
      'when it unfolds and folds again, and Back is pressed until Home, '
      'then you still go back to Search first (A655).',
      (tester) async {
        await start(tester);
        setWindowSize(tester, unfolded);
        await letPageSettle(tester);
        setWindowSize(tester, folded);
        await letPageSettle(tester);

        final way = await backToHome(tester);

        expect(way, ['Retry fix', 'Search', 'Home']);
      },
    );

    testWidgets("when Android's back gesture starts and is let go, "
        'then Search shows.', (tester) async {
      await start(tester);

      await backGesture(
        tester,
        const MethodCall('startBackGesture', {
          'touchOffset': [0.0, 300.0],
          'progress': 0.0,
          'swipeEdge': 0,
        }),
      );
      await backGesture(tester, const MethodCall('commitBackGesture'));
      await letPageSettle(tester);

      expect(phoneShows(tester), 'Search');
    });

    testWidgets("when Android's back gesture starts and is cancelled, "
        'then Retry fix still shows, Search under it.', (tester) async {
      await start(tester);

      await backGesture(
        tester,
        const MethodCall('startBackGesture', {
          'touchOffset': [0.0, 300.0],
          'progress': 0.0,
          'swipeEdge': 0,
        }),
      );
      await backGesture(tester, const MethodCall('cancelBackGesture'));
      await letPageSettle(tester);

      expect(
        (shows: phoneShows(tester), stack: phoneStack(tester).join(', ')),
        (shows: 'Retry fix', stack: 'Home, ChatScreen, ChatScreen'),
      );
    });
  });

  testWidgets(
    "Given P8's title tapped, which leads to its card in its chat, "
    "when Back is pressed, "
    'then P8 slides back into sight as it stood, its screen never built anew.',
    (tester) async {
      await showHome(tester, DecisionsPage.backend());
      await showChat(tester, DecisionsPage.designPages.id);
      await openPhoneDecision(tester, DecisionsPage.p8.id);
      final stood = tester.element(find.byType(DecisionScreen));
      await tapAndSettle(
        tester,
        find.byWidgetPredicate(
          (widget) =>
              widget is HeadLink && widget.label == 'Where it was asked',
        ),
      );

      await tester.binding.handlePopRoute();
      await letPageSettle(tester);

      expect(
        identical(tester.element(find.byType(DecisionScreen)), stood),
        true,
      );
    },
  );

  group(
    'Given seven chats, each opened from the one before by its name in its last message, the first from Home,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: ChatState.chats,
          threads: naming({
            ChatState.retryFix.id: 'Search',
            ChatState.search.id: 'Design pages',
            ChatState.designPages.id: 'Observações',
            ChatState.observacoes.id: 'Contagens',
            ChatState.contagens.id: 'Triage',
            ChatState.triage.id: 'Cadernos',
          }),
        ),
      );

      Future<void> start(WidgetTester tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.retryFix.id);
        for (var step = 1; step <= 6; step++) {
          await tapItsMention(tester);
        }
      }

      testWidgets('when the agent of each of the five furthest down writes, '
          'then nothing is built on their screens.', (tester) async {
        await start(tester);
        final further = {
          ChatState.retryFix.id,
          ChatState.search.id,
          ChatState.designPages.id,
          ChatState.observacoes.id,
          ChatState.contagens.id,
        };

        final builds = await buildsUnder<ChatScreen>(() async {
          for (final chat in further) {
            backend.write(chat, [
              AgentMessage(
                id: 'news-${chat.value}',
                at: DateTime(2026, 11, 6, 14, 32),
                text: 'It passed.',
              ),
            ]);
          }
          await letPageSettle(tester);
        }, which: (screen) => further.contains(screen.chat));

        expect(builds, 0);
      });

      testWidgets(
        "when Triage's agent writes, under Cadernos, and Back is pressed, "
        'then what it wrote shows.',
        (tester) async {
          await start(tester);
          backend.write(ChatState.triage.id, [
            AgentMessage(
              id: 'news',
              at: DateTime(2026, 11, 6, 14, 32),
              text: 'It passed.',
            ),
          ]);
          await letPageSettle(tester);

          await tester.binding.handlePopRoute();
          await letPageSettle(tester);

          expect(find.text('It passed.').hitTestable(), findsOneWidget);
        },
      );

      testWidgets('when Back is pressed until Home, '
          'then you go back through each, the last opened first.', (
        tester,
      ) async {
        await start(tester);

        final way = await backToHome(tester);

        expect(way, [
          'Cadernos',
          'Triage',
          'Contagens',
          'Observações',
          'Design pages',
          'Search',
          'Retry fix',
          'Home',
        ]);
      });
    },
  );

  testWidgets(
    'Given eight chats, each opened from the one before by its name in its last message, the first from Home, '
    'when Back is pressed until Home, '
    'then you go back through each, the first too, whose screen was let go.',
    (tester) async {
      final backend = FakeBackend(
        chats: [...ChatState.chats, DecisionsPage.brief],
        threads: naming({
          ChatState.retryFix.id: 'Search',
          ChatState.search.id: 'Design pages',
          ChatState.designPages.id: 'Observações',
          ChatState.observacoes.id: 'Contagens',
          ChatState.contagens.id: 'Triage',
          ChatState.triage.id: 'Cadernos',
          ChatState.cadernos.id: 'Brief',
        }),
      );
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.retryFix.id);
      for (var step = 1; step <= 7; step++) {
        await tapItsMention(tester);
      }

      final way = await backToHome(tester);

      expect(way, [
        'Brief',
        'Cadernos',
        'Triage',
        'Contagens',
        'Observações',
        'Design pages',
        'Search',
        'Retry fix',
        'Home',
      ]);
    },
  );

  testWidgets("Given P13 open over Design pages' chat on the phone, "
      "when a call for Search's chat is tapped, Back pressed until Home and Design pages opened from there, "
      'then P13 shows, as its chat had it open.', (tester) async {
    await showHome(tester, PhoneDecisionPage.backend());
    await showChat(tester, DecisionsPage.designPages.id);
    await openPhoneDecision(tester, PhoneDecisionPage.p13.id);
    await showOverChat(tester, DecisionsPage.search.id, ChatState.search.id);
    await backToHome(tester);

    await showChat(tester, DecisionsPage.designPages.id);
    await letPageSettle(tester);

    expect(phoneShows(tester), 'P13');
  });

  group(
    "Given a review open from its card in Design pages' chat on the phone, picker.dart open from its list,",
    () {
      Future<void> start(WidgetTester tester) async {
        await openReviewOnPhone(tester, ReviewPage.backend());
        await openOnPhone(tester, 'picker.dart');
      }

      testWidgets('when its ← is tapped, '
          'then its list shows.', (tester) async {
        await start(tester);

        await tester.tap(reviewBack);
        await letPageSettle(tester);

        expect(
          (shows: phoneShows(tester), list: listShows()),
          (shows: 'a review', list: true),
        );
      });

      testWidgets('when its ← is tapped twice, '
          'then the chat shows, where you opened it from.', (tester) async {
        await start(tester);

        await tester.tap(reviewBack);
        await letPageSettle(tester);
        await tester.tap(reviewBack);
        await letPageSettle(tester);

        expect(phoneShows(tester), 'Design pages');
      });

      testWidgets("when Android's Back is pressed, "
          'then its list shows.', (tester) async {
        await start(tester);

        await tester.binding.handlePopRoute();
        await letPageSettle(tester);

        expect(
          (shows: phoneShows(tester), list: listShows()),
          (shows: 'a review', list: true),
        );
      });
    },
  );

  testWidgets(
    "Given Retry fix's chat open on the phone, "
    "when the notification that Search's reviewer finished is tapped and Back pressed until Home, "
    "then you go to its coordinator's chat, then Home, never Retry fix.",
    (tester) async {
      final push = FakePush(first: 'fcm-1');
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: TeamState.atRest),
        overrides: [pushProvider.overrideWithValue(push)],
      );
      await showChat(tester, ChatState.retryFix.id);
      push.tap(CallItem(CallType.finished, TeamState.reviewer.id));
      await letPageSettle(tester);

      final way = await backToHome(tester);

      expect(way, ['reviewer', 'Search', 'Home']);
    },
  );

  testWidgets("Given Retry fix's agent naming Search's reviewer in its chat, "
      "when the reviewer's chip is tapped and Back pressed until Home, "
      "then you go back to Retry fix, never to the reviewer's coordinator.", (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: TeamState.atRest,
        threads: naming({
          ChatState.retryFix.id:
              'reviewer (chat ${TeamState.reviewer.id.value})',
        }),
      ),
    );
    await showChat(tester, ChatState.retryFix.id);
    await tapItsMention(tester);

    final way = await backToHome(tester);

    expect(way, ['reviewer', 'Retry fix', 'Home']);
  });

  testWidgets(
    "Given a thread on socket_path.dart's lines in Design pages' Threads on the phone, "
    'when its lines are tapped and Back pressed until Home, '
    'then you go back to the Threads, then the chat.',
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

      final way = await backToHome(tester);

      expect(way, [CodeFiles.socketPath, 'threads', 'Design pages', 'Home']);
    },
  );

  testWidgets(
    "Given Home on All on the phone, Release notes open from it, linking harbor's #6150, "
    'when the link is tapped and Back pressed until Home, '
    'then Home is on All, never on the project the issue is of.',
    (tester) async {
      await startOnIssuesPhone(
        tester,
        HarborIssues.backend(
          threads: {
            HarborAsk.releaseNotes.id: [
              AgentMessage(
                id: 'm1',
                at: HarborIssues.ago(const Duration(hours: 1)),
                text:
                    'It is [the berth path](https://github.com/harbor-dev/harbor/issues/6150).',
              ),
            ],
          },
        ),
        page: null,
      );
      containerOf(tester).read(railProvider.notifier).showChats();
      await letPageSettle(tester);
      await showChat(tester, HarborAsk.releaseNotes.id);
      await tester.tapOnText(find.textRange.ofSubstring('the berth path'));
      await letPageSettle(tester);

      final way = await backToHome(tester);

      expect(
        (way: way.join(', '), projects: projectsShow(tester)),
        (way: '#6150, Release notes, Home', projects: false),
      );
    },
  );
}
