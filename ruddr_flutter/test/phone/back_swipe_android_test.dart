import 'package:flutter/widgets.dart'
    show AppLifecycleState, BorderRadius, Brightness, Radius;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show ThreadItem;
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/phone/page_screen.dart'
    show ListScreen, PageScreen;

import '../support/app.dart';
import '../support/ask_once.dart' show question;
import '../support/back_swipe.dart';
import '../support/files_fixtures.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/system.dart' show setReducedMotion, setSystemBrightness;
import '../support/way_back.dart';
import '../support/work_fixtures.dart' show CodeWork;
import 'back_from_notification_test.dart'
    show
        Lists,
        homeDrawn,
        member,
        memberDecision,
        startPhone,
        tapNotification,
        teamBackend;
import 'file_threads_test.dart' show openFileThreads;
import 'files_test.dart' show fileScreen, inFileScreen;
import 'find_widens_test.dart' show openProjectViewOnThePhone;
import 'home_find_test.dart' show typeIn, wordsIn;
import 'page_answers_test.dart' show openPageSheet, startOnPhone;
import 'unpair_test.dart' show tapOnPhone, unpairLink;

// On Android, a swipe back shows where it goes before you let go (A587;
// small-r9/p1 A, design page 131; motion.md's Phone row): the screen you leave
// draws back with the finger, from either edge, over the one Back leads to; a
// sheet goes down with it; and where Back does anything else, nothing moves
// until you let go.

/// Where [screen] stands and how much of the window it takes, against the
/// window.
({bool smaller, bool inside, String leans}) drawnBack(
  WidgetTester tester,
  Finder screen,
) {
  final window = Offset.zero & phoneDrawing;
  final at = tester.getRect(screen);
  final aside = at.center.dx - window.center.dx;
  return (
    smaller: at.width < window.width && at.height < window.height,
    inside: at.top > window.top && at.bottom < window.bottom,
    leans: aside > 0
        ? 'right'
        : aside < 0
        ? 'left'
        : 'nowhere',
  );
}

/// How many of [screen] stand in sight, whole or part.
int inSight(Finder screen) => screen.evaluate().length;

void main() {
  readsSemantics();

  group('Given Search open from Home on an Android phone,', () {
    Future<void> start(WidgetTester tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.chats));
      await showChat(tester, ChatState.search.id);
    }

    final chat = find.byType(ChatScreen);

    testWidgets(
      'when a finger swipes from the left edge a third of the way across, '
      'then Search stands smaller, leaning right, and Home is in sight behind it (small-r9/p1 A).',
      (tester) async {
        await start(tester);
        final before = inSight(find.byType(Home));

        await holdBack(tester, left: true, across: .33);

        expect(
          (
            before: before,
            home: inSight(find.byType(Home)),
            search: drawnBack(tester, chat),
          ),
          (
            before: 0,
            home: 1,
            search: (smaller: true, inside: true, leans: 'right'),
          ),
        );
        await letGoToStay(tester);
        await settle(tester);
      },
    );

    testWidgets(
      'when a finger swipes from the right edge a third of the way across, '
      'then Search stands smaller, leaning left (small-r9/p1 A).',
      (tester) async {
        await start(tester);

        await holdBack(tester, left: false, across: .33);

        expect(drawnBack(tester, chat), (
          smaller: true,
          inside: true,
          leans: 'left',
        ));
        await letGoToStay(tester);
        await settle(tester);
      },
    );

    testWidgets('when a finger swipes down as it goes across, '
        'then Search goes a little down with it.', (tester) async {
      await start(tester);
      await holdBack(tester, left: true, across: .33);
      final level = tester.getCenter(chat).dy;
      await letGoToStay(tester);
      await settle(tester);

      await holdBack(tester, left: true, across: .33, down: 120);

      final by = tester.getCenter(chat).dy - level;
      expect((down: by > 0, little: by < 120 / 2), (down: true, little: true));
      await letGoToStay(tester);
      await settle(tester);
    });

    testWidgets('when it is swiped a third of the way across and let go, '
        'then it goes on from there, a step each frame, and Home shows.', (
      tester,
    ) async {
      await start(tester);
      await holdBack(tester, left: true, across: .33);
      final held = tester.getRect(chat).width;

      await letGoBack(tester);
      final widths = await eachFrame(
        tester,
        motionLimit,
        () => chat.evaluate().isEmpty
            ? null
            : tester.getRect(chat).width / phoneDrawing.width,
      );

      expect(widths, fadesEachFrameAway);
      expect(widths.first, lessThanOrEqualTo(held / phoneDrawing.width));
      expect(phoneShows(tester), 'Home');
    });

    testWidgets('when it is swiped a third of the way across and let go, '
        'and Search is opened again, then it fills the screen.', (
      tester,
    ) async {
      await start(tester);
      await holdBack(tester, left: true, across: .33);
      await letGoBack(tester);
      await letPageSettle(tester);

      await showChat(tester, ChatState.search.id);

      expect(tester.getRect(chat), Offset.zero & phoneDrawing);
    });

    testWidgets(
      'when it is swiped a third of the way across and let go, and Search is opened again as it still goes, '
      'then it comes in whole from the right, a step each frame, to fill the screen.',
      (tester) async {
        await start(tester);
        await holdBack(tester, left: true, across: .33);
        await letGoBack(tester);
        await tester.pump(const Duration(milliseconds: 48));
        final leaves = drawnBack(tester, chat).smaller;

        openChat(tester, ChatState.search.id);
        await tester.pump();
        final frames = await eachFrame(
          tester,
          motionLimit,
          () => tester.getRect(chat),
        );

        expect(leaves, isTrue);
        expect([
          for (final at in frames) at.left / phoneDrawing.width,
        ], stepsEachFrameTo(0));
        expect({for (final at in frames) at.size}, {phoneDrawing});
      },
    );

    testWidgets('when it is flicked, let go before the finger is far, '
        'then Home shows.', (tester) async {
      await start(tester);
      await holdBack(tester, left: true, across: .04);

      await letGoBack(tester);
      await letPageSettle(tester);

      expect(phoneShows(tester), 'Home');
    });

    testWidgets('when it is swiped, then back to the edge and let go there, '
        'then it comes back to fill the screen, a step each frame.', (
      tester,
    ) async {
      await start(tester);
      await holdBack(tester, left: true, across: .33);

      await letGoToStay(tester);
      final widths = await eachFrame(
        tester,
        motionLimit,
        () => tester.getRect(chat).width,
      );

      expect(widths, stepsEachFrameTo(phoneDrawing.width));
      expect(phoneShows(tester), 'Search');
    });

    testWidgets("when it is swiped with the phone's animations off, "
        'then nothing moves, and letting go shows Home.', (tester) async {
      setReducedMotion(tester);
      await start(tester);

      await holdBack(tester, left: true, across: .33);
      final held = tester.getRect(chat);
      await letGoBack(tester);
      await letPageSettle(tester);

      expect(
        (held: held, shows: phoneShows(tester)),
        (held: Offset.zero & phoneDrawing, shows: 'Home'),
      );
    });

    testWidgets('when it is swiped and deleted before the finger lets go, '
        'then Home shows, and the app is still open.', (tester) async {
      final left = hearLeaving(tester);
      final backend = FakeBackend(chats: ChatState.chats);
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      await holdBack(tester, left: true, across: .33);
      await backend.deleteChat(ChatState.search.id);
      await tester.pump();

      await letGoBack(tester);
      await letPageSettle(tester);

      expect(
        (shows: phoneShows(tester), left: left.length),
        (shows: 'Home', left: 0),
      );
    });
  });

  group(
    "Given Search open from Home on an Android phone whose own screen's corners are 60 round at its top and 44 at its foot,",
    () {
      const top = 60.0, foot = 44.0;

      Future<void> start(WidgetTester tester) async {
        setSystemBrightness(tester, Brightness.light);
        setFinePhoneDrawing(tester);
        await pumpApp(
          tester,
          backend: FakeBackend(chats: ChatState.chats),
          corners: const BorderRadius.vertical(
            top: Radius.circular(top),
            bottom: Radius.circular(foot),
          ),
        );
        await showChat(tester, ChatState.search.id);
      }

      final chat = find.byType(ChatScreen);

      testWidgets('when no finger has it, '
          'then its corners are square (small-r9/p1 A).', (tester) async {
        await start(tester);

        final drawn = await cornersDrawn(tester, chat);

        expect(drawn, [0, 0, 0, 0]);
      });

      testWidgets(
        'when a finger swipes from its edge half way across, '
        "then its corners are as round as the phone's own, at the size it's drawn (small-r9/p1 A).",
        (tester) async {
          await start(tester);

          await holdBack(tester, left: true, across: .5);

          final drawn = await cornersDrawn(tester, chat);
          final size = tester.getRect(chat).width / phoneDrawing.width;
          expect(drawn, [
            closeTo(top * size, 1.5),
            closeTo(top * size, 1.5),
            closeTo(foot * size, 1.5),
            closeTo(foot * size, 1.5),
          ]);
          await letGoToStay(tester);
          await settle(tester);
        },
      );

      testWidgets(
        'when a finger swipes from its edge a little way, then a little further, then half way across, '
        'then each of its corners is rounder each time (small-r9/p1 A).',
        (tester) async {
          await start(tester);

          await holdBack(tester, left: true, across: .03);
          final little = await cornersDrawn(tester, chat);
          await goOnBack(tester, left: true, from: .03, to: .07);
          final further = await cornersDrawn(tester, chat);
          await goOnBack(tester, left: true, from: .07, to: .5);
          final half = await cornersDrawn(tester, chat);

          for (var corner = 0; corner < 4; corner++) {
            expect(little[corner], greaterThan(0));
            expect(further[corner], greaterThan(little[corner]));
            expect(half[corner], greaterThan(further[corner]));
          }
          await letGoToStay(tester);
          await settle(tester);
        },
      );

      testWidgets(
        'when a finger swipes half way across, goes back to the edge and lets go there, '
        'then its corners are square again (small-r9/p1 A).',
        (tester) async {
          await start(tester);
          await holdBack(tester, left: true, across: .5);
          final held = await cornersDrawn(tester, chat);

          await goOnBack(tester, left: true, from: .5, to: 0);
          await letGoToStay(tester);
          await settle(tester);

          final back = await cornersDrawn(tester, chat);
          expect(held, everyElement(greaterThan(0)));
          expect(back, [0, 0, 0, 0]);
        },
      );

      testWidgets(
        "when a finger swipes half way across with the phone's animations off, "
        'then its corners stay square (small-r9/p1 A).',
        (tester) async {
          setReducedMotion(tester);
          await start(tester);

          await holdBack(tester, left: true, across: .5);

          expect(await cornersDrawn(tester, chat), [0, 0, 0, 0]);
          await letGoToStay(tester);
          await settle(tester);
        },
      );
    },
  );

  testWidgets("Given a page open from Design pages' chat on an Android phone, "
      'when it is swiped from the edge, held, and let go, '
      'then the chat is in sight behind it, and shows once it has gone.', (
    tester,
  ) async {
    await startPhoneWithPage(tester, PagesPage.backend(), FakePageWeb());
    await showChat(tester, PagesPage.chat.id);
    await tester.tap(find.text('Open page'));
    await letPageSettle(tester);
    await holdBack(tester, left: true, across: .33);
    final behind = (
      chat: inSight(find.byType(ChatScreen)),
      page: drawnBack(tester, find.byType(PageScreen)).smaller,
    );

    await letGoBack(tester);
    await letPageSettle(tester);

    expect(
      (behind: behind, shows: phoneShows(tester)),
      (behind: (chat: 1, page: true), shows: 'Design pages'),
    );
  });

  testWidgets(
    'Given P14 open from its notification on an Android phone, '
    'when it is swiped from the edge, held, and let go, '
    "then app-implementer's chat is in sight behind it, and shows once it has gone.",
    (tester) async {
      final push = await startPhone(tester, teamBackend());
      await tapNotification(
        tester,
        push,
        CallItem(CallType.decision, member, decision: memberDecision.id),
      );
      await holdBack(tester, left: false, across: .33);
      final behind = (
        chat: inSight(find.byType(ChatScreen)),
        decision: drawnBack(tester, find.byType(DecisionScreen)).smaller,
      );

      await letGoBack(tester);
      await letPageSettle(tester);

      expect(
        (behind: behind, shows: phoneShows(tester)),
        (behind: (chat: 1, decision: true), shows: 'app-implementer'),
      );
    },
  );

  group("Given Machine's sheet open on an Android phone's Home,", () {
    Future<void> start(WidgetTester tester) async {
      await startPhone(tester, teamBackend());
      await openMachineSheet(tester);
    }

    testWidgets('when a finger swipes back a quarter of the way across, '
        "then the sheet stands lower, and Home doesn't move (small-r9/p1 A).", (
      tester,
    ) async {
      await start(tester);
      final before = tester.getTopLeft(machinePanel).dy;
      final home = tester.getRect(find.byType(Home));

      await holdBack(tester, left: true, across: .25);

      expect(
        (
          lower: tester.getTopLeft(machinePanel).dy > before,
          home: tester.getRect(find.byType(Home)),
        ),
        (lower: true, home: home),
      );
      await letGoToStay(tester);
      await settle(tester);
    });

    testWidgets('when it is swiped and let go, '
        'then it goes on down, a step each frame, and Home shows.', (
      tester,
    ) async {
      await start(tester);
      await holdBack(tester, left: true, across: .25);

      await letGoBack(tester);
      final leaves = await eachFrame(tester, motionLimit, () {
        return machinePanel.evaluate().isEmpty
            ? null
            : 1 - tester.getTopLeft(machinePanel).dy / phoneDrawing.height;
      });

      expect(leaves, fadesEachFrameAway);
      expect(phoneShows(tester), 'Home');
    });

    testWidgets('when it is swiped, then back to the edge and let go there, '
        'then it stands where it stood.', (tester) async {
      await start(tester);
      final before = tester.getRect(machinePanel);
      await holdBack(tester, left: true, across: .25);

      await letGoToStay(tester);
      await letPageSettle(tester);

      expect(tester.getRect(machinePanel), before);
    });

    testWidgets(
      "when Unpair…'s question stands over it and it is swiped, "
      'then nothing moves until the finger lets go, which closes the question alone.',
      (tester) async {
        await start(tester);
        await tapOnPhone(tester, unpairLink);
        final before = (
          question: tester.getRect(question),
          sheet: tester.getRect(machinePanel),
        );

        await holdBack(tester, left: true, across: .33);
        final held = (
          question: tester.getRect(question),
          sheet: tester.getRect(machinePanel),
        );
        await letGoBack(tester);
        await letPageSettle(tester);

        expect(
          (
            still: held == before,
            questions: question.evaluate().length,
            sheets: machinePanel.evaluate().length,
          ),
          (still: true, questions: 0, sheets: 1),
        );
      },
    );
  });

  testWidgets(
    "Given a page's threads up in its sheet on an Android phone, "
    'when it is swiped from the edge, held, and let go, '
    'then the sheet goes down with the finger, the page still, and the page shows once it has gone.',
    (tester) async {
      await startOnPhone(
        tester,
        PagesPage.backend(
          row: PagesPage.together,
          view: PagesPage.v1Waiting,
          questions: [PagesPage.p9],
        ),
      );
      await openPageSheet(tester);
      final before = tester.getTopLeft(theSheet).dy;
      await holdBack(tester, left: true, across: .2);
      final held = (
        lower: tester.getTopLeft(theSheet).dy > before,
        page: drawnBack(tester, find.byType(PageScreen)).smaller,
      );

      await letGoBack(tester);
      await letPageSettle(tester);

      expect(
        (
          held: held,
          sheets: theSheet.evaluate().length,
          shows: phoneShows(tester),
        ),
        (held: (lower: true, page: false), sheets: 0, shows: 'Decisions page'),
      );
    },
  );

  testWidgets(
    "Given a file's threads up in its sheet on an Android phone, "
    'when it is swiped from the edge, held, and let go, '
    'then the sheet goes down with the finger, the file still, and the file shows once it has gone.',
    (tester) async {
      await openFileThreads(
        tester,
        CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
          notes: [CodeFiles.macNote],
          said: {
            CodeFiles.macNote.id: <ThreadItem>[CodeFiles.macNoteWords],
          },
        ),
      );
      final sheet = inFileScreen(find.bySemanticsLabel("The page's sheet"));
      final before = tester.getTopLeft(sheet).dy;
      await holdBack(tester, left: true, across: .2);
      final held = (
        lower: tester.getTopLeft(sheet).dy > before,
        file: drawnBack(tester, fileScreen).smaller,
      );

      await letGoBack(tester);
      await letPageSettle(tester);

      expect(
        (
          held: held,
          sheets: sheet.evaluate().length,
          files: fileScreen.hitTestable().evaluate().length,
        ),
        (held: (lower: true, file: false), sheets: 0, files: 1),
      );
    },
  );

  testWidgets(
    "Given kestrel's Notes open from Projects on an Android phone, 'need' in their Find, "
    'when they are swiped from the edge, held, and let go, '
    'then nothing moves under the finger, and letting go closes Find, the Notes still there.',
    (tester) async {
      await openProjectViewOnThePhone(tester, 'Notes');
      await typeIn(tester, ListScreen, 'need');
      final before = (
        find: wordsIn(tester, ListScreen),
        notes: tester.getRect(find.byType(ListScreen)),
      );
      await holdBack(tester, left: true, across: .33);
      final held = (
        find: wordsIn(tester, ListScreen),
        notes: tester.getRect(find.byType(ListScreen)),
      );

      await letGoBack(tester);
      await letPageSettle(tester);

      expect(
        (
          typed: before.find,
          still: held == before,
          find: wordsIn(tester, ListScreen),
          shows: phoneShows(tester),
        ),
        (typed: 'need', still: true, find: '', shows: "kestrel's Notes"),
      );
    },
  );

  testWidgets(
    "Given app-implementer's Finished tapped as Ruddr starts on an Android phone, its PC yet to answer, Home showing meanwhile, "
    'when it is swiped from the edge and let go, '
    'then Home stands still under the finger, and the app is still open.',
    (tester) async {
      final left = hearLeaving(tester);
      final backend = teamBackend();
      Lists(backend);
      final push = await startPhone(tester, backend);
      await tapNotification(tester, push, CallItem(CallType.finished, member));

      await holdBack(tester, left: true, across: .33);
      final smaller = drawnBack(tester, find.byType(Home)).smaller;
      await letGoBack(tester);
      await letPageSettle(tester);

      expect(
        (
          smaller: smaller,
          homes: homeDrawn.evaluate().length,
          left: left.length,
        ),
        (smaller: false, homes: 1, left: 0),
      );
    },
  );

  testWidgets(
    'Given Search opened and left on an Android phone, Home showing, '
    'when Search is opened and left again, '
    "then Android hears each time whether Back is the app's, and on Home it isn't.",
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.chats));
      // The app tells Android nothing of Back before it's in front.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await showChat(tester, ChatState.search.id);
      await tester.binding.handlePopRoute();
      await letPageSettle(tester);
      final told = hearTakingBack(tester);

      await showChat(tester, ChatState.search.id);
      final open = told.lastOrNull;
      await tester.binding.handlePopRoute();
      await letPageSettle(tester);

      expect((open: open, home: told.lastOrNull), (open: true, home: false));
    },
  );
}
