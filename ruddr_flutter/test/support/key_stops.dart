import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/shell/composer.dart' show Composer;
import 'package:ruddr_flutter/src/shell/review_code.dart' show RenderCodeLine;
import 'package:ruddr_flutter/src/shell/screen_view.dart' show KeyedTerminal;
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/key_stops.dart';

import 'keys.dart';
import 'motion.dart';
import 'semantics.dart';

// Tab in the window (navigation.md, *Tab reaches every button*; A681).

/// What has the keys, by the name a screen reader gives it: what Tab came on,
/// or the box you write in; null while neither has them.
String? keysOn(WidgetTester tester) {
  final focus = FocusManager.instance.primaryFocus;
  final context = focus?.context;
  if (focus == null || focus is FocusScopeNode || context == null) return null;
  final data = _nodeAt(tester, context).getSemanticsData();
  final name = [
    data.label,
    data.hint,
    data.tooltip,
    data.value,
  ].firstWhere((words) => words.isNotEmpty, orElse: () => '');
  return name.split('\n').first;
}

/// Whether a screen reader hears that the keyboard is on what has the keys.
bool heardFocused(WidgetTester tester) {
  final context = FocusManager.instance.primaryFocus!.context!;
  return tester
          .getSemantics(
            find.byElementPredicate((element) => identical(element, context)),
          )
          .getSemanticsData()
          .flagsCollection
          .isFocused ==
      Tristate.isTrue;
}

/// All that a screen reader hears as having the keyboard, each by the first line
/// of its name.
List<String> heardKeyed() => [
  for (final node in screenReaderNodes())
    if (node.getSemanticsData() case final data
        when data.flagsCollection.isFocused == Tristate.isTrue)
      data.label.split('\n').first,
];

/// What Tab comes on, until it comes round, that a screen reader doesn't hear
/// the keyboard on, each by its name; but no link in words, whose node Flutter
/// makes and says no focus on.
Future<List<String>> unheardRound(WidgetTester tester) async {
  final unheard = <String>[];
  // By what has the keys, and which link of its words: never by what's heard,
  // where two may be one.
  (BuildContext, String?)? first;
  for (var press = 0; press < 400; press++) {
    final [on] = await tab(tester);
    final at = FocusManager.instance.primaryFocus?.context;
    if (at == null) continue;
    final isLink = at.widget is RichText;
    final stop = (at, isLink ? on : null);
    if (stop == first) return unheard;
    first ??= stop;
    if (!isLink && !heardFocused(tester)) unheard.add(on ?? '');
  }
  throw TestFailure('Tab never came round: $unheard');
}

/// Waits out what a key moves, where an agent's face may go on moving.
Future<void> waitOut(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Presses Tab [times] times, or Shift+Tab [back], and returns what each came
/// on.
Future<List<String?>> tab(
  WidgetTester tester, {
  int times = 1,
  bool back = false,
}) async {
  final reached = <String?>[];
  for (var press = 0; press < times; press++) {
    await pressKey(tester, LogicalKeyboardKey.tab, shift: back);
    await waitOut(tester);
    reached.add(keysOn(tester));
  }
  return reached;
}

/// Presses Tab until the keyboard is on what [finder] finds, or on what holds
/// it.
Future<void> tabTo(WidgetTester tester, Finder finder) async {
  for (var press = 0; press < 200; press++) {
    await pressOn(tester, LogicalKeyboardKey.tab);
    if (isAt(tester, finder)) return;
  }
  throw TestFailure('Tab never came on $finder');
}

/// Presses Tab until the keyboard is on what a screen reader calls [name].
Future<void> tabToNamed(WidgetTester tester, String name) async {
  for (var press = 0; press < 200; press++) {
    final [on] = await tab(tester);
    if (on == name) return;
  }
  throw TestFailure('Tab never came on $name');
}

/// The node a screen reader finds at [finder], which stays the same as the
/// keyboard comes on it, its name, and whether it's pressed there and says that
/// the keyboard is.
({int node, String name, bool pressed, bool keyed}) heardAt(
  WidgetTester tester,
  Finder finder,
) {
  final node = tester.getSemantics(finder);
  final data = node.getSemanticsData();
  return (
    node: node.id,
    name: data.label,
    pressed: data.hasAction(SemanticsAction.tap),
    keyed: data.flagsCollection.isFocused == Tristate.isTrue,
  );
}

/// Presses Shift+Tab until the keyboard is in the chat's thread, or has come
/// round without it, which fails.
Future<void> backToThread(WidgetTester tester) async {
  final passed = <(BuildContext, String?)>{};
  while (true) {
    final [on] = await tab(tester, back: true);
    if (isInThread(tester)) return;
    final at = FocusManager.instance.primaryFocus?.context;
    // A link in words, by its own.
    if (at == null || !passed.add((at, at.widget is RichText ? on : null))) {
      throw TestFailure("Shift+Tab never came in the chat's thread");
    }
  }
}

/// Goes to the first row of the list the keyboard is in, then down it until
/// it's on [row], [rows] at the most.
Future<void> downTo(WidgetTester tester, Finder row, {int rows = 60}) async {
  await pressOn(tester, LogicalKeyboardKey.home);
  for (var press = 0; press < rows; press++) {
    if (isAt(tester, row)) return;
    await pressOn(tester, LogicalKeyboardKey.arrowDown);
  }
  throw TestFailure('↓ never came on $row');
}

/// What Tab comes on until it comes round to what it came on first, in turn:
/// each control's node among those a screen reader finds, with its name.
Future<Map<int, String>> tabRound(WidgetTester tester) async {
  final reached = <int, String>{};
  for (var press = 0; press < 400; press++) {
    final [on] = await tab(tester);
    final at = FocusManager.instance.primaryFocus?.context;
    if (at == null) continue;
    final node = _nodeAt(tester, at).id;
    if (reached.keys.firstOrNull == node) return reached;
    reached[node] = on ?? '';
  }
  throw TestFailure('Tab never came round: $reached');
}

/// What a screen reader finds where the keys are, at [context]: of words with
/// links, the link that's ringed.
SemanticsNode _nodeAt(WidgetTester tester, BuildContext context) {
  if (context.widget is RichText) {
    final ring = _ringOf(tester).center;
    final ratio = tester.view.devicePixelRatio;
    final links = [
      for (final node in screenReaderNodes())
        if (node.getSemanticsData().hasAction(SemanticsAction.tap)) node,
    ];
    double off(SemanticsNode node) => (_centreOf(node) / ratio - ring).distance;
    return links.reduce((one, other) => off(other) < off(one) ? other : one);
  }
  return tester.getSemantics(
    find.byElementPredicate((element) => identical(element, context)),
  );
}

/// Where the ring stands in the window: round a link, its first line's.
Rect _ringOf(WidgetTester tester) {
  final canvas = TestRecordingCanvas();
  final box = tester.renderObject<RenderCustomPaint>(ringed);
  box.painter!.paint(canvas, box.size);
  final drawn = canvas.invocations.firstWhere(
    (call) => call.invocation.memberName == #drawRRect,
  );
  final corners = drawn.invocation.positionalArguments.first as RRect;
  return MatrixUtils.transformRect(box.getTransformTo(null), corners.outerRect);
}

/// The names of those of [pressable] that Tab didn't come on, as it [reached]
/// others, though of the same name.
List<String> missedOf(Map<int, String> pressable, Map<int, String> reached) => [
  for (final MapEntry(key: node, value: name) in pressable.entries)
    if (!reached.containsKey(node)) name,
];

/// All that a screen reader can press in the window, but in a list's rows,
/// whose own the arrows go through, and the lines of code, which has the keys
/// itself ([TakesKeys]): each control's node, with its name.
Map<int, String> pressableOutsideLists(WidgetTester tester) {
  final rows = [
    for (final list in find.byType(KeyList).evaluate())
      ..._childrenOf(list).map(_rectOf),
  ];
  final lines = {
    for (final line
        in find
            .byElementPredicate(
              (element) =>
                  element is RenderObjectElement &&
                  element.renderObject is RenderCodeLine,
            )
            .evaluate()
            .toList())
      _nodeAt(tester, line).id,
  };
  final ratio = tester.view.devicePixelRatio;
  return {
    for (final node in screenReaderNodes())
      if (node.getSemanticsData() case final data
          when data.hasAction(SemanticsAction.tap) &&
              !lines.contains(node.id) &&
              !rows.any((row) => row.contains(_centreOf(node) / ratio)))
        node.id: [data.label, data.hint, data.tooltip, data.value]
            .firstWhere((words) => words.isNotEmpty, orElse: () => '')
            .split('\n')
            .first,
  };
}

Offset _centreOf(SemanticsNode node) {
  var at = node.rect.center;
  for (SemanticsNode? each = node; each != null; each = each.parent) {
    if (each.transform case final moved?) {
      at = MatrixUtils.transformPoint(moved, at);
    }
  }
  return at;
}

/// The boxes a [KeyList] lays its children out in.
Iterable<RenderBox> _childrenOf(Element list) sync* {
  final boxes = <RenderBox>[];
  void find(RenderObject at) {
    if (at is RenderBox) {
      if (at.hasSize && !at.size.isEmpty) boxes.add(at);
    } else {
      at.visitChildren(find);
    }
  }

  find(list.renderObject!);
  yield* boxes;
}

Rect _rectOf(RenderBox box) =>
    MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size);

/// Whether the keys are on what [finder] finds, on what holds it, or on what
/// it's made of.
bool isAt(WidgetTester tester, Finder finder) {
  final focus = FocusManager.instance.primaryFocus;
  final on = focus?.context;
  final at = finder.evaluate().firstOrNull;
  if (focus is FocusScopeNode || on is! Element || at == null) return false;
  bool under(Element one, Element other) {
    var found = identical(one, other);
    one.visitAncestorElements((each) => !(found |= identical(each, other)));
    return found;
  }

  return under(at, on) || under(on, at);
}

/// Presses Tab until the keyboard is in the thread that holds [note], and
/// returns whether it came in on the whole of [note].
Future<bool> tabIntoThreadOf(WidgetTester tester, Finder note) async {
  final thread = find
      .ancestor(of: note, matching: find.byType(KeyList))
      .evaluate()
      .first;
  for (var press = 0; press < 200; press++) {
    await pressOn(tester, LogicalKeyboardKey.tab);
    var isIn = false;
    FocusManager.instance.primaryFocus?.context?.visitAncestorElements(
      (at) => !(isIn = identical(at, thread)),
    );
    if (isIn) return isOnWhole(tester, note);
  }
  throw TestFailure('Tab never came in the thread of $note');
}

/// Presses → until the keyboard is on the whole of [note], which its row holds.
Future<void> rightTo(WidgetTester tester, Finder note) async {
  for (var press = 0; press < 20; press++) {
    await pressOn(tester, LogicalKeyboardKey.arrowRight);
    if (isOnWhole(tester, note)) return;
  }
  throw TestFailure('→ never came on $note');
}

/// Where what has the keys stands in the window.
Rect placeOfKeys(WidgetTester tester) => _rectOf(
  FocusManager.instance.primaryFocus!.context!.findRenderObject()! as RenderBox,
);

/// Whether the keyboard is on the whole of what [finder] finds, as a list's
/// row, rather than on what it holds.
bool isOnWhole(WidgetTester tester, Finder finder) {
  if (!isAt(tester, finder)) return false;
  final on = placeOfKeys(tester);
  final whole = tester.getRect(finder);
  return (on.topLeft - whole.topLeft).distance < 1 &&
      (on.bottomRight - whole.bottomRight).distance < 1;
}

/// Presses Tab until the keyboard is in the list that holds [row], then goes
/// down it from its first until it's on [row].
Future<void> goToRow(WidgetTester tester, Finder row) async {
  await tabTo(
    tester,
    find.ancestor(of: row, matching: find.byType(KeyList)).first,
  );
  await pressOn(tester, LogicalKeyboardKey.home);
  for (var press = 0; press < 60; press++) {
    if (isOnWhole(tester, row)) return;
    await pressOn(tester, LogicalKeyboardKey.arrowDown);
  }
  throw TestFailure('The arrows never came on $row');
}

/// What → comes on as it's pressed [times] times.
Future<List<String?>> rightBy(WidgetTester tester, int times) async {
  final reached = <String?>[];
  for (var press = 0; press < times; press++) {
    await pressOn(tester, LogicalKeyboardKey.arrowRight);
    reached.add(keysOn(tester));
  }
  return reached;
}

/// Whether the keyboard is on a message of the chat's thread.
bool isInThread(WidgetTester tester) {
  var found = false;
  FocusManager.instance.primaryFocus?.context?.visitAncestorElements((at) {
    if (at.widget case KeyList(pieces: true)) found = true;
    return !found;
  });
  return found;
}

/// Whether the composer's box has the keys.
bool boxHasKeys(WidgetTester tester) => tester
    .widget<EditableText>(
      find.descendant(
        of: find.byType(Composer),
        matching: find.byType(EditableText),
      ),
    )
    .focusNode
    .hasFocus;

/// Whether what you type goes to the terminal that shows.
bool terminalHasKeys(WidgetTester tester) =>
    tester.widget<KeyedTerminal>(find.byType(KeyedTerminal)).focus.hasFocus;

/// Presses [key], and lets what it moves end.
Future<void> pressOn(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await waitOut(tester);
}

/// What draws the ring.
final ringed = find.descendant(
  of: find.byType(KeyStops),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is CustomPaint && '${widget.painter.runtimeType}' == '_KeysRing',
  ),
);

/// Expects the ring round [at], as far in as [shown], and nowhere else.
void expectRing(WidgetTester tester, Finder at, {double shown = 1}) {
  final accent = Palette.of(tester.element(at)).accent;
  final around = tester.getRect(at);
  final own = tester.getTopLeft(ringed);
  expect(
    ringed,
    paints..something((method, arguments) {
      if (method != #drawRRect) return false;
      final [corners as RRect, paint as Paint] = arguments;
      return corners.outerRect.shift(own).center.dx.round() ==
              around.center.dx.round() &&
          corners.outerRect.shift(own).center.dy.round() ==
              around.center.dy.round() &&
          corners.width > around.width &&
          (paint.color.a - accent.a * shown).abs() < .01;
    }),
  );
}

/// A window whose keys are [KeyStops]', round [child].
Future<void> pumpStops(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => KeyStops(child: child!),
      home: Material(child: child),
    ),
  );
  await tester.pump();
}
