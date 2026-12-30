import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/calls.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/decision_thread.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/open_item.dart';
import 'package:ruddr_flutter/src/shell/page_card.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/shell/side_panel.dart';
import 'package:ruddr_flutter/src/shell/web_page_pane.dart' show LiveHead;
import 'package:ruddr_flutter/src/shell/side_widths.dart';
import 'package:ruddr_flutter/src/theme/css.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/captures.dart' show desktopDrawing;
import '../support/decision_fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/side_lines.dart' show drawnWideIn;
import '../support/system.dart';
import '../support/selection.dart' show paragraphOf;
import 'page_margin_test.dart' show newNoteCard, onScreen;
import 'page_one_margin_test.dart' show resolvedTab;

/// The page telling the window you clicked P7's rule to note it, at the
/// card's state, its element in the page's window at [rect], reading
/// [text].
PageNoteClick ruleClicked({
  Rect rect = const Rect.fromLTWH(160, 300, 600, 22),
  String text = PagesPage.ruleText,
}) => PageNoteClick(
  path: PagesPage.rulePath,
  tag: 'li',
  text: text,
  rect: rect,
  viewport: const Size(904, 720),
  address: '#d-card',
  name: 'From the card',
);

/// A note's field and its Send, in the page's pane: the new note's, or a
/// thread's, Send showing once words are written in it.
Finder get pageWords => inPage(find.byType(EditableText));
Finder get pageSend => inPage(find.bySemanticsLabel('Send'));

/// The thread of your note on the element reading [text], in the page's
/// pane.
Finder threadOn(String text) => inPage(
  find.bySemanticsLabel(RegExp('^Your note on ${RegExp.escape(text)}')),
);

/// Writes [words] in the page's note field and sends them, and waits out
/// what that moves.
Future<void> sendNote(WidgetTester tester, String words) async {
  await tester.enterText(pageWords, words);
  await tester.pump();
  await tester.tap(pageSend);
  await letPageSettle(tester);
}

/// What the window's providers hold now.
ProviderContainer containerOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(RuddrApp)));

/// Your second note, still open, on the page's first rule: n4, after your
/// note's reply and your Add it.
final secondNote = PageEntry(
  kind: PageEntryKind.note,
  at: DateTime(2026, 11, 6, 14, 22),
  id: 'n4',
  note: 'n4',
  words: 'Should the card say who opened it?',
  version: 2,
  path: '#rules > li:nth-child(1)',
  text: "A decision opens from its chat's card.",
  address: '#d-card',
);

/// Your third note, n5, on a row v2 took away.
final thirdNote = PageEntry(
  kind: PageEntryKind.note,
  at: DateTime(2026, 11, 6, 14, 23),
  id: 'n5',
  note: 'n5',
  words: 'Is this row still needed?',
  version: 2,
  path: '#built > li:nth-child(4)',
  text: 'Gone row',
  address: '#d-tryit',
);

/// [css], a colour as the page's layer takes it, `#rrggbb` or
/// `rgba(r, g, b, a)`, as a colour.
Color cssColor(String css) {
  if (css.startsWith('#')) {
    return Color(0xFF000000 | int.parse(css.substring(1), radix: 16));
  }
  final parts = css
      .substring(css.indexOf('(') + 1, css.indexOf(')'))
      .split(',')
      .map((part) => num.parse(part.trim()))
      .toList();
  return Color.fromARGB(
    (parts[3] * 255).round(),
    parts[0].toInt(),
    parts[1].toInt(),
    parts[2].toInt(),
  );
}

void main() {
  readsSemantics();

  group('Given a page its agent opened, never seen, and its card in the chat,', () {
    late FakeBackend backend;
    late FakePageWeb web;

    setUp(() {
      backend = PagesPage.backend();
      web = FakePageWeb();
    });

    testWidgets(
      'when Open page is clicked, '
      "then the panel docks the page beside the chat, under Pages, its bar the panel's head.",
      (tester) async {
        await startWithPage(tester, backend, web);

        await tester.tap(find.widgetWithText(Button, 'Open page'));
        await letPageSettle(tester);

        expect(
          tester.getRect(find.byType(SidePanelView)).width,
          drawnWideIn(desktopDrawing.width),
        );
        expect(
          {
            'kind': ProviderScope.containerOf(
              tester.element(find.byType(SidePanelView)),
            ).read(sidePanelProvider).shows,
            'head': find
                .descendant(
                  of: find.byType(LiveHead),
                  matching: find.byType(PageHeadTitle),
                )
                .evaluate()
                .length,
          },
          {'kind': PanelKind.pages, 'head': 1},
        );
      },
    );

    testWidgets(
      'when Open page is clicked, '
      'then the page itself shows in the panel, as wide as the panel is beside its line.',
      (tester) async {
        await startWithPage(tester, backend, web);

        await tester.tap(find.widgetWithText(Button, 'Open page'));
        await letPageSettle(tester);

        expect(
          tester.getSize(inPage(find.bySemanticsLabel('The page'))).width,
          tester.getRect(find.byType(SidePanelView)).width -
              SidePanelView.edgeWidth,
        );
      },
    );

    testWidgets('when Open page is clicked, '
        "then the page loads its v1 at the page's own start.", (tester) async {
      await startWithPage(tester, backend, web);

      await tester.tap(find.widgetWithText(Button, 'Open page'));
      await letPageSettle(tester);

      expect(web.shown.loads, [
        Uri.parse('http://page.test/p1/v1/${PagesPage.file}'),
      ]);
    });

    testWidgets(
      'when Open page is clicked, '
      'then the bar shows its topic and the version it shows, but not its file.',
      (tester) async {
        await startWithPage(tester, backend, web);

        await tester.tap(find.widgetWithText(Button, 'Open page'));
        await letPageSettle(tester);

        expect(inPageBar(find.text('Decisions page')), findsOneWidget);
        expect(inPageBar(find.text('v1')), findsOneWidget);
        expect(inPage(find.text(PagesPage.file)), findsNothing);
      },
    );

    testWidgets('when Open page is clicked, '
        'then the server is told you saw its v1.', (tester) async {
      await startWithPage(tester, backend, web);

      await tester.tap(find.widgetWithText(Button, 'Open page'));
      await letPageSettle(tester);

      expect(backend.pagesSeen, [(PagesPage.id, 1)]);
    });

    testWidgets(
      'when the page opens in the light theme, '
      "then the page's layer takes the theme's colours, its line as translucent as the theme has it.",
      (tester) async {
        await startWithPage(tester, backend, web);

        await openPageIn(tester);

        final palette = Palette.light;
        expect(
          {
            for (final MapEntry(key: name, value: css)
                in web.shown.themes.last.entries)
              if (name != 'shadow2') name: cssColor(css).toARGB32(),
          },
          {
            'accent': palette.accent.toARGB32(),
            'ink': palette.ink.toARGB32(),
            'ink2': palette.ink2.toARGB32(),
            'ink3': palette.ink3.toARGB32(),
            'surface': palette.surface.toARGB32(),
            'line2': palette.line2.toARGB32(),
            'ink4': palette.ink4.toARGB32(),
            'accentSoft': palette.accentSoft.toARGB32(),
          },
        );
      },
    );

    testWidgets('when the window turns to the dark theme while the page shows, '
        "then the page's layer takes the dark theme's colours.", (
      tester,
    ) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithPage(tester, backend, web);
      await openPageIn(tester);

      setSystemBrightness(tester, Brightness.dark);
      await letPageSettle(tester);

      final palette = Palette.dark;
      expect(
        {
          for (final MapEntry(key: name, value: css)
              in web.shown.themes.last.entries)
            if (name != 'shadow2') name: cssColor(css).toARGB32(),
        },
        {
          'accent': palette.accent.toARGB32(),
          'ink': palette.ink.toARGB32(),
          'ink2': palette.ink2.toARGB32(),
          'ink3': palette.ink3.toARGB32(),
          'surface': palette.surface.toARGB32(),
          'line2': palette.line2.toARGB32(),
          'ink4': palette.ink4.toARGB32(),
          'accentSoft': palette.accentSoft.toARGB32(),
        },
      );
    });

    testWidgets(
      'when the page opens in the dark theme, '
      "then the page's layer takes the theme's second shadow, for its Note chip.",
      (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await startWithPage(tester, backend, web);

        await openPageIn(tester);

        expect(
          web.shown.themes.last['shadow2'],
          cssShadow(Palette.dark.shadow2),
        );
      },
    );

    testWidgets(
      'when the page opens and Threads is clicked, '
      'then its margin says how to pin a note, with Note on or with Ctrl+click.',
      (tester) async {
        await startWithPage(tester, backend, web);
        await openPageIn(tester);

        await openThreads(tester);

        expect(
          inPage(
            find.text(
              'Turn Note on and click anything on the page to pin a note to '
              'it, or Ctrl+click it.',
            ),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('when Note is clicked, '
        "then the page's note mode is on.", (tester) async {
      await startWithPage(tester, backend, web);
      await openPageIn(tester);

      await tester.tap(noteButton);
      await letPageSettle(tester);

      expect(web.shown.notings, [false, true]);
    });

    testWidgets('when Ctrl is held, '
        'then the page is told so, as it may not hear it.', (tester) async {
      await startWithPage(tester, backend, web);
      await openPageIn(tester);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();

      expect(web.shown.ctrls, [true]);
    });

    testWidgets('when Ctrl is held and let go, '
        'then the page is told both.', (tester) async {
      await startWithPage(tester, backend, web);
      await openPageIn(tester);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();

      expect(web.shown.ctrls, [true, false]);
    });

    testWidgets(
      'when Ctrl is held and C pressed with it, '
      "then the page is told Ctrl isn't held alone any more, as a shortcut's.",
      (tester) async {
        await startWithPage(tester, backend, web);
        await openPageIn(tester);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.keyC);
        await tester.pump();

        expect(web.shown.ctrls, [true, false]);
      },
    );

    testWidgets(
      'when the page tells a click to note the rule, '
      "then a new note's card comes up beside the page on the rule, at its state.",
      (tester) async {
        await startWithPage(tester, backend, web);
        await openPageIn(tester);

        web.shown.tell(ruleClicked());
        await letPageSettle(tester);

        final head = inPage(
          find.text('On “${PagesPage.ruleText}” · From the card'),
        );
        expect(head, findsOneWidget);
        expect(
          tester.getTopLeft(head).dx,
          greaterThanOrEqualTo(tester.getTopRight(thePage).dx),
        );
      },
    );

    testWidgets('when the page tells a click to note the rule, '
        'then the page rings the rule.', (tester) async {
      await startWithPage(tester, backend, web);
      await openPageIn(tester);

      web.shown.tell(ruleClicked());
      await letPageSettle(tester);

      expect(web.shown.layers.last.ring, (
        path: PagesPage.rulePath,
        text: PagesPage.ruleText,
      ));
    });

    testWidgets('when the page tells a click to note the rule, '
        "then the panel stays docked beside the chat in the drawing's "
        'window, the margin beside the page.', (tester) async {
      await startWithPage(tester, backend, web);
      await openPageIn(tester);
      final docked = tester.getRect(find.byType(PagePane));

      web.shown.tell(ruleClicked());
      await letPageSettle(tester);

      expect(tester.getRect(find.byType(PagePane)), docked);
      expect(theMargin, findsOneWidget);
    });

    testWidgets('when the page tells a click to note the rule, '
        'then the page follows the rule for the note.', (tester) async {
      await startWithPage(tester, backend, web);
      await openPageIn(tester);

      web.shown.tell(ruleClicked());
      await letPageSettle(tester);

      expect(web.shown.anchors, [PagesPage.rulePath]);
    });

    testWidgets(
      'when the page tells a click to note the rule 600 points down its 720-point window, low in it, '
      'then the page stays where it was, with no sheet to clear.',
      (tester) async {
        await startWithPage(tester, backend, web);
        await openPageIn(tester);

        web.shown.tell(
          ruleClicked(rect: const Rect.fromLTWH(160, 600, 600, 22)),
        );
        await letPageSettle(tester);

        expect(web.shown.wentTo, isEmpty);
        expect(theSheet, findsNothing);
      },
    );
  });

  group('Given the composer open on the rule,', () {
    late FakeBackend backend;
    late FakePageWeb web;

    setUp(() {
      backend = PagesPage.backend();
      web = FakePageWeb();
    });

    Future<void> compose(WidgetTester tester) async {
      await startWithPage(tester, backend, web);
      await openPageIn(tester);
      web.shown.tell(ruleClicked());
      await letPageSettle(tester);
    }

    testWidgets(
      'when words are written and sent, '
      'then the server takes your note on the rule, at its state and version.',
      (tester) async {
        await compose(tester);

        await sendNote(tester, 'Too hard for real projects?');

        final (page, entry) = backend.pageNotes.single;
        expect(page, PagesPage.id);
        expect(
          (entry.kind, entry.path, entry.text, entry.address, entry.version),
          (
            PageEntryKind.note,
            PagesPage.rulePath,
            PagesPage.ruleText,
            '#d-card',
            1,
          ),
        );
        expect(entry.words, 'Too hard for real projects?');
      },
    );

    testWidgets('when words are written and sent, '
        'then the note stays focused beside the page, whole, with no sheet.', (
      tester,
    ) async {
      await compose(tester);

      await sendNote(tester, 'Too hard for real projects?');

      expect(
        find.descendant(
          of: threadOn(PagesPage.ruleText),
          matching: find.text('Reply…'),
        ),
        findsOneWidget,
      );
      expect(theSheet, findsNothing);
    });

    testWidgets('when words are written and sent, '
        'then the page stays where it was.', (tester) async {
      await compose(tester);

      await sendNote(tester, 'Too hard for real projects?');

      expect(web.shown.wentTo, isEmpty);
      expect(web.shown.scrolledTo, isEmpty);
    });

    testWidgets('when words are written and sent, '
        "then the margin's head counts one more.", (tester) async {
      await compose(tester);

      await sendNote(tester, 'Too hard for real projects?');

      final count = tester.getTopLeft(inPageBar(find.text('1')));
      final page = tester.getTopRight(thePage);
      expect(count.dx, greaterThanOrEqualTo(page.dx));
      expect(count.dy, greaterThanOrEqualTo(page.dy));
    });

    testWidgets('when Escape is pressed, '
        "then the new note's card folds away within the motion limit.", (
      tester,
    ) async {
      await compose(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(midMotion);
      final folding = newNoteCard.evaluate().length;
      await tester.pump(motionLimit);

      expect(folding, 1);
      expect(newNoteCard, findsNothing);
    });

    testWidgets('when Escape is pressed, '
        'then the page stops following the rule.', (tester) async {
      await compose(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await letPageSettle(tester);

      expect(web.shown.anchors, [PagesPage.rulePath, null]);
    });

    testWidgets('when the server refuses the note, '
        "then the new note's card says why and keeps your words.", (
      tester,
    ) async {
      backend.pageRefusals[PagesPage.id] = 'the page moved to another chat';
      await compose(tester);

      await sendNote(tester, 'Too hard for real projects?');

      expect(
        find.descendant(
          of: newNoteCard,
          matching: find.text('Not sent · the page moved to another chat'),
        ),
        findsOneWidget,
      );
      expect(inPage(find.text('Too hard for real projects?')), findsOneWidget);
    });

    testWidgets('when v2 is published, '
        'then the page waits for the composer before it loads v2.', (
      tester,
    ) async {
      await compose(tester);

      backend.publishPage(PagesPage.id, PagesPage.v2);
      await letPageSettle(tester);

      expect(web.shown.loads, hasLength(1));
    });

    testWidgets('when v2 is published and the composer is closed, '
        "then the page loads v2 at the page's start, where it was.", (
      tester,
    ) async {
      await compose(tester);
      backend.publishPage(PagesPage.id, PagesPage.v2);
      await letPageSettle(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await letPageSettle(tester);

      expect(
        web.shown.loads.last,
        Uri.parse('http://page.test/p1/v2/${PagesPage.file}'),
      );
    });
  });

  group(
    'Given the page seen at v1, open at the card\'s state, 340 px down,',
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = PagesPage.backend(
          row: PagesPage.page.copyWith(seenVersion: 1),
          view: PagesPage.v1Talked,
          questions: [PagesPage.p9],
        );
        web = FakePageWeb();
      });

      Future<void> publishV2(WidgetTester tester) async {
        await startWithPage(tester, backend, web);
        await openPageIn(tester);
        web.shown
          ..y = 340
          ..tell(const PageAt(address: '#d-card', name: 'From the card'));
        await letPageSettle(tester);
        backend.publishPage(PagesPage.id, PagesPage.v2);
        await letPageSettle(tester);
      }

      testWidgets('when v2 is published, '
          'then the page loads v2 where you were, as far down.', (
        tester,
      ) async {
        await publishV2(tester);

        expect(
          web.shown.loads.last,
          Uri.parse('http://page.test/p1/v2/${PagesPage.file}#d-card'),
        );
        expect(web.shown.scrolledTo, [340]);
      });

      testWidgets('when v2 is published, '
          'then the bar counts what changed since you looked, with Seen.', (
        tester,
      ) async {
        await publishV2(tester);

        expect(
          inPageBar(find.text('3 changes since you looked')),
          findsOneWidget,
        );
        expect(inPageBar(find.bySemanticsLabel('Seen')), findsOneWidget);
      });

      testWidgets('when v2 is published, '
          'then the page outlines what changed.', (tester) async {
        await publishV2(tester);

        expect(web.shown.layers.last.changes, [
          'html>body:2>main:1>section:2>ol:2>li:3',
          'html>body:2>main:1>section:2>ol:2>li:4',
          'html>body:2>main:1>section:3>ul:2>li:4',
        ]);
      });

      testWidgets('when v2 is published and Seen is clicked, '
          'then the server is told you saw v2.', (tester) async {
        await publishV2(tester);

        await tester.tap(inPageBar(find.bySemanticsLabel('Seen')));
        await letPageSettle(tester);

        expect(backend.pagesSeen.last, (PagesPage.id, 2));
      });

      testWidgets('when v2 is published and Seen is clicked, '
          'then the page outlines nothing, and the bar counts nothing.', (
        tester,
      ) async {
        await publishV2(tester);

        await tester.tap(inPageBar(find.bySemanticsLabel('Seen')));
        await letPageSettle(tester);

        expect(web.shown.layers.last.changes, isEmpty);
        expect(
          inPageBar(find.textContaining('since you looked')),
          findsNothing,
        );
      });
    },
  );

  group(
    'Given v2 with P9 and P10 open on it, and your notes: one it answered, one open, its element at the top of the page, and one whose row it took away,',
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
          view: AgentPageView(
            page: PagesPage.id,
            version: 2,
            file: PagesPage.file,
            thread: [...PagesPage.v2.thread, secondNote, thirdNote],
          ),
          questions: [PagesPage.p10, PagesPage.p9],
        );
        web = FakePageWeb()
          ..notePlaces['n4'] = const Rect.fromLTWH(98, 30, 592, 22);
      });

      Future<void> show(WidgetTester tester) async {
        web.goneNotes.add('n5');
        await startWithPage(tester, backend, web);
        await openPageIn(tester);
        await openThreads(tester);
      }

      testWidgets(
        'when Threads is clicked, '
        'then the margin holds the questions in page order at its top, the gone note under them, and the open one next.',
        (tester) async {
          await show(tester);

          double top(String text) =>
              tester.getTopLeft(inPage(find.text(text))).dy;
          final tops = [
            top('P10 · ${PagesPage.p10Question}'),
            top('P9 · ${PagesPage.p9Question}'),
            top(thirdNote.words!),
            top(secondNote.words!),
          ];
          expect(tops, orderedEquals([...tops]..sort()));
        },
      );

      testWidgets('when Threads is clicked, '
          "then the answered note's card isn't among the open ones.", (
        tester,
      ) async {
        await show(tester);

        expect(inPage(find.text(PagesPage.noteWords)), findsNothing);
      });

      testWidgets("when Threads is clicked and then the margin's Resolved, "
          'then the answered note shows alone in the margin.', (tester) async {
        await show(tester);

        await tester.tap(resolvedTab);
        await letPageSettle(tester);

        expect(
          [
            inPage(find.text(PagesPage.noteWords)),
            inPage(find.text(secondNote.words!)),
          ].map((each) => each.evaluate().length),
          [1, 0],
        );
      });

      testWidgets('when Threads is clicked, '
          "then the gone note's card says what it was on, and Gone.", (
        tester,
      ) async {
        await show(tester);

        expect(inPage(find.text('On “Gone row” · Gone')), findsOneWidget);
      });

      testWidgets(
        "when the page changes and its layer finds the gone note's row again, "
        'then the note is no longer marked Gone.',
        (tester) async {
          await show(tester);

          web.shown.tell(
            const PageFound(
              LayerFound(
                notes: {'n1': 3, 'n4': 1, 'n5': 4},
                questions: {'10': 0, '9': 2},
              ),
            ),
          );
          await letPageSettle(tester);

          expect(inPage(find.text('On “Gone row” · Try it')), findsOneWidget);
        },
      );

      testWidgets('when the page shows, '
          "then its layer follows each note's element and each question's.", (
        tester,
      ) async {
        await show(tester);

        final layer = web.shown.layers.last;
        expect(
          [for (final note in layer.notes) (note.id, note.path)],
          [
            ('n1', PagesPage.rulePath),
            ('n4', secondNote.path),
            ('n5', thirdNote.path),
          ],
        );
        expect(
          [for (final question in layer.questions) (question.id, question.on)],
          [
            ('${PagesPage.p10.id.value}', PagesPage.p10.pageOn),
            ('9', PagesPage.p9.pageOn),
          ],
        );
      });

      testWidgets("when the open note's card is clicked, "
          'then it shows whole beside the page, focused.', (tester) async {
        await show(tester);

        await tester.tap(inPage(find.text(secondNote.words!)));
        await letPageSettle(tester);

        final card = threadOn(secondNote.text!);
        expect(
          find.descendant(of: card, matching: find.text('Reply…')),
          findsOneWidget,
        );
        expect(
          tester.getTopLeft(card).dx,
          greaterThanOrEqualTo(tester.getTopRight(thePage).dx),
        );
      });

      testWidgets(
        "when the gone note's card is clicked, "
        'then the page goes to its state and where its element was, under no sheet.',
        (tester) async {
          await show(tester);

          await tester.tap(inPage(find.text(thirdNote.words!)));
          await letPageSettle(tester);

          final went = web.shown.wentTo.last;
          expect(
            (went.address, went.path, went.text, went.covered),
            ('#d-tryit', thirdNote.path, thirdNote.text, 0),
          );
        },
      );

      testWidgets(
        "when P9's card is clicked, "
        "then P9 opens in the margin beside the page, ‹ Threads at the margin's head.",
        (tester) async {
          await show(tester);

          await tester.tap(inPage(find.text('P9 · ${PagesPage.p9Question}')));
          await letPageSettle(tester);

          final pane = tester.widget<DecisionPane>(find.byType(DecisionPane));
          expect((pane.id, pane.onPage), (PagesPage.p9.id, true));
          expect(
            tester.getTopLeft(find.byType(DecisionPane)).dx,
            greaterThanOrEqualTo(tester.getTopRight(thePage).dx),
          );
          expect(
            inMargin(find.bySemanticsLabel('Back to Threads')),
            findsOneWidget,
          );
        },
      );

      testWidgets("when P9's card is clicked, "
          "then the page rings P9's element.", (tester) async {
        await show(tester);

        await tester.tap(inPage(find.text('P9 · ${PagesPage.p9Question}')));
        await letPageSettle(tester);

        expect(web.shown.layers.last.ring, (path: '#rule-tryit', text: ''));
      });
    },
  );

  group("Given the answered note's thread open on v2,", () {
    late FakeBackend backend;
    late FakePageWeb web;

    setUp(() {
      backend = PagesPage.backend(
        row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
        view: PagesPage.v2,
        questions: [PagesPage.p9],
      );
      web = FakePageWeb();
    });

    Future<void> show(WidgetTester tester) async {
      await startWithPage(tester, backend, web);
      await openPageIn(tester, shows: const PageNoteShows('n1'));
    }

    testWidgets('when it shows, '
        "then it holds your note, the agent's reply and yours.", (
      tester,
    ) async {
      await show(tester);

      expect(
        inPage(find.text(PagesPage.noteWords, findRichText: true)),
        findsOneWidget,
      );
      expect(
        inPage(find.text(PagesPage.reply.words!, findRichText: true)),
        findsOneWidget,
      );
      expect(inPage(find.text('Add it', findRichText: true)), findsOneWidget);
    });

    testWidgets('when it shows, '
        "then v2's entry counts what v2 changed and the question it "
        'opened.', (tester) async {
      await show(tester);

      expect(inPage(find.text('3 changes · P9 opened')), findsOneWidget);
    });

    testWidgets('when it shows, '
        "then v2's Show follows its line's words, not the column's end.", (
      tester,
    ) async {
      await show(tester);

      final words = tester.getRect(inPage(find.text('3 changes · P9 opened')));
      final link = tester.getRect(inPage(find.text('Show v2')));
      expect(link.left, greaterThan(words.right));
      expect(link.left - words.right, lessThan(link.width));
    });

    testWidgets('when Show v2 is clicked, '
        'then the column shows P9, the question v2 opened.', (tester) async {
      await show(tester);

      await tester.tap(inPage(find.text('Show v2')));
      await letPageSettle(tester);

      expect(
        tester.widget<DecisionPane>(find.byType(DecisionPane)).id,
        PagesPage.p9.id,
      );
    });

    testWidgets('when words are written in its field and sent, '
        'then the server takes them in the note, which they open again.', (
      tester,
    ) async {
      await show(tester);

      await tester.enterText(pageWords, 'Keep the App tab as it is');
      await tester.pump();
      await tester.tap(pageSend);
      await letPageSettle(tester);

      final (_, entry) = backend.pageNotes.single;
      expect(
        (entry.kind, entry.note, entry.words),
        (PageEntryKind.write, 'n1', 'Keep the App tab as it is'),
      );
    });

    testWidgets('when words are written in its field, '
        "then the chat's Send draws the arrow its Send draws.", (tester) async {
      await show(tester);

      await tester.enterText(pageWords, 'Keep the App tab as it is');
      await tester.pump();

      GlyphData glyphOf(Finder send) => tester
          .widget<Glyph>(
            find.descendant(of: send, matching: find.byType(Glyph)),
          )
          .data;
      final chatSend = find.descendant(
        of: find.byType(Composer),
        matching: find.bySemanticsLabel('Send'),
      );
      expect(glyphOf(chatSend), glyphOf(pageSend));
    });

    testWidgets("when it shows, "
        'then its field says your words open the note again.', (tester) async {
      await show(tester);

      expect(inPage(find.text('Write to reopen it')), findsOneWidget);
    });
  });

  group(
    'Given v2 docked beside the chat, with P9 open on it, its element showing, and your note, which v2 answered,',
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
          view: PagesPage.v2,
          questions: [PagesPage.p9],
        );
        web = FakePageWeb()
          ..questionPlaces['9'] = const Rect.fromLTWH(98, 138, 592, 22);
      });

      Future<void> show(WidgetTester tester) async {
        await startWithPage(tester, backend, web);
        await openPageIn(tester);
      }

      /// P9's line in its card in the margin.
      const p9Row = 'P9 · ${PagesPage.p9Question}';

      testWidgets('when it shows, '
          'then neither its questions nor its notes cover the page.', (
        tester,
      ) async {
        await show(tester);

        expect(inPage(find.text(p9Row)), findsNothing);
      });

      testWidgets(
        'when Threads is clicked, '
        "then its questions show in the margin, your answered note not among them, and nothing over the page.",
        (tester) async {
          await show(tester);

          await openThreads(tester);

          expect(inPage(find.text(p9Row)), findsOneWidget);
          expect(inPage(find.text(PagesPage.noteWords)), findsNothing);
          expect(inPage(find.text('QUESTIONS')), findsNothing);
        },
      );

      testWidgets('when Threads is clicked, '
          "then P9's card stands in the margin beside the page, level with "
          'its element.', (tester) async {
        await show(tester);

        await openThreads(tester);

        // P9's card is named P9 and no more.
        final card = tester.getTopLeft(
          inPage(
            find.byWidgetPredicate(
              (widget) =>
                  widget is Semantics && widget.properties.label == 'P9',
            ),
          ),
        );
        expect(card.dx, greaterThanOrEqualTo(tester.getTopRight(thePage).dx));
        expect(
          card.dy,
          onScreen(tester, const Rect.fromLTWH(98, 138, 592, 22)).top,
        );
      });

      testWidgets('when Threads is clicked twice, '
          'then the margin no longer shows its questions.', (tester) async {
        await show(tester);
        await openThreads(tester);

        await openThreads(tester);

        expect(inPage(find.text(p9Row)), findsNothing);
      });

      testWidgets('when Threads is clicked and Escape is pressed, '
          'then the margin no longer shows its questions.', (tester) async {
        await show(tester);
        await openThreads(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await letPageSettle(tester);

        expect(inPage(find.text(p9Row)), findsNothing);
      });

      testWidgets(
        'when Threads is clicked, '
        "then the margin comes in from the panel's end within the motion limit as the panel takes the window, P9's card in it, to stand beside the page.",
        (tester) async {
          await show(tester);

          await tester.tap(threadsButton);
          await tester.pump();
          await tester.pump(midMotion);
          final coming = tester.getTopLeft(inPage(find.text(p9Row))).dx;
          await tester.pump(motionLimit);
          final standing = tester.getTopLeft(inPage(find.text(p9Row))).dx;

          expect(coming, greaterThan(standing));
          expect(
            tester.getTopRight(inPage(find.bySemanticsLabel('The page'))).dx,
            lessThanOrEqualTo(standing),
          );
        },
      );
    },
  );

  testWidgets(
    "Given v2 docked beside the chat in the drawing's window, and reduced motion, "
    'when Threads is clicked, '
    "then one frame shows the panel docked as it stood, P9's card beside the page.",
    (tester) async {
      setReducedMotion(tester);
      await startWithPage(
        tester,
        PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
          view: PagesPage.v2,
          questions: [PagesPage.p9],
        ),
        FakePageWeb(),
      );
      await openPageIn(tester);
      final docked = tester.getRect(find.byType(PagePane));

      await tester.tap(threadsButton);
      await tester.pump();

      expect(tester.getRect(find.byType(PagePane)), docked);
      expect(
        tester.getTopLeft(inPage(find.text('P9 · ${PagesPage.p9Question}'))).dx,
        greaterThanOrEqualTo(tester.getTopRight(thePage).dx),
      );
    },
  );

  group('Given the page given the window,', () {
    late FakeBackend backend;
    late FakePageWeb web;

    setUp(() {
      backend = PagesPage.backend(
        row: PagesPage.page.copyWith(seenVersion: 1),
        view: PagesPage.v1,
      );
      web = FakePageWeb();
    });

    testWidgets('when Collapse is clicked, '
        'then the page docks beside the chat, on the one surface.', (
      tester,
    ) async {
      await startWithPage(tester, backend, web);
      await openPageExpanded(tester);

      await tester.tap(find.bySemanticsLabel('Collapse'));
      await letPageSettle(tester);

      expect(
        tester.getRect(find.byType(SidePanelView)).width,
        drawnWideIn(desktopDrawing.width),
      );
      expect((web.surfaces.length, web.shown.disposed), (1, false));
    });

    testWidgets('when Collapse is clicked and Expand again, '
        "then the page's view keeps its resting size as the panel grows "
        'back to the window.', (tester) async {
      await startWithPage(tester, backend, web);
      await openPageExpanded(tester);
      await tester.tap(find.bySemanticsLabel('Collapse'));
      await letPageSettle(tester);
      web.shown.sizes.clear();

      await tester.tap(find.bySemanticsLabel('Expand'));
      await settle(tester);

      final resting = tester.getSize(inPage(find.bySemanticsLabel('The page')));
      expect(web.shown.sizes.toSet(), {resting});
    });

    testWidgets('when Collapse is clicked, '
        "then the page's view keeps its docked size as the panel shrinks "
        'beside the chat.', (tester) async {
      await startWithPage(tester, backend, web);
      await openPageExpanded(tester);
      web.shown.sizes.clear();

      await tester.tap(find.bySemanticsLabel('Collapse'));
      await settle(tester);

      final resting = tester.getSize(inPage(find.bySemanticsLabel('The page')));
      expect(web.shown.sizes.toSet(), {resting});
    });

    testWidgets(
      'when a decision is opened, '
      'then the decision fades in over the page as the page fades out, within the motion limit.',
      (tester) async {
        await startWithPage(tester, backend, web);
        await openPageIn(tester);

        openDecision(tester, DecisionsPage.p8.id);
        await tester.pump();
        await tester.pump(midMotion);
        final coming = opacityOf(tester, find.byType(DecisionPane));
        final going = opacityOf(tester, find.byType(PagePane));
        await tester.pump(motionLimit - midMotion);

        expect(coming, inExclusiveRange(0, 1));
        expect(going, inExclusiveRange(0, 1));
        expect(opacityOf(tester, find.byType(DecisionPane)), 1);
        expect(opacityOf(tester, find.byType(PagePane)), 0);
      },
    );

    testWidgets(
      'when a decision is opened and then Pages is clicked, '
      'then the page fades back in as the decision fades out, within the motion limit.',
      (tester) async {
        await startWithPage(tester, backend, web);
        await openPageIn(tester);
        openDecision(tester, DecisionsPage.p8.id);
        await letPageSettle(tester);

        await tester.tap(pagesButton);
        await tester.pump();
        await tester.pump(midMotion);
        final coming = opacityOf(tester, find.byType(PagePane));
        final going = opacityOf(tester, find.byType(DecisionPane));
        await tester.pump(motionLimit - midMotion);

        expect(coming, inExclusiveRange(0, 1));
        expect(going, inExclusiveRange(0, 1));
        expect(opacityOf(tester, find.byType(PagePane)), 1);
        expect(opacityOf(tester, find.byType(DecisionPane)), 0);
      },
    );

    testWidgets('when a decision is opened and then Pages is clicked, '
        'then the page shows as it was, on the one surface.', (tester) async {
      await startWithPage(tester, backend, web);
      await openPageIn(tester);
      openDecision(tester, DecisionsPage.p8.id);
      await letPageSettle(tester);

      await tester.tap(pagesButton);
      await letPageSettle(tester);

      expect(
        containerOf(tester).read(sidePanelProvider).shows,
        PanelKind.pages,
      );
      expect(web.surfaces, hasLength(1));
    });

    testWidgets('when the panel is closed, '
        "then the page's surface is closed with it.", (tester) async {
      await startWithPage(tester, backend, web);
      await openPageIn(tester);

      await tester.tap(find.bySemanticsLabel('Close the panel'));
      await settle(tester);

      expect(web.shown.disposed, isTrue);
    });

    testWidgets('when the window reads the chat it shows on top, '
        "then it is the page's chat.", (tester) async {
      await startWithPage(tester, backend, web);
      await openPageIn(tester);

      expect(
        containerOf(tester).read(shownChatProvider(DecisionShows.besideChat)),
        PagesPage.chat.id,
      );
    });
  });

  testWidgets(
    'Given the page given a window wide enough for its margin beside the chat, '
    "when Collapse is clicked, Threads, and the note's card clicked, "
    "then the panel stays docked, as wide as it is drawn, the note's card in the margin.",
    (tester) async {
      await startWithPage(
        tester,
        PagesPage.backend(
          row: PagesPage.page.copyWith(seenVersion: 1),
          view: PagesPage.v1,
        ),
        FakePageWeb(),
        size: wideWindow,
      );
      await openPageExpanded(tester);
      await tester.tap(find.bySemanticsLabel('Collapse'));
      await letPageSettle(tester);
      await openThreads(tester);

      await tester.tap(threadOn(PagesPage.ruleText));
      await letPageSettle(tester);

      expect(
        tester.getRect(find.byType(SidePanelView)).width,
        drawnWideIn(wideWindow.width),
      );
      expect(
        tester.getTopLeft(threadOn(PagesPage.ruleText)).dx,
        greaterThanOrEqualTo(tester.getTopRight(thePage).dx),
      );
    },
  );

  testWidgets("Given your note's line in the chat, "
      'when it is clicked, '
      "then the page opens with the note's thread in the margin beside it.", (
    tester,
  ) async {
    final backend = PagesPage.backend(
      row: PagesPage.page.copyWith(seenVersion: 1),
      view: PagesPage.v1,
      lines: [
        PageLine(
          id: 'page:1:n1:0',
          at: PagesPage.note.at,
          page: PagesPage.id,
          entry: PagesPage.note,
        ),
      ],
    );
    await startWithPage(tester, backend, FakePageWeb());

    await tester.tap(find.text('Your note on Decisions page'));
    await letPageSettle(tester);

    expect(
      tester.getTopLeft(threadOn(PagesPage.ruleText)).dx,
      greaterThanOrEqualTo(tester.getTopRight(thePage).dx),
    );
  });

  testWidgets(
    "Given your note's line in the chat after the page's v1 line, the run it closes resting on it, "
    "when the page's name in it is clicked, "
    "then the page opens with the note's thread in the margin beside it.",
    (tester) async {
      final backend = PagesPage.backend(
        row: PagesPage.page.copyWith(seenVersion: 1),
        view: PagesPage.v1,
        lines: [
          PageLine(
            id: 'page:1:v1',
            at: DateTime(2026, 11, 6, 14),
            page: PagesPage.id,
            entry: PageEntry(
              kind: PageEntryKind.version,
              at: DateTime(2026, 11, 6, 14),
              version: 1,
            ),
          ),
          PageLine(
            id: 'page:1:n1:0',
            at: PagesPage.note.at,
            page: PagesPage.id,
            entry: PagesPage.note,
          ),
        ],
      );
      await startWithPage(tester, backend, FakePageWeb());

      await tester.tapOnText(
        find.textRange.ofSubstring(
          'Decisions page',
          descendentOf: find.byWidgetPredicate(
            (widget) =>
                widget is PageLineView &&
                widget.line.id == 'page:1:n1:0' &&
                widget.resting,
          ),
        ),
      );
      await letPageSettle(tester);

      expect(
        tester.getTopLeft(threadOn(PagesPage.ruleText)).dx,
        greaterThanOrEqualTo(tester.getTopRight(thePage).dx),
      );
    },
  );

  group(
    'Given P9, which v2 opened from your note, its thread holding that note as the server copies it, in the margin beside the page,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
          view: PagesPage.v2,
          questions: [PagesPage.p9],
        );
      });

      Future<void> show(WidgetTester tester) async {
        await startWithPage(tester, backend, FakePageWeb());
        await openPageExpanded(
          tester,
          shows: const PageQuestionShows(DecisionId(9)),
        );
      }

      testWidgets('when it shows, '
          'then its thread counts the note it came from once, drawn once.', (
        tester,
      ) async {
        await show(tester);

        expect(inPage(find.text('· 1')), findsOneWidget);
        expect(
          find.descendant(
            of: inPage(find.byType(DecisionThread)),
            matching: find.text(PagesPage.noteWords, findRichText: true),
          ),
          findsNothing,
        );
        expect(inPage(find.textContaining('No notes yet')), findsNothing);
      });

      testWidgets(
        'when it shows, '
        'then its thread starts with your note, its state and the version that resolved it kept whole.',
        (tester) async {
          await show(tester);

          expect(
            inPage(find.text('From your note on ${PagesPage.ruleText}')),
            findsOneWidget,
          );
          final resolved = paragraphOf(
            tester,
            inPage(find.text('From the card · resolved in v2')),
          );
          expect(resolved.didExceedMaxLines, isFalse);
        },
      );

      testWidgets(
        'when it shows, '
        "then its field's hint reads on one line, without the pick, which it has no room for (L732).",
        (tester) async {
          await show(tester);

          final hint = paragraphOf(
            tester,
            inPage(find.text('Write a note for Design pages')),
          );
          expect(
            hint.size.height,
            moreOrLessEquals(
              hint.getFullHeightForCaret(const TextPosition(offset: 0)),
              epsilon: .5,
            ),
          );
        },
      );
    },
  );

  testWidgets(
    "Given kestrel's pages, P9 open on the decisions page from your note, "
    'and its state named longer than the margin, '
    'and the panel docked beside Design pages at its least, '
    'when P9 opens at its page, '
    "then the line its thread starts with fits, the state's name cut short.",
    (tester) async {
      final web = FakePageWeb();
      web.stateNames['#d-card'] =
          'From the card, with its overlay open over the App tab while '
          "Try it runs the project's harness";
      await startWithPage(
        tester,
        KestrelPages.backend(),
        web,
        frame: FakeFrame(
          sideWidths: const SideWidths(panel: SideWidths.panelLeast),
        ),
      );

      await openPageIn(
        tester,
        id: KestrelPages.decisions.id,
        shows: const PageQuestionShows(DecisionId(9)),
      );

      expect(tester.takeException(), isNull);
      final state = paragraphOf(
        tester,
        inPage(
          find.text(
            'From the card, with its overlay open over the App tab while '
            "Try it runs the project's harness · resolved in v2",
          ),
        ),
      );
      expect(state.didExceedMaxLines, isTrue);
    },
  );

  testWidgets('Given the page showing and reduced motion, '
      'when the page tells a click to note the rule, '
      "then the new note's card stands beside the page as it comes, "
      'whole.', (tester) async {
    setReducedMotion(tester);
    final web = FakePageWeb();
    await startWithPage(tester, PagesPage.backend(), web);
    await openPageIn(tester);

    web.shown.tell(ruleClicked());
    // A frame for the page's word to land, and one for the margin.
    await tester.pump();
    await tester.pump();

    expect(
      tester.getTopLeft(newNoteCard).dx,
      greaterThanOrEqualTo(tester.getTopRight(thePage).dx),
    );
    expect(opacityOf(tester, pageWords), 1);
  });

  testWidgets("Given the page's list showing your note, and reduced motion, "
      "when the note's row is picked, "
      'then one frame shows its thread whole.', (tester) async {
    setReducedMotion(tester);
    await startWithPage(
      tester,
      PagesPage.backend(view: PagesPage.v1),
      FakePageWeb(),
    );
    await openPageIn(tester);
    await openThreads(tester);

    await tester.tap(inPage(find.text(PagesPage.noteWords)));
    await tester.pump();

    expect(opacityOf(tester, threadOn(PagesPage.ruleText)), 1);
  });

  testWidgets(
    'Given a decision in the panel, given the window, before any page opened, '
    'when the first page opens under Pages, '
    'then the page fades in over the decision as the decision fades out, within the motion limit.',
    (tester) async {
      await startWithPage(tester, PagesPage.backend(), FakePageWeb());
      openDecision(tester, DecisionsPage.p8.id, expanded: true);
      await letPageSettle(tester);

      containerOf(
        tester,
      ).read(sidePanelProvider.notifier).openPage(PagesPage.id);
      await tester.pump();
      await tester.pump(midMotion);
      final coming = opacityOf(tester, find.byType(PagePane));
      final going = opacityOf(tester, find.byType(DecisionPane));
      await tester.pump(motionLimit - midMotion);

      expect(coming, inExclusiveRange(0, 1));
      expect(going, inExclusiveRange(0, 1));
      expect(opacityOf(tester, find.byType(PagePane)), 1);
      expect(opacityOf(tester, find.byType(DecisionPane)), 0);
    },
  );

  testWidgets(
    'Given a decision in the panel before any page opened, and reduced motion, '
    'when the first page opens under Pages, '
    'then one frame shows the page whole, and the decision hidden.',
    (tester) async {
      setReducedMotion(tester);
      await startWithPage(tester, PagesPage.backend(), FakePageWeb());
      openDecision(tester, DecisionsPage.p8.id, expanded: true);
      await letPageSettle(tester);

      containerOf(
        tester,
      ).read(sidePanelProvider.notifier).openPage(PagesPage.id);
      await tester.pump();

      expect(opacityOf(tester, find.byType(PagePane)), 1);
      expect(opacityOf(tester, find.byType(DecisionPane)), 0);
    },
  );

  testWidgets("Given Design pages' chat, with its agent's page, "
      'when the page opens in the side panel, '
      "then the page's view is laid out at its resting size from the "
      "motion's first frame to its last.", (tester) async {
    final web = FakePageWeb();
    await startWithPage(tester, PagesPage.backend(), web);

    containerOf(tester).read(sidePanelProvider.notifier).openPage(PagesPage.id);
    await settle(tester);

    final resting = tester.getSize(inPage(find.bySemanticsLabel('The page')));
    expect(web.shown.sizes.toSet(), {resting});
  });

  testWidgets('Given the page in the panel and reduced motion, '
      'when a decision is opened, '
      'then one frame shows the decision whole, and the page hidden.', (
    tester,
  ) async {
    setReducedMotion(tester);
    await startWithPage(tester, PagesPage.backend(), FakePageWeb());
    await openPageIn(tester);

    openDecision(tester, DecisionsPage.p8.id);
    await tester.pump();

    expect(opacityOf(tester, find.byType(DecisionPane)), 1);
    expect(opacityOf(tester, find.byType(PagePane)), 0);
  });

  testWidgets("Given P9 waiting on the page, its card's question opened, in "
      "a window wide enough for the page's margin beside the chat, "
      'when the panel opens it, '
      'then it opens the page docked, as wide as it is drawn, P9 in its '
      'margin.', (tester) async {
    final backend = PagesPage.backend(
      row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
      view: PagesPage.v2,
      questions: [PagesPage.p9],
    );
    await startWithPage(tester, backend, FakePageWeb(), size: wideWindow);

    openDecision(tester, PagesPage.p9.id);
    await letPageSettle(tester);

    expect(
      containerOf(tester).read(sidePanelProvider).pageShows,
      const PageQuestionShows(DecisionId(9)),
    );
    expect(
      tester.getRect(find.byType(SidePanelView)).width,
      drawnWideIn(wideWindow.width),
    );
    final pane = find.byType(DecisionPane);
    expect(tester.widget<DecisionPane>(pane).onPage, isTrue);
    expect(
      tester.getTopLeft(pane).dx,
      greaterThanOrEqualTo(tester.getTopRight(thePage).dx),
    );
  });

  testWidgets('Given a page the server lists but has no view of, '
      'when it opens, '
      'then its page loads nothing.', (tester) async {
    final backend = PagesPage.backend();
    final web = FakePageWeb();
    backend.agentPages = [
      PagesPage.page,
      AgentPage(
        id: const PageId(7),
        project: PagesPage.page.project,
        topic: 'shell-page',
        chat: PagesPage.chat.id,
        file: 'design/shell/index.html',
        latestVersion: 1,
      ),
    ];
    await startWithPage(tester, backend, web);

    await openPageIn(tester, id: const PageId(7));

    expect(web.shown.loads, isEmpty);
  });
}
