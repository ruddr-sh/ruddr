import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart'
    show EditableText, Image, SizedBox;
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/model/links.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/bar_panel.dart' show PanelBack;
import 'package:ruddr_flutter/src/shell/chat_doors.dart' show ChatDoor;
import 'package:ruddr_flutter/src/shell/chat_pages.dart' show ListedRow;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/live_pages.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PagePane;
import 'package:ruddr_flutter/src/shell/page_web.dart'
    show PageAt, PageKey, SiteKey;
import 'package:ruddr_flutter/src/shell/side_panel.dart' show SidePanelView;
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/shell/web_page_pane.dart' show SiteIcon;
import 'package:ruddr_flutter/src/widgets/chips.dart';

import '../support/app.dart';
import '../support/captures.dart' show desktopDrawing;
import '../support/decision_fixtures.dart';
import '../support/keys.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/side_lines.dart' show drawnWideIn;
import '../support/system.dart';
import 'copy_test.dart' show selectWithMouse;
import '../support/threads.dart' show restOn;
import 'side_panel_test.dart' show bodyOf, panelOf;

// A new page (live.md, *A new page*; page 19 v6; L119): Ctrl+T anywhere in
// a chat, + at the strip's end, New page in the title's list, or + in the
// head of the chat's Pages puts a field in the head's title's place, which
// takes words or an address: an address goes straight there, and words
// search with your search engine, Google unless you choose another, which
// this machine keeps. Where the panel shows none of the chat's live pages,
// the field stands alone, the panel opening on it, and Escape gives the
// panel back as it was (A109). Words you select in a chat offer Search
// beside Copy, the results a live page in the panel.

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
    tester.widget<HeaderChip>(inNewPageOptions(find.byType(HeaderChip))).label;

/// A new page's foot line in page 19's words, with no engine chosen.
Finder get footWords => inNewPageOptions(
  find.textContaining(
    RegExp(
      r'^Words search with \uFFFC, Google unless you choose another; '
      r'an address goes straight there\.$',
    ),
    findRichText: true,
  ),
);

/// Design pages' live pages, by address, in order.
List<Uri> livePagesOf(WidgetTester tester) =>
    livePagesIn(tester, PagesPage.chat.id);

/// Chat [chat]'s live pages, by address, in order.
List<Uri> livePagesIn(WidgetTester tester, ChatId chat) => [
  for (final page in ProviderScope.containerOf(
    tester.element(find.byType(RuddrApp)),
  ).read(livePagesProvider).of(chat))
    page.url,
];

/// Brief, a chat of kestrel's with no page, artifact or live page.
final brief = DecisionsPage.brief.id;

/// Google's results for drift, as a new page searches for them.
final googleDrift = Uri.parse('https://www.google.com/search?q=drift');

/// Starts on Design pages, with no live page, and opens Brief, its panel
/// closed.
Future<FakePageWeb> openBrief(WidgetTester tester) async {
  final web = await openPages(tester, const []);
  await showChat(tester, brief);
  return web;
}

/// Presses Ctrl+T where the keys are.
Future<void> pressCtrlT(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyT);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
}

/// Clicks the open chat's composer, which takes the keys, and presses
/// Ctrl+T there.
Future<void> ctrlTInComposer(WidgetTester tester) async {
  await tester.tap(composerField);
  await tester.pump();
  await pressCtrlT(tester);
}

/// Whether the new page's field holds the keys.
bool fieldHasKeys(WidgetTester tester) =>
    tester.widget<EditableText>(newPageField).focusNode.hasFocus;

/// What the new page's field holds.
String fieldWords(WidgetTester tester) =>
    tester.widget<EditableText>(newPageField).controller.text;

/// How wide the panel stands docked as drawn, in a window with no frame,
/// which draws at its own size.
final dockedWidth = drawnWideIn(desktopDrawing.width);

/// A live page's own view under the panel's head, the site's still.
Finder get siteUnder => inWebPage(find.byType(Image));

/// + in the head of the chat's Pages, by its tip.
Finder get plusInPages => find.descendant(
  of: find.byType(SidePanelView),
  matching: findTip('New page'),
);

void main() {
  readsSemantics();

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
        inNewPageOptions(find.text('Search for drift transaction isolation')),
        findsOneWidget,
      );
      expect(inNewPageOptions(find.text('Enter')), findsOneWidget);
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

    testWidgets(
      'when the globe + after its one tab is clicked, '
      "then the head holds the new page's field, + standing after the last site whatever their count (web-nav/p2 D).",
      (tester) async {
        await openPages(tester, [drift]);

        await tester.tap(inLiveHead(findTip('New page')));
        await letPageSettle(tester);

        expect(newPageField, findsOneWidget);
      },
    );

    testWidgets("when Bing is chosen in the field's foot and words searched, "
        "then the new page is Bing's results for them.", (tester) async {
      final web = await openPages(tester, [drift]);
      web.shownSite.press(SiteKey.newPage);
      await letPageSettle(tester);
      await tester.tap(inNewPageOptions(find.text('your search engine')));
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

      await tester.tap(inNewPageOptions(find.text('your search engine')));
      await letPageSettle(tester);
      await tester.tap(find.text('Bing'));
      await letPageSettle(tester);

      expect(engineChipLabel(tester), 'Bing');
      expect(
        inNewPageOptions(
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

    testWidgets(
      'when Ctrl+L is pressed in it and Ctrl+T in the address it gives, '
      "then the head holds the new page's field, drift's page under it.",
      (tester) async {
        final web = await openPages(tester, [drift]);
        web.shownSite.press(SiteKey.address);
        await letPageSettle(tester);

        await pressCtrlT(tester);
        await letPageSettle(tester);

        expect(newPageField, findsOneWidget);
        expect(siteUnder, findsOneWidget);
      },
    );

    testWidgets("when Ctrl+T is pressed in Design pages' composer, "
        "then the head holds the new page's field, drift's page under it.", (
      tester,
    ) async {
      await openPages(tester, [drift]);

      await ctrlTInComposer(tester);
      await letPageSettle(tester);

      expect(newPageField, findsOneWidget);
      expect(siteUnder, findsOneWidget);
    });

    testWidgets(
      "when Ctrl+T is pressed in Design pages' composer and Escape pressed, "
      "then the head shows drift's title again, its page on screen.",
      (tester) async {
        await openPages(tester, [drift]);
        await ctrlTInComposer(tester);
        await letPageSettle(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await letPageSettle(tester);

        expect(inLiveHead(find.byType(SiteIcon)), findsOneWidget);
        expect(siteUnder, findsOneWidget);
      },
    );
  });

  group("Given drift's page live in Design pages, its panel closed,", () {
    testWidgets(
      'when Ctrl+T is pressed in its composer, '
      "then the panel opens on a new page's field, with no page under it and no ⋯ for one.",
      (tester) async {
        await openPages(tester, [drift]);
        await tester.tap(find.bySemanticsLabel('Close the panel'));
        await letPageSettle(tester);

        await ctrlTInComposer(tester);
        await letPageSettle(tester);

        expect(newPageField, findsOneWidget);
        expect(siteUnder, findsNothing);
        expect(inLiveHead(findTip('More')), findsNothing);
      },
    );

    testWidgets(
      'when Ctrl+T is pressed in its composer, an address typed and Enter pressed, '
      "then the chat has a new live page there after drift's, on screen.",
      (tester) async {
        final web = await openPages(tester, [drift]);
        await tester.tap(find.bySemanticsLabel('Close the panel'));
        await letPageSettle(tester);
        await ctrlTInComposer(tester);
        await letPageSettle(tester);

        await typeAndGo(tester, 'docs.flutter.dev/testing');

        expect(livePagesOf(tester), [drift, testing]);
        expect(web.shownSite.loads, [testing]);
      },
    );
  });

  group('Given Brief open, a chat with no page, its panel closed,', () {
    testWidgets('when Ctrl+T is pressed in its composer, '
        "then the panel opens on a new page's field, which holds the keys.", (
      tester,
    ) async {
      await openBrief(tester);

      await ctrlTInComposer(tester);
      await letPageSettle(tester);

      expect(newPageField, findsOneWidget);
      expect(fieldHasKeys(tester), isTrue);
    });

    testWidgets('when Ctrl+T is pressed in its composer, '
        'then the field stands alone, with no page under it and no ‹.', (
      tester,
    ) async {
      await openBrief(tester);

      await ctrlTInComposer(tester);
      await letPageSettle(tester);

      expect(newPageField, findsOneWidget);
      expect(siteUnder, findsNothing);
      expect(inLiveHead(find.byType(PanelBack)), findsNothing);
    });

    testWidgets('when Ctrl+T is pressed in its composer, '
        "then the new page's field opens, its header with no Pages door yet.", (
      tester,
    ) async {
      await openBrief(tester);

      await ctrlTInComposer(tester);
      await letPageSettle(tester);

      expect(newPageField, findsOneWidget);
      expect(pagesButton, findsNothing);
    });

    testWidgets(
      'when Ctrl+T is pressed in its composer, drift typed and Enter pressed, '
      "then Brief has a live page of Google's results for drift, on screen.",
      (tester) async {
        final web = await openBrief(tester);
        await ctrlTInComposer(tester);
        await letPageSettle(tester);

        await typeAndGo(tester, 'drift');

        expect(livePagesIn(tester, brief), [googleDrift]);
        expect(web.shownSite.loads, [googleDrift]);
      },
    );

    testWidgets(
      'when Ctrl+T is pressed in its composer, drift typed and Enter pressed, '
      'then its header has the Pages door, counting none.',
      (tester) async {
        await openBrief(tester);
        await ctrlTInComposer(tester);
        await letPageSettle(tester);

        await typeAndGo(tester, 'drift');

        expect(tester.widget<ChatDoor>(pagesButton).waiting, 0);
      },
    );

    testWidgets(
      'when Ctrl+T is pressed in its composer, drift searched and its page closed by its own Ctrl+W, '
      'then its header has no Pages door again.',
      (tester) async {
        final web = await openBrief(tester);
        await ctrlTInComposer(tester);
        await letPageSettle(tester);
        await typeAndGo(tester, 'drift');

        web.shownSite.press(SiteKey.close);
        await letPageSettle(tester);

        expect(pagesButton, findsNothing);
      },
    );

    testWidgets(
      'when words are written in its composer and Ctrl+T pressed there, '
      "then the new page's field opens, the composer keeping the words as written.",
      (tester) async {
        await openBrief(tester);
        await writeInComposer(tester, 'Look at the queue');
        await tester.pump();

        await pressCtrlT(tester);
        await letPageSettle(tester);

        expect(newPageField, findsOneWidget);
        expect(
          tester.widget<EditableText>(composerField).controller.text,
          'Look at the queue',
        );
      },
    );

    testWidgets(
      'when Ctrl+T is pressed in its composer and half a short motion passes, '
      "then the panel is sliding in from the window's right.",
      (tester) async {
        await openBrief(tester);
        final right = bodyOf(tester).right;

        await ctrlTInComposer(tester);
        await tester.pump();
        await tester.pump(midMotion);

        expect(
          panelOf(tester).left,
          inExclusiveRange(right - dockedWidth, right),
        );
      },
    );

    testWidgets(
      "when Ctrl+T is pressed in its composer and motion.md's limit passes, "
      "then the panel stands at the window's right.",
      (tester) async {
        await openBrief(tester);

        await ctrlTInComposer(tester);
        await tester.pump();
        await tester.pump(motionLimit);

        expect(
          (panelOf(tester).right, panelOf(tester).width),
          (bodyOf(tester).right, dockedWidth),
        );
      },
    );

    testWidgets(
      'when Ctrl+T is pressed in its composer under reduced motion and a frame passes, '
      "then the panel stands at the window's right.",
      (tester) async {
        setReducedMotion(tester);
        await openBrief(tester);

        await ctrlTInComposer(tester);
        await tester.pump();
        await tester.pump();

        expect(
          (panelOf(tester).right, panelOf(tester).width),
          (bodyOf(tester).right, dockedWidth),
        );
      },
    );

    testWidgets(
      'when Ctrl+T is pressed in its composer, drift typed, Escape pressed and half a short motion passes, '
      'then the panel sliding out still holds the field with drift in it.',
      (tester) async {
        await openBrief(tester);
        await ctrlTInComposer(tester);
        await letPageSettle(tester);
        await tester.enterText(newPageField, 'drift');
        await tester.pump();
        final right = bodyOf(tester).right;

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        await tester.pump(midMotion);

        expect(
          panelOf(tester).left,
          inExclusiveRange(right - dockedWidth, right),
        );
        expect(fieldWords(tester), 'drift');
        expect(inNewPageOptions(find.text('Search for drift')), findsOneWidget);
      },
    );

    testWidgets(
      "when Ctrl+T is pressed in its composer, drift typed, Escape pressed and motion.md's limit passes, "
      'then the panel is closed again, and no page opened.',
      (tester) async {
        await openBrief(tester);
        await ctrlTInComposer(tester);
        await letPageSettle(tester);
        await tester.enterText(newPageField, 'drift');
        await tester.pump();

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        await tester.pump(motionLimit);

        expect(find.byType(SidePanelView), findsNothing);
        expect(livePagesIn(tester, brief), isEmpty);
      },
    );

    testWidgets(
      'when Ctrl+T is pressed in its composer under reduced motion, Escape pressed and a frame passes, '
      'then the panel is closed again.',
      (tester) async {
        setReducedMotion(tester);
        await openBrief(tester);
        await ctrlTInComposer(tester);
        await letPageSettle(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        await tester.pump();

        expect(find.byType(SidePanelView), findsNothing);
      },
    );

    testWidgets(
      'when Ctrl+T is pressed in its composer and the composer clicked again, '
      'then the panel is closed again.',
      (tester) async {
        await openBrief(tester);
        await ctrlTInComposer(tester);
        await letPageSettle(tester);

        await tester.tap(composerField);
        await letPageSettle(tester);

        expect(find.byType(SidePanelView), findsNothing);
      },
    );

    testWidgets(
      'when Ctrl+T is pressed in its composer and Expand clicked, '
      "then the panel has the window, the new page's field still holding the keys.",
      (tester) async {
        await openBrief(tester);
        await ctrlTInComposer(tester);
        await letPageSettle(tester);

        await tester.tap(find.bySemanticsLabel('Expand'));
        await letPageSettle(tester);

        expect(panelOf(tester).width, bodyOf(tester).width);
        expect(fieldHasKeys(tester), isTrue);
      },
    );

    testWidgets(
      'when Ctrl+T is pressed in its composer, drift typed, Escape pressed and Ctrl+T pressed again as the panel slides out, '
      "then the new page's field opens again with nothing in it, holding the keys.",
      (tester) async {
        await openBrief(tester);
        await ctrlTInComposer(tester);
        await letPageSettle(tester);
        await tester.enterText(newPageField, 'drift');
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        await tester.pump(midMotion);

        await pressCtrlT(tester);
        await letPageSettle(tester);

        expect(fieldWords(tester), isEmpty);
        expect(fieldHasKeys(tester), isTrue);
      },
    );

    testWidgets(
      'when Ctrl+T is pressed in its composer, drift typed, Escape pressed, Ctrl+T pressed again as the panel slides out, drift typed again and Enter pressed, '
      "then Brief has a live page of Google's results for drift.",
      (tester) async {
        await openBrief(tester);
        await ctrlTInComposer(tester);
        await letPageSettle(tester);
        await tester.enterText(newPageField, 'drift');
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        await tester.pump(midMotion);
        await pressCtrlT(tester);
        await letPageSettle(tester);

        await typeAndGo(tester, 'drift');

        expect(livePagesIn(tester, brief), [googleDrift]);
      },
    );
  });

  group(
    "Given Design pages' page in its panel, gone on to its Try it state, 300 px down,",
    () {
      Future<FakePageWeb> standAtTryIt(WidgetTester tester) async {
        final web = await openPages(tester, const []);
        await openPageIn(tester);
        web.shown
          ..tell(const PageAt(address: '#d-tryit', name: 'Try it'))
          ..scrollBy(300);
        await letPageSettle(tester);
        return web;
      }

      testWidgets(
        'when Ctrl+T is pressed in the page, as its script tells, '
        "then a new page's field opens in the head beside it, holding the keys, the page staying (web-nav/p2 D).",
        (tester) async {
          final web = await standAtTryIt(tester);

          web.shown.tell(const PageKey(SiteKey.newPage));
          await letPageSettle(tester);

          expect(
            {
              'page': find.byType(PagePane).evaluate().length,
              'keys': fieldHasKeys(tester),
            },
            {'page': 1, 'keys': true},
          );
        },
      );

      group('when Ctrl+T is pressed in its composer and Escape pressed,', () {
        Future<(FakePageWeb, int)> cancel(WidgetTester tester) async {
          final web = await standAtTryIt(tester);
          final loads = web.shown.loads.length;
          await ctrlTInComposer(tester);
          await letPageSettle(tester);
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await letPageSettle(tester);
          return (web, loads);
        }

        testWidgets(
          'then its page loads nothing again, staying at its Try it state.',
          (tester) async {
            final (web, loads) = await cancel(tester);

            expect(web.shown.loads.length - loads, 0);
          },
        );

        testWidgets(
          'then its page stands 300 px down still, never taken there again.',
          (tester) async {
            final (web, _) = await cancel(tester);

            expect(web.shown.scrolledTo, isEmpty);
          },
        );
      });
    },
  );

  group('Given Design pages open, its page among its Pages, its panel closed,', () {
    testWidgets(
      "when the agent's line in its thread is clicked and Ctrl+T pressed, "
      "then the panel opens on a new page's field, which holds the keys.",
      (tester) async {
        await openPages(tester, const []);
        await tester.tap(find.text(said));
        await tester.pump();

        await pressCtrlT(tester);
        await letPageSettle(tester);

        expect(fieldHasKeys(tester), isTrue);
      },
    );

    testWidgets(
      'when its composer is clicked, its Decisions door clicked with the mouse and Ctrl+T pressed, '
      "then a new page's field takes the place of its Decisions, holding the keys.",
      (tester) async {
        await openPages(tester, const []);
        await tester.tap(composerField);
        await tester.pump();
        await tester.tap(
          doorTo(PanelKind.decisions),
          kind: PointerDeviceKind.mouse,
        );
        await letPageSettle(tester);

        await pressCtrlT(tester);
        await letPageSettle(tester);

        expect(panelNamed('Decisions'), findsNothing);
        expect(fieldHasKeys(tester), isTrue);
      },
    );

    testWidgets(
      'when its Decisions door is clicked, Ctrl+T pressed and Escape pressed, '
      'then the panel shows its Decisions again.',
      (tester) async {
        await openPages(tester, const []);
        await goThrough(tester, PanelKind.decisions);
        await pressCtrlT(tester);
        await letPageSettle(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await letPageSettle(tester);

        expect(panelNamed('Decisions'), findsOneWidget);
        expect(newPageField, findsNothing);
      },
    );

    testWidgets(
      'when its Pages door is clicked and the pointer rests on + in the head of its list, '
      'then its tip says New page, naming Ctrl+T.',
      (tester) async {
        await openPages(tester, const []);
        await goThrough(tester, PanelKind.pages);

        await restOn(tester, plusInPages);

        expect(
          tipSays(plusInPages, 'New page', keys: 'Ctrl+T'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'when its Pages door is clicked and + in the head of its list clicked, '
      "then a new page's field takes the list's place, holding the keys.",
      (tester) async {
        await openPages(tester, const []);
        await goThrough(tester, PanelKind.pages);

        await tester.tap(plusInPages);
        await letPageSettle(tester);

        expect(pagesList, findsNothing);
        expect(fieldHasKeys(tester), isTrue);
      },
    );

    testWidgets(
      'when its Pages door is clicked, + in the head of its list clicked, drift typed and Enter pressed, '
      "then the panel holds a live page of Google's results for drift.",
      (tester) async {
        final web = await openPages(tester, const []);
        await goThrough(tester, PanelKind.pages);
        await tester.tap(plusInPages);
        await letPageSettle(tester);

        await typeAndGo(tester, 'drift');

        expect(livePagesOf(tester), [googleDrift]);
        expect(web.shownSite.loads, [googleDrift]);
      },
    );

    testWidgets(
      'when its Pages door is clicked, + in the head of its list clicked and Escape pressed, '
      'then the panel shows its list of pages again.',
      (tester) async {
        await openPages(tester, const []);
        await goThrough(tester, PanelKind.pages);
        await tester.tap(plusInPages);
        await letPageSettle(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await letPageSettle(tester);

        expect(pagesList, findsOneWidget);
        expect(newPageField, findsNothing);
      },
    );
  });

  testWidgets(
    "Given drift's and the testing docs' pages live in Design pages' panel, "
    "when + at the strip's end is clicked, "
    "then the head holds the new page's field beside the two tabs (web-nav/p2 D).",
    (tester) async {
      await openPages(tester, [drift, testing]);

      await tester.tap(inLiveHead(find.bySemanticsLabel('New page')));
      await letPageSettle(tester);

      expect(
        {
          'field': newPageField.evaluate().length,
          'tabs': inLiveHead(find.byType(SiteIcon)).evaluate().length,
        },
        {'field': 1, 'tabs': 2},
      );
    },
  );

  testWidgets('Given a machine that keeps your search engine, '
      'when Bing is chosen in a new page\'s foot, and the next window searches words, '
      "then it searches with Bing.", (tester) async {
    final engine = KeptSearchEngine();
    var web = await openPages(tester, [drift], engine: engine);
    web.shownSite.press(SiteKey.newPage);
    await letPageSettle(tester);
    await tester.tap(inNewPageOptions(find.text('your search engine')));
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
  });

  testWidgets(
    "Given Design pages, its agent's line saying what a test selects, "
    'when the line is selected, and Search clicked in its menu, '
    "then the panel holds a live page of Google's results for its words.",
    (tester) async {
      final web = await openPages(tester, const []);
      await selectWithMouse(tester, from: find.text(said), to: find.text(said));
      final words = tester.getCenter(find.text(said));
      final mouse = await tester.startGesture(
        words,
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await mouse.up();
      await settle(tester);

      await tester.tap(find.text('Search'));
      await letPageSettle(tester);

      expect(web.shownSite.loads, [
        Uri.parse(
          'https://www.google.com/search?q='
          '${Uri.encodeQueryComponent(said)}',
        ),
      ]);
      expect(find.byType(ThreadView), findsOneWidget);
    },
  );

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
            inNewPageOptions(find.textContaining('sqlite.org/isolation.html')),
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

          expect(
            inNewPageOptions(find.text("IN THIS CHAT'S LINKS")),
            findsOneWidget,
          );
          expect(
            [
              for (final row in tester.widgetList<ListedRow>(
                inNewPageOptions(find.byType(ListedRow)),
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

          await tester.tap(inNewPageOptions(find.text('Transactions')));
          await letPageSettle(tester);

          expect(livePagesOf(tester), [drift, transactions]);
          expect(web.shownSite.loads, [transactions]);
        },
      );
    },
  );
}
