import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/chat_composer.dart' show ChatComposer;
import 'package:ruddr_flutter/src/shell/chat_threads.dart'
    show ReplyCard, ThreadBox;
import 'package:ruddr_flutter/src/shell/composer.dart' show MessageBox;
import 'package:ruddr_flutter/src/shell/decision_view.dart' show DecisionPane;
import 'package:ruddr_flutter/src/shell/file_threads.dart' show NewFileNote;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PagePane;
import 'package:ruddr_flutter/src/shell/review_pane.dart' show ReviewPane;

import 'app.dart' show deliver;
import 'images.dart' show drawnInField;
import 'motion.dart';

/// A window with room for a chat and its side panel, one with room for one
/// of them, and one as narrow as the phone's frame.
const besideWindow = Size(1280, 915);
const halfWindow = Size(900, 915);
const narrowWindow = Size(500, 915);

/// Makes the window as big as [to] and draws it once there, what it moves
/// still to come, as what you press right after finds it.
Future<void> resizeNow(WidgetTester tester, Size to) async {
  tester.view.physicalSize = to;
  await tester.pump();
}

/// Makes the window as big as [to], and waits out what it moves.
Future<void> resizeTo(WidgetTester tester, Size to) async {
  await resizeNow(tester, to);
  await tester.pump(motionLimit);
  await tester.pump();
}

/// What a box is of, as far as where the keys stand.
enum BoxOf {
  chat,
  decision,
  thread,
  newThread,
  review,
  page,
  fileNote,
  another,
}

/// The box the keys stand in, with what's written in it and how far in it
/// your cursor stands; null while they stand in none.
({BoxOf of, String words, int cursor})? boxWithKeys(WidgetTester tester) {
  final context = FocusManager.instance.primaryFocus?.context;
  final field = context?.findAncestorStateOfType<EditableTextState>();
  if (field == null) return null;
  bool within<T extends Widget>() =>
      field.context.findAncestorWidgetOfExactType<T>() != null;
  final value = field.textEditingValue;
  return (
    of: !within<MessageBox>()
        ? BoxOf.another
        : within<ChatComposer>()
        ? BoxOf.chat
        : within<ReplyCard>()
        ? BoxOf.newThread
        : within<ThreadBox>()
        ? BoxOf.thread
        : within<ReviewPane>()
        ? BoxOf.review
        : within<PagePane>()
        ? BoxOf.page
        : within<NewFileNote>()
        ? BoxOf.fileNote
        : within<DecisionPane>()
        ? BoxOf.decision
        : BoxOf.another,
    words: value.text,
    cursor: value.selection.extentOffset,
  );
}

/// The box the keys stand in, with what it draws: its words, each picture in
/// its place as its number, as `<1>`; null while they stand in none.
({BoxOf of, String draws})? boxDrawnWithKeys(WidgetTester tester) {
  final box = boxWithKeys(tester);
  if (box == null) return null;
  final field = FocusManager.instance.primaryFocus!.context!
      .findAncestorStateOfType<EditableTextState>()!;
  return (of: box.of, draws: drawnInField(tester, find.byWidget(field.widget)));
}

/// Types [word], its letters small, where the keys are: a box takes it at your
/// cursor, and a terminal each of its keys.
Future<void> typeWord(WidgetTester tester, String word) async {
  final context = FocusManager.instance.primaryFocus?.context;
  final field = context?.findAncestorStateOfType<EditableTextState>();
  if (field != null) {
    final value = field.textEditingValue;
    tester.testTextInput.updateEditingValue(
      value.replaced(value.selection, word),
    );
  } else {
    for (final letter in word.split('')) {
      await tester.sendKeyEvent(
        LogicalKeyboardKey.findKeyByKeyId(letter.codeUnitAt(0))!,
        character: letter,
      );
    }
  }
  await deliver(tester);
}

/// Writes [words] in the field [box] finds, as you'd type them, your cursor
/// left after the first [cursor] of their letters.
Future<void> writeIn(
  WidgetTester tester,
  Finder box,
  String words, {
  required int cursor,
}) async {
  await tester.enterText(box, words);
  tester.testTextInput.updateEditingValue(
    TextEditingValue(
      text: words,
      selection: TextSelection.collapsed(offset: cursor),
    ),
  );
  await tester.pump();
}
