import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/page_edits.dart';
import 'package:ruddr_flutter/src/model/page_text.dart';
import 'package:ruddr_flutter/src/model/page_typing.dart';
import 'package:ruddr_flutter/src/shell/page_blocks.dart';
import 'package:ruddr_flutter/src/shell/page_field.dart';
import 'package:ruddr_flutter/src/shell/page_pictures.dart' show PagePictures;
import 'package:ruddr_flutter/src/shell/page_row.dart';
import 'package:ruddr_flutter/src/shell/page_rows.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart' show CodeGutter;
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/wheel_glide.dart';

import 'descendant.dart';

// The Markdown page you type in, on the screen ([PageField]; docs.md, *You type
// into the page*; A757).

/// How the page's rows are set in its tests, as its list sets them.
final pageLook = PageLook(
  palette: Palette.light,
  scaler: TextScaler.noScaling,
  gutter: CodeGutter.none,
  zoom: 1,
);

/// [row] as its page draws it.
PageRowRead drawnRow(TypedRow row) => PageRowRead(
  row.part,
  id: row,
  cardParts: row.cardParts,
  colours: row.colours,
  held: row.held,
  asLines: row.asLines,
);

/// Shows [typing]'s page with its caret in it, in a window [width] by [height], in
/// [theme];
/// [said] gets what each key says it did, and [changes] says whether it shows
/// your changes; its pictures come from [pictures]. It has the keys, but with no
/// [autofocus]. Returns its scroll.
Future<ScrollController> showPageField(
  WidgetTester tester,
  PageTyping typing, {
  double width = 900,
  double height = 700,
  Brightness theme = Brightness.light,
  List<PageDid>? said,
  ValueNotifier<bool>? changes,
  PagePictures? pictures,
  bool autofocus = true,
}) async {
  tester.view
    ..physicalSize = Size(width, height)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final scroll = WheelGlideController();
  final places = PageRowPlaces();
  final focus = FocusNode();
  addTearDown(scroll.dispose);
  addTearDown(focus.dispose);
  addTearDown(typing.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: switch (theme) {
        Brightness.light => AppTheme.light,
        Brightness.dark => AppTheme.dark,
      },
      home: PageField(
        typing: typing,
        places: places,
        scroll: scroll,
        focus: focus,
        autofocus: autofocus,
        list: (rows, bodyOf, {glides = true, floats}) => PageRows(
          rows: rows,
          places: places,
          scroll: scroll,
          bodyOf: bodyOf,
          pictures: pictures,
          glides: glides,
          floats: floats,
        ),
        changes: changes,
        onDid: said?.add,
      ),
    ),
  );
  await tester.pump();
  return scroll;
}

/// The words drawn in the page that read [text], letter by letter, a row's or a
/// cell's: what's round the page may say them too, as the phone's head does a page's
/// title.
RenderParagraph wordsDrawn(WidgetTester tester, String text) =>
    tester.renderObject(
      descendant(
        of: find.byType(PageBody),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is RichText &&
              widget.text.toPlainText(includeSemanticsLabels: false) == text,
          description: 'the words "$text"',
        ),
      ),
    );

/// Where the letter [at] of the words that read [text] is drawn.
Rect letterDrawn(WidgetTester tester, String text, int at) {
  final words = wordsDrawn(tester, text);
  final box = words
      .getBoxesForSelection(TextSelection(baseOffset: at, extentOffset: at + 1))
      .single;
  return box.toRect().shift(words.localToGlobal(Offset.zero));
}

/// The left half of that letter, a click on which puts the caret before it.
Offset beforeLetter(WidgetTester tester, String text, int at) {
  final letter = letterDrawn(tester, text, at);
  return letter.centerLeft + Offset(letter.width / 4, 0);
}

/// The ink of the letter [at] of the words that read [text].
Color? inkDrawn(WidgetTester tester, String text, int at) => wordsDrawn(
  tester,
  text,
).text.getSpanForPosition(TextPosition(offset: at))?.style?.color;

/// How far across the ground goes of the code block whose corner says [language],
/// which stands at one place in it.
double groundEdge(WidgetTester tester, String language) =>
    tester.getRect(find.text(language)).right;

/// Where the caret is drawn.
Rect caretDrawn(WidgetTester tester) =>
    tester.getRect(find.byKey(PageField.caret));

/// Clicks at [place] with the mouse, [times] in a row.
Future<void> clickOn(
  WidgetTester tester,
  Offset place, {
  int times = 1,
  int button = kPrimaryButton,
}) async {
  for (var time = 0; time < times; time++) {
    await tester.tapAt(place, kind: PointerDeviceKind.mouse, buttons: button);
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Touches [place] with a finger, [times] in a row, and lets a menu that opens show.
Future<void> touchOn(WidgetTester tester, Offset place, {int times = 1}) async {
  for (var time = 0; time < times; time++) {
    await tester.tapAt(place);
    await tester.pump(const Duration(milliseconds: 50));
  }
  await letMenuShow(tester);
}

/// Holds a finger at [place] until it takes what it's on, and leaves it there.
Future<TestGesture> holdOn(WidgetTester tester, Offset place) async {
  final finger = await tester.startGesture(place);
  await tester.pump(kLongPressTimeout + kPressTimeout);
  await tester.pump();
  return finger;
}

/// Lets the menu over what's selected ask what the clipboard has, and show.
Future<void> letMenuShow(WidgetTester tester) async {
  for (var frame = 0; frame < 3; frame++) {
    await tester.pump();
  }
}

/// The system's handle at the end of what's selected, whose last letter is [at] of
/// the words that read [text]; or, with [first], the one at its start.
Offset handleDrawn(
  WidgetTester tester,
  String text,
  int at, {
  bool first = false,
}) {
  final letter = letterDrawn(tester, text, at);
  return first
      ? letter.bottomLeft + const Offset(-6, 10)
      : letter.bottomRight + const Offset(6, 10);
}

/// Drags the handle at [from] with a finger to under the middle of [to], and lifts.
Future<void> dragHandle(WidgetTester tester, Offset from, Rect to) async {
  final under = Offset(to.center.dx, to.bottom + 10);
  final finger = await tester.startGesture(from);
  await tester.pump();
  await finger.moveTo(Offset.lerp(from, under, .5)!);
  await tester.pump();
  await finger.moveTo(under);
  await tester.pump();
  await finger.up();
  await letMenuShow(tester);
}

/// Presses the mouse at [from] and drags it to [to], and holds it there.
Future<TestGesture> dragAcross(
  WidgetTester tester,
  Offset from,
  Offset to,
) async {
  final mouse = await tester.startGesture(from, kind: PointerDeviceKind.mouse);
  await tester.pump();
  await mouse.moveTo(Offset.lerp(from, to, .5)!);
  await tester.pump();
  await mouse.moveTo(to);
  await tester.pump();
  return mouse;
}

/// Presses [key] with Ctrl held, and [shift].
Future<void> pressCtrl(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  bool shift = false,
}) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(key);
  if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

/// Presses [key] with Shift held.
Future<void> pressShift(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pump();
}

/// The system's keyboard: it holds the words it was told, puts its letters among
/// them and says what they are now, as each system's does.
class SystemKeyboard {
  SystemKeyboard(this.tester);

  final WidgetTester tester;
  Map<String, dynamic>? _told;
  late TextEditingValue _value;

  /// What it has: what it was told last, or what it made of it since.
  TextEditingValue get value {
    final told = tester.testTextInput.editingState!;
    if (!identical(told, _told)) {
      _told = told;
      _value = TextEditingValue.fromJSON(told);
    }
    return _value;
  }

  /// Types [letters], one at a time, in the place of what's selected, the caret
  /// after each.
  Future<void> type(String letters) async {
    for (final letter in letters.split('')) {
      final was = value;
      final at = was.selection;
      await _say(
        was
            .replaced(at, letter)
            .copyWith(
              selection: TextSelection.collapsed(
                offset: at.start + letter.length,
              ),
            ),
      );
    }
  }

  /// Presses its Backspace, which takes the letter before the caret of what it has,
  /// if there's one.
  Future<void> backspace() async {
    final was = value;
    final at = was.selection.extentOffset;
    if (at == 0) return;
    await _say(
      was
          .replaced(TextRange(start: at - 1, end: at), '')
          .copyWith(selection: TextSelection.collapsed(offset: at - 1)),
    );
  }

  /// Slides its caret [by] letters, as a finger along its space does.
  Future<void> slide(int by) async {
    final was = value;
    await _say(
      was.copyWith(
        selection: TextSelection.collapsed(
          offset: was.selection.extentOffset + by,
        ),
      ),
    );
  }

  /// Puts [letter] at the caret as one it's still spelling, in the place of what
  /// it spelled so far; and, once [done], for good.
  Future<void> spell(String letter, {bool done = false}) async {
    final was = value;
    final at = was.isComposingRangeValid ? was.composing : was.selection;
    await _say(
      was
          .replaced(at, letter)
          .copyWith(
            composing: done
                ? TextRange.empty
                : TextRange(start: at.start, end: at.start + letter.length),
          ),
    );
  }

  /// Takes what it's still spelling as it stands: neither the words nor the caret
  /// changes, only that it's spelled.
  Future<void> takeSpelled() =>
      _say(value.copyWith(composing: TextRange.empty));

  Future<void> _say(TextEditingValue now) async {
    _value = now;
    tester.testTextInput.updateEditingValue(now);
    await tester.pump();
  }
}
