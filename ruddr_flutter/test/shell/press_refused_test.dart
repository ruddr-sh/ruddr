import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewClose;
import 'package:ruddr_flutter/src/widgets/beam.dart' show AvatarPalettes;
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;

import '../support/app.dart';
import '../support/ask_once.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/chat_menu.dart' show showAgentsPage;
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/new_project_fixtures.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/pair_phone.dart' show openPairPhone, startPairing;
import '../support/pause_all.dart';
import '../support/pause_all_fixtures.dart';
import '../support/pause_steps.dart';
import '../support/pause_steps_fixtures.dart';
import '../support/pull_review_fixtures.dart';
import '../support/refused_presses.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/standing_sheets.dart' show toastWords;
import '../support/stops.dart' as stops;
import '../support/templates.dart' show iconButtonSaying;
import '../support/threads.dart' show restOn;
import 'limit_wait_test.dart' show resumeNowOf;
import 'paired_phones_test.dart' as phones;
import 'pause_all_asks_test.dart' show click, clickPauseAll, showOnDesktop;
import 'pause_all_test.dart' as pausing;
import 'project_colour_test.dart'
    show leaveColour, offlineColoursOf, openColour;
import 'review_closed_test.dart' show reopenOnHead;
import 'stop_resume_test.dart' show pressResume;

// What you press on the desktop that the server refuses (A685): the app's one
// toast says why in the server's words, under what you pressed it on, as a
// chat's menu does, and what you pressed stands as it was. A question that
// asked says it itself, in red.

void main() {
  readsSemantics();

  testWidgets(
    'Given five of sixteen agents at work on the desktop, on a PC whose full disk has its server refuse Pause all, '
    'when Pause all is held its whole second in the status bar, '
    "then the toast says the PC's disk is full under Pause all, and nothing opens.",
    (tester) async {
      await showOnDesktop(
        tester,
        PauseStepsPage.running,
        backend: refusingSteps,
      );

      await pullHold(tester, holdButton('Pause all'));
      await deliver(tester);
      await settle(tester);

      expect(tester.takeException(), diskFull);
      expect(
        {
          'says': toastWords(tester),
          'sheets': pausingSheet.evaluate().length,
          'waits': pauseWaits.evaluate().length,
          'offers': holdButton('Pause all').evaluate().length,
        },
        {
          'says': ['Pause all', "Your PC's disk is full."],
          'sheets': 0,
          'waits': 0,
          'offers': 1,
        },
      );
    },
  );

  testWidgets(
    "Given Pause all's question open on the desktop, on a PC whose full disk has its server refuse it, "
    "when the question's own Pause all is clicked, "
    "then it still asks, and says the PC's disk is full under its words, with no toast.",
    (tester) async {
      await showOnDesktop(
        tester,
        PauseStepsPage.running,
        backend: refusingAsks,
      );
      await clickPauseAll(tester);

      await click(tester, sheetButton('Pause all'));

      expect(tester.takeException(), diskFull);
      expect(
        {
          'says': onSheet("Your PC's disk is full.").evaluate().length,
          'asks': sheetButton('Pause all').evaluate().length,
          'toast': toastWords(tester),
        },
        {'says': 1, 'asks': 1, 'toast': <String>[]},
      );
    },
  );

  testWidgets(
    "Given Pausing all open on the desktop, five agents at work, on a PC whose disk filled up since, "
    'when Pause now is clicked, '
    "then the toast says the PC's disk is full under Pause now, which can be clicked again.",
    (tester) async {
      final backend = await pausing.showOnDesktop(tester, PauseAllPage.running);
      await pullHold(tester, holdButton('Pause all'));
      backend.pressRefusal = diskFull;

      await click(tester, sheetButton('Pause now'));

      expect(tester.takeException(), diskFull);
      expect(
        {
          'says': toastWords(tester),
          'again':
              tester.widget<Button>(sheetButton('Pause now')).onPressed != null,
        },
        {
          'says': ['Pause now', "Your PC's disk is full."],
          'again': true,
        },
      );
    },
  );

  group(
    'Given every agent paused by Pause all on the desktop, on a PC whose full disk has its server refuse Resume all,',
    () {
      testWidgets(
        'when Resume all is held its whole second in the status bar, '
        "then the toast says the PC's disk is full under Resume all, and every agent is still paused.",
        (tester) async {
          await showOnDesktop(
            tester,
            PauseStepsPage.paused,
            backend: refusingSteps,
          );

          await pullHold(tester, holdButton('Resume all'));
          await deliver(tester);
          await settle(tester);

          expect(tester.takeException(), diskFull);
          expect(
            {
              'says': toastWords(tester),
              'paused': barSays(
                'Paused at 18:42 · 16 agents in 8 chats',
              ).evaluate().length,
              'offers': holdButton('Resume all').evaluate().length,
            },
            {
              'says': ['Resume all', "Your PC's disk is full."],
              'paused': 1,
              'offers': 1,
            },
          );
        },
      );

      testWidgets(
        "when the bar's Paused is clicked and the sheet's Resume all is held its whole second, "
        "then the toast says the PC's disk is full under Resume all, and the sheet stands at All paused.",
        (tester) async {
          await showOnDesktop(
            tester,
            PauseStepsPage.paused,
            backend: refusingSteps,
          );
          await click(
            tester,
            barSays('Paused at 18:42 · 16 agents in 8 chats'),
          );

          await pullHold(
            tester,
            find.descendant(
              of: pausingSheet,
              matching: holdButton('Resume all'),
            ),
          );
          await deliver(tester);
          await settle(tester);

          expect(tester.takeException(), diskFull);
          expect(
            {
              'says': toastWords(tester),
              'stands': onSheet('All paused').evaluate().length,
            },
            {
              'says': ['Resume all', "Your PC's disk is full."],
              'stands': 1,
            },
          );
        },
      );
    },
  );

  testWidgets(
    'Given every agent paused by Pause all on the desktop, to resume after a restart, on a PC whose full disk has its server refuse to change that, '
    "when the bar's Paused is clicked and the switch turned off, "
    "then the toast says the PC's disk is full under the switch's words, and it reads on again.",
    (tester) async {
      final backend = await showOnDesktop(
        tester,
        PauseStepsPage.paused,
        backend: PauseStepsPage.backend,
      );
      backend.resumesAfterRestartFails = diskFull;
      await click(tester, barSays('Paused at 18:42 · 16 agents in 8 chats'));

      await click(tester, resumesSwitch);
      await deliver(tester);

      expect(tester.takeException(), diskFull);
      expect(
        {'says': toastWords(tester), 'on': resumesReadsOn(tester)},
        {
          'says': [
            'Resume automatically after a restart',
            "Your PC's disk is full.",
          ],
          'on': true,
        },
      );
    },
  );

  group(
    "Given Design pages at Claude's capacity until 14:36 and Search on an older Claude Code, on a desktop whose PC's full disk has its server refuse what you press,",
    () {
      /// Opens the panel at what's interrupted, from the bar's count.
      Future<void> open(WidgetTester tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: refusingInterrupted());
        await deliver(tester);
        await tester.tap(
          barSays('1 interrupted · next try 14:36'),
          kind: PointerDeviceKind.mouse,
        );
        await opens(tester);
      }

      testWidgets(
        "when the bar's count is clicked and the panel's Resume all now, "
        "then the toast says the PC's disk is full under Resume all now, and Design pages still waits for 14:36.",
        (tester) async {
          await open(tester);

          await click(tester, sheetButton('Resume all now'));

          expect(tester.takeException(), diskFull);
          expect(
            {'says': toastWords(tester), 'rows': sheetRows(tester).first},
            {
              'says': ['Resume all now', "Your PC's disk is full."],
              'rows': 'Design pages · kestrel | trying again at 14:36',
            },
          );
        },
      );

      testWidgets(
        "when the bar's count is clicked and the panel's Update all now, "
        "then the toast says the PC's disk is full under Update all now, and Search is still on 2.1.300.",
        (tester) async {
          await open(tester);

          await click(tester, sheetButton('Update all now'));

          expect(tester.takeException(), diskFull);
          expect(
            {'says': toastWords(tester), 'rows': sheetRows(tester).last},
            {
              'says': ['Update all now', "Your PC's disk is full."],
              'rows':
                  'Search · Larch | 2.1.300 · updates with its next message',
            },
          );
        },
      );
    },
  );

  testWidgets(
    "Given Search held by Claude's usage limit until 16:00, the panel open on it on a desktop whose PC's full disk has its server refuse to resume it, "
    "when its row's Resume now is clicked, "
    "then the toast says the PC's disk is full under Search, whose row still offers it.",
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: refusingHeld());
      await deliver(tester);
      await tester.tap(
        onBar(find.textContaining('1 interrupted')),
        kind: PointerDeviceKind.mouse,
      );
      await opens(tester);

      await click(tester, resumeNowOf(ChatState.search.id));

      expect(tester.takeException(), diskFull);
      expect(
        {
          'says': toastWords(tester),
          'offers': resumeNowOf(ChatState.search.id).evaluate().length,
        },
        {
          'says': ['Search', "Your PC's disk is full."],
          'offers': 1,
        },
      );
    },
  );

  group(
    "Given Claude's subscriptions open in Providers on the desktop, Second a token on Max,",
    () {
      late FakeBackend backend;

      setUp(() => backend = FakeBackend(machine: PlansDrawn.machineWith()));

      Future<void> open(WidgetTester tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, claudeMark);
        await tapInProviders(tester, inProvidersPanel(find.text('Claude')));
      }

      testWidgets(
        "when Remove is clicked in Second's question and the server refuses it, its disk full, "
        "then the toast says the PC's disk is full under Second, which is still there.",
        (tester) async {
          backend.removeRefusal = diskFull;
          await open(tester);
          await restOn(tester, inProvidersPanel(find.text('Second')));
          await tapInProviders(tester, iconButtonSaying('Remove Second'));

          await tapInProviders(tester, inQuestion(find.text('Remove')));

          expect(tester.takeException(), diskFull);
          expect(
            {
              'says': toastWords(tester),
              'there': inProvidersPanel(find.text('Second')).evaluate().length,
            },
            {
              'says': ['Second', "Your PC's disk is full."],
              'there': 1,
            },
          );
        },
      );

      testWidgets(
        "when Ultra is picked in Second's plans and the server refuses it, its disk full, "
        "then the toast says the PC's disk is full under Second, whose chip reads Max again.",
        (tester) async {
          backend.planRefusal = diskFull;
          await open(tester);
          await tapInProviders(tester, inProvidersPanel(find.text('Max')));

          await tapInProviders(tester, inPlanMenu(find.text('Ultra')));

          expect(tester.takeException(), diskFull);
          expect(
            {
              'says': toastWords(tester),
              'max': inProvidersPanel(find.text('Max')).evaluate().length,
            },
            {
              'says': ['Second', "Your PC's disk is full."],
              'max': 1,
            },
          );
        },
      );
    },
  );

  testWidgets(
    'Given a Pixel 9 paired with this PC, whose full disk has its server refuse to unpair it, Pair a phone open, '
    "when Unpair is clicked in the Pixel 9's question, "
    "then the toast says the PC's disk is full under Pixel 9, which is still listed.",
    (tester) async {
      final clock = phones.halfPastTwo();
      final backend = FakeBackend(chats: [ChatState.search], clock: clock)
        ..pairs([phones.pixel])
        ..pressRefusal = diskFull;
      await startPairing(
        tester,
        backend,
        clock: clock,
        network: phones.pcOnWiFi,
      );
      await openPairPhone(tester);
      await phones.restOnPhone(tester, 'Pixel 9');
      await phones.click(tester, iconButtonSaying('Unpair Pixel 9'));

      await phones.click(tester, inQuestion(find.text('Unpair')));

      expect(tester.takeException(), diskFull);
      expect(
        {'says': toastWords(tester), 'lists': phones.phonesWords(tester)},
        {
          'says': ['Pixel 9', "Your PC's disk is full."],
          'lists': ['Paired', 'Pixel 9', 'last here Dec 14'],
        },
      );
    },
  );

  testWidgets(
    "Given pebble_sync's colour open from its Overview on the desktop, on a PC whose full disk has its server refuse to keep it, "
    'when cyan is clicked and its colour left, '
    "then the toast says the PC's disk is full under pebble_sync, whose chats are in its purple again.",
    (tester) async {
      final backend = ProjectOfYourOwn.backend()..pressRefusal = diskFull;
      await showAgentsPage(tester, backend);
      await showProject(tester, Projects.pebbleSync.id);
      await openColour(tester);

      await tester.tap(swatchOf('cyan'));
      await settle(tester);
      await leaveColour(tester);

      expect(tester.takeException(), diskFull);
      expect(
        {
          'says': toastWords(tester),
          'purple': offlineColoursOf(tester) == AvatarPalettes.pebbleSync,
        },
        {
          'says': ['pebble_sync', "Your PC's disk is full."],
          'purple': true,
        },
      );
    },
  );

  testWidgets(
    'Given the review of PR #212 closed as the PR merged, given the window on the desktop, on a PC whose full disk has its server refuse to reopen it, '
    'when Reopen is clicked on its head, '
    "then the toast says the PC's disk is full under Reopen, which can be clicked again.",
    (tester) async {
      final backend = ReviewPage.backend(
        review: PullReview.closedReview(),
        view: ReviewPage.viewOf([
          ReviewPage.note,
          PullReview.closeAs(ReviewClose.merged),
        ]),
      )..pressRefusal = diskFull;
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await tester.tap(reopenOnHead);
      await letPageSettle(tester);

      expect(tester.takeException(), diskFull);
      expect(
        {
          'says': toastWords(tester),
          'again': tester.widget<Button>(reopenOnHead).onPressed != null,
        },
        {
          'says': ['Reopen', "Your PC's disk is full."],
          'again': true,
        },
      );
    },
  );

  testWidgets(
    'Given Design pages open on the desktop, its agent waiting for you after 6 hours of tries at capacity, on a PC whose full disk has its server refuse to resume it, '
    "when you press its card's Resume, "
    "then the toast says the PC's disk is full under Design pages, whose card still offers Resume.",
    (tester) async {
      await stops.showOnDesktop(
        tester,
        stops.interruptedFor6Hours()..pressRefusal = diskFull,
      );

      await pressResume(tester);

      expect(tester.takeException(), diskFull);
      expect(
        {
          'says': toastWords(tester),
          'offers': stops.cardButton('Resume').evaluate().length,
        },
        {
          'says': ['Design pages', "Your PC's disk is full."],
          'offers': 1,
        },
      );
    },
  );
}
