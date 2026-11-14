import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' show EditableText, SizedBox;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/links.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_pages.dart' show ListedRow;
import 'package:ruddr_flutter/src/shell/live_pages.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart' show SiteKey;
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/shell/web_page_pane.dart' show SiteIcon;
import 'package:ruddr_flutter/src/widgets/chips.dart';

import '../support/page_fixtures.dart';
import '../support/pages.dart';
import 'copy_test.dart' show selectWithMouse;

// A new page (live.md, *A new page*; page 19 v6; L119): Ctrl+T, + at the
// strip's end, or New page in the title's list puts a field in the head's
// title's place, which takes words or an address: an address goes straight
// there, and words search with your search engine, Google unless you
// choose another, which this machine keeps. Words you select in a chat
// offer Search beside Copy, the results a live page in the panel.

/// The drift package's page on pub.dev, a live page of Design pages'.
final drift = Uri.parse('https://pub.dev/packages/drift');

/// Flutter's testing docs, another.
final testing = Uri.parse('https://docs.flutter.dev/testing');

/// drift's page on transactions, a link of Design pages'.
final transactions = Uri.parse(
  'https://drift.simonbinder.eu/docs/transactions/',
);

/// What the agent of Design pages said, which a test selects.
const said = 'Reads inside a transaction see the rows it wrote';

/// Design pages with its page's card and the agent's line [said].
FakeBackend withSaid() => PagesPage.backend(
  lines: [AgentMessage(id: 'said', at: DateTime(2026, 11, 6, 14), text: said)],
);

/// The field a new page's head holds.
Finder get newPageField => inLiveHead(find.byType(EditableText));

/// Starts on Design pages with [opened] each open as a live page, the last
/// on screen, its engine kept in [engine] when given.
Future<FakePageWeb> openPages(
  WidgetTester tester,
  List<Uri> opened, {
  KeptSearchEngine? engine,
  FakeBackend? backend,
}) async {
  final web = siteWeb();
  await startWithPage(
    tester,
    backend ?? withSaid(),
    web,
    overrides: [...?engine?.startsWith],
  );
  for (final url in opened) {
    await openLink(tester, url);
  }
  return web;
}

/// Types [typed] in the new page's field and presses Enter.
Future<void> typeAndGo(WidgetTester tester, String typed) async {
  await tester.enterText(newPageField, typed);
  await tester.pump();
  await tester.testTextInput.receiveAction(TextInputAction.go);
  await letPageSettle(tester);
}

/// What the chip in a new page's foot says.
String engineChipLabel(WidgetTester tester) =>
    tester.widget<HeaderChip>(inWebPage(find.byType(HeaderChip))).label;

/// A new page's foot line in page 19's words, with no engine chosen.
Finder get footWords => inWebPage(
  find.textContaining(
    RegExp(
      r'^Words search with \uFFFC, Google unless you choose another; '
      r'an address goes straight there\.$',
    ),
    findRichText: true,
  ),
);

/// Design pages' live pages, by address, in order.
List<Uri> livePagesOf(WidgetTester tester) => [
  for (final page in ProviderScope.containerOf(
    tester.element(find.byType(RuddrApp)),
  ).read(livePagesProvider).of(PagesPage.chat.id))
    page.url,
];

void main() {
  group("Given drift's page live in Design pages' panel,", () {
    testWidgets(
      'when Ctrl+T is pressed in it, an address typed and Enter pressed, '
      'then the chat has a new live page there, over https, on screen.',
      (tester) async {
        final web = await openPages(tester, [drift]);
        web.shownSite.press(SiteKey.newPage);
        await letPageSettle(tester);

        await typeAndGo(tester, 'docs.flutter.dev/testing');

        expect(livePagesOf(tester), [drift, testing]);
        expect(web.shownSite.loads, [testing]);
      },
    );

    testWidgets('when Ctrl+T is pressed in it, words typed and Enter pressed, '
        "then the chat has a new live page of Google's results for them.", (
      tester,
    ) async {
      final web = await openPages(tester, [drift]);
      web.shownSite.press(SiteKey.newPage);
      await letPageSettle(tester);

      await typeAndGo(tester, 'drift transaction isolation');

      expect(web.shownSite.loads, [
        Uri.parse(
          'https://www.google.com/search?q=drift+transaction+isolation',
        ),
      ]);
    });

    testWidgets('when Ctrl+T is pressed in it and words typed, '
        'then under the field it offers to search for them, Enter beside it.', (
      tester,
    ) async {
      final web = await openPages(tester, [drift]);
      web.shownSite.press(SiteKey.newPage);
      await letPageSettle(tester);

      await tester.enterText(newPageField, 'drift transaction isolation');
      await tester.pump();

      expect(
        inWebPage(find.text('Search for drift transaction isolation')),
        findsOneWidget,
      );
      expect(inWebPage(find.text('Enter')), findsOneWidget);
    });

    testWidgets('when Ctrl+T is pressed in it, words typed and Escape pressed, '
        'then the head shows its title again, and no page opens.', (
      tester,
    ) async {
      final web = await openPages(tester, [drift]);
      web.shownSite.press(SiteKey.newPage);
      await letPageSettle(tester);
      await tester.enterText(newPageField, 'drift');

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await letPageSettle(tester);

      expect(newPageField, findsNothing);
      expect(inLiveHead(find.byType(SiteIcon)), findsOneWidget);
      expect(livePagesOf(tester), [drift]);
    });

    testWidgets('when its title is clicked and New page clicked in its list, '
        'then the head holds the new page\'s field.', (tester) async {
      await openPages(tester, [drift]);
      await tester.tap(inLiveHead(find.byType(SiteIcon)));
      await letPageSettle(tester);

      await tester.tap(find.text('New page: search or an address…'));
      await letPageSettle(tester);

      expect(newPageField, findsOneWidget);
    });

    testWidgets("when Bing is chosen in the field's foot and words searched, "
        "then the new page is Bing's results for them.", (tester) async {
      final web = await openPages(tester, [drift]);
      web.shownSite.press(SiteKey.newPage);
      await letPageSettle(tester);
      await tester.tap(inWebPage(find.text('your search engine')));
      await letPageSettle(tester);
      await tester.tap(find.text('Bing'));
      await letPageSettle(tester);

      await typeAndGo(tester, 'drift');

      expect(web.shownSite.loads, [
        Uri.parse('https://www.bing.com/search?q=drift'),
      ]);
    });

    testWidgets(
      'when Ctrl+T is pressed in it, with no engine chosen, '
      "then the field's foot says page 19's words, Google unless you choose another.",
      (tester) async {
        final web = await openPages(tester, [drift]);

        web.shownSite.press(SiteKey.newPage);
        await letPageSettle(tester);

        expect(engineChipLabel(tester), 'your search engine');
        expect(footWords, findsOneWidget);
      },
    );

    testWidgets("when Bing is chosen in the field's foot, "
        'then the chip names Bing, and the clause about Google goes.', (
      tester,
    ) async {
      final web = await openPages(tester, [drift]);
      web.shownSite.press(SiteKey.newPage);
      await letPageSettle(tester);

      await tester.tap(inWebPage(find.text('your search engine')));
      await letPageSettle(tester);
      await tester.tap(find.text('Bing'));
      await letPageSettle(tester);

      expect(engineChipLabel(tester), 'Bing');
      expect(
        inWebPage(
          find.textContaining(
            RegExp(
              r'^Words search with \uFFFC; an address goes straight there\.$',
            ),
            findRichText: true,
          ),
        ),
        findsOneWidget,
      );
    });
  });

  group(
    "Given drift's and the testing docs' pages live in Design pages' panel,",
    () {
      testWidgets("when + at the strip's end is clicked, "
          "then the head holds the new page's field in the strip's place.", (
        tester,
      ) async {
        await openPages(tester, [drift, testing]);

        await tester.tap(inLiveHead(find.bySemanticsLabel('New page')));
        await letPageSettle(tester);

        expect(newPageField, findsOneWidget);
        expect(inLiveHead(find.byType(SiteIcon)), findsNothing);
      });
    },
  );

  group('Given a machine that keeps your search engine,', () {
    testWidgets(
      'when Bing is chosen in a new page\'s foot, and the next window searches words, '
      "then it searches with Bing.",
      (tester) async {
        final engine = KeptSearchEngine();
        var web = await openPages(tester, [drift], engine: engine);
        web.shownSite.press(SiteKey.newPage);
        await letPageSettle(tester);
        await tester.tap(inWebPage(find.text('your search engine')));
        await letPageSettle(tester);
        await tester.tap(find.text('Bing'));
        await letPageSettle(tester);

        await tester.pumpWidget(const SizedBox());
        web = await openPages(tester, [drift], engine: engine);
        web.shownSite.press(SiteKey.newPage);
        await letPageSettle(tester);
        await typeAndGo(tester, 'drift');

        expect(web.shownSite.loads, [
          Uri.parse('https://www.bing.com/search?q=drift'),
        ]);
      },
    );
  });

  group("Given Design pages, its agent's line saying what a test selects,", () {
    testWidgets('when the line is selected, and Search clicked in its menu, '
        "then the panel holds a live page of Google's results for its words.", (
      tester,
    ) async {
      final web = await openPages(tester, const []);
      await selectWithMouse(tester, from: find.text(said), to: find.text(said));
      final words = tester.getCenter(find.text(said));
      final mouse = await tester.startGesture(
        words,
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await mouse.up();
      await tester.pump();

      await tester.tap(find.text('Search'));
      await letPageSettle(tester);

      expect(web.shownSite.loads, [
        Uri.parse(
          'https://www.google.com/search?q='
          '${Uri.encodeQueryComponent(said)}',
        ),
      ]);
      expect(find.byType(ThreadView), findsOneWidget);
    });
  });

  group(
    "Given drift's page live in Design pages' panel, "
    "and drift's package, drift's transactions, Flutter's testing docs and SQLite's isolation page, untitled, among the chat's links,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = withSaid()
          ..chatLinks[PagesPage.chat.id] = ChatLinks(
            links: [
              ChatLink(
                url: '$testing',
                at: DateTime(2026, 11, 6, 13, 55),
                title: 'Testing Flutter apps',
              ),
              ChatLink(
                url: '$drift',
                at: DateTime(2026, 11, 6, 11, 40),
                title: 'drift',
              ),
              ChatLink(
                url: '$transactions',
                at: DateTime(2026, 11, 6, 11, 20),
                title: 'Transactions',
              ),
              ChatLink(
                url: 'https://sqlite.org/isolation.html',
                at: DateTime(2026, 11, 6, 10, 5),
              ),
            ],
          );
      });

      testWidgets(
        'when Ctrl+T is pressed in it and isolation typed, '
        "then SQLite's link under the field says its address once, with no line under it.",
        (tester) async {
          final web = await openPages(tester, [drift], backend: backend);
          web.shownSite.press(SiteKey.newPage);
          await letPageSettle(tester);

          await tester.enterText(newPageField, 'isolation');
          await tester.pump();

          expect(
            inWebPage(find.textContaining('sqlite.org/isolation.html')),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when Ctrl+T is pressed in it and Drift typed, '
        "then under the field, under In this chat's links, it lists the two whose address or title holds it, the newest first.",
        (tester) async {
          final web = await openPages(tester, [drift], backend: backend);
          web.shownSite.press(SiteKey.newPage);
          await letPageSettle(tester);

          await tester.enterText(newPageField, 'Drift');
          await tester.pump();

          expect(inWebPage(find.text("IN THIS CHAT'S LINKS")), findsOneWidget);
          expect(
            [
              for (final row in tester.widgetList<ListedRow>(
                inWebPage(find.byType(ListedRow)),
              ))
                row.title,
            ],
            ['drift', 'Transactions'],
          );
        },
      );

      testWidgets(
        'when Ctrl+T is pressed in it, drift typed and Transactions clicked under the field, '
        'then the chat has a new live page there, on screen.',
        (tester) async {
          final web = await openPages(tester, [drift], backend: backend);
          web.shownSite.press(SiteKey.newPage);
          await letPageSettle(tester);
          await tester.enterText(newPageField, 'drift');
          await tester.pump();

          await tester.tap(inWebPage(find.text('Transactions')));
          await letPageSettle(tester);

          expect(livePagesOf(tester), [drift, transactions]);
          expect(web.shownSite.loads, [transactions]);
        },
      );
    },
  );
}
