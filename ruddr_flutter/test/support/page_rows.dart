import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart' show MaterialApp;
import 'package:ruddr_flutter/src/model/page_change.dart';
import 'package:ruddr_flutter/src/shell/page_blocks.dart';
import 'package:ruddr_flutter/src/shell/page_row.dart';
import 'package:ruddr_flutter/src/shell/page_rows.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/wheel_glide.dart';
import 'package:ruddr_flutter/src/widgets/zoom.dart';

import 'motion.dart';

// A Markdown page's rows in their list ([PageRows]; docs.md, *You type into the
// page*; A756).

/// The rows of the page that [text] is, at rest, each named by its first text and
/// how many of the same stand over it.
List<PageRowRead> pageRowsOf(String text) {
  final page = PageChange.read(was: text, now: text, changes: const [])!;
  final named = <String, int>{};
  return [
    for (final part in page.parts)
      PageRowRead(
        part,
        id: switch (part.block.words.firstOrNull?.text ?? '') {
          final words => (
            words,
            named.update(words, (seen) => seen + 1, ifAbsent: () => 0),
          ),
        },
        cardParts: page.cards[part.card] ?? [part],
      ),
  ];
}

/// The name of the first row that reads [words].
Object rowReading(String words) => (words, 0);

/// Shows the page that [text] is in a window [width] by [height], the app drawn
/// [zoom] times its size, and [places] telling where its rows stand; shown again
/// with another text, the page changes to it. Returns its scroll.
Future<ScrollController> showPageRows(
  WidgetTester tester,
  String text, {
  required PageRowPlaces places,
  double width = 1000,
  double height = 700,
  double zoom = 1,
}) async {
  tester.view
    ..physicalSize = Size(width, height)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final scroll = WheelGlideController();
  addTearDown(scroll.dispose);
  await changePageRows(
    tester,
    text,
    places: places,
    scroll: scroll,
    zoom: zoom,
  );
  return scroll;
}

/// The page that [scroll] scrolls is [text] now.
Future<void> changePageRows(
  WidgetTester tester,
  String text, {
  required PageRowPlaces places,
  required ScrollController scroll,
  double zoom = 1,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Zoom(
        factor: zoom,
        child: PageRows(
          rows: pageRowsOf(text),
          places: places,
          scroll: scroll,
          bodyOf: _body,
        ),
      ),
    ),
  );
  await settle(tester);
}

Widget _body(PageRowDrawn row, PageLook look, double across) => PageBody(
  row: row,
  look: look,
  across: across,
  form: look.formOf(row, diff: true),
);

/// Where the row drawn that reads [words] stands in the window.
Rect rowDrawn(WidgetTester tester, String words) => tester.getRect(
  find.byWidgetPredicate(
    (widget) =>
        widget is PageBody && widget.row.part.block.words.first.text == words,
    description: 'the row that reads "$words"',
  ),
);
