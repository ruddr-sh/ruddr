import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../shell/copy_test.dart' show click;
import '../shell/notes_test.dart' show textField;
import '../shell/post_issue_test.dart' show actionIn, fieldOf, post, postSheet;
import 'app.dart' show deliver;
import 'motion.dart' show settle;

// A note's Post as an issue that nothing answered as Ruddr closed (A640), on
// both devices.

/// Opens the note [card] finds and clicks its Post as an issue, with a mouse
/// that goes then, so that the window can start again.
Future<void> opensPost(WidgetTester tester, Finder card) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  await click(tester, mouse, textField(card));
  await settle(tester);
  await click(tester, mouse, actionIn(card, 'Post as an issue'));
  await settle(tester);
  await mouse.removePointer();
  await settle(tester);
}

/// Writes [title] and [text] in the sheet open, presses Post, and hears
/// nothing of it yet.
Future<void> postsAs(
  WidgetTester tester, {
  required String title,
  required String text,
}) async {
  await tester.enterText(fieldOf('Title'), title);
  await tester.enterText(fieldOf('Text'), text);
  await tester.pump();
  await tester.tap(post);
  await tester.pump();
}

/// Presses Post in the sheet open, as it stands, and hears what comes of it.
Future<void> postsAgain(WidgetTester tester) async {
  await tester.tap(post);
  await deliver(tester);
  await settle(tester);
}

/// Closes the sheet open with its Cancel.
Future<void> closesSheet(WidgetTester tester) async {
  await tester.tap(
    find.descendant(of: postSheet, matching: find.text('Cancel')),
  );
  await settle(tester);
}

/// What the sheet open holds, and whether it says [says].
({String title, String text, bool says}) sheetHolds(
  WidgetTester tester, {
  required String says,
}) => (
  title: tester.widget<EditableText>(fieldOf('Title')).controller.text,
  text: tester.widget<EditableText>(fieldOf('Text')).controller.text,
  says: find
      .descendant(of: postSheet, matching: find.text(says))
      .evaluate()
      .isNotEmpty,
);

/// The issues [backend] made, by their titles, and how many ids they were
/// asked under.
({List<String> made, int ids}) issuesMade(FakeBackend backend) => (
  made: [for (final (_, :title, body: _) in backend.postedIssues) title],
  ids: backend.noteSendIds.toSet().length,
);
