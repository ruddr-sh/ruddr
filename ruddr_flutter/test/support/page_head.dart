import 'dart:convert' show utf8;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart'
    show
        EditableText,
        Offset,
        RichText,
        Size,
        StringCharacters,
        TextDirection,
        TextPainter,
        TextPosition,
        TextSpan;
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_flutter/src/app.dart' show RuddrApp;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart' show Text;
import 'package:ruddr_flutter/src/shell/page_edit.dart' show PageMode;
import 'package:ruddr_flutter/src/shell/page_markdown.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show NewsDot, PageEditsBar, PageHeadButtons, PageHeadTitle, PageModeTabs;
import 'package:ruddr_flutter/src/shell/page_views.dart' show pageViewsProvider;
import 'package:ruddr_flutter/src/shell.dart' show Shell;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show panelOwnerProvider;
import 'package:ruddr_flutter/src/shell/side_widths.dart' show SideWidths;
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;
import 'package:ruddr_flutter/src/widgets/tip.dart' show Tip;

import 'app.dart' show FakeFrame;
import 'page_fixtures.dart';
import 'pages.dart';

// The bar of a Markdown page in the panel, in a narrow one (A767): what stands in it,
// and your changes to it, as many as a test says.

/// Twelve items of a list, apart from each other, under the page's heading.
final _items = [
  '# Decisions',
  for (var at = 1; at <= 12; at++) ...['', '- Item $at waits.', '', 'Then:'],
];

/// Design pages' Markdown page, its twelve items at v1, which the window shows, its
/// agent's [latest] version later.
FakeBackend twelveItems({int latest = 1}) =>
    PagesPage.backend(
      row: MarkdownPage.page.copyWith(
        latestVersion: latest,
        seenVersion: latest,
      ),
      view: MarkdownPage.v1,
    )..setPageFile(
      PagesPage.id,
      1,
      MarkdownPage.file,
      utf8.encode('${_items.join('\n')}\n'),
    );

/// Opens the page of [backend] docked in a panel [panel] wide, on a full-HD window,
/// the window's own buttons over the panel's end, as on Windows and Linux, or at the
/// window's start with [lights], as on a Mac.
Future<void> openInPanel(
  WidgetTester tester,
  FakeBackend backend, {
  required double panel,
  bool lights = false,
}) async {
  await startWithPage(
    tester,
    backend,
    FakePageWeb(),
    size: const Size(1920, 1080),
    frame: FakeFrame(
      sideWidths: SideWidths(panel: panel),
      lights: lights ? 70 : null,
    ),
  );
  await openPageIn(tester);
}

/// A desktop's window 760 of the app's points wide, as its zoom draws them.
const windowOf760 = Size(760 * Shell.zoom, 900);

/// Goes to [mode] of the page, wherever its switch stands.
Future<void> chooseMode(WidgetTester tester, PageMode mode) async {
  final app = ProviderScope.containerOf(tester.element(find.byType(RuddrApp)));
  app
      .read(pageViewsProvider)
      .shownOf(app.read(panelOwnerProvider), PagesPage.id)!
      .editing
      .actions!
      .choose(mode);
  await letPageSettle(tester);
}

/// Writes the first [count] of its twelve items again, one after the other, each a
/// change of its own, and goes back to Edit.
Future<void> changeItems(WidgetTester tester, int count) async {
  await chooseMode(tester, PageMode.markdown);
  final lines = [..._items];
  final items = [
    for (final (at, line) in _items.indexed)
      if (line.startsWith('- ')) at,
  ];
  for (final at in items.take(count)) {
    lines[at] = '${lines[at]} Now.';
    await tester.enterText(
      find.descendant(
        of: find.byType(PageMarkdown),
        matching: find.byType(EditableText),
      ),
      lines.join('\n'),
    );
    await tester.pump();
  }
  await letPageSettle(tester);
  await chooseMode(tester, PageMode.edit);
}

/// What stands in the page's head, left to right, as a click reaches it: the page's
/// title and its file, its version, the switch's three as one, by their words or, in
/// brackets, their icons' tips, what it says of your changes after its dot, each button by its words, and each icon by its tip; … after
/// what's cut at its end, and no more than … for what has no room for its first letter
/// before it.
String headStands(WidgetTester tester) {
  Iterable<Finder> each(Finder finder) => [
    for (var at = 0; at < finder.evaluate().length; at++) finder.at(at),
  ];
  Iterable<Finder> texts(Finder of) =>
      each(find.descendant(of: of, matching: find.byType(Text)).hitTestable());
  String said(Finder words) {
    final text = tester.widget<Text>(words);
    final whole = text.data ?? text.textSpan!.toPlainText();
    final drawn = tester.renderObject<RenderParagraph>(words);
    if (!drawn.didExceedMaxLines) return whole;
    final least = TextPainter(
      text: TextSpan(
        text: '${whole.characters.first}…',
        style: drawn.text
            .getSpanForPosition(const TextPosition(offset: 0))
            ?.style,
      ),
      textDirection: TextDirection.ltr,
      textScaler: drawn.textScaler,
    )..layout();
    final holds = drawn.size.width >= least.width;
    least.dispose();
    return holds ? '$whole…' : '…';
  }

  final parts = <({double at, String name})>[];
  void add(Finder part, String name) =>
      parts.add((at: tester.getRect(part).left, name: name));

  for (final part in [PageHeadTitle, PageHeadButtons]) {
    for (final words in texts(inLiveHead(find.byType(part)))) {
      add(words, said(words));
    }
  }
  for (final tabs in each(inLiveHead(find.byType(PageModeTabs)))) {
    final words = texts(tabs).map(said).join('/');
    final icons = [
      for (final tip in each(
        find.descendant(of: tabs, matching: find.byType(Tip)).hitTestable(),
      ))
        tester.widget<Tip>(tip).tip,
    ].join('/');
    add(tabs, words.isEmpty ? '[$icons]' : words);
  }
  for (final bar in each(inLiveHead(find.byType(PageEditsBar)))) {
    for (final dot in each(
      find.descendant(of: bar, matching: find.byType(NewsDot)),
    )) {
      add(dot, '●');
    }
    for (final words in texts(bar)) {
      add(words, said(words));
    }
  }
  for (final tip in each(inLiveHead(find.byType(Tip)).hitTestable())) {
    final says = tester.widget<Tip>(tip).tip;
    final said = find.descendant(
      of: tip,
      matching: find.byWidgetPredicate(
        (widget) => widget is NewsDot || widget is Button,
      ),
    );
    final tab = find.ancestor(of: tip, matching: find.byType(PageModeTabs));
    if (says != null && said.evaluate().isEmpty && tab.evaluate().isEmpty) {
      add(tip, says);
    }
  }
  parts.sort((one, other) => one.at.compareTo(other.at));
  return parts.map((part) => part.name).join(' | ');
}

/// The modes of the page's switch that stand whole in its head, each reached by a click at
/// both ends of its word, in the order they stand.
String modesWhole(WidgetTester tester) {
  final words = find.descendant(
    of: inLiveHead(find.byType(PageModeTabs)),
    matching: find.byType(RichText),
  );
  return [
    for (final element in words.evaluate())
      if ([
        for (final (end, inset) in [(true, 1.0), (false, -1.0)])
          tester
              .hitTestOnBinding(switch (tester.getRect(
                find.byWidget(element.widget),
              )) {
                final rect =>
                  (end ? rect.centerLeft : rect.centerRight) + Offset(inset, 0),
              })
              .path
              .any((entry) => entry.target == element.renderObject),
      ].every((reached) => reached))
        (element.widget as RichText).text.toPlainText(),
  ].join('/');
}
