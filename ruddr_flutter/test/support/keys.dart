import 'package:flutter/material.dart' show Tooltip;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/tip.dart' show TapTip;

// The window's keys and the tips that name them (navigation.md, *Doors,
// menus and keys*): pressing a key as a keyboard does, and reading a
// control's tip as it shows.

/// Presses [key] where the keys are, Ctrl, ⌘ ([command]), Shift and Alt
/// held down first when asked, and let go after it.
Future<void> pressKey(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  bool ctrl = false,
  bool command = false,
  bool shift = false,
  bool alt = false,
}) async {
  final held = [
    if (ctrl) LogicalKeyboardKey.controlLeft,
    if (command) LogicalKeyboardKey.metaLeft,
    if (shift) LogicalKeyboardKey.shiftLeft,
    if (alt) LogicalKeyboardKey.altLeft,
  ];
  for (final each in held) {
    await tester.sendKeyDownEvent(each);
  }
  await tester.sendKeyEvent(key);
  for (final each in held.reversed) {
    await tester.sendKeyUpEvent(each);
  }
}

/// A point a little above [control]'s face, out of what it draws but in
/// the touch room it takes on the phone ([TouchTarget]), as a thumb lands.
Offset justAbove(WidgetTester tester, Finder control) =>
    tester.getRect(control).topCenter.translate(0, -3);

/// A point a little under [control]'s face, out of what it draws but in
/// the touch room it takes on the phone, as a thumb lands.
Offset justUnder(WidgetTester tester, Finder control) =>
    tester.getRect(control).bottomCenter.translate(0, 3);

/// [control]'s tip, its own, as an icon button holds it (L270), or the
/// nearest over it, showing as it reads: its words [tip], then the [keys]
/// it names, for none its words alone. What the room between them is drawn
/// with reads as one placeholder. A row's tap tip on the phone ([TapTip])
/// is its tip too.
Finder tipSays(Finder control, String tip, {String? keys}) {
  final tips = find.byWidgetPredicate(
    (widget) => widget is Tooltip || widget is TapTip,
  );
  final own = find.descendant(of: control, matching: tips, matchRoot: true);
  return find.descendant(
    of: own.evaluate().isNotEmpty
        ? own.first
        : find.ancestor(of: control, matching: tips, matchRoot: true).first,
    matching: find.text(keys == null ? tip : '$tip\u{FFFC}$keys'),
  );
}

/// What shows the tip [tip], whatever keys it names.
Finder tipped(String tip) => find.byWidgetPredicate(
  (widget) =>
      widget is Tooltip &&
      (widget.message == tip ||
          ((widget.richMessage as TextSpan?)?.children?.first as TextSpan?)
                  ?.text ==
              tip),
);
