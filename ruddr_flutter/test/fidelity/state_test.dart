import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/phone.dart';
import '../support/quiet_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart';

void main() {
  testWidgets(
    'Given Round 2 at rest, S24 and A24 changed as it showed, its strip reading its headline with 2 new, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      final backend = QuietPage.backend(state: QuietPage.beforeRest);
      await showRound2(tester, backend);
      await tellRound2(tester, backend, QuietPage.atRest);

      final size = await captureWindow(tester, 'state-rest.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Round 2 at rest, S24 and A24 changed as it showed, its strip reading its headline with 2 new, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      final backend = QuietPage.backend(state: QuietPage.beforeRest);
      await showRound2(tester, backend);
      await tellRound2(tester, backend, QuietPage.atRest);

      final size = await captureWindow(tester, 'state-rest.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Round 2\'s state open over its thread, S24 and A24 changed as it showed, S24 unfolded, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      final backend = QuietPage.backend(state: QuietPage.beforeRest);
      await showRound2(tester, backend);
      await tellRound2(tester, backend, QuietPage.atRest);
      await openState(tester);
      await tapAndLetEnd(tester, inState(find.text('S24 · Pause one agent')));

      final size = await captureWindow(tester, 'state-open.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Round 2\'s state open over its thread, S24 and A24 changed as it showed, S24 unfolded, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      final backend = QuietPage.backend(state: QuietPage.beforeRest);
      await showRound2(tester, backend);
      await tellRound2(tester, backend, QuietPage.atRest);
      await openState(tester);
      await tapAndLetEnd(tester, inState(find.text('S24 · Pause one agent')));

      final size = await captureWindow(tester, 'state-open.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Round 2\'s state open over its thread, scrolled to Done and its Clear all, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await showRound2(tester, QuietPage.backend());
      await openState(tester);
      await tester.ensureVisible(inState(find.text('Clear all')));
      await letMotionEnd(tester);

      final size = await captureWindow(tester, 'state-done.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Round 2\'s state open over its thread, scrolled to Done and its Clear all, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await showRound2(tester, QuietPage.backend());
      await openState(tester);
      await tester.ensureVisible(inState(find.text('Clear all')));
      await letMotionEnd(tester);

      final size = await captureWindow(tester, 'state-done.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Round 2 opened with four blocks changed since you looked, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await showRound2(
        tester,
        QuietPage.backend(
          state: QuietPage.since,
          thread: QuietPage.threadSince,
          chats: QuietPage.chatsSince,
          decisions: QuietPage.decisionsAt(QuietPage.sinceAt),
        ),
        at: QuietPage.sinceAt,
      );

      final size = await captureWindow(tester, 'state-since.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Round 2 opened with four blocks changed since you looked, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await showRound2(
        tester,
        QuietPage.backend(
          state: QuietPage.since,
          thread: QuietPage.threadSince,
          chats: QuietPage.chatsSince,
          decisions: QuietPage.decisionsAt(QuietPage.sinceAt),
        ),
        at: QuietPage.sinceAt,
      );

      final size = await captureWindow(tester, 'state-since.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Round 2\'s run open at rest, ending on its state\'s lines, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      final backend = QuietPage.backend(state: QuietPage.beforeRest);
      await showRound2(tester, backend);
      await tellRound2(tester, backend, QuietPage.atRest);
      await tapAndLetEnd(tester, inThread(find.text(QuietPage.restingLine)));

      final size = await captureWindow(tester, 'state-run.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Round 2\'s run open at rest, ending on its state\'s lines, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      final backend = QuietPage.backend(state: QuietPage.beforeRest);
      await showRound2(tester, backend);
      await tellRound2(tester, backend, QuietPage.atRest);
      await tapAndLetEnd(tester, inThread(find.text(QuietPage.restingLine)));

      final size = await captureWindow(tester, 'state-run.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Home on the phone, Round 2\'s row reading its headline, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhoneHome(
        tester,
        QuietPage.backend(
          chats: QuietPage.phoneChats,
          decisions: QuietPage.phoneDecisions,
        ),
      );

      final size = await captureWindow(tester, 'phone-state-home.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Home on the phone, Round 2\'s row reading its headline, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPhoneHome(
        tester,
        QuietPage.backend(
          chats: QuietPage.phoneChats,
          decisions: QuietPage.phoneDecisions,
        ),
      );

      final size = await captureWindow(tester, 'phone-state-home.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Round 2 on the phone, S24 and A24 changed as it showed, its strip under the app bar, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = QuietPage.backend(
        state: QuietPage.beforeRest,
        chats: QuietPage.phoneChats,
        decisions: QuietPage.phoneDecisions,
        thread: QuietPage.phoneThread,
      );
      await showRound2OnPhone(tester, backend);
      await tellRound2(tester, backend, QuietPage.atRest);

      final size = await captureWindow(tester, 'phone-state-chat.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Round 2 on the phone, S24 and A24 changed as it showed, its strip under the app bar, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = QuietPage.backend(
        state: QuietPage.beforeRest,
        chats: QuietPage.phoneChats,
        decisions: QuietPage.phoneDecisions,
        thread: QuietPage.phoneThread,
      );
      await showRound2OnPhone(tester, backend);
      await tellRound2(tester, backend, QuietPage.atRest);

      final size = await captureWindow(tester, 'phone-state-chat.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Round 2\'s state open on the phone, S24 and A24 changed as it showed, S24 unfolded, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = QuietPage.backend(
        state: QuietPage.beforeRest,
        chats: QuietPage.phoneChats,
        decisions: QuietPage.phoneDecisions,
        thread: QuietPage.phoneThread,
      );
      await showRound2OnPhone(tester, backend);
      await tellRound2(tester, backend, QuietPage.atRest);
      await openState(tester);
      await tapAndLetEnd(tester, inState(find.text('S24 · Pause one agent')));

      final size = await captureWindow(tester, 'phone-state-open.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Round 2\'s state open on the phone, S24 and A24 changed as it showed, S24 unfolded, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = QuietPage.backend(
        state: QuietPage.beforeRest,
        chats: QuietPage.phoneChats,
        decisions: QuietPage.phoneDecisions,
        thread: QuietPage.phoneThread,
      );
      await showRound2OnPhone(tester, backend);
      await tellRound2(tester, backend, QuietPage.atRest);
      await openState(tester);
      await tapAndLetEnd(tester, inState(find.text('S24 · Pause one agent')));

      final size = await captureWindow(tester, 'phone-state-open.dark');

      expect(size, phoneDrawing);
    },
  );
}
