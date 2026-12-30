import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewClose;
import 'package:ruddr_flutter/src/shell/review_post.dart'
    show ReopenReviewButton;
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;

import '../shell/limit_wait_test.dart' show resumeNowOf;
import '../shell/pause_all_test.dart' show footSays;
import '../shell/project_colour_test.dart'
    show leaveColour, openColour, shownChats;
import '../shell/projects_rail_test.dart' show projectView;
import '../shell/stop_resume_test.dart' show pressResume;
import '../support/app.dart';
import '../support/ask_once.dart';
import '../support/chat_menu.dart' show showAgentsPageOnPhone;
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/new_project_fixtures.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/pause_all.dart';
import '../support/pause_all_fixtures.dart';
import '../support/pause_steps.dart';
import '../support/pause_steps_fixtures.dart';
import '../support/phone.dart';
import '../support/pull_review_fixtures.dart';
import '../support/refused_presses.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/standing_sheets.dart';
import '../support/stops.dart' as stops;
import 'older_version_test.dart' show openAtInterrupted;
import 'pause_steps_test.dart' show pullOnPhone;

// What you press on the phone that the server refuses (A685), as on the
// desktop: the app's one toast says why in the server's words, over the sheet
// you pressed it on, under what you pressed, which stands as it was. A question
// that asked says it itself, in red.

void main() {
  readsSemantics();

  testWidgets(
    'Given five of sixteen agents at work, on the phone of a PC whose full disk has its server refuse Pause all, '
    "when Pause all is held its whole second at the machine's sheet's foot, "
    "then the toast says the PC's disk is full under Pause all, and nothing opens.",
    (tester) async {
      await pullOnPhone(
        tester,
        PauseStepsPage.running,
        size: phoneDrawing,
        backend: refusingSteps,
      );
      await deliver(tester);
      await settle(tester);

      expect(tester.takeException(), diskFull);
      expect(
        {
          'says': toastWords(tester),
          'inFront': toastInFront(),
          'sheets': pausingSheet.evaluate().length,
          'waits': pauseWaits.evaluate().length,
        },
        {
          'says': ['Pause all', "Your PC's disk is full."],
          'inFront': true,
          'sheets': 0,
          'waits': 0,
        },
      );
    },
  );

  testWidgets(
    "Given Pause all's question open on the phone of a PC whose full disk has its server refuse it, "
    "when the question's own Pause all is tapped, "
    "then it still asks, and says the PC's disk is full under its words, with no toast.",
    (tester) async {
      setWindowSize(tester, phoneDrawing);
      await showSteps(tester, PauseStepsPage.running, backend: refusingAsks);
      await openMachineSheet(tester);
      await tester.tap(inMachinePanel(holdButton('Pause all')));
      await settle(tester);

      await tester.tap(sheetButton('Pause all'));
      await deliver(tester);
      await settle(tester);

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
    'Given Pausing all open on the phone, five agents at work, its PC whose disk filled up since, '
    'when Pause now is tapped, '
    "then the toast says the PC's disk is full under Pause now, which can be tapped again.",
    (tester) async {
      setPhoneDrawingSize(tester);
      final backend = await showPauseAll(tester, PauseAllPage.running);
      await openMachineSheet(tester);
      await pullHold(
        tester,
        inMachinePanel(holdButton('Pause all')),
        kind: PointerDeviceKind.touch,
      );
      await tester.ensureVisible(sheetButton('Pause now'));
      await tester.pump();
      backend.pressRefusal = diskFull;

      await tester.tap(sheetButton('Pause now'));
      await deliver(tester);
      await settle(tester);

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

  testWidgets(
    'Given every agent paused by Pause all, on the phone of a PC whose full disk has its server refuse Resume all, '
    "when Resume all is held its whole second at the machine's sheet's foot, "
    "then the toast says the PC's disk is full under Resume all, and every agent is still paused.",
    (tester) async {
      setWindowSize(tester, phoneDrawing);
      await showSteps(tester, PauseStepsPage.paused, backend: refusingSteps);
      await openMachineSheet(tester);

      await pullHold(
        tester,
        inMachinePanel(holdButton('Resume all')),
        kind: PointerDeviceKind.touch,
      );
      await deliver(tester);
      await settle(tester);

      expect(tester.takeException(), diskFull);
      expect(
        {
          'says': toastWords(tester),
          'inFront': toastInFront(),
          'paused': footSays.evaluate().length,
        },
        {
          'says': ['Resume all', "Your PC's disk is full."],
          'inFront': true,
          'paused': 1,
        },
      );
    },
  );

  testWidgets(
    'Given Pausing all open on the phone, its agents to resume after a restart, on a PC whose full disk has its server refuse to change that, '
    'when that switch is tapped, '
    "then the toast says the PC's disk is full under the switch's words, and it reads on again.",
    (tester) async {
      final backend = await pullOnPhone(
        tester,
        PauseStepsPage.running,
        size: phoneDrawing,
        backend: PauseStepsPage.backend,
      );
      await settle(tester);
      backend.resumesAfterRestartFails = diskFull;

      await tester.tap(resumesSwitch);
      await deliver(tester);
      await settle(tester);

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
    "Given Design pages at Claude's capacity until 14:36 and Search on an older Claude Code, on the phone of a PC whose full disk has its server refuse what you press,",
    () {
      testWidgets(
        "when the foot's count is tapped and the sheet's Resume all now, "
        "then the toast says the PC's disk is full under Resume all now, and Design pages still waits for 14:36.",
        (tester) async {
          await openAtInterrupted(
            tester,
            refusingInterrupted(),
            '1 interrupted · next try 14:36',
          );

          await tester.ensureVisible(sheetButton('Resume all now'));
          await tester.pump();
          await tester.tap(sheetButton('Resume all now'));
          await deliver(tester);
          await settle(tester);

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
        "when the foot's count is tapped and the sheet's Update all now, "
        "then the toast says the PC's disk is full under Update all now, and Search is still on 2.1.300.",
        (tester) async {
          await openAtInterrupted(
            tester,
            refusingInterrupted(),
            '1 interrupted · next try 14:36',
          );

          await tester.ensureVisible(sheetButton('Update all now'));
          await tester.pump();
          await tester.tap(sheetButton('Update all now'));
          await deliver(tester);
          await settle(tester);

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
    "Given Search held by Claude's usage limit until 16:00, the sheet open on it on the phone of a PC whose full disk has its server refuse to resume it, "
    "when its row's Resume now is tapped, "
    "then the toast says the PC's disk is full under Search, whose row still offers it.",
    (tester) async {
      await showPhone(tester, refusingHeld());
      // What the foot says opens in as its line comes, its next try's time
      // among it.
      await tester.pump(motionLimit);
      await tester.tap(onFoot(find.textContaining('1 interrupted')));
      await opens(tester);

      await tester.tap(resumeNowOf(ChatState.search.id));
      await deliver(tester);
      await settle(tester);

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
    "Given Claude's subscriptions open in Studio-PC's Providers on the phone, Second a token on Max,",
    () {
      late FakeBackend backend;

      setUp(() => backend = pairedWithStudio(PlansDrawn.machineWith()));

      Future<void> open(WidgetTester tester) async {
        await showPhone(tester, backend);
        await openProvidersSheet(tester);
        await tapInProviders(tester, inProvidersPanel(find.text('Claude')));
      }

      testWidgets(
        'when Second is held, Remove tapped in its question, and the server refuses it, its disk full, '
        "then the toast says the PC's disk is full under Second, which is still there.",
        (tester) async {
          backend.removeRefusal = diskFull;
          await open(tester);
          await tester.longPress(inProvidersPanel(find.text('Second')));
          await settle(tester);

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
    "Given pebble_sync's colour open from its Overview, on the phone of a PC whose full disk has its server refuse to keep it, "
    'when cyan is tapped and its sheet closed, '
    "then the toast says the PC's disk is full under pebble_sync, whose Retry fix is in its purple again.",
    (tester) async {
      await showAgentsPageOnPhone(
        tester,
        ProjectOfYourOwn.backend()..pressRefusal = diskFull,
      );
      await tester.tap(find.text('Projects'));
      await settle(tester);
      await showProject(tester, Projects.pebbleSync.id, page: null);
      await tester.tap(projectView('Overview'));
      await settle(tester);
      await openColour(tester);

      await tester.tap(swatchOf('cyan'));
      await settle(tester);
      await leaveColour(tester);

      expect(tester.takeException(), diskFull);
      expect(
        {
          'says': toastWords(tester),
          'purple':
              shownChats(tester)
                  .firstWhere((chat) => chat.name == ChatState.retryFix.name)
                  .palette ==
              Projects.pebbleSync.palette,
        },
        {
          'says': ['pebble_sync', "Your PC's disk is full."],
          'purple': true,
        },
      );
    },
  );

  testWidgets(
    'Given the review of PR #212 closed as the PR merged, on the phone of a PC whose full disk has its server refuse to reopen it, '
    'when Open review is tapped and Reopen at its foot, '
    "then the toast says the PC's disk is full under Reopen, which can be tapped again.",
    (tester) async {
      final backend = ReviewPage.backend(
        review: PullReview.closedReview(),
        view: ReviewPage.viewOf([
          ReviewPage.note,
          PullReview.closeAs(ReviewClose.merged),
        ]),
      )..pressRefusal = diskFull;
      await openReviewOnPhone(tester, backend);
      final reopen = inReview(
        find.widgetWithText(Button, ReopenReviewButton.label),
      );

      await tester.tap(reopen);
      await letPageSettle(tester);

      expect(tester.takeException(), diskFull);
      expect(
        {
          'says': toastWords(tester),
          'again': tester.widget<Button>(reopen).onPressed != null,
        },
        {
          'says': ['Reopen', "Your PC's disk is full."],
          'again': true,
        },
      );
    },
  );

  testWidgets(
    'Given Design pages open, its agent waiting for you after 6 hours of tries at capacity, on the phone of a PC whose full disk has its server refuse to resume it, '
    "when you press its card's Resume, "
    "then the toast says the PC's disk is full under Design pages, whose card still offers Resume.",
    (tester) async {
      await stops.showOnPhone(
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
