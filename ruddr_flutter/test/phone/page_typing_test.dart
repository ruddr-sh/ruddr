import 'dart:async';

import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/markdown_edits.dart';
import 'package:ruddr_flutter/src/model/page_change.dart' show PageWord;
import 'package:ruddr_flutter/src/shell/page_field.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show NewNoteCard;

import '../support/diagrams.dart' show colourOfWords, diagramsIn, drawnDiagrams;
import '../support/images.dart' show fakeClipboard;
import '../support/keys.dart' show findTip;
import '../support/motion.dart';
import '../support/page_field.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneDrawing, raiseKeyboard;
import '../support/phone_typing.dart';
import '../support/read_page.dart';
import '../support/selection.dart' show heldMenu;
import '../support/semantics.dart';
import '../support/system.dart' show setReducedMotion;
import '../support/type_in_page.dart' show isCaretInRead;
import 'page_screen_test.dart' show goBack, pageBack;
import 'sideways_page_test.dart' show sideways;

// A Markdown page typed in on the phone (docs.md, *You type into the page*; design
// page 151; A762): its pen, its head while your changes wait, and the row over the
// keyboard. What a finger does in the page is page_fingers_test's.

const _tide = 'High water comes late today.';
const _page =
    '# Tides\n'
    '\n'
    '$_tide\n'
    '\n'
    '- Read the gauge\n'
    '- Sound the bar\n'
    '\n'
    '| Berth | Depth |\n'
    '|---|---|\n'
    '| Near | Deep |\n'
    '\n'
    '```dart\n'
    'final tide = 3;\n'
    '```\n';

/// Where the words of the page stand in the window.
List<Rect> _wordsOf(WidgetTester tester) => [
  for (final words in ['Tides', _tide, 'Read the gauge', 'final tide = 3;'])
    tester.getRect(textOfRead(words)),
];

/// How far [part] of the head has faded in, or is still there as it fades out.
double _fadeOf(WidgetTester tester, Finder part) => tester
    .widget<FadeTransition>(
      find
          .ancestor(
            of: inPhoneHead(part),
            matching: find.byType(FadeTransition),
          )
          .first,
    )
    .opacity
    .value;

/// The last berth of a page of them that's whole on the screen.
String _lowestBerth(WidgetTester tester) => [
  for (var n = 1; n <= 60; n++)
    if (readBlock(berth(n)) case final block
        when block.evaluate().isNotEmpty &&
            tester.getRect(block).bottom < phoneDrawing.height)
      berth(n),
].last;

/// Whether the row's key that says [label] can do something.
bool _acts(WidgetTester tester, String label) => tester
    .getSemantics(
      find.descendant(of: keysRow, matching: find.bySemanticsLabel(label)),
    )
    .getSemanticsData()
    .hasAction(SemanticsAction.tap);

void main() {
  readsSemantics();

  group('Given a Markdown page open on the phone,', () {
    testWidgets('when its pen is tapped, '
        'then no word moves, and no keyboard is asked for.', (tester) async {
      await readOnPhone(tester, _page);
      final stood = _wordsOf(tester);

      await tapInHead(tester, 'Edit');

      expect(_wordsOf(tester), stood);
      expect(tester.testTextInput.isVisible, isFalse);
    });

    testWidgets('when its pen is tapped, then the letter before "late", '
        'then the caret stands there, and the keyboard is asked for.', (
      tester,
    ) async {
      await readOnPhone(tester, _page);

      await writeWithPen(tester, _tide, before: 'late', keyboard: 0);

      expect(
        caretDrawn(tester).left,
        moreOrLessEquals(
          letterDrawn(tester, _tide, _tide.indexOf('late')).left,
          epsilon: 1,
        ),
      );
      expect(tester.testTextInput.isVisible, isTrue);
    });

    testWidgets('when its pen is tapped twice, '
        'then a finger on its words puts no caret there.', (tester) async {
      await readOnPhone(tester, _page);

      await tapInHead(tester, 'Edit');
      await tapInHead(tester, 'Edit');
      await touchOn(tester, beforeLetter(tester, _tide, 0));

      expect(find.byKey(PageField.caret), findsNothing);
    });

    testWidgets('when a finger is held on "late" in Edit, '
        'then the word is selected, and no note is begun.', (tester) async {
      fakeClipboard(tester);
      await readOnPhone(tester, _page);
      await tapInHead(tester, 'Edit');

      final finger = await holdOn(
        tester,
        letterDrawn(tester, _tide, _tide.indexOf('late') + 1).center,
      );
      await finger.up();
      await letPageSettle(tester);

      expect(find.text('Copy'), findsOneWidget);
      expect(find.byType(NewNoteCard), findsNothing);
    });
  });

  testWidgets('Given an HTML page open on the phone, '
      'when its head is read, '
      'then it has no pen.', (tester) async {
    await startPhoneWithPage(tester, PagesPage.backend(), FakePageWeb());
    await openPageIn(tester);

    final pen = inPhoneHead(find.bySemanticsLabel('Edit'));

    expect(pen, findsNothing);
  });

  group(
    'Given a page on the phone with " again" typed at the end of its words,',
    () {
      const reads = 'High water comes late today again.';
      late FakeBackend backend;

      Future<void> type(WidgetTester tester) async {
        backend = await readOnPhone(tester, _page);
        await writeWithPen(tester, _tide, before: '.');
        await SystemKeyboard(tester).type(' again');
        await letPageSettle(tester);
      }

      testWidgets('when its head is read, '
          'then it counts the change and saves it, its pen gone.', (
        tester,
      ) async {
        await type(tester);

        final (count, save, pen) = (
          inPhoneHead(find.text('1 change')),
          inPhoneHead(find.text('Save as v2')),
          inPhoneHead(find.bySemanticsLabel('Edit')),
        );

        expect(count, findsOneWidget);
        expect(save, findsOneWidget);
        expect(pen, findsNothing);
      });

      testWidgets('when Save is tapped, '
          'then the page is saved as you typed it, and its pen is back.', (
        tester,
      ) async {
        await type(tester);

        await tester.tap(inPhoneHead(find.text('Save as v2')));
        await letPageSettle(tester);

        expect(backend.markdownSaves.single.changes, const [
          MarkdownEdit(from: 3, to: 3, lines: [reads]),
        ]);
        expect(find.byKey(PageField.caret), findsNothing);
        expect(inPhoneHead(find.bySemanticsLabel('Edit')), findsOneWidget);
      });

      testWidgets('when Ctrl+S is pressed on a keyboard attached to it, '
          'then the page is saved as you typed it.', (tester) async {
        await type(tester);

        await pressCtrl(tester, LogicalKeyboardKey.keyS);
        await letPageSettle(tester);

        expect(backend.markdownSaves.single.changes, const [
          MarkdownEdit(from: 3, to: 3, lines: [reads]),
        ]);
      });

      testWidgets('when the count is tapped, '
          'then the page marks what came, the keyboard let go.', (
        tester,
      ) async {
        await type(tester);

        await tester.tap(inPhoneHead(find.text('1 change')));
        await letPageSettle(tester);

        expect(wordsMarked(tester, PageWord.came).trim(), 'again');
        expect(find.byKey(PageField.caret), findsNothing);
        expect(keysRow, findsNothing);
        expect(tester.testTextInput.isVisible, isFalse);
      });

      testWidgets('when the count is tapped twice, '
          'then nothing is marked, and the caret and its keyboard are back.', (
        tester,
      ) async {
        await type(tester);

        await tester.tap(inPhoneHead(find.text('1 change')));
        await letPageSettle(tester);
        await tester.tap(inPhoneHead(find.text('1 change')));
        await letPageSettle(tester);

        expect(wordsMarked(tester, PageWord.came), isEmpty);
        expect(isCaretInRead(tester, reads), isTrue);
        expect(tester.testTextInput.isVisible, isTrue);
      });

      testWidgets('when the count and then the page are tapped, '
          'then nothing is marked, and the caret and its keyboard are back.', (
        tester,
      ) async {
        await type(tester);

        await tester.tap(inPhoneHead(find.text('1 change')));
        await letPageSettle(tester);
        await touchOn(tester, tester.getCenter(readBlock('Tides')));
        await letPageSettle(tester);

        expect(wordsMarked(tester, PageWord.came), isEmpty);
        expect(find.byKey(PageField.caret), findsOneWidget);
        expect(tester.testTextInput.isVisible, isTrue);
      });

      testWidgets('when a finger is held on "late" and then ⋯ is tapped, '
          "then the word's menu goes as the sheet comes.", (tester) async {
        fakeClipboard(tester);
        await type(tester);
        final finger = await holdOn(
          tester,
          letterDrawn(tester, reads, reads.indexOf('late') + 1).center,
        );
        await finger.up();
        await letPageSettle(tester);
        final before = heldMenu.evaluate().length;

        await tapInHead(tester, 'More');

        expect((before, heldMenu.evaluate().length), (1, 0));
        expect(find.text('Discard…'), findsOneWidget);
      });

      testWidgets('when Discard is chosen in ⋯, '
          'then it asks first, the page as you typed it.', (tester) async {
        await type(tester);

        await tapInHead(tester, 'More');
        await tester.tap(find.text('Discard…'));
        await letPageSettle(tester);

        expect(find.text('Discard 1 change?'), findsOneWidget);
        expect(readBlock(reads), findsOneWidget);
      });

      testWidgets('when Discard is chosen in ⋯ and answered, '
          'then the page reads as v1 has it, its pen back.', (tester) async {
        await type(tester);

        await tapInHead(tester, 'More');
        await tester.tap(find.text('Discard…'));
        await letPageSettle(tester);
        await tester.tap(find.text('Discard'));
        await letPageSettle(tester);

        expect(readBlock(_tide), findsOneWidget);
        expect(inPhoneHead(find.bySemanticsLabel('Edit')), findsOneWidget);
      });

      testWidgets('when ‹ is tapped and the page is opened again, '
          'then it is there as you typed it, yours to type in.', (
        tester,
      ) async {
        await type(tester);

        await goBack(tester, pageBack);
        await openPageIn(tester);
        await touchOn(tester, beforeLetter(tester, reads, 0));

        expect(inPhoneHead(find.text('1 change')), findsOneWidget);
        expect(isCaretInRead(tester, reads), isTrue);
      });

      testWidgets('when Undo is tapped in the row over the keyboard, '
          "then the page reads as v1 has it, and stays yours to type in.", (
        tester,
      ) async {
        await type(tester);

        await tapKey(tester, 'Undo');

        expect(readBlock(_tide), findsOneWidget);
        expect(find.byKey(PageField.caret), findsOneWidget);
      });
    },
  );

  testWidgets('Given a page on the phone with "early" typed over its "late", '
      'when the count is tapped, '
      'then the page marks "late" as gone and "early" as come.', (
    tester,
  ) async {
    await readOnPhone(tester, _page);
    await writeWithPen(tester, _tide);
    await touchOn(
      tester,
      letterDrawn(tester, _tide, _tide.indexOf('late') + 1).center,
      times: 2,
    );
    await SystemKeyboard(tester).type('early');
    await letPageSettle(tester);

    await tester.tap(inPhoneHead(find.text('1 change')));
    await letPageSettle(tester);

    expect(wordsMarked(tester, PageWord.went).trim(), 'late');
    expect(wordsMarked(tester, PageWord.came).trim(), 'early');
  });

  group(
    'Given a page on the phone with " again" typed and, at once, " so" still being spelled after it,',
    () {
      Future<void> type(WidgetTester tester) async {
        await readOnPhone(tester, _page);
        await writeWithPen(tester, _tide, before: '.');
        final keyboard = SystemKeyboard(tester);
        await keyboard.type(' again');
        await keyboard.spell(' so');
      }

      testWidgets('when Undo is tapped, '
          'then what was being spelled goes alone.', (tester) async {
        await type(tester);

        await tapKey(tester, 'Undo');

        expect(readBlock('High water comes late today again.'), findsOneWidget);
      });

      testWidgets('when Undo and then Redo are tapped, '
          'then both words stand.', (tester) async {
        await type(tester);

        await tapKey(tester, 'Undo');
        await tapKey(tester, 'Redo');

        expect(
          readBlock('High water comes late today again so.'),
          findsOneWidget,
        );
      });

      testWidgets('when Undo is tapped twice and Redo twice, '
          'then both words stand.', (tester) async {
        await type(tester);

        await tapKey(tester, 'Undo');
        await tapKey(tester, 'Undo');
        await tapKey(tester, 'Redo');
        await tapKey(tester, 'Redo');

        expect(
          readBlock('High water comes late today again so.'),
          findsOneWidget,
        );
      });
    },
  );

  group(
    'Given a page on the phone with " again" typed, " so" a second after it, and its Save on its way,',
    () {
      const both = 'High water comes late today again so.';
      late Completer<void> answer;

      Future<void> save(WidgetTester tester) async {
        final backend = await readOnPhone(tester, _page);
        answer = Completer<void>();
        backend
          ..refusesSaves = {(from: 3, to: 3)}
          ..saveAnswers = answer.future;
        await writeWithPen(tester, _tide, before: '.');
        final keyboard = SystemKeyboard(tester);
        await keyboard.type(' again');
        await tester.pump(const Duration(seconds: 1));
        await keyboard.type(' so');
        await letPageSettle(tester);
        await tester.tap(inPhoneHead(find.text('Save as v2')));
        await letPageSettle(tester);
      }

      testWidgets('when Undo is tapped, '
          'then the page stands as it was, Undo faint.', (tester) async {
        await save(tester);

        await tapKey(tester, 'Undo');

        expect(readBlock(both), findsOneWidget);
        expect(_acts(tester, 'Undo'), isFalse);
      });

      testWidgets(
        'when Undo is tapped, the save is refused and Undo tapped again, '
        'then the last word alone goes.',
        (tester) async {
          await save(tester);

          await tapKey(tester, 'Undo');
          answer.complete();
          await letPageSettle(tester);
          await tapKey(tester, 'Undo');

          expect(
            readBlock('High water comes late today again.'),
            findsOneWidget,
          );
        },
      );
    },
  );

  group('Given a page on the phone with the caret at its start,', () {
    testWidgets('when a letter is typed, '
        'then halfway the count fades in as the pen fades out.', (
      tester,
    ) async {
      await readOnPhone(tester, _page);
      await writeWithPen(tester, 'Tides');

      await SystemKeyboard(tester).type('T');
      await tester.pump(midMotion);

      final isHalfway = inExclusiveRange(0, 1);
      expect(_fadeOf(tester, find.text('1 change')), isHalfway);
      expect(_fadeOf(tester, findTip('Edit')), isHalfway);
    });

    testWidgets('when a letter is typed with reduced motion, '
        'then the count stands in place of the pen at once.', (tester) async {
      setReducedMotion(tester);
      await readOnPhone(tester, _page);
      await writeWithPen(tester, 'Tides');

      await SystemKeyboard(tester).type('T');
      await tester.pump();

      expect(inPhoneHead(find.text('1 change')), findsOneWidget);
      expect(inPhoneHead(find.bySemanticsLabel('Edit')), findsNothing);
      expect(moving(tester), isFalse);
    });
  });

  group('Given a page typed in on the phone, longer than its screen,', () {
    testWidgets(
      'when the keyboard comes up under a caret low on the screen, '
      "then the caret's line stands over the row, and the row on the keyboard.",
      (tester) async {
        await readOnPhone(tester, berthsTo(60));
        final low = _lowestBerth(tester);

        await writeWithPen(tester, low);

        final row = tester.getRect(keysRow);
        expect(
          row.bottom,
          moreOrLessEquals(phoneDrawing.height - phoneKeyboard),
        );
        expect(caretDrawn(tester).bottom, lessThan(row.top));
      },
    );

    testWidgets('when the arrow at the end of the row is tapped, '
        'then the keyboard is let go.', (tester) async {
      await readOnPhone(tester, berthsTo(60));
      await writeWithPen(tester, berth(1));

      await tapKey(tester, 'Hide the keyboard');

      expect(tester.testTextInput.isVisible, isFalse);
      expect(keysRow, findsNothing);
    });

    testWidgets(
      'when the phone is on its side, a keyboard over most of its screen, '
      "then the caret's line is seen over the row.",
      (tester) async {
        await readOnPhone(tester, berthsTo(60), size: sideways);

        await writeWithPen(tester, berth(1), keyboard: 280);

        final page = tester.getRect(drawnPage);
        final caret = caretDrawn(tester);
        expect(caret.top, greaterThanOrEqualTo(0));
        expect(caret.top, greaterThanOrEqualTo(page.top));
        expect(caret.bottom, lessThanOrEqualTo(tester.getRect(keysRow).top));
      },
    );
  });

  group('Given a page of a list, a table and code typed in on the phone,', () {
    testWidgets('when In is tapped with the caret in the second item, '
        'then the item goes under the first.', (tester) async {
      final backend = await readOnPhone(tester, _page);
      await writeWithPen(tester, 'Sound the bar');

      await tapKey(tester, 'Move in');
      await tester.tap(inPhoneHead(find.text('Save as v2')));
      await letPageSettle(tester);

      expect(backend.markdownSaves.single.changes, const [
        MarkdownEdit(from: 6, to: 6, lines: ['  - Sound the bar']),
      ]);
    });

    testWidgets('when the caret is in the first item, '
        'then neither Out nor In can act.', (tester) async {
      await readOnPhone(tester, _page);

      await writeWithPen(tester, 'Read the gauge');

      expect(
        (_acts(tester, 'Move out'), _acts(tester, 'Move in')),
        (false, false),
      );
    });

    testWidgets('when the next cell is asked for in the table, '
        'then what is typed is saved there.', (tester) async {
      final backend = await readOnPhone(tester, _page);
      await writeWithPen(tester, 'Near');

      await tapKey(tester, 'Next cell');
      await SystemKeyboard(tester).type('Low');
      await letPageSettle(tester);
      await tester.tap(inPhoneHead(find.text('Save as v2')));
      await letPageSettle(tester);

      expect(backend.markdownSaves.single.changes, const [
        MarkdownEdit(from: 10, to: 10, lines: ['| Near | Low |']),
      ]);
    });

    testWidgets('when the caret is in the code, '
        'then neither Bold nor Italic can act.', (tester) async {
      await readOnPhone(tester, _page);

      await writeWithPen(tester, 'final tide = 3;');

      expect((_acts(tester, 'Bold'), _acts(tester, 'Italic')), (false, false));
    });

    testWidgets('when Bold is tapped with "late" selected by a finger, '
        'then the word is saved between its marks.', (tester) async {
      final backend = await readOnPhone(tester, _page);
      await writeWithPen(tester, _tide);
      await touchOn(
        tester,
        letterDrawn(tester, _tide, _tide.indexOf('late') + 1).center,
        times: 2,
      );

      await tapKey(tester, 'Bold');
      await tester.tap(inPhoneHead(find.text('Save as v2')));
      await letPageSettle(tester);

      expect(backend.markdownSaves.single.changes, const [
        MarkdownEdit(
          from: 3,
          to: 3,
          lines: ['High water comes **late** today.'],
        ),
      ]);
    });
  });

  group(
    'Given a Markdown page with a Mermaid drawing, in Edit on the phone,',
    () {
      const last = 'The bar is shallow.';

      Future<void> openLines(WidgetTester tester) async {
        await touchOn(tester, tester.getCenter(drawnDiagrams));
        await raiseKeyboard(tester, phoneKeyboard);
        await letPageSettle(tester);
        await touchOn(
          tester,
          tester.getCenter(
            find
                .descendant(of: drawnPage, matching: find.text('Edit'))
                .hitTestable(),
          ),
        );
        await letPageSettle(tester);
      }

      Future<void> edit(WidgetTester tester) async {
        await readOnPhone(
          tester,
          '$_tide\n\n```mermaid\nflowchart LR\n  tide --> bar\n```\n\n$last',
        );
        await tapInHead(tester, 'Edit');
      }

      testWidgets('when the drawing is touched, then Edit in its corner, '
          'then its lines stand in its place.', (tester) async {
        await edit(tester);

        await openLines(tester);

        expect(drawnDiagrams, findsNothing);
        expect(textOfRead('  tide --> bar'), findsOneWidget);
      });

      testWidgets(
        'when its lines are opened there, an arrow more is typed and the words under it are touched, '
        "then it's drawn again, with that arrow.",
        (tester) async {
          await edit(tester);

          await openLines(tester);
          await SystemKeyboard(tester).slide('flowchart LR'.length);
          await SystemKeyboard(tester).type('; bar-->sea');
          await touchOn(tester, beforeLetter(tester, last, 0));
          await letPageSettle(tester);

          expect(
            [
              for (final scene in diagramsIn(tester, drawnPage))
                colourOfWords(scene, 'sea'),
            ],
            [isNotNull],
          );
        },
      );
    },
  );
}
