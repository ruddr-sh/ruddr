import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/tip.dart' show ShownTip, TapTip, Tip;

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
/// is its tip too, which floats its own; a [Tip]'s shows in its window's
/// layer ([ShownTip]; A336).
Finder tipSays(Finder control, String tip, {String? keys}) {
  final tips = find.byWidgetPredicate(
    (widget) => widget is Tip || widget is TapTip,
  );
  final own = find.descendant(of: control, matching: tips, matchRoot: true);
  final its = own.evaluate().isNotEmpty
      ? own.first
      : find.ancestor(of: control, matching: tips, matchRoot: true).first;
  final shown = find.byWidgetPredicate(
    (widget) => switch (widget) {
      TapTip() => its.evaluate().any((each) => identical(each.widget, widget)),
      ShownTip(:final target) => its.evaluate().any(
        (each) => identical(each.renderObject, target),
      ),
      _ => false,
    },
  );
  return find.descendant(
    of: shown,
    matching: find.text(keys == null ? tip : '$tip\u{FFFC}$keys'),
  );
}

/// The [Tip] that says [tip], whatever keys it names: what holds it, as an
/// icon button holds its own (A336).
Finder findTip(Pattern tip, {bool skipOffstage = true}) =>
    find.byWidgetPredicate((widget) {
      if (widget is! Tip) return false;
      final words = widget.tip ?? widget.rich!.toPlainText();
      return tip is RegExp ? tip.hasMatch(words) : words == tip;
    }, skipOffstage: skipOffstage);

/// The tip its window shows, as it reads.
final shownTip = find.byType(ShownTip);
