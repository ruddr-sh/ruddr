import 'package:flutter/gestures.dart'
    show PointerDeviceKind, PointerScrollEvent, kMiddleMouseButton;
import 'package:flutter/rendering.dart' show RenderCustomPaint;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_flutter/src/material.dart' show MaterialApp;
import 'package:ruddr_flutter/src/model/page_change.dart';
import 'package:ruddr_flutter/src/shell/message_text.dart' show ListMark;
import 'package:ruddr_flutter/src/shell/page_blocks.dart';
import 'package:ruddr_flutter/src/shell/page_drawn.dart';
import 'package:ruddr_flutter/src/shell/page_find.dart' show PageFindOver;
import 'package:ruddr_flutter/src/shell/page_pictures.dart' show PagePictures;
import 'package:ruddr_flutter/src/shell/page_rows.dart' show PageRows;
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/theme/form_factor.dart' show onPhoneProvider;
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/zoom.dart' show Unzoomed;

import 'app.dart' show startsOnPhone;
import 'descendant.dart';
import 'pages.dart' show letPageSettle;
import 'selection.dart' show clickAt, wordsLinesIn, wordsRectIn;

// A Markdown page as you read it, which the app draws ([DrawnSurface]; docs.md,
// *You type into the page*; A756).

/// The [n]th berth's paragraph.
String berth(int n) => 'Berth $n takes a boat of ten meters at high water.';

/// A page of the first [count] berths, each a paragraph: the nth stands on line
/// 2n − 1 of it.
String berthsTo(int count) =>
    [for (var n = 1; n <= count; n++) berth(n)].join('\n\n');

/// The words that the page marks as [word], come or gone, as a review's document does.
String wordsMarked(WidgetTester tester, PageWord word) => [
  for (final body in tester.widgetList<PageBody>(
    find.descendant(of: drawnPage, matching: find.byType(PageBody)),
  ))
    for (final words in body.row.part.pieces)
      for (final each in words)
        if (each.word == word) each.run.words,
].join();

/// A page shown to you, and all it told since it did.
typedef ReadPage = ({DrawnSurface surface, List<PageEvent> told});

/// Shows the page that [text] is, read from its top, in a window [width] by
/// [height], in [theme], its pictures from [pictures]; [onLines], a file's of
/// Files', whose notes are on its lines; with its own Find over it, shut, where it
/// [finds].
Future<ReadPage> readPage(
  WidgetTester tester,
  String text, {
  double width = 1000,
  double height = 700,
  Brightness theme = Brightness.light,
  PagePictures? pictures,
  bool onLines = false,
  bool finds = false,
}) async {
  tester.view
    ..physicalSize = Size(width, height)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final surface = DrawnSurface();
  addTearDown(surface.dispose);
  final told = <PageEvent>[];
  final hears = surface.events.listen(told.add);
  addTearDown(hears.cancel);
  final shows = surface.shows(text, pictures: pictures);
  await surface.onLines(onLines);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [onPhoneProvider.overrideWithValue(startsOnPhone(tester))],
      child: MaterialApp(
        theme: switch (theme) {
          Brightness.light => AppTheme.light,
          Brightness.dark => AppTheme.dark,
        },
        home: finds
            ? Stack(
                children: [
                  Positioned.fill(child: Builder(builder: surface.build)),
                  PageFindOver(page: surface, zoom: 1),
                ],
              )
            : Builder(builder: surface.build),
      ),
    ),
  );
  await letPageSettle(tester);
  await shows;
  told.clear();
  return (surface: surface, told: told);
}

/// The page the app draws where you look, no version that waits under it.
Finder get drawnPage => find.byElementPredicate(
  (element) => element.widget is PageRows && !_waits(element),
  description: 'the page in sight',
);

/// How far down that page is, in whole pixels.
int depthOfRead(WidgetTester tester) => _scrollOf(tester).offset.round();

/// How far under the first line of the block reading [words] the top of [card]
/// stands, in whole pixels.
int underRead(WidgetTester tester, Finder card, String words) =>
    (tester.getTopLeft(card).dy - tester.getTopLeft(textOfRead(words)).dy)
        .round();

/// The words of the first of its blocks whose middle is in sight.
String firstRead(WidgetTester tester) {
  final page = tester.getRect(drawnPage);
  final blocks = [
    for (final block in _blocksOfRead.evaluate())
      (block: block.widget as PageBody, at: _middleOf(tester, block).dy),
  ]..sort((a, b) => a.at.compareTo(b.at));
  return _wordsOf(
    blocks.firstWhere((each) => each.at >= page.top).block.row.part,
  );
}

Finder get _blocksOfRead =>
    find.descendant(of: drawnPage, matching: find.byType(PageBody));

Offset _middleOf(WidgetTester tester, Element block) =>
    tester.getCenter(find.byElementPredicate((each) => each == block));

/// How far down that page goes.
double endOfRead(WidgetTester tester) =>
    _scrollOf(tester).position.maxScrollExtent;

/// Reads that page on to [y] down it, and waits out what that moves.
Future<void> readDownTo(WidgetTester tester, double y) async {
  _scrollOf(tester).jumpTo(y);
  await letPageSettle(tester);
}

/// Whether the first line of the block reading [words] is in sight on that page.
bool isReadInSight(WidgetTester tester, String words) {
  if (readBlock(words).evaluate().isEmpty) return false;
  final block = textOfRead(words);
  final page = tester.getRect(drawnPage);
  return page.contains(tester.getTopLeft(block)) &&
      page.contains(tester.getRect(block).topRight);
}

/// How tall the block reading [words] is drawn in the window.
double tallOfRead(WidgetTester tester, String words) =>
    tester.getRect(textOfRead(words)).height;

/// Turns the wheel [by] over that page, down for more than none, with [held] held
/// if any, and waits out what that moves.
Future<void> wheelRead(
  WidgetTester tester,
  double by, {
  LogicalKeyboardKey? held,
}) async {
  if (held != null) await tester.sendKeyDownEvent(held);
  tester.binding.handlePointerEvent(
    PointerScrollEvent(
      position: tester.getCenter(drawnPage),
      scrollDelta: Offset(0, by),
    ),
  );
  await letPageSettle(tester);
  if (held != null) await tester.sendKeyUpEvent(held);
  await tester.pump();
}

/// Has two fingers on that page, [from] apart, part or meet until they're [to]
/// apart, lifts them, and waits out what that moves.
Future<void> pinchRead(
  WidgetTester tester, {
  required Offset from,
  required Offset to,
}) async {
  final middle = tester.getCenter(drawnPage);
  final one = await tester.startGesture(middle - from / 2);
  final other = await tester.startGesture(middle + from / 2);
  await tester.pump();
  const steps = 8;
  final by = (to - from) / (2.0 * steps);
  for (var step = 0; step < steps; step++) {
    await one.moveBy(-by);
    await other.moveBy(by);
    await tester.pump();
  }
  await one.up();
  await other.up();
  await letPageSettle(tester);
}

/// Scrolls that page [by], as the next frame shows it.
void scrollRead(WidgetTester tester, double by) {
  final scroll = _scrollOf(tester);
  scroll.jumpTo(scroll.offset + by);
}

ScrollController _scrollOf(WidgetTester tester) =>
    tester.widget<PageRows>(drawnPage).scroll;

/// What stands in the ring of what you have open on that page, and in the outline
/// of what a click would note: the words of its blocks, one after another; none
/// where nothing is outlined so.
String ringedOnRead(WidgetTester tester) =>
    _outlinedOnRead(tester, (palette) => palette.ink3);
String notableOnRead(WidgetTester tester) =>
    _outlinedOnRead(tester, (palette) => palette.ink3.withValues(alpha: .5));

/// The same of the outlines round what changed since you last looked.
String changedOnRead(WidgetTester tester) =>
    _outlinedOnRead(tester, (palette) => palette.accent);

String _outlinedOnRead(WidgetTester tester, Color Function(Palette) ink) {
  final outlines = find.ancestor(
    of: drawnPage,
    matching: find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.foregroundPainter != null,
    ),
  );
  final layer = tester.renderObject<RenderCustomPaint>(outlines.first);
  final color = ink(Palette.of(tester.element(drawnPage)));
  final canvas = TestRecordingCanvas();
  layer.foregroundPainter!.paint(canvas, layer.size);
  final outlined = [
    for (final RecordedInvocation(:invocation) in canvas.invocations)
      if (invocation.memberName == #drawRRect)
        if (invocation.positionalArguments case [
          final RRect box,
          final Paint paint,
        ] when paint.color.toARGB32() == color.toARGB32())
          MatrixUtils.transformRect(layer.getTransformTo(null), box.outerRect),
  ];
  return [
    for (final block in _blocksOfRead.evaluate())
      if (outlined.any((box) => box.contains(_middleOf(tester, block))))
        _wordsOf((block.widget as PageBody).row.part),
  ].join(' ');
}

/// The one block of the page in sight that reads [words], a table's row's cells
/// apart by a space; none of a version that waits under it.
Finder readBlock(String words) => find.byElementPredicate(
  (element) => switch (element.widget) {
    PageBody(:final row) => _wordsOf(row.part) == words && !_waits(element),
    _ => false,
  },
  description: 'the block that reads "$words"',
);

/// Whether [element] is of a version that waits under the one in sight, which takes
/// none of your presses; nor does a list as it glides, inside its page.
bool _waits(Element element) {
  var inList = element.widget is! PageRows;
  var waits = false;
  element.visitAncestorElements((over) {
    if (inList) {
      inList = over.widget is! PageRows;
      return true;
    }
    waits = switch (over.widget) {
      IgnorePointer(:final ignoring) => ignoring,
      _ => false,
    };
    // No further than its own page's views.
    return !waits && over.widget is! Unzoomed;
  });
  return waits;
}

String _wordsOf(PagePart part) =>
    [for (final each in part.block.words) each.text].join(' ');

/// The words of that block, as they're drawn, past an item's mark, a picture among
/// them in place of its name; a table's row's first cell's.
Finder textOfRead(String words) => descendant(
  of: readBlock(words),
  matching: find.byElementPredicate((element) {
    final widget = element.widget;
    if (widget is! RichText) return false;
    final drawn = widget.text.toPlainText();
    return drawn.isNotEmpty &&
        words.startsWith(drawn.split('\uFFFC').first) &&
        // An item's disc is a text of one drawing, as a picture is.
        element.findAncestorWidgetOfExactType<ListMark>() == null;
  }),
).first;

/// The middle of [words] in the block reading [block], in the window.
Offset middleOfRead(WidgetTester tester, String block, String words) =>
    wordsRectIn(tester, textOfRead(block), words).center;

/// Clicks [words] in the block reading [block], once, with [held] held if any, and
/// waits out what that moves.
Future<void> clickRead(
  WidgetTester tester,
  String block,
  String words, {
  LogicalKeyboardKey? held,
}) async {
  final at = middleOfRead(tester, block, words);
  if (held != null) await tester.sendKeyDownEvent(held);
  await clickAt(tester, at, times: 1);
  if (held != null) await tester.sendKeyUpEvent(held);
  await letPageSettle(tester);
}

/// Clicks [words] in the block reading [block] with the wheel, and waits out what
/// that moves.
Future<void> middleClickRead(
  WidgetTester tester,
  String block,
  String words,
) async {
  await tester.tapAt(
    middleOfRead(tester, block, words),
    buttons: kMiddleMouseButton,
    kind: PointerDeviceKind.mouse,
  );
  await letPageSettle(tester);
}

/// Drags the mouse from the start of [from], in the block reading [block], to the
/// end of [to], in that block or in the one reading [toBlock], under it or over it,
/// lets go, and waits out what that moves.
Future<void> dragRead(
  WidgetTester tester, {
  required String block,
  required String from,
  String? toBlock,
  required String to,
}) async {
  final start = wordsLinesIn(tester, textOfRead(block), from).first;
  final end = wordsLinesIn(tester, textOfRead(toBlock ?? block), to).last;
  const inside = Offset(1, 0);
  final mouse = await tester.startGesture(
    start.centerLeft + inside,
    kind: PointerDeviceKind.mouse,
  );
  await tester.pump();
  await mouse.moveTo(end.centerRight - inside);
  await tester.pump();
  await mouse.up();
  await letPageSettle(tester);
}
