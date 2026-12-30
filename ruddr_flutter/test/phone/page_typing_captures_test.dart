import 'dart:ui' show Brightness;

import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/harbor_page.dart';
import '../support/page_field.dart';
import '../support/pages.dart';
import '../support/phone.dart' show lowerKeyboard, phoneDrawing;
import '../support/phone_typing.dart';
import '../support/semantics.dart';
import '../support/system.dart';

// Captures of a page typed in on the phone, beside design page 151's states: the pen,
// typing, your changes and saved (A762).

const _note = 'The gauge is read by hand on Sundays.';
const _bar = 'Sound the bar, where the sand moves in winter';

/// Opens the harbor's page on the phone, and types after the note's last word, the
/// keyboard up.
Future<void> _write(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await readOnPhone(tester, harborPage);
  await writeWithPen(tester, _note, before: '.');
  await SystemKeyboard(tester).type(' and holidays');
  await letPageSettle(tester);
  await touchOn(
    tester,
    beforeLetter(tester, _noteTyped, _noteTyped.indexOf('.')),
  );
  await letPageSettle(tester);
}

const _noteTyped = 'The gauge is read by hand on Sundays and holidays.';

/// And types in the list's second item, the keyboard gone again.
Future<void> _writeTwice(WidgetTester tester, Brightness brightness) async {
  await _write(tester, brightness);
  await lowerKeyboard(tester, phoneKeyboard);
  await touchOn(tester, beforeLetter(tester, _bar, _bar.indexOf('winter')));
  await SystemKeyboard(tester).type('early ');
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  // A caret doesn't blink while it's captured.
  setUp(() => EditableText.debugDeterministicCursor = true);

  tearDown(() => EditableText.debugDeterministicCursor = false);

  testWidgets("Given a harbor's page on the phone, in the light theme, "
      'when its pen is tapped and the window is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await readOnPhone(tester, harborPage);

    await tapInHead(tester, 'Edit');
    final size = await captureWindow(tester, 'a762/pen.light');

    expect(size, phoneDrawing);
  });

  testWidgets("Given a harbor's page on the phone, in the dark theme, "
      'when its pen is tapped and the window is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await readOnPhone(tester, harborPage);

    await tapInHead(tester, 'Edit');
    final size = await captureWindow(tester, 'a762/pen.dark');

    expect(size, phoneDrawing);
  });

  testWidgets(
    "Given a harbor's page typed in on the phone, the keyboard up, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _write(tester, Brightness.light);

      final size = await captureWindow(tester, 'a762/type.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a harbor's page typed in on the phone, the keyboard up, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _write(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a762/type.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a harbor's page with two changes of yours on the phone, in the light theme, "
    'when its count is tapped and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _writeTwice(tester, Brightness.light);

      await tester.tap(inPhoneHead(find.text('2 changes')));
      await letPageSettle(tester);
      final size = await captureWindow(tester, 'a762/changes.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a harbor's page with two changes of yours on the phone, in the dark theme, "
    'when its count is tapped and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _writeTwice(tester, Brightness.dark);

      await tester.tap(inPhoneHead(find.text('2 changes')));
      await letPageSettle(tester);
      final size = await captureWindow(tester, 'a762/changes.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a harbor's page with two changes of yours on the phone, in the light theme, "
    'when it is saved and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _writeTwice(tester, Brightness.light);

      await tester.tap(inPhoneHead(find.text('Save as v2')));
      await letPageSettle(tester);
      final size = await captureWindow(tester, 'a762/saved.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a harbor's page with two changes of yours on the phone, in the dark theme, "
    'when it is saved and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _writeTwice(tester, Brightness.dark);

      await tester.tap(inPhoneHead(find.text('Save as v2')));
      await letPageSettle(tester);
      final size = await captureWindow(tester, 'a762/saved.dark');

      expect(size, phoneDrawing);
    },
  );
}
