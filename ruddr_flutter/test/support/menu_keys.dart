import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/escape_order.dart';
import 'package:ruddr_flutter/src/widgets/menu_keys.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import 'motion.dart';
import 'semantics.dart';

// The keyboard in a menu (navigation.md, *Doors, menus and keys*; A680).

/// What the keyboard is on in the menu that shows, as a screen reader hears
/// it, by its name; null for nothing. What you write in, which has the focus,
/// is none.
String? keyboardOn() => [
  for (final node in screenReaderNodes())
    if (node.getSemanticsData() case final data
        when data.flagsCollection.isFocused == Tristate.isTrue &&
            !data.flagsCollection.isTextField)
      data.label.split('\n').first,
].singleOrNull;

/// The items drawn lit, by their words, of those of a menu that shows none
/// chosen: each ground that hovering brings in.
List<String> litItems(WidgetTester tester) => [
  for (final item in find.byType(MenuItem).evaluate())
    if (_groundOf(tester, item) case final ground? when ground.a > 0)
      (item.widget as MenuItem).label,
];

/// The colour of what [item] stands on, its first.
Color? _groundOf(WidgetTester tester, Element item) {
  final ground = tester.widget<Container>(
    find
        .descendant(
          of: find.byElementPredicate((each) => each == item),
          matching: find.byType(Container),
        )
        .first,
  );
  return (ground.decoration as BoxDecoration?)?.color;
}

/// The ground of each of the menu's [rows], in their order, as it shows on the
/// menu's own.
List<Color> groundsOnMenu(WidgetTester tester, Finder rows) => [
  for (final row in rows.evaluate())
    Color.alphaBlend(
      _groundOf(tester, row) ?? const Color(0x00000000),
      Palette.of(row).surface,
    ),
];

/// Presses [key], and lets what it moves end.
Future<void> pressInMenu(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await settle(tester);
}

/// What the keyboard comes on as ↓ is pressed [times] times.
Future<List<String?>> downBy(WidgetTester tester, int times) async {
  final reached = <String?>[];
  for (var press = 0; press < times; press++) {
    await pressInMenu(tester, LogicalKeyboardKey.arrowDown);
    reached.add(keyboardOn());
  }
  return reached;
}

/// Goes down the menu that shows until the keyboard comes round, and returns
/// what it came on, in turn.
Future<List<String>> walkMenu(WidgetTester tester) async {
  final reached = <String>[];
  while (true) {
    await pressInMenu(tester, LogicalKeyboardKey.arrowDown);
    final on = keyboardOn();
    if (on == null || reached.contains(on)) return reached;
    reached.add(on);
  }
}

/// What a screen reader can press in the menu that shows, over what it hides,
/// each by its name.
List<String> pressableInMenu() => [
  for (final node in screenReaderNodes())
    if (node.getSemanticsData() case final data
        when data.hasAction(SemanticsAction.tap) && data.label.isNotEmpty)
      data.label.split('\n').first,
];

/// A window with a box you write in, which has the keys, and a second field
/// after it; between them a button, Menu, that opens a menu of what [items]
/// gives, as F2 does. It's the box's own, as the composer's are, so that a click
/// on it leaves the box the keys. Returns the keys the box hears, once the
/// window shows.
Future<List<LogicalKeyboardKey>> pumpBoxAndMenu(
  WidgetTester tester, {
  required List<Widget> Function(VoidCallback close) items,
  bool hover = false,
}) async {
  final heard = <LogicalKeyboardKey>[];
  final asks = PopoverAsks();
  addTearDown(asks.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) =>
          HearsMenuKeys(child: EscapeKeys(child: child!)),
      home: Material(
        child: CallbackShortcuts(
          bindings: {const SingleActivator(LogicalKeyboardKey.f2): asks.ask},
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Focus(
                canRequestFocus: false,
                skipTraversal: true,
                onKeyEvent: (_, event) {
                  if (event is! KeyUpEvent) heard.add(event.logicalKey);
                  return KeyEventResult.ignored;
                },
                child: const TextField(key: ValueKey('box'), autofocus: true),
              ),
              Popover(
                asks: asks,
                hover: hover,
                anchor: (context, toggle) => TextFieldTapRegion(
                  child: GestureDetector(
                    onTap: toggle,
                    child: const SizedBox(
                      width: 80,
                      height: 24,
                      child: Text('Menu'),
                    ),
                  ),
                ),
                panel: (context, close) => MenuPanel(children: items(close)),
              ),
              const TextField(key: ValueKey('after')),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return heard;
}

/// Opens the menu of [pumpBoxAndMenu] with a mouse, which then leaves.
Future<void> clickMenu(WidgetTester tester) async {
  final mouse = await tester.startGesture(
    tester.getCenter(find.text('Menu')),
    kind: PointerDeviceKind.mouse,
  );
  await mouse.up();
  await mouse.removePointer();
  await settle(tester);
}

/// Whether the field [key] of [pumpBoxAndMenu] has the focus.
bool fieldHasKeys(WidgetTester tester, String key) => tester
    .state<EditableTextState>(
      find.descendant(
        of: find.byKey(ValueKey(key)),
        matching: find.byType(EditableText),
      ),
    )
    .widget
    .focusNode
    .hasFocus;
