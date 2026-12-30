import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/phone/phone_shell.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/hold_button.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/pause_all.dart';
import '../support/pause_all_fixtures.dart';
import '../support/phone.dart';
import '../support/system.dart';
import '../support/buttons.dart';

// L129: Pause all leaves Home's foot (design page 21: Its foot, The
// machine; phone.md, *Pause all leaves Home's foot*): the foot keeps the
// machine's line alone, and the machine's sheet, the Machine panel at the
// phone's size, has Pause all at its foot.

/// The hold at the machine's sheet's foot that reads [label] at rest.
Finder sheetHold(String label) => inMachinePanel(holdButton(label));

/// The words after [hold]'s, muted, as the chats it pulls.
String? detailOf(WidgetTester tester, Finder hold) => tester
    .widget<Button>(find.descendant(of: hold, matching: find.byType(Button)))
    .detail;

/// Stands the phone at its drawing's size and starts the app on [chats], as
/// Pause all's page has them.
Future<FakeBackend> showPhonePauseAll(
  WidgetTester tester,
  List<Chat> chats,
) async {
  setPhoneDrawingSize(tester);
  final backend = await showPauseAll(tester, chats);
  await settle(tester);
  return backend;
}

void main() {
  testWidgets('Given the phone, every agent at rest, '
      'when Home shows, '
      'then its foot holds no hold button, Pause all gone from it.', (
    tester,
  ) async {
    await showPhonePauseAll(tester, PauseAllPage.atRest);

    expect(onFoot(find.byType(HoldButton)), findsNothing);
  });

  group('Given the phone, every agent at rest,', () {
    testWidgets(
      "when the machine's sheet opens, "
      "then Pause all stands under every figure's words, across the sheet but for its sides, and Ruddr's version under it, at the foot.",
      (tester) async {
        await showPhonePauseAll(tester, PauseAllPage.atRest);

        await openMachineSheet(tester);

        final hold = sheetHold('Pause all');
        final drawn = tester.getRect(hold);
        final version = tester.getRect(inMachinePanel(find.text('Ruddr')));
        final lowest = [
          for (final words in inMachinePanel(find.byType(RichText)).evaluate())
            if (words.findAncestorWidgetOfExactType<HoldButton>() == null &&
                tester.getRect(find.byWidget(words.widget)).top < version.top)
              tester.getRect(find.byWidget(words.widget)).bottom,
        ].reduce(math.max);
        final sheet = tester.getRect(machinePanel);
        final side = SheetSizes.side * PhoneShell.zoom;
        expect(drawn.top, greaterThan(lowest));
        expect(drawn.left - sheet.left, moreOrLessEquals(side));
        expect(sheet.right - drawn.right, moreOrLessEquals(side));
        expect(version.top, greaterThan(drawn.bottom));
      },
    );

    testWidgets(
      "when the machine's sheet opens, "
      'then Pause all says the 16 agents it pauses, members included, and none working.',
      (tester) async {
        await showPhonePauseAll(tester, PauseAllPage.atRest);

        await openMachineSheet(tester);

        expect(detailOf(tester, sheetHold('Pause all')), '· 16 agents');
      },
    );

    testWidgets(
      "when the machine's sheet opens and Retry fix's agent starts working, "
      'then Pause all says 1 of its 16 agents is working.',
      (tester) async {
        final backend = await showPhonePauseAll(tester, PauseAllPage.atRest);
        await openMachineSheet(tester);

        backend.chats = [
          for (final chat in PauseAllPage.atRest)
            chat.id == ChatState.retryFix.id
                ? chat.copyWith(state: AgentState.working, word: 'working')
                : chat,
        ];
        await deliver(tester);

        expect(
          detailOf(tester, sheetHold('Pause all')),
          '· 16 agents (1 working)',
        );
      },
    );

    testWidgets(
      "when the machine's sheet opens, Retry fix's agent starts working, and its row then says pausing, its turn going on, "
      'then Pause all says none of its 16 agents is working.',
      (tester) async {
        final backend = await showPhonePauseAll(tester, PauseAllPage.atRest);
        await openMachineSheet(tester);

        backend.chats = [
          for (final chat in PauseAllPage.atRest)
            chat.id == ChatState.retryFix.id
                ? chat.copyWith(state: AgentState.working, word: 'working')
                : chat,
        ];
        await deliver(tester);
        backend.chats = [
          for (final chat in PauseAllPage.atRest)
            chat.id == ChatState.retryFix.id
                ? chat.copyWith(
                    state: AgentState.working,
                    word: 'working',
                    pausing: true,
                  )
                : chat,
        ];
        await deliver(tester);

        expect(detailOf(tester, sheetHold('Pause all')), '· 16 agents');
      },
    );

    testWidgets("when the machine's sheet opens, "
        'then it is titled Machine, with no Close.', (tester) async {
      await showPhonePauseAll(tester, PauseAllPage.atRest);

      await openMachineSheet(tester);

      expect(
        (
          title: find
              .descendant(
                of: find.byType(SheetTitle),
                matching: find.text('Machine'),
              )
              .evaluate()
              .length,
          close: inMachinePanel(findGlyph(Glyphs.x)).evaluate().length,
        ),
        (title: 1, close: 0),
      );
    });
  });

  group(
    "Given the phone, Retry fix's agent working, every other agent at rest,",
    () {
      late List<Chat> chats;

      setUp(
        () => chats = [
          for (final chat in PauseAllPage.atRest)
            chat.id == ChatState.retryFix.id
                ? chat.copyWith(state: AgentState.working, word: 'working')
                : chat,
        ],
      );

      testWidgets(
        "when the machine's sheet opens and Retry fix's agent stops working, "
        'then Pause all says its 16 agents, none working.',
        (tester) async {
          final backend = await showPhonePauseAll(tester, chats);
          await openMachineSheet(tester);

          backend.chats = PauseAllPage.atRest;
          await deliver(tester);

          expect(detailOf(tester, sheetHold('Pause all')), '· 16 agents');
        },
      );
    },
  );

  testWidgets("Given the phone, the team's 16 agents live, 5 of them working, "
      "when the machine's sheet opens, "
      'then Pause all says the 16 agents it pauses, then the 5 working.', (
    tester,
  ) async {
    await showPhonePauseAll(tester, PauseAllPage.running);

    await openMachineSheet(tester);

    expect(detailOf(tester, sheetHold('Pause all')), '· 16 agents (5 working)');
  });

  testWidgets("Given the phone, Retry fix's agent the only one live, at rest, "
      "when the machine's sheet opens, "
      'then Pause all says 1 agent.', (tester) async {
    await showPhonePauseAll(tester, [
      for (final chat in PauseAllPage.atRest)
        chat.id == ChatState.retryFix.id ? chat : chat.copyWith(agentId: null),
    ]);

    await openMachineSheet(tester);

    expect(detailOf(tester, sheetHold('Pause all')), '· 1 agent');
  });

  testWidgets(
    "Given the phone, Search's coordinator compacting, every other agent at rest, "
    "when Pause all is held its whole second at the machine's sheet's foot, "
    "then the machine's sheet goes and Pause all's sheet stands in its place.",
    (tester) async {
      await showPhonePauseAll(tester, PauseAllPage.compacting);
      await openMachineSheet(tester);

      await holdUntilShows(
        tester,
        sheetHold('Pause all'),
        pausingSheet,
        kind: PointerDeviceKind.touch,
      );
      await settle(tester);

      expect(
        (
          machine: machinePanel.evaluate().length,
          pausing: pausingSheet.evaluate().length,
        ),
        (machine: 0, pausing: 1),
      );
    },
  );

  testWidgets('Given the phone, every agent paused by Pause all, '
      "when the machine's sheet opens, "
      'then Resume all stands at its foot, saying the 16 agents it holds.', (
    tester,
  ) async {
    await showPhonePauseAll(tester, PauseAllPage.paused);

    await openMachineSheet(tester);

    expect(
      (
        pause: sheetHold('Pause all').evaluate().length,
        resume: detailOf(tester, sheetHold('Resume all')),
      ),
      (pause: 0, resume: '· 16 agents'),
    );
  });

  testWidgets('Given the phone, every agent paused by Pause all, '
      "when the machine's sheet opens, "
      'then Resume all stands on the ink with round ends, as Send.', (
    tester,
  ) async {
    await showPhonePauseAll(tester, PauseAllPage.paused);

    await openMachineSheet(tester);

    final hold = sheetHold('Resume all');
    expect(faceOf(tester, hold), inkFace(paletteOf(tester, hold)));
  });

  testWidgets(
    'Given the phone, every agent paused by Pause all, '
    "when Resume all is tapped at the machine's sheet's foot, "
    'then it says "Hold to resume" for a moment, as on the desktop, then Resume all again, and brings none back.',
    (tester) async {
      final backend = await showPhonePauseAll(tester, PauseAllPage.paused);
      await openMachineSheet(tester);
      final hold = sheetHold('Resume all');

      await tester.tap(hold);
      await tester.pump();
      final said = holdSays(tester, hold);
      await tester.pump(HoldButton.hintFor);
      final after = holdSays(tester, hold);

      expect([said, after], ['Hold to resume', 'Resume all']);
      expect(backend.resumeAlls, 0);
    },
  );

  testWidgets(
    "Given the phone, every agent at rest on a server that can't ask first, "
    "when Pause all is tapped at the machine's sheet's foot, "
    'then it says "Hold to pause" for a moment, as on the desktop, then Pause all again.',
    (tester) async {
      await showPhonePauseAll(tester, PauseAllPage.atRest);
      await openMachineSheet(tester);
      final hold = sheetHold('Pause all');

      await tester.tap(hold);
      await tester.pump();
      final said = holdSays(tester, hold);
      await tester.pump(HoldButton.hintFor);
      final after = holdSays(tester, hold);

      expect([said, after], ['Hold to pause', 'Pause all']);
      expect(pausingSheet, findsNothing);
    },
  );

  testWidgets('Given the phone, every agent paused by Pause all, '
      "when Resume all is held half its second at the machine's sheet's foot, "
      "then its fill reads on the ink, in its words' tint.", (tester) async {
    await showPhonePauseAll(tester, PauseAllPage.paused);
    await openMachineSheet(tester);
    final hold = sheetHold('Resume all');
    final palette = paletteOf(tester, hold);

    final press = await pressOn(tester, hold, kind: PointerDeviceKind.touch);
    await tester.pump();
    await tester.pump(Motion.holdFor ~/ 2);
    final ground = holdGroundOf(tester, hold);
    await press.cancel();
    await settle(tester);

    expect(ground, (
      filled: Color.alphaBlend(
        palette.page.withValues(alpha: .22),
        palette.ink,
      ),
      rest: palette.ink,
    ));
  });

  testWidgets('Given the phone, every agent paused by Pause all, '
      "when Resume all is held its whole second at the machine's sheet's foot, "
      "then the machine's sheet goes and Resume all is asked once.", (
    tester,
  ) async {
    final backend = await showPhonePauseAll(tester, PauseAllPage.paused);
    await openMachineSheet(tester);

    await pullHold(
      tester,
      sheetHold('Resume all'),
      kind: PointerDeviceKind.touch,
    );
    await settle(tester);

    expect(
      (machine: machinePanel.evaluate().length, asked: backend.resumeAlls),
      (machine: 0, asked: 1),
    );
  });

  group("Given Home's foot and the machine drawn on design page 21,", () {
    // Captures beside the page's states, light and dark, over a bar.
    void overBars(WidgetTester tester, Brightness theme) {
      setSystemBrightness(tester, theme);
      const bars = FakeViewPadding(top: 30, bottom: 24);
      tester.view.padding = bars;
      tester.view.viewPadding = bars;
      addTearDown(tester.view.reset);
    }

    // [chats] at the phone drawing's size, the machine as the page reads it.
    Future<void> drawn(WidgetTester tester, List<Chat> chats) async {
      setPhoneDrawingSize(tester);
      await showPauseAll(
        tester,
        chats,
        backend: (chats, clock) => FakeBackend(
          chats: chats,
          projects: Projects.all,
          clock: clock,
          machine: MachinePage.drawn,
        ),
      );
      await settle(tester);
    }

    testWidgets("when Home's foot is captured in the light theme, "
        "then the capture is the phone's drawing's size.", (tester) async {
      overBars(tester, Brightness.light);
      await drawn(tester, PauseAllPage.atRest);

      expect(await captureWindow(tester, 'l129/foot.light'), phoneDrawing);
    });

    testWidgets("when Home's foot is captured in the dark theme, "
        "then the capture is the phone's drawing's size.", (tester) async {
      overBars(tester, Brightness.dark);
      await drawn(tester, PauseAllPage.atRest);

      expect(await captureWindow(tester, 'l129/foot.dark'), phoneDrawing);
    });

    testWidgets("when Home's foot is captured paused in the light theme, "
        "then the capture is the phone's drawing's size.", (tester) async {
      overBars(tester, Brightness.light);
      await drawn(tester, PauseAllPage.paused);

      expect(
        await captureWindow(tester, 'l129/foot-paused.light'),
        phoneDrawing,
      );
    });

    testWidgets("when Home's foot is captured paused in the dark theme, "
        "then the capture is the phone's drawing's size.", (tester) async {
      overBars(tester, Brightness.dark);
      await drawn(tester, PauseAllPage.paused);

      expect(
        await captureWindow(tester, 'l129/foot-paused.dark'),
        phoneDrawing,
      );
    });

    testWidgets("when the machine's sheet is captured in the light theme, "
        "then the capture is the phone's drawing's size.", (tester) async {
      overBars(tester, Brightness.light);
      await drawn(tester, PauseAllPage.atRest);
      await openMachineSheet(tester);

      expect(await captureWindow(tester, 'l129/machine.light'), phoneDrawing);
    });

    testWidgets("when the machine's sheet is captured in the dark theme, "
        "then the capture is the phone's drawing's size.", (tester) async {
      overBars(tester, Brightness.dark);
      await drawn(tester, PauseAllPage.atRest);
      await openMachineSheet(tester);

      expect(await captureWindow(tester, 'l129/machine.dark'), phoneDrawing);
    });

    testWidgets(
      "when the machine's sheet is captured paused in the light theme, "
      "then the capture is the phone's drawing's size.",
      (tester) async {
        overBars(tester, Brightness.light);
        await drawn(tester, PauseAllPage.paused);
        await openMachineSheet(tester);

        expect(
          await captureWindow(tester, 'l129/machine-paused.light'),
          phoneDrawing,
        );
      },
    );

    testWidgets(
      "when the machine's sheet is captured paused in the dark theme, "
      "then the capture is the phone's drawing's size.",
      (tester) async {
        overBars(tester, Brightness.dark);
        await drawn(tester, PauseAllPage.paused);
        await openMachineSheet(tester);

        expect(
          await captureWindow(tester, 'l129/machine-paused.dark'),
          phoneDrawing,
        );
      },
    );

    testWidgets(
      "when the machine's sheet is captured with the team's 5 agents working in the light theme, "
      "then the capture is the phone's drawing's size.",
      (tester) async {
        overBars(tester, Brightness.light);
        await drawn(tester, PauseAllPage.running);
        await openMachineSheet(tester);

        expect(
          await captureWindow(tester, 'l137/machine-working.light'),
          phoneDrawing,
        );
      },
    );

    testWidgets(
      "when the machine's sheet is captured with the team's 5 agents working in the dark theme, "
      "then the capture is the phone's drawing's size.",
      (tester) async {
        overBars(tester, Brightness.dark);
        await drawn(tester, PauseAllPage.running);
        await openMachineSheet(tester);

        expect(
          await captureWindow(tester, 'l137/machine-working.dark'),
          phoneDrawing,
        );
      },
    );
  });
}
