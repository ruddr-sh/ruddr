import 'package:flutter/gestures.dart'
    show PointerDeviceKind, kDoubleTapMinTime;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/markdown_edits.dart';
import 'package:ruddr_flutter/src/model/page_typing.dart';
import 'package:ruddr_flutter/src/shell/page_drawn.dart' show DrawnSurface;
import 'package:ruddr_flutter/src/shell/page_field.dart';

import 'page_field.dart';
import 'pages.dart' show letPageSettle;
import 'read_page.dart';

// A Markdown page typed in where you read it, as its window shows it in Edit (docs.md,
// *You type into the page*; A758).

/// Clicks at [at] with the mouse, [times] in a row, which leaves the window then.
Future<void> _clickAt(
  WidgetTester tester,
  Offset at, {
  required int times,
}) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.moveTo(at);
  for (var click = 0; click < times; click++) {
    if (click > 0) await tester.pump(kDoubleTapMinTime);
    await mouse.down(at);
    await mouse.up();
  }
  await tester.pump();
  await mouse.removePointer();
}

/// Puts the caret in the block of the page that reads [block], in Edit, before
/// [before], or at the block's end with none, by a click; and waits out what that
/// moves.
Future<void> caretInRead(
  WidgetTester tester,
  String block, {
  String? before,
}) async {
  final Offset place;
  if (before == null) {
    final last = letterDrawn(tester, block, block.length - 1);
    place = last.centerRight - Offset(last.width / 4, 0);
  } else {
    place = beforeLetter(tester, block, block.indexOf(before));
  }
  await _clickAt(tester, place, times: 1);
  await letPageSettle(tester);
}

/// Types [words] there, a letter at a time, and waits out what they move.
Future<void> typeInRead(
  WidgetTester tester,
  String block,
  String words, {
  String? before,
}) async {
  await caretInRead(tester, block, before: before);
  await SystemKeyboard(tester).type(words);
  await letPageSettle(tester);
}

/// Types [words] in the place of all that the block reading [block] says, as three
/// clicks select it; with none, takes its words out.
Future<void> retypeRead(WidgetTester tester, String block, String words) async {
  await _clickAt(tester, beforeLetter(tester, block, 0), times: 3);
  await letPageSettle(tester);
  if (words.isEmpty) {
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
  } else {
    await SystemKeyboard(tester).type(words);
  }
  await letPageSettle(tester);
}

/// Whether the page's caret stands in the block that reads [block]; false where
/// none is drawn.
bool isCaretInRead(WidgetTester tester, String block) {
  final caret = find.byKey(PageField.caret);
  if (caret.evaluate().isEmpty) return false;
  return tester
      .getRect(readBlock(block))
      .inflate(2)
      .contains(tester.getCenter(caret));
}

/// Has the page that [surface] shows be typed in where it's read from now on, the keys
/// in it, as Edit does.
Future<PageTyping> editRead(WidgetTester tester, DrawnSurface surface) async {
  final typing = PageTyping(MarkdownEdits.of(1, surface.text));
  addTearDown(typing.dispose);
  surface.types(typing: typing, on: true);
  await letPageSettle(tester);
  surface.takesKeys();
  await tester.pump();
  return typing;
}
