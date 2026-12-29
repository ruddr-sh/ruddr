import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/captures.dart';
import '../support/drafts_in_place.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'review_github_threads_test.dart' show gitHubCard;

// Captures of a draft for GitHub edited where it stands in a long thread
// (L727), before its Edit, as it begins and with four more lines, for the
// coordinator to hold beside each other.

FakeBackend get _longReply => replyDraftedReading(
  'It returns so that a second pick of the same model keeps nothing: `_keep` writes the settings file each time.\n\n'
  'Three places read it:\n\n'
  '- the picker, as it opens\n'
  '- the card of a new chat\n'
  '- a role\'s, in Roles and teams\n\n'
  'None of them writes it back, so the early return is safe there, and the test under the picker holds it.',
);

/// Presses the draft's Edit, where it stands.
Future<void> _edit(WidgetTester tester) async {
  final edit = find.descendant(
    of: gitHubCard,
    matching: find.bySemanticsLabel('Edit'),
  );
  await tester.tap(edit, kind: PointerDeviceKind.mouse);
  await letPageSettle(tester);
}

Future<void> _addFourLines(WidgetTester tester) async {
  final field = tester.state<EditableTextState>(draftFieldIn(gitHubCard));
  final text =
      '${field.textEditingValue.text}\n\nOne more thing:\n- the first\n- the second';
  field.updateEditingValue(
    TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    ),
  );
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    "Given tvaldez's thread holding a long draft of your reply, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(tester, _longReply);
      await openReviewOnFile(tester, 'picker.dart');
      await openWhole(tester, gitHubCard);

      final size = await captureWindow(tester, 'draft-in-place-before.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the long draft of your reply in tvaldez's thread, its Edit pressed, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(tester, _longReply);
      await openReviewOnFile(tester, 'picker.dart');
      await openWhole(tester, gitHubCard);
      await _edit(tester);

      final size = await captureWindow(tester, 'draft-in-place-begun.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the long draft of your reply in tvaldez's thread, its Edit pressed and four lines added, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(tester, _longReply);
      await openReviewOnFile(tester, 'picker.dart');
      await openWhole(tester, gitHubCard);
      await _edit(tester);
      await _addFourLines(tester);

      final size = await captureWindow(tester, 'draft-in-place-longer.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given tvaldez's thread holding a long draft of your reply, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(tester, _longReply);
      await openReviewOnFile(tester, 'picker.dart');
      await openWhole(tester, gitHubCard);

      final size = await captureWindow(tester, 'draft-in-place-before.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the long draft of your reply in tvaldez's thread, its Edit pressed, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(tester, _longReply);
      await openReviewOnFile(tester, 'picker.dart');
      await openWhole(tester, gitHubCard);
      await _edit(tester);

      final size = await captureWindow(tester, 'draft-in-place-begun.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the long draft of your reply in tvaldez's thread, its Edit pressed and four lines added, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(tester, _longReply);
      await openReviewOnFile(tester, 'picker.dart');
      await openWhole(tester, gitHubCard);
      await _edit(tester);
      await _addFourLines(tester);

      final size = await captureWindow(tester, 'draft-in-place-longer.dark');

      expect(size, desktopDrawing);
    },
  );
}
