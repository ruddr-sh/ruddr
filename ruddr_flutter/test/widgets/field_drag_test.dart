import 'dart:io';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/widgets/field_drag.dart';
import 'package:ruddr_flutter/src/widgets/zoom.dart';

// A drag in a field selects from the letter you pressed, however far its words
// or the scroll it stands in go meanwhile (A718), under a zoom of 1.1. The
// app's boxes are in test/shell/select_past_edge_test.dart.

/// Thirty lines of three words, `one 1 end` to `one 30 end`.
final _lines = [
  for (var line = 1; line <= 30; line++) 'one $line end',
].join('\n');

/// [child] in the window, at a zoom of 1.1.
Widget _zoomed(Widget child) => MaterialApp(
  home: Material(
    child: Zoom(
      factor: 1.1,
      child: Align(alignment: Alignment.topLeft, child: child),
    ),
  ),
);

EditableTextState _field(WidgetTester tester) =>
    tester.state<EditableTextState>(find.byType(EditableText));

TextSelection _selected(WidgetTester tester) =>
    _field(tester).textEditingValue.selection;

/// Where the letter [at] so far into the field's words stands, in the window.
Offset _letter(WidgetTester tester, int at) {
  final render = _field(tester).renderEditable;
  final caret = render.getLocalRectForCaret(TextPosition(offset: at));
  return render.localToGlobal(caret.center + const Offset(1, 0));
}

/// Moves [pointer] to [to] and back a hair, [times] over, as a hand that holds
/// it there does.
Future<void> _holdAt(
  WidgetTester tester,
  TestGesture pointer,
  Offset to, {
  required int times,
}) async {
  for (var move = 0; move < times; move++) {
    await pointer.moveTo(to + Offset((move % 2).toDouble(), 0));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  group('Given a field five lines tall that holds thirty, at a zoom of 1.1,', () {
    late TextEditingController words;

    setUp(() => words = TextEditingController(text: _lines));
    tearDown(() => words.dispose());

    Future<void> open(WidgetTester tester) => tester.pumpWidget(
      _zoomed(
        SizedBox(
          width: 300,
          child: FieldDrag(child: TextField(controller: words, maxLines: 5)),
        ),
      ),
    );

    testWidgets(
      'when a double click on a word of its second line is dragged past its foot, fifteen lines on, '
      'then the selection begins at the start of that word.',
      (tester) async {
        await open(tester);
        final word = _lines.indexOf('end', _lines.indexOf('one 2 '));
        final at = _letter(tester, word + 1);

        await tester.tapAt(at, kind: PointerDeviceKind.mouse);
        await tester.pump(const Duration(milliseconds: 50));
        final mouse = await tester.startGesture(
          at,
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump(const Duration(milliseconds: 50));
        final foot = tester.getRect(find.byType(TextField)).bottom;
        await _holdAt(tester, mouse, Offset(at.dx, foot + 12), times: 16);
        final selection = _selected(tester);
        await mouse.up();
        await tester.pumpAndSettle();

        expect(
          (
            begins: selection.baseOffset,
            far: selection.extentOffset > _lines.indexOf('one 15 '),
          ),
          (begins: word, far: true),
        );
      },
    );

    testWidgets(
      'when a finger rests on a word of its second line, and is dragged past its foot, fifteen lines on, '
      'then the selection begins at the start of that word.',
      (tester) async {
        await open(tester);
        final word = _lines.indexOf('end', _lines.indexOf('one 2 '));
        final at = _letter(tester, word + 1);

        final finger = await tester.startGesture(at);
        await tester.pump(const Duration(milliseconds: 600));
        final foot = tester.getRect(find.byType(TextField)).bottom;
        await _holdAt(tester, finger, Offset(at.dx, foot + 12), times: 16);
        final selection = _selected(tester);
        await finger.up();
        await tester.pumpAndSettle();

        expect(
          (
            begins: selection.baseOffset,
            far: selection.extentOffset > _lines.indexOf('one 15 '),
          ),
          (begins: word, far: true),
        );
      },
    );
  });

  testWidgets(
    'Given a field of one line, longer than its room, at a zoom of 1.1, '
    'when a selection is dragged from its third letter past its end until its words went by, '
    'then it begins at that letter.',
    (tester) async {
      final words = TextEditingController(text: 'abcdefghij ' * 20);
      addTearDown(words.dispose);
      await tester.pumpWidget(
        _zoomed(
          SizedBox(
            width: 200,
            child: FieldDrag(child: TextField(controller: words)),
          ),
        ),
      );
      final at = _letter(tester, 2);

      final mouse = await tester.startGesture(
        at,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump(const Duration(milliseconds: 50));
      final end = tester.getRect(find.byType(TextField)).right;
      await _holdAt(tester, mouse, Offset(end + 60, at.dy), times: 20);
      final selection = _selected(tester);
      final went = _field(tester).renderEditable.offset.pixels;
      await mouse.up();
      await tester.pumpAndSettle();

      expect(
        (begins: selection.baseOffset, went: went > 200),
        (begins: 2, went: true),
      );
    },
  );

  testWidgets(
    'Given a field as tall as its thirty lines in a list, at a zoom of 1.1, a letter of its tenth line pressed with the mouse, and the list then scrolled 100 px before the pointer moves, '
    'when a selection is dragged on from there, '
    'then it begins at the letter pressed.',
    (tester) async {
      final words = TextEditingController(text: _lines);
      final scroll = ScrollController();
      addTearDown(words.dispose);
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        _zoomed(
          SizedBox(
            width: 300,
            height: 300,
            child: ListView(
              controller: scroll,
              children: [
                FieldDrag(child: TextField(controller: words, maxLines: null)),
                const SizedBox(height: 600),
              ],
            ),
          ),
        ),
      );
      final pressed = _lines.indexOf('end', _lines.indexOf('one 10 '));
      final at = _letter(tester, pressed);
      final mouse = await tester.startGesture(
        at,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump(const Duration(milliseconds: 50));
      scroll.jumpTo(100);
      await tester.pump();

      await _holdAt(tester, mouse, at + const Offset(20, 10), times: 4);
      final selection = _selected(tester);
      await mouse.up();
      await tester.pumpAndSettle();

      expect(selection.baseOffset, pressed);
    },
  );

  test("Given the app's sources, "
      'when each TextField in them is read, '
      'then it stands in a FieldDrag.', () {
    final field = RegExp(r'(?<![\w.`\[])TextField\(');
    final held = RegExp(r'FieldDrag\(\s*child:\s*TextField\(');

    final bare = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File && file.path.endsWith('.dart'))
          if (field.allMatches(file.readAsStringSync()).length !=
              held.allMatches(file.readAsStringSync()).length)
            file.path,
    ];

    expect(bare, isEmpty);
  });
}
