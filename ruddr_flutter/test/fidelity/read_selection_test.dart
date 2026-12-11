import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/changes_state.dart';
import 'package:ruddr_flutter/src/shell/whats_new.dart';

import '../phone/selection_drag_test.dart' show longPressAt;
import '../shell/state_list_test.dart' show openSyncV2;
import '../shell/whats_new_test.dart' show startWith;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/changes_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/selection.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';

// What you read, selected outside the chat's thread (L144): What's new's
// first change with its menu, Search beside Copy; your message in a
// thread's card; the state's line and its first item; and What's new on
// the phone after a long press, each in both themes.

/// What's new's first change.
final firstChange = find.descendant(
  of: find.byType(WhatsNewSheet),
  matching: find.text(PageChanges.bold.text),
);

/// What's new over the window in [brightness], its first change selected
/// and its menu open.
Future<void> drawWhatsNew(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startWith(tester, PageChanges.afterReopen);
  await dragAcross(tester, from: firstChange, to: firstChange);
  await rightClick(tester, firstChange);
  await tester.pump(motionLimit);
}

/// A context with no window whole in the Threads panel in [brightness],
/// your "Good. And the phone?" selected.
Future<void> drawThread(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startThreaded(tester, Threaded.backend());
  await tapThenSettle(tester, pillOf(Threaded.context));
  final yours = find.descendant(
    of: cardOf(Threaded.context),
    matching: find.text('Good. And the phone?', findRichText: true),
  );
  await dragAcross(tester, from: yours, to: yours);
  await tester.pump(motionLimit);
}

/// The state of Sync v2 working alone, open in [brightness], its line and
/// its first item's title selected.
Future<void> drawState(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await openSyncV2(tester, StatePage.backend(chats: StatePage.alone));
  await dragAcross(
    tester,
    from: inState(find.text('3 new since you read it at 16:30')),
    to: inState(find.text('Conflict resolution')),
  );
  await tester.pump(motionLimit);
}

/// What's new's sheet over Home on the phone in [brightness], its first
/// change's first word long-pressed, its handles and menu showing.
Future<void> drawPhone(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: FakeBackend(chats: ChatState.atRest),
    overrides: [
      changesAtStartProvider.overrideWithValue(PageChanges.afterReopen),
    ],
  );
  await settle(tester);
  final touch = await longPressAt(
    tester,
    tester.getRect(firstChange).topLeft + const Offset(8, 8),
  );
  await touch.up();
  await settle(tester);
}

void main() {
  testWidgets("Given What's new's first change selected, its menu open, "
      'in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawWhatsNew(tester, Brightness.light);

    final size = await captureWindow(tester, 'selected-whats-new.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given What's new's first change selected, its menu open, "
      'in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawWhatsNew(tester, Brightness.dark);

    final size = await captureWindow(tester, 'selected-whats-new.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given your message selected in a thread's card, "
      'in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawThread(tester, Brightness.light);

    final size = await captureWindow(tester, 'selected-thread.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given your message selected in a thread's card, "
      'in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawThread(tester, Brightness.dark);

    final size = await captureWindow(tester, 'selected-thread.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given the line and first item selected in the state of a chat working alone, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawState(tester, Brightness.light);

      final size = await captureWindow(tester, 'selected-state.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the line and first item selected in the state of a chat working alone, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawState(tester, Brightness.dark);

      final size = await captureWindow(tester, 'selected-state.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets("Given What's new's first word long-pressed on the phone, "
      'in the light theme, '
      'when the screen is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    await drawPhone(tester, Brightness.light);

    final size = await captureWindow(tester, 'selected-phone-whats-new.light');

    expect(size, phoneDrawing);
  });

  testWidgets("Given What's new's first word long-pressed on the phone, "
      'in the dark theme, '
      'when the screen is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    await drawPhone(tester, Brightness.dark);

    final size = await captureWindow(tester, 'selected-phone-whats-new.dark');

    expect(size, phoneDrawing);
  });
}
