import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/markdown_edits.dart';
import 'package:ruddr_flutter/src/model/page.dart' show AgentPageView;
import 'package:ruddr_flutter/src/shell/page_markdown.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart';
import 'package:ruddr_flutter/src/widgets/toast.dart' show toastStays;

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/keys.dart' show pressKey, tipSays;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import 'page_notes_test.dart' show restOn;

// A Markdown page edited where you read it (docs.md, *Read, Edit,
// Markdown*; design page 73, #doc-b to #doc-d; A268): its bar's switch,
// a block opened as its Markdown where it stands and closed with your
// words, the changes counted and saved as the page's next version, or
// dropped; and the whole Markdown edited as text, its changed lines
// marked. The page's own script is the stand-in's (page_edit_script_test
// runs it in Chromium).

/// What the toast of a save says first.
final savedToast = find.text('Saved as v2');

/// Presses Save as v2 and lets frames come until its toast shows, its
/// motion starting.
Future<void> saveUntilToast(WidgetTester tester) async {
  await tester.tap(inLiveHead(find.text('Save as v2')));
  for (var frame = 0; savedToast.evaluate().isEmpty; frame++) {
    if (frame == 6) throw StateError('no toast after Save');
    await tester.pump();
  }
}

/// The list's first item, line 5, as v1 has it.
const firstItem =
    "- **The card opens the decision**: a decision opens from its chat's card.";

/// It as you write it.
const yourItem =
    "- **The card opens the decision**: a decision opens from its chat's "
    'card, or from its row in Needs you.';

/// Design pages' Markdown page open given the window, as design page 73
/// draws it, on [web], in Edit.
Future<void> openInEdit(
  WidgetTester tester,
  FakeBackend backend,
  FakePageWeb web,
) async {
  await startWithPage(tester, backend, web);
  await openPageExpanded(tester);
  await tester.tap(inLiveHead(find.text('Edit')));
  await letPageSettle(tester);
}

/// The list's first item clicked open on [web]'s page, your words typed in
/// it, and Esc pressed.
Future<void> changeFirstItem(WidgetTester tester, FakePageWeb web) async {
  web.shown.clickBlock(5, 5, item: true);
  await letPageSettle(tester);
  web.shown
    ..typeInBlock(yourItem)
    ..escapeBlock();
  await letPageSettle(tester);
}

/// v2 of Design pages' Markdown page published by its agent, its list's
/// first item read again as [MarkdownPage.v2FirstItem] has it.
void publishV2(FakeBackend backend) => backend
  ..setPageFile(
    PagesPage.id,
    2,
    MarkdownPage.file,
    utf8.encode('${v2Lines.join('\n')}\n'),
  )
  ..publishPage(
    PagesPage.id,
    const AgentPageView(
      page: PagesPage.id,
      version: 2,
      file: MarkdownPage.drawn,
    ),
  );

/// v2's lines: v1's, its list's first item read again.
final v2Lines = [...MarkdownPage.v1Lines]..[4] = yourItem;

/// The lines of the whole Markdown marked as changed, by their numbers.
List<int?> markedLines(WidgetTester tester) => [
  for (final row in tester.widgetList<ReviewLineRow>(
    find.byType(ReviewLineRow),
  ))
    if (row.row.edited) row.row.line.newLine,
];

void main() {
  testWidgets('Given Design pages\' Markdown page, docs/features/decisions.md, '
      "when it opens in the panel, "
      "then its head shows Read, Edit and Markdown.", (tester) async {
    await startWithPage(tester, MarkdownPage.backend(), FakePageWeb());

    await openPageIn(tester);

    expect(
      [
        for (final mode in ['Read', 'Edit', 'Markdown'])
          inLiveHead(find.text(mode)).evaluate().length,
      ],
      [1, 1, 1],
    );
  });

  testWidgets('Given the decisions page, an HTML page, '
      'when it opens in the panel, '
      'then its head shows none of Read, Edit and Markdown.', (tester) async {
    await startWithPage(tester, PagesPage.backend(), FakePageWeb());

    await openPageIn(tester);

    expect(
      [
        for (final mode in ['Read', 'Edit', 'Markdown'])
          inLiveHead(find.text(mode)).evaluate().length,
      ],
      [0, 0, 0],
    );
  });

  group("Given Design pages' Markdown page at v1, in Edit,", () {
    late FakeBackend backend;
    late FakePageWeb web;

    setUp(() {
      backend = MarkdownPage.backend();
      web = FakePageWeb();
    });

    testWidgets("when the list's first item is clicked, "
        'then its line opens as its Markdown, where it stands.', (
      tester,
    ) async {
      await openInEdit(tester, backend, web);

      web.shown.clickBlock(5, 5, item: true);
      await letPageSettle(tester);

      expect(web.shown.opened, [(first: 5, last: 5, text: firstItem)]);
    });

    testWidgets("when the list's first item is clicked, "
        "then its bold words' marks are muted, as the composer mutes them.", (
      tester,
    ) async {
      await openInEdit(tester, backend, web);

      web.shown.clickBlock(5, 5, item: true);
      await letPageSettle(tester);

      expect(
        [
          for (final (:from, :to, :marks) in web.shown.open!.marks)
            (firstItem.substring(from, to), marks),
        ],
        [('**', 'm'), ('The card opens the decision', 'b'), ('**', 'm')],
      );
    });

    testWidgets(
      "when the list's first item is clicked, your words typed in it and Esc pressed, "
      "then the page draws it again from the Markdown with your words, and the head counts 1 change.",
      (tester) async {
        await openInEdit(tester, backend, web);

        await changeFirstItem(tester, web);

        expect(backend.markdownBlocksAsked.last, (
          markdown: ([...MarkdownPage.v1Lines]..[4] = yourItem).join('\n'),
          from: 5,
          to: 5,
          item: true,
        ));
        expect(web.shown.drawnBlocks, [
          (
            id: 1,
            html: '<p data-lines="5-5">${htmlEscaped(yourItem)}</p>',
            first: 5,
          ),
        ]);
        expect(inLiveHead(find.text('1 change')), findsOneWidget);
      },
    );
  });

  group(
    "Given Design pages' Markdown page at v1, its list's first item changed in Edit,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = MarkdownPage.backend();
        web = FakePageWeb(
          rendered: {
            (PagesPage.id, 1, MarkdownPage.drawn): MarkdownPage.renderedWith(
              MarkdownPage.v1FirstItem,
            ),
            (PagesPage.id, 2, MarkdownPage.drawn): MarkdownPage.renderedWith(
              MarkdownPage.v2FirstItem,
            ),
          },
        );
      });

      testWidgets('when the pointer rests on Save as v2, '
          'then its tip says Save what you wrote, naming Ctrl+S (L529).', (
        tester,
      ) async {
        await openInEdit(tester, backend, web);
        await changeFirstItem(tester, web);
        final save = inLiveHead(find.text('Save as v2'));

        await restOn(tester, save);

        expect(
          tipSays(save, 'Save what you wrote', keys: 'Ctrl+S'),
          findsOneWidget,
        );
      });

      testWidgets('when Save as v2 is pressed, '
          'then the server is sent the change to line 5 of v1.', (
        tester,
      ) async {
        await openInEdit(tester, backend, web);
        await changeFirstItem(tester, web);

        await tester.tap(inLiveHead(find.text('Save as v2')));
        await letPageSettle(tester);

        final saved = backend.markdownSaves.single;
        expect((saved.page, saved.version), (PagesPage.id, 1));
        expect(saved.changes, [
          const MarkdownEdit(from: 5, to: 5, lines: [yourItem]),
        ]);
      });

      testWidgets(
        'when Save as v2 is pressed, '
        'then the page shows v2, its first item outlined, and the head reads its count of changes since you looked, with Seen.',
        (tester) async {
          await openInEdit(tester, backend, web);
          await changeFirstItem(tester, web);

          await tester.tap(inLiveHead(find.text('Save as v2')));
          await letPageSettle(tester);

          expect(
            web.shown.loads.last.path,
            endsWith('/v2/${MarkdownPage.drawn}'),
          );
          expect(web.shown.layers.last.changes, [
            'html>body:2>main:1>ul:3>li:1',
          ]);
          expect(
            [
              for (final words in [
                '1 change since you looked',
                'Seen',
                '1 change',
              ])
                inLiveHead(find.text(words)).evaluate().length,
            ],
            [1, 1, 0],
          );
        },
      );

      testWidgets('when Save as v2 is pressed, '
          "then a toast says Saved as v2, and that the chat's agent is told.", (
        tester,
      ) async {
        await openInEdit(tester, backend, web);
        await changeFirstItem(tester, web);

        await tester.tap(inLiveHead(find.text('Save as v2')));
        await letPageSettle(tester);

        expect(
          [
            find.text('Saved as v2').evaluate().length,
            find
                .text("· the chat's agent is told what changed")
                .evaluate()
                .length,
          ],
          [1, 1],
        );
      });

      testWidgets(
        'when Save as v2 is pressed, '
        'then its toast rises into its place as it fades in, within the motion limit.',
        (tester) async {
          await openInEdit(tester, backend, web);
          await changeFirstItem(tester, web);

          await saveUntilToast(tester);
          await tester.pump(midMotion);
          final rising = (
            opacityOf(tester, savedToast),
            tester.getTopLeft(savedToast).dy,
          );
          await tester.pump(motionLimit);
          final standing = (
            opacityOf(tester, savedToast),
            tester.getTopLeft(savedToast).dy,
          );

          expect(rising.$1, inExclusiveRange(0, 1));
          expect(rising.$2, greaterThan(standing.$2));
          expect(standing.$1, 1);
        },
      );

      testWidgets(
        "when Save as v2 is pressed and its toast's 6 seconds pass, "
        'then the toast fades out where it stands, within the motion limit.',
        (tester) async {
          await openInEdit(tester, backend, web);
          await changeFirstItem(tester, web);

          await saveUntilToast(tester);
          await tester.pump(motionLimit);
          final standing = tester.getTopLeft(savedToast).dy;
          await tester.pump(toastStays);
          await tester.pump(midMotion);
          final fading = (
            opacityOf(tester, savedToast),
            tester.getTopLeft(savedToast).dy,
          );
          await tester.pump(motionLimit);

          expect(fading.$1, inExclusiveRange(0, 1));
          expect(fading.$2, standing);
          expect(savedToast, findsNothing);
        },
      );

      testWidgets(
        'when Discard is pressed, '
        'then v1 loads again in a view of its own, as its server draws it, and the head counts no change.',
        (tester) async {
          await openInEdit(tester, backend, web);
          await changeFirstItem(tester, web);
          final changed = web.shown;

          await tester.tap(inLiveHead(find.text('Discard')));
          await letPageSettle(tester);

          expect(web.shown, isNot(same(changed)));
          expect(
            web.shown.loads.single.path,
            endsWith('/v1/${MarkdownPage.drawn}'),
          );
          expect(inLiveHead(find.text('1 change')), findsNothing);
        },
      );

      testWidgets(
        'when its agent publishes v2, which waits beside the page, and Discard is pressed while the server is slow to draw a block, '
        'then v2 takes its place as its server draws it, nothing drawn over it.',
        (tester) async {
          await openInEdit(tester, backend, web);
          await changeFirstItem(tester, web);
          publishV2(backend);
          await letPageSettle(tester);
          final waiting = web.shown;
          final drawing = Completer<void>();
          backend.markdownBlockAnswers = drawing.future;

          await tester.tap(inLiveHead(find.text('Discard')));
          await letPageSettle(tester);
          drawing.complete();
          await letPageSettle(tester);

          expect(
            waiting.loads.single.path,
            endsWith('/v2/${MarkdownPage.drawn}'),
          );
          expect(viewsDrawn(tester, web), [('v2', 1.0)]);
          expect(waiting.drawnWhole, isEmpty);
        },
      );

      testWidgets(
        'when Save as v2 is pressed and its answer comes once v2 has loaded beside the page, '
        'then v2 takes its place with Edit off, its clicks its own.',
        (tester) async {
          await openInEdit(tester, backend, web);
          await changeFirstItem(tester, web);
          final answer = Completer<void>();
          backend.saveAnswers = answer.future;

          await tester.tap(inLiveHead(find.text('Save as v2')));
          await letPageSettle(tester);
          final v2 = web.shown;
          answer.complete();
          await letPageSettle(tester);

          expect(viewsDrawn(tester, web), [('v2', 1.0)]);
          expect(v2.edits.lastOrNull?.on ?? false, isFalse);
        },
      );

      testWidgets(
        'when Save as v2 is pressed, its answer held, and the second item clicked, '
        'then the page takes Edit off, and no block opens.',
        (tester) async {
          await openInEdit(tester, backend, web);
          await changeFirstItem(tester, web);
          backend.saveAnswers = Completer<void>().future;
          final page = web.shown;
          final opened = page.opened.length;

          await tester.tap(inLiveHead(find.text('Save as v2')));
          await letPageSettle(tester);
          page.clickBlock(6, 6, item: true);
          await letPageSettle(tester);

          expect(page.edits.last, (on: false, saves: false));
          expect(page.opened, hasLength(opened));
        },
      );

      testWidgets(
        'when the second item is clicked open and typed in, and Save as v2 clicked twice while the page is slow to close it, '
        'then the server is sent one save.',
        (tester) async {
          await openInEdit(tester, backend, web);
          await changeFirstItem(tester, web);
          final page = web.shown..clickBlock(6, 6, item: true);
          await letPageSettle(tester);
          page.typeInBlock(
            '- **Needs you is what blocks**: waiting decisions sit there, oldest first.',
          );
          await letPageSettle(tester);
          final closing = Completer<void>();
          page.closeAnswers = closing.future;
          final save = tester.getCenter(inLiveHead(find.text('Save as v2')));

          await tester.tapAt(save);
          await tester.pump();
          await tester.tapAt(save);
          await tester.pump();
          closing.complete();
          await letPageSettle(tester);

          expect(backend.markdownSaves, hasLength(1));
        },
      );

      testWidgets(
        'when Search, Observações, Contagens and Triage each open a page, '
        "then Search's view, the least recent of the others kept, is let go, and the one you changed stays.",
        (tester) async {
          await openInEdit(tester, backend, web);
          await changeFirstItem(tester, web);
          final changed = web.shown;

          await showChat(tester, ChatState.search.id);
          await openPageIn(tester);
          final search = web.shown;
          await showChat(tester, ChatState.observacoes.id);
          await openPageIn(tester);
          await showChat(tester, ChatState.contagens.id);
          await openPageIn(tester);
          await showChat(tester, ChatState.triage.id);
          await openPageIn(tester);

          expect((search.disposed, changed.disposed), (true, false));
        },
      );

      testWidgets(
        "when Search, Observações, Contagens and Triage each open a page and Design pages opens again, "
        'then its view is the one you changed, and the head still counts 1 change.',
        (tester) async {
          await openInEdit(tester, backend, web);
          await changeFirstItem(tester, web);
          final changed = web.shown;

          for (final chat in [
            ChatState.search,
            ChatState.observacoes,
            ChatState.contagens,
            ChatState.triage,
          ]) {
            await showChat(tester, chat.id);
            await openPageIn(tester);
          }
          await showChat(tester, PagesPage.chat.id);
          await letPageSettle(tester);

          expect(changed.disposed, isFalse);
          expect(inLiveHead(find.text('1 change')), findsOneWidget);
        },
      );
    },
  );

  group(
    "Given Design pages' Markdown page at v1, its list's first item changed in Edit, which its agent changed since v1,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = MarkdownPage.backend()..refusesSaves = {(from: 5, to: 5)};
        web = FakePageWeb()..blocks[5] = (first: 5, last: 5);
      });

      testWidgets('when Save as v2 is pressed, '
          'then the item opens again with your words.', (tester) async {
        await openInEdit(tester, backend, web);
        await changeFirstItem(tester, web);

        await tester.tap(inLiveHead(find.text('Save as v2')));
        await letPageSettle(tester);

        expect(web.shown.open?.text, yourItem);
      });

      testWidgets('when Save as v2 is pressed, '
          'then the head says Design pages changed it since v1.', (
        tester,
      ) async {
        await openInEdit(tester, backend, web);
        await changeFirstItem(tester, web);

        await tester.tap(inLiveHead(find.text('Save as v2')));
        await letPageSettle(tester);

        expect(
          inLiveHead(find.text('Design pages changed it since v1')),
          findsOneWidget,
        );
      });
    },
  );

  testWidgets(
    "Given Design pages' Markdown page at v1, its list's first item taken out in Edit, which its agent changed since v1, "
    'when Save as v2 is pressed, '
    'then no block opens again, and the head says Design pages changed it since v1.',
    (tester) async {
      final backend = MarkdownPage.backend()..refusesSaves = {(from: 5, to: 5)};
      final web = FakePageWeb()..blocks[5] = (first: 5, last: 5);
      await openInEdit(tester, backend, web);
      web.shown.clickBlock(5, 5, item: true);
      await letPageSettle(tester);
      web.shown
        ..typeInBlock('')
        ..escapeBlock();
      await letPageSettle(tester);

      await tester.tap(inLiveHead(find.text('Save as v2')));
      await letPageSettle(tester);

      expect(web.shown.open, isNull);
      expect(
        inLiveHead(find.text('Design pages changed it since v1')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given Design pages' Markdown page at v1, in Read, "
    'when Markdown is chosen, '
    'then its whole Markdown rises into its place as it fades in, within the motion limit.',
    (tester) async {
      await startWithPage(tester, MarkdownPage.backend(), FakePageWeb());
      await openPageExpanded(tester);
      final markdown = find.byType(PageMarkdown);

      await tester.tap(inLiveHead(find.text('Markdown')));
      for (var frame = 0; markdown.evaluate().isEmpty; frame++) {
        if (frame == 6) throw StateError('no Markdown after the switch');
        await tester.pump();
      }
      await tester.pump(midMotion);
      final rising = (
        opacityOf(tester, markdown),
        tester.getTopLeft(markdown).dy,
      );
      await tester.pump(motionLimit);
      final standing = (
        opacityOf(tester, markdown),
        tester.getTopLeft(markdown).dy,
      );

      expect(rising.$1, inExclusiveRange(0, 1));
      expect(rising.$2, greaterThan(standing.$2));
      expect(standing.$1, 1);
    },
  );

  testWidgets(
    "Given Design pages' Markdown page at v1, in Markdown, "
    'when Read is chosen, '
    'then the page comes down into its place as it fades in, within the motion limit.',
    (tester) async {
      final web = FakePageWeb();
      await startWithPage(tester, MarkdownPage.backend(), web);
      await openPageExpanded(tester);
      await tester.tap(inLiveHead(find.text('Markdown')));
      await letPageSettle(tester);
      final page = viewOf(web.shown);
      final stands = tester.getTopLeft(page).dy;

      await tester.tap(inLiveHead(find.text('Read')));
      await tester.pump();
      await tester.pump(midMotion);
      final coming = (opacityOf(tester, page), tester.getTopLeft(page).dy);
      await tester.pump(motionLimit);
      final standing = (opacityOf(tester, page), tester.getTopLeft(page).dy);

      expect(coming.$1, inExclusiveRange(0, 1));
      expect(coming.$2, lessThan(stands));
      expect(standing, (1.0, stands));
    },
  );

  group("Given Design pages' Markdown page at v1, in Markdown,", () {
    late FakeBackend backend;
    late FakePageWeb web;

    setUp(() {
      backend = MarkdownPage.backend();
      web = FakePageWeb();
    });

    Future<void> openInMarkdown(WidgetTester tester) async {
      await startWithPage(tester, backend, web);
      await openPageExpanded(tester);
      await tester.tap(inLiveHead(find.text('Markdown')));
      await letPageSettle(tester);
    }

    Finder field() => find.descendant(
      of: find.byType(PageMarkdown),
      matching: find.byType(EditableText),
    );

    testWidgets('when it shows, '
        'then no line is marked as changed.', (tester) async {
      await openInMarkdown(tester);

      expect(markedLines(tester), isEmpty);
    });

    testWidgets(
      'when words are typed at the end of line 3, '
      'then line 3 alone is marked as changed, and the head counts 1 change.',
      (tester) async {
        await openInMarkdown(tester);

        await tester.enterText(
          field(),
          ([...MarkdownPage.v1Lines]
                ..[2] =
                    "A decision opens from its chat's "
                    'card, or its row.')
              .join('\n'),
        );
        await letPageSettle(tester);

        expect(markedLines(tester), [3]);
        expect(inLiveHead(find.text('1 change')), findsOneWidget);
      },
    );

    testWidgets(
      'when words are typed at the end of line 3 and Save as v2 pressed, '
      'then the server is sent the change to line 3 of v1.',
      (tester) async {
        await openInMarkdown(tester);
        await tester.enterText(
          field(),
          ([...MarkdownPage.v1Lines]
                ..[2] =
                    "A decision opens from its chat's "
                    'card, or its row.')
              .join('\n'),
        );
        await letPageSettle(tester);

        await tester.tap(inLiveHead(find.text('Save as v2')));
        await letPageSettle(tester);

        expect(backend.markdownSaves.single.changes, [
          const MarkdownEdit(
            from: 3,
            to: 3,
            lines: ["A decision opens from its chat's card, or its row."],
          ),
        ]);
      },
    );

    testWidgets('when words are typed at the end of line 3 and Ctrl+S pressed, '
        'then the server is sent the change to line 3 of v1 (L529).', (
      tester,
    ) async {
      await openInMarkdown(tester);
      await tester.enterText(
        field(),
        ([...MarkdownPage.v1Lines]
              ..[2] =
                  "A decision opens from its chat's "
                  'card, or its row.')
            .join('\n'),
      );
      await letPageSettle(tester);

      await pressKey(tester, LogicalKeyboardKey.keyS, ctrl: true);
      await letPageSettle(tester);

      expect(backend.markdownSaves.single.changes, [
        const MarkdownEdit(
          from: 3,
          to: 3,
          lines: ["A decision opens from its chat's card, or its row."],
        ),
      ]);
    });

    testWidgets('when its agent publishes v2, '
        "then the whole Markdown shows v2's text.", (tester) async {
      await openInMarkdown(tester);

      publishV2(backend);
      await letPageSettle(tester);
      await letPageSettle(tester);

      expect(
        tester.widget<EditableText>(field()).controller.text,
        v2Lines.join('\n'),
      );
    });

    testWidgets(
      'when line 3 is typed, Save as v2 pressed with its answer held, Backspace pressed and the answer let come, '
      'then the key changes nothing, and v2 holds the text that was shown.',
      (tester) async {
        await openInMarkdown(tester);
        final answer = Completer<void>();
        backend.saveAnswers = answer.future;
        final shown = ([
          ...MarkdownPage.v1Lines,
        ]..[2] = 'A decision opens.').join('\n');

        await tester.enterText(field(), shown);
        await letPageSettle(tester);
        await tester.tap(inLiveHead(find.text('Save as v2')));
        await letPageSettle(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await letPageSettle(tester);
        final typed = tester.widget<EditableText>(field()).controller.text;
        answer.complete();
        await letPageSettle(tester);
        final v2 = utf8.decode(
          await backend.agentPageFile(PagesPage.id, 2, MarkdownPage.file),
        );

        expect(typed, shown);
        expect(v2, '$shown\n');
      },
    );

    testWidgets(
      'when line 3 is typed and Save as v2 pressed with its answer held, '
      'then the head reads Saving… in its place.',
      (tester) async {
        await openInMarkdown(tester);
        backend.saveAnswers = Completer<void>().future;

        await tester.enterText(
          field(),
          ([...MarkdownPage.v1Lines]..[2] = 'A decision opens.').join('\n'),
        );
        await letPageSettle(tester);
        await tester.tap(inLiveHead(find.text('Save as v2')));
        await letPageSettle(tester);

        expect(
          [
            inLiveHead(find.text('Saving…')).evaluate().length,
            inLiveHead(find.text('Save as v2')).evaluate().length,
          ],
          [1, 0],
        );
      },
    );

    testWidgets(
      'when line 3 is typed and Save as v2 pressed, the server failing it, '
      "then the field is yours again with its words, and the head says the change didn't save.",
      (tester) async {
        await openInMarkdown(tester);
        backend.saveRefusal = Refused('the server went away');
        final shown = ([
          ...MarkdownPage.v1Lines,
        ]..[2] = 'A decision opens.').join('\n');

        await tester.enterText(field(), shown);
        await letPageSettle(tester);
        await tester.tap(inLiveHead(find.text('Save as v2')));
        await letPageSettle(tester);

        final markdown = tester.widget<EditableText>(field());
        expect((markdown.readOnly, markdown.controller.text), (false, shown));
        expect(inLiveHead(find.text("1 change didn't save")), findsOneWidget);
      },
    );

    testWidgets(
      'when line 3 is typed and saved, its agent having changed line 3 since v1, and line 6 typed and Save as v2 pressed, the server failing it, '
      "then the head says 2 changes didn't save, and no more that Design pages changed it.",
      (tester) async {
        await openInMarkdown(tester);
        backend.refusesSaves = {(from: 3, to: 3)};
        final first = [...MarkdownPage.v1Lines]..[2] = 'A decision opens.';
        await tester.enterText(field(), first.join('\n'));
        await letPageSettle(tester);
        await tester.tap(inLiveHead(find.text('Save as v2')));
        await letPageSettle(tester);

        await tester.enterText(
          field(),
          ([...first]..[5] = '- **Needs you is what blocks**.').join('\n'),
        );
        await letPageSettle(tester);
        backend.saveRefusal = Refused('the server went away');
        await tester.tap(inLiveHead(find.text('Save as v2')));
        await letPageSettle(tester);

        expect(
          [
            inLiveHead(find.text("2 changes didn't save")).evaluate().length,
            inLiveHead(
              find.text('Design pages changed it since v1'),
            ).evaluate().length,
          ],
          [1, 0],
        );
      },
    );

    testWidgets(
      'when line 3 is typed and Save as v2 pressed, its agent having changed line 3 since v1, '
      'then the field is yours again with its words.',
      (tester) async {
        await openInMarkdown(tester);
        backend.refusesSaves = {(from: 3, to: 3)};
        final shown = ([
          ...MarkdownPage.v1Lines,
        ]..[2] = 'A decision opens.').join('\n');

        await tester.enterText(field(), shown);
        await letPageSettle(tester);
        await tester.tap(inLiveHead(find.text('Save as v2')));
        await letPageSettle(tester);

        final markdown = tester.widget<EditableText>(field());
        expect((markdown.readOnly, markdown.controller.text), (false, shown));
      },
    );

    testWidgets(
      "when line 3 is typed in the panel, Save as v2 pressed with its answer held, Search's chat opened, the answer let come and Design pages' chat opened again, "
      'then its head reads v2 with no change counted.',
      (tester) async {
        await startWithPage(tester, backend, web);
        await openPageIn(tester);
        await tester.tap(inLiveHead(find.text('Markdown')));
        await letPageSettle(tester);
        final answer = Completer<void>();
        backend.saveAnswers = answer.future;

        await tester.enterText(
          field(),
          ([...MarkdownPage.v1Lines]..[2] = 'A decision opens.').join('\n'),
        );
        await letPageSettle(tester);
        await tester.tap(inLiveHead(find.text('Save as v2')));
        await letPageSettle(tester);
        await showChat(tester, ChatState.search.id);
        await letPageSettle(tester);
        answer.complete();
        await letPageSettle(tester);
        await showChat(tester, PagesPage.chat.id);
        await letPageSettle(tester);

        expect(
          [
            inLiveHead(find.text('v2')).evaluate().length,
            inLiveHead(find.text('1 change')).evaluate().length,
          ],
          [1, 0],
        );
      },
    );
  });
}

/// [text] as HTML escapes it, as the server draws it.
String htmlEscaped(String text) => const HtmlEscape().convert(text);
