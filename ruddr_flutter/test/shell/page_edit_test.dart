import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/markdown_edits.dart';
import 'package:ruddr_flutter/src/model/page.dart' show AgentPageView;
import 'package:ruddr_flutter/src/model/page_change.dart' show PageWord;
import 'package:ruddr_flutter/src/shell/page_edit.dart' show PageMode;
import 'package:ruddr_flutter/src/shell/page_field.dart' show PageField;
import 'package:ruddr_flutter/src/shell/page_markdown.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart' show Tabs;
import 'package:ruddr_flutter/src/widgets/toast.dart' show toastStays;

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/keys.dart' show pressKey, tipSays;
import '../support/motion.dart';
import '../support/page_field.dart' show SystemKeyboard, pressCtrl;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/read_page.dart';
import '../support/type_in_page.dart';
import 'page_notes_test.dart' show restOn;

// A Markdown page edited where you read it (docs.md, *You type into the page*; design
// page 73, #doc-b to #doc-d; A268, A758): its bar's switch, the page typed in where
// it's read, the changes counted, shown and saved as the page's next version, or
// dropped; and the whole Markdown edited as text, its changed lines marked.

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

/// What you write in it, before its last period, and it with that.
const yours = ', or from its row in Needs you';
const yourItem =
    "- **The card opens the decision**: a decision opens from its chat's "
    'card, or from its row in Needs you.';

/// How the page reads it as v1 has it, and then.
const firstItemReads =
    "The card opens the decision: a decision opens from its chat's card.";
const yourItemReads =
    "The card opens the decision: a decision opens from its chat's card, or "
    'from its row in Needs you.';

/// Its paragraph, line 3, as v1 has it and as its agent writes it in v2.
const paragraph = "A decision opens from its chat's card.";
const paragraphV2 = 'A decision opens from its card.';

/// Design pages' Markdown page open given the window, as design page 73
/// draws it, on [web], in Edit, with [overrides].
Future<void> openInEdit(
  WidgetTester tester,
  FakeBackend backend,
  FakePageWeb web, {
  List<Override> overrides = const [],
}) async {
  await startWithPage(tester, backend, web, overrides: overrides);
  await openPageExpanded(tester);
  await tester.tap(inLiveHead(find.text('Edit')));
  await letPageSettle(tester);
}

/// [yours] typed in the list's first item, in Edit.
Future<void> changeFirstItem(WidgetTester tester) =>
    typeInRead(tester, firstItemReads, yours, before: '.');

/// Where each line of the page's words stands in the window.
List<Rect> _placesOf(WidgetTester tester) => [
  for (final words in ['Decisions', paragraph, firstItemReads])
    tester.getRect(textOfRead(words)),
];

/// v2 of Design pages' Markdown page published by its agent, its paragraph written
/// again as [paragraphV2].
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

/// v2's lines: v1's, its paragraph written again.
final v2Lines = [...MarkdownPage.v1Lines]..[2] = paragraphV2;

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

  group("Given Design pages' Markdown page at v1, as it reads,", () {
    late FakeBackend backend;

    setUp(() {
      backend = MarkdownPage.backend();
    });

    testWidgets(
      'when Edit is chosen, '
      'then none of its words moves (docs.md, You type into the page; A758).',
      (tester) async {
        await startWithPage(tester, backend, FakePageWeb());
        await openPageExpanded(tester);
        final read = _placesOf(tester);

        await tester.tap(inLiveHead(find.text('Edit')));
        await letPageSettle(tester);

        expect(_placesOf(tester), read);
      },
    );

    testWidgets(
      'when Edit is chosen, '
      'then a caret stands at its first words, and what you type goes there.',
      (tester) async {
        await startWithPage(tester, backend, FakePageWeb());
        await openPageExpanded(tester);

        await tester.tap(inLiveHead(find.text('Edit')));
        await letPageSettle(tester);
        final caret = isCaretInRead(tester, 'Decisions');
        await SystemKeyboard(tester).type('All ');
        await letPageSettle(tester);

        expect(caret, isTrue);
        expect(readBlock('All Decisions'), findsOneWidget);
      },
    );
  });

  testWidgets(
    "Given Design pages' Markdown page, 120 berths long, read down to the 60th, "
    'when Edit is chosen, '
    'then it stands where you read it.',
    (tester) async {
      final backend = MarkdownPage.backend()
        ..setPageFile(
          PagesPage.id,
          1,
          MarkdownPage.file,
          utf8.encode(berthsTo(120)),
        );
      await startWithPage(tester, backend, FakePageWeb());
      await openPageExpanded(tester);
      await readDownTo(tester, endOfRead(tester) / 2);
      final reads = (depthOfRead(tester), firstRead(tester));

      await tester.tap(inLiveHead(find.text('Edit')));
      await letPageSettle(tester);

      expect((depthOfRead(tester), firstRead(tester)), reads);
    },
  );

  group(
    "Given Design pages' Markdown page at v1 with your note on its list's first item, its threads beside it,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = MarkdownPage.backend(view: MarkdownPage.v1WithNote);
      });

      testWidgets('when Edit is chosen, '
          "then the note's card stands where it stood.", (tester) async {
        await startWithPage(tester, backend, FakePageWeb());
        await openPageExpanded(tester);
        await openThreads(tester);
        final read = tester.getRect(find.text(MarkdownPage.note.words!));

        await tester.tap(inLiveHead(find.text('Edit')));
        await letPageSettle(tester);

        expect(tester.getRect(find.text(MarkdownPage.note.words!)), read);
      });

      testWidgets('when a paragraph is typed over the list in Edit, '
          "then the note's card goes down with its item.", (tester) async {
        await openInEdit(tester, backend, FakePageWeb());
        await openThreads(tester);
        double apart() =>
            tester.getTopLeft(find.text(MarkdownPage.note.words!)).dy -
            tester.getTopLeft(readBlock(firstItemReads)).dy;
        final was = apart();
        final stood = tester.getTopLeft(readBlock(firstItemReads)).dy;

        await caretInRead(tester, paragraph);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await SystemKeyboard(tester).type('It opens there.');
        await letPageSettle(tester);

        expect(
          tester.getTopLeft(readBlock(firstItemReads)).dy,
          greaterThan(stood),
        );
        expect(apart(), moreOrLessEquals(was));
      });
    },
  );

  group("Given Design pages' Markdown page at v1, in Edit,", () {
    late FakeBackend backend;

    setUp(() {
      backend = MarkdownPage.backend();
    });

    testWidgets(
      "when words are typed in the list's first item, "
      'then the item reads them where it stands, and the head counts 1 change.',
      (tester) async {
        await openInEdit(tester, backend, FakePageWeb());

        await typeInRead(tester, firstItemReads, yours, before: '.');

        expect(readBlock(yourItemReads), findsOneWidget);
        expect(inLiveHead(find.text('1 change')), findsOneWidget);
      },
    );

    testWidgets(
      "when words are typed in the list's first item and Ctrl+S pressed, "
      'then the server is sent the change to line 5 of v1 (L529).',
      (tester) async {
        await openInEdit(tester, backend, FakePageWeb());

        await typeInRead(tester, firstItemReads, yours, before: '.');
        await pressCtrl(tester, LogicalKeyboardKey.keyS);
        await letPageSettle(tester);

        expect(backend.markdownSaves.single.changes, [
          const MarkdownEdit(from: 5, to: 5, lines: [yourItem]),
        ]);
      },
    );

    testWidgets(
      "when its lines end in Windows' line ends and its last in none, words are typed in the list's first item and Ctrl+S pressed, "
      'then the server is sent that line alone, with no line end of its own.',
      (tester) async {
        backend.setPageFile(
          PagesPage.id,
          1,
          MarkdownPage.file,
          utf8.encode(MarkdownPage.v1Lines.join('\r\n')),
        );
        await openInEdit(tester, backend, FakePageWeb());

        await typeInRead(tester, firstItemReads, yours, before: '.');
        await pressCtrl(tester, LogicalKeyboardKey.keyS);
        await letPageSettle(tester);

        expect(backend.markdownSaves.single.changes, [
          const MarkdownEdit(from: 5, to: 5, lines: [yourItem]),
        ]);
      },
    );

    testWidgets('when a word is typed in its paragraph and taken out again, '
        'then the head counts no change, and has no Save.', (tester) async {
      await openInEdit(tester, backend, FakePageWeb());

      await typeInRead(tester, paragraph, ' ok');
      final typed = inLiveHead(find.text('1 change')).evaluate().length;
      for (var letter = 0; letter < ' ok'.length; letter++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      }
      await letPageSettle(tester);

      expect(typed, 1);
      expect(inLiveHead(find.textContaining('change')), findsNothing);
      expect(inLiveHead(find.text('Save as v2')), findsNothing);
    });
  });

  group(
    "Given Design pages' Markdown page at v1, its list's first item changed in Edit,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = MarkdownPage.backend();
        web = FakePageWeb();
      });

      testWidgets('when the pointer rests on Save as v2, '
          'then its tip says Save what you wrote, naming Ctrl+S (L529).', (
        tester,
      ) async {
        await openInEdit(tester, backend, web);
        await changeFirstItem(tester);
        final save = inLiveHead(find.text('Save as v2'));

        await restOn(tester, save);

        expect(
          tipSays(save, 'Save what you wrote', keys: 'Ctrl+S'),
          findsOneWidget,
        );
      });

      testWidgets(
        'when Read is chosen, '
        'then the page still reads your words, and the head counts 1 change.',
        (tester) async {
          await openInEdit(tester, backend, web);
          await changeFirstItem(tester);

          await tester.tap(inLiveHead(find.text('Read')));
          await letPageSettle(tester);

          expect(find.byKey(PageField.caret), findsNothing);
          expect(readBlock(yourItemReads), findsOneWidget);
          expect(inLiveHead(find.text('1 change')), findsOneWidget);
        },
      );

      testWidgets('when 1 change is clicked in the head, '
          'then the page shows it in the item, in place of the caret (A758).', (
        tester,
      ) async {
        await openInEdit(tester, backend, web);
        await changeFirstItem(tester);

        await tester.tap(inLiveHead(find.text('1 change')));
        await letPageSettle(tester);

        expect(wordsMarked(tester, PageWord.came), yours);
        expect(find.byKey(PageField.caret), findsNothing);
      });

      testWidgets(
        'when 1 change is clicked in the head and then the page, '
        'then the caret stands where you typed last, and nothing is marked (A758).',
        (tester) async {
          await openInEdit(tester, backend, web);
          await changeFirstItem(tester);

          await tester.tap(inLiveHead(find.text('1 change')));
          await letPageSettle(tester);
          await tester.tapAt(tester.getCenter(readBlock('Decisions')));
          await letPageSettle(tester);

          expect(isCaretInRead(tester, yourItemReads), isTrue);
          expect(wordsMarked(tester, PageWord.came), isEmpty);
        },
      );

      testWidgets('when Read is chosen and 1 change clicked in the head, '
          'then Edit is raised, the page showing the change.', (tester) async {
        await openInEdit(tester, backend, web);
        await changeFirstItem(tester);

        await tester.tap(inLiveHead(find.text('Read')));
        await letPageSettle(tester);
        await tester.tap(inLiveHead(find.text('1 change')));
        await letPageSettle(tester);

        expect(
          tester
              .widget<Tabs<PageMode>>(inLiveHead(find.byType(Tabs<PageMode>)))
              .chosen,
          PageMode.edit,
        );
        expect(wordsMarked(tester, PageWord.came), yours);
      });

      testWidgets('when Save as v2 is pressed, '
          'then the server is sent the change to line 5 of v1.', (
        tester,
      ) async {
        await openInEdit(tester, backend, web);
        await changeFirstItem(tester);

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
          await changeFirstItem(tester);

          await tester.tap(inLiveHead(find.text('Save as v2')));
          await letPageSettle(tester);

          expect(changedOnRead(tester), yourItemReads);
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
        await changeFirstItem(tester);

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
          await changeFirstItem(tester);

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
          await changeFirstItem(tester);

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

      testWidgets('when Discard is pressed, '
          'then the item reads as v1 has it, and the head counts no change.', (
        tester,
      ) async {
        await openInEdit(tester, backend, web);
        await changeFirstItem(tester);

        await tester.tap(inLiveHead(find.text('Discard')));
        await letPageSettle(tester);

        expect(readBlock(firstItemReads), findsOneWidget);
        expect(inLiveHead(find.text('1 change')), findsNothing);
      });

      testWidgets('when its agent publishes v2, its paragraph written again, '
          'then the page still reads your words, over v1.', (tester) async {
        await openInEdit(tester, backend, web);
        await changeFirstItem(tester);

        publishV2(backend);
        await letPageSettle(tester);

        expect(readBlock(yourItemReads), findsOneWidget);
        expect(readBlock(paragraph), findsOneWidget);
        expect(inLiveHead(find.text('1 change')), findsOneWidget);
      });

      testWidgets(
        'when its agent publishes v2, its paragraph written again, and Discard is pressed, '
        'then the page reads as v2 has it.',
        (tester) async {
          await openInEdit(tester, backend, web);
          await changeFirstItem(tester);

          publishV2(backend);
          await letPageSettle(tester);
          await tester.tap(inLiveHead(find.text('Discard')));
          await letPageSettle(tester);

          expect(readBlock(paragraphV2), findsOneWidget);
          expect(readBlock(firstItemReads), findsOneWidget);
        },
      );

      testWidgets(
        'when Save as v2 is pressed and its answer comes once v2 has loaded beside the page, '
        'then v2 takes its place, reading your words, with nothing to save in it.',
        (tester) async {
          await openInEdit(tester, backend, web);
          await changeFirstItem(tester);
          final answer = Completer<void>();
          backend.saveAnswers = answer.future;

          await tester.tap(inLiveHead(find.text('Save as v2')));
          await letPageSettle(tester);
          answer.complete();
          await letPageSettle(tester);

          expect(readBlock(yourItemReads), findsOneWidget);
          expect(find.byKey(PageField.caret), findsNothing);
          expect(inLiveHead(find.text('1 change')), findsNothing);
        },
      );

      testWidgets(
        'when Save as v2 is pressed, its answer held, and Backspace pressed, '
        'then the page keeps every letter.',
        (tester) async {
          await openInEdit(tester, backend, web);
          await changeFirstItem(tester);
          backend.saveAnswers = Completer<void>().future;

          await tester.tap(inLiveHead(find.text('Save as v2')));
          await letPageSettle(tester);
          await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
          await letPageSettle(tester);

          // v2 waits beside it, reading the same.
          expect(readBlock(yourItemReads), findsOneWidget);
          expect(
            readBlock(yourItemReads.replaceFirst('you.', 'yo.')),
            findsNothing,
          );
        },
      );

      testWidgets('when Save as v2 is clicked twice, '
          'then the server is sent one save.', (tester) async {
        await openInEdit(tester, backend, web);
        await changeFirstItem(tester);
        backend.saveAnswers = Completer<void>().future;
        final save = tester.getCenter(inLiveHead(find.text('Save as v2')));

        await tester.tapAt(save);
        await tester.pump();
        await tester.tapAt(save);
        await letPageSettle(tester);

        expect(backend.markdownSaves, hasLength(1));
      });

      testWidgets(
        "when Search, Observações, Contagens, Triage, Retry fix, Cadernos and Home each open a page and Design pages opens again, "
        'then its page still reads your words, and the head counts 1 change.',
        (tester) async {
          await openInEdit(tester, backend, web);
          await changeFirstItem(tester);

          for (final chat in [
            ChatState.search,
            ChatState.observacoes,
            ChatState.contagens,
            ChatState.triage,
            ChatState.retryFix,
            ChatState.cadernos,
            ChatState.home,
          ]) {
            await showChat(tester, chat.id);
            await openPageIn(tester);
          }
          await showChat(tester, PagesPage.chat.id);
          await letPageSettle(tester);

          expect(readBlock(yourItemReads), findsOneWidget);
          expect(inLiveHead(find.text('1 change')), findsOneWidget);
        },
      );
    },
  );

  group(
    "Given Design pages' Markdown page at v1, its list's first item changed in Edit, which its agent changed since v1,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = MarkdownPage.backend()..refusesSaves = {(from: 5, to: 5)};
      });

      testWidgets('when Save as v2 is pressed, '
          'then the item keeps your words, the caret in it.', (tester) async {
        await openInEdit(tester, backend, FakePageWeb());
        await changeFirstItem(tester);

        await tester.tap(inLiveHead(find.text('Save as v2')));
        await letPageSettle(tester);

        expect(isCaretInRead(tester, yourItemReads), isTrue);
      });

      testWidgets('when Save as v2 is pressed, '
          'then the head says Design pages changed it since v1.', (
        tester,
      ) async {
        await openInEdit(tester, backend, FakePageWeb());
        await changeFirstItem(tester);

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
      await startWithPage(tester, MarkdownPage.backend(), FakePageWeb());
      await openPageExpanded(tester);
      await tester.tap(inLiveHead(find.text('Markdown')));
      await letPageSettle(tester);
      final page = drawnPage;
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
