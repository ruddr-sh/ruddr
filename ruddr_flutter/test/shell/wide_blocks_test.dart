import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/copy_button.dart';
import 'package:ruddr_flutter/src/shell/decision_text.dart'
    show CodeReference, DecisionTable;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PendingReply;
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadView;

import '../phone/page_screen_test.dart' show n4OnPhone;
import '../support/app.dart' show FakeFrame, showChat, turnWheel;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/diagrams.dart' show drawnDiagrams;
import '../support/fixtures.dart' show Projects;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone_decision.dart' show showPhoneDecision;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart'
    show cardOf, lineOf, startThreaded, tapThenSettle;
import '../support/wide_blocks.dart';
import '../widgets/quiet_scrollbar_test.dart' show thumbOf, thumbRect;
import 'copy_test.dart' show openFormattedOnPhone, pressCopy;
import 'formatted_bubble_test.dart' show linesOf, searchWith;
import 'page_docked_test.dart' show n4Row;
import 'page_margin_test.dart' show n4Card, webWith;
import 'selection_drag_test.dart' show desktop, openOnDesktop, threadScroll;
import 'selection_scroll_test.dart'
    show afternoon, dragOver, endOfWords, startOfWords;
import 'selection_threads_test.dart' show decisionThread, pageMargin;
import 'team_lines_test.dart' show clipboardOf;

// What's wider than its room (A773; wide/p1 A; scroll.md, *What's wider than
// its room*; design page 152), in each place a message's words stand: a line
// of code wraps, a table's columns share the room, a tree drawn with letters
// stays whole and scrolls with its bar under it, never on it, and all of it
// copies as it was written.

/// What changed in the first of the two parts, the longest words of the table.
const _changed =
    'the field keeps its hint while you type, its clear button stands at its '
    'end, and the hint fades as the first letter comes in';

/// The command's block and the tree's.
Finder get _command => codeBlock(wideCommand);
Finder get _tree => codeBlock('lib/src/search');

/// Where the first letter of [block]'s code stands.
Offset _startOf(WidgetTester tester, Finder block) =>
    rowsIn(tester, block).first.at.topLeft;

/// How a table with [part] in one cell and [changed] in another stands in
/// [within]: on how many lines the one, whether the other goes on in several,
/// all of them inside it, and how far the table scrolls.
({int part, bool goesOn, bool inside, double scrolls}) _tableIn(
  WidgetTester tester,
  Finder within, {
  required String part,
  required String changed,
}) {
  final lines = linesOf(changed, within: within);
  final room = windowRect(tester, within);
  return (
    part: linesOf(part, within: within).length,
    goesOn: lines.length > 1,
    inside: lines.every((line) => line.right <= room.right),
    scrolls: acrossOf(tester, wordsUnder(within, changed)).maxScrollExtent,
  );
}

/// How [block]'s bar stands: whether it shows whole, under what the block holds,
/// which ends at [foot], and inside the block.
({bool shows, bool under, bool inside}) _barIn(
  WidgetTester tester,
  Finder block, {
  required double foot,
}) {
  final bar = thumbRect(tester, block);
  return (
    shows: thumbOf(tester, block).shown == 1,
    under: bar.top >= foot,
    inside: bar.bottom <= windowRect(tester, block).bottom,
  );
}

/// P3 with [context] for its context, and [code], the lines the server read of
/// its code references.
FakeBackend _p3With(String context, {List<DecisionCode> code = const []}) =>
    DecisionsPage.backend(
      views: {
        DecisionsPage.p3.id: DecisionView(
          version: 1,
          blocks: [
            const DecisionBlock(id: 'q', text: 'Search: how do the parts run?'),
            DecisionBlock(id: 'ctx', text: context),
            const DecisionBlock(id: 'A', title: 'Together'),
            const DecisionBlock(id: 'B', title: 'One at a time'),
          ],
          code: code,
        ),
      },
    );

/// v1 with your note n4 on the page's first rule, and its agent's reply there,
/// [words].
AgentPageView _n4Answered(String words) => AgentPageView(
  page: PagesPage.id,
  version: 1,
  file: PagesPage.file,
  thread: [
    PagesPage.n4,
    PageEntry(
      kind: PageEntryKind.reply,
      id: 'n5',
      note: 'n4',
      at: DateTime(2026, 11, 6, 16),
      words: words,
    ),
  ],
);

void main() {
  readsSemantics();

  group(
    "Given Search on the desktop, its agent's answer a table of two parts, the command that runs their tests and a tree of where they lie, each wider than the thread,",
    () {
      late List<ThreadItem> thread;

      setUp(() => thread = [answerOf(partsWords)]);

      testWidgets(
        'when it opens, '
        'then the command goes on in rows inside its block, two letters in (wide/p1 A).',
        (tester) async {
          await openOnDesktop(tester, thread);

          expect(standsIn(tester, _command), (
            goesOn: true,
            inside: true,
            after: 2,
          ));
        },
        variant: desktop,
      );

      testWidgets(
        'when it opens, '
        "then the table's columns share the thread, a part's name on one line and what changed in it over several (wide/p1 A).",
        (tester) async {
          await openOnDesktop(tester, thread);

          expect(
            _tableIn(
              tester,
              find.byType(ThreadView),
              part: 'search_field_windows',
              changed: _changed,
            ),
            (part: 1, goesOn: true, inside: true, scrolls: 0.0),
          );
        },
        variant: desktop,
      );

      testWidgets(
        'when it opens, '
        'then the tree stands as it was drawn, a row for each line, wider than its block (wide/p1 A).',
        (tester) async {
          await openOnDesktop(tester, thread);

          expect(
            [for (final row in rowsIn(tester, _tree)) row.words].join('\n'),
            wideTree,
          );
          expect(acrossIn(tester, _tree).maxScrollExtent, greaterThan(0));
        },
        variant: desktop,
      );

      testWidgets(
        'when the pointer comes to rest on the tree, '
        'then its bar shows under its last line, inside its block, which stands as it stood (wide/p1 A).',
        (tester) async {
          await openOnDesktop(tester, thread);
          final before = windowRect(tester, _tree);

          await pointAt(tester, _tree);

          final block = windowRect(tester, _tree);
          final bar = thumbRect(tester, _tree);
          expect(
            (
              under: bar.top >= rowsIn(tester, _tree).last.at.bottom,
              inside: bar.bottom <= block.bottom,
              block: block,
            ),
            (under: true, inside: true, block: before),
          );
        },
        variant: desktop,
      );

      testWidgets(
        'when it opens, '
        'then the tree fades at its right alone, where it is cut (wide/p1 A).',
        (tester) async {
          await openOnDesktop(tester, thread);

          expect(fadesOf(tester, _tree), (left: false, right: true));
        },
        variant: desktop,
      );

      testWidgets(
        'when the wheel turns down over the tree with Shift held, to its end, '
        'then the tree fades at its left alone, where it is cut by then (wide/p1 A).',
        (tester) async {
          await openOnDesktop(tester, thread);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await turnWheel(
            tester,
            tester.getCenter(_tree),
            2 * acrossIn(tester, _tree).maxScrollExtent,
          );
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await settle(tester);

          expect(fadesOf(tester, _tree), (left: true, right: false));
        },
        variant: desktop,
      );

      testWidgets('when the pointer comes to rest on the command, '
          'then Wrap stands beside its Copy, pressed (wide/p1 A).', (
        tester,
      ) async {
        await openOnDesktop(tester, thread);

        await pointAt(tester, _command);

        final wrap = tester.widget<CopyButton>(wrapOf(_command));
        expect(
          (
            shown: wrap.shown,
            pressed: wrap.pressed,
            beside:
                windowRect(tester, wrapOf(_command)).left <
                windowRect(tester, codeCopyIn(_command)).left,
          ),
          (shown: true, pressed: true, beside: true),
        );
      }, variant: desktop);

      testWidgets(
        "when the pointer comes to rest on the command and Wrap is clicked, "
        'then the command stands on one row, and scrolls sideways (wide/p1 A).',
        (tester) async {
          await openOnDesktop(tester, thread);
          final mouse = await pointAt(tester, _command);

          await clickOn(tester, mouse, wrapOf(_command));

          expect(
            [for (final row in rowsIn(tester, _command)) row.words],
            [wideCommand],
          );
          expect(acrossIn(tester, _command).maxScrollExtent, greaterThan(0));
        },
        variant: desktop,
      );

      testWidgets(
        "when the pointer comes to rest on the command, and its Copy is clicked, "
        'then the clipboard holds the command as it was written, on one line (wide/p1 A).',
        (tester) async {
          await openOnDesktop(tester, thread);
          final copied = clipboardOf(tester);
          final mouse = await pointAt(tester, _command);

          await clickOn(tester, mouse, codeCopyIn(_command));

          expect(copied, [wideCommand]);
        },
        variant: desktop,
      );

      testWidgets(
        "when you drag from the command's start to its end and copy, "
        'then the clipboard holds the command as it was written, on one line (wide/p1 A).',
        (tester) async {
          await openOnDesktop(tester, thread);
          final copied = clipboardOf(tester);

          await dragOver(
            tester,
            startOfWords('flutter test test/search'),
            endOfWords('--concurrency=2'),
          );
          await pressCopy(tester);

          expect(copied, [wideCommand]);
        },
        variant: desktop,
      );

      testWidgets(
        "when the command's first word is clicked three times and copied, "
        'then the clipboard holds the command whole (wide/p1 A).',
        (tester) async {
          await openOnDesktop(tester, thread);
          final copied = clipboardOf(tester);
          final word = startOfWords('flutter test test/search');
          final mouse = await pointAt(tester, _command);
          await mouse.moveTo(word);
          await tester.pump();

          for (var click = 0; click < 3; click++) {
            await mouse.down(word);
            await mouse.up();
            await tester.pump(const Duration(milliseconds: 40));
          }
          await settle(tester);
          await pressCopy(tester);

          expect(copied, [wideCommand]);
        },
        variant: desktop,
      );
    },
  );

  group(
    "Given Search on the desktop, its agent's answer two commands each wider than the thread and one that fits,",
    () {
      late List<ThreadItem> thread;

      setUp(
        () => thread = [
          answerOf(
            'Run them:\n\n${fenced(wideCommand)}\n\n${fenced(wideFormat)}\n\n'
            '${fenced(shortCommand)}',
          ),
        ],
      );

      testWidgets(
        "when the pointer comes to rest on the first and its Wrap is clicked, "
        "then the first stands on one row, and the second's rows as they were (wide/p1 A).",
        (tester) async {
          await openOnDesktop(tester, thread);
          final second = rowsIn(tester, codeBlock(wideFormat)).length;
          final mouse = await pointAt(tester, _command);

          await clickOn(tester, mouse, wrapOf(_command));

          expect(
            (
              first: rowsIn(tester, _command).length,
              second: rowsIn(tester, codeBlock(wideFormat)).length,
            ),
            (first: 1, second: second),
          );
        },
        variant: desktop,
      );

      testWidgets('when the pointer comes to rest on the one that fits, '
          'then its Copy shows alone, no Wrap (wide/p1 A).', (tester) async {
        await openOnDesktop(tester, thread);
        final short = codeBlock(shortCommand);

        await pointAt(tester, short);

        expect(
          (
            copy: tester.widget<CopyButton>(codeCopyIn(short)).shown,
            wrap: wrapOf(short).evaluate().length,
          ),
          (copy: true, wrap: 0),
        );
      }, variant: desktop);
    },
  );

  group(
    "Given Search on the desktop, scrolled up its agent's afternoon to the answer with the command wider than the thread and the tree,",
    () {
      late List<ThreadItem> thread;

      setUp(
        () => thread = [
          ...afternoon.take(10),
          answerOf(partsWords),
          ...afternoon.skip(10).take(10),
        ],
      );

      Future<ScrollPosition> open(WidgetTester tester) async {
        await openOnDesktop(tester, thread);
        final scroll = threadScroll(tester);
        while (_command.evaluate().isEmpty ||
            _startOf(tester, _command).dy < 300) {
          scroll.jumpTo(scroll.pixels + 100);
          await tester.pump();
        }
        await settle(tester);
        return scroll;
      }

      testWidgets(
        'when Wrap on the command is clicked, '
        "then the command stands on one row, its first letter where it stood (wide/p1 A).",
        (tester) async {
          await open(tester);
          final before = _startOf(tester, _command);
          final mouse = await pointAt(tester, _command);

          await clickOn(tester, mouse, wrapOf(_command));

          expect(rowsIn(tester, _command), hasLength(1));
          expect(_startOf(tester, _command), offsetMoreOrLessEquals(before));
        },
        variant: desktop,
      );

      testWidgets(
        'when Wrap on the command is clicked, and clicked again, '
        "then the command goes on in rows again, its first letter where it stood (wide/p1 A).",
        (tester) async {
          await open(tester);
          final before = _startOf(tester, _command);
          final mouse = await pointAt(tester, _command);

          await clickOn(tester, mouse, wrapOf(_command));
          await clickOn(tester, mouse, wrapOf(_command));

          expect(standsIn(tester, _command).goesOn, isTrue);
          expect(_startOf(tester, _command), offsetMoreOrLessEquals(before));
        },
        variant: desktop,
      );

      testWidgets('when the wheel turns up over the tree, '
          'then the thread scrolls up, and the tree stands (wide/p1 A).', (
        tester,
      ) async {
        final scroll = await open(tester);
        final before = scroll.pixels;

        await turnWheel(tester, tester.getCenter(_tree), -120);
        await settle(tester);

        expect(
          (
            thread: scroll.pixels > before,
            tree: acrossIn(tester, _tree).pixels,
          ),
          (thread: true, tree: 0.0),
        );
      }, variant: desktop);

      testWidgets(
        'when the wheel turns down over the tree with Shift held, '
        'then the tree scrolls sideways, and the thread stands (wide/p1 A).',
        (tester) async {
          final scroll = await open(tester);
          final before = scroll.pixels;

          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await turnWheel(tester, tester.getCenter(_tree), 120);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await settle(tester);

          expect(
            (thread: scroll.pixels, tree: acrossIn(tester, _tree).pixels > 0),
            (thread: before, tree: true),
          );
        },
        variant: desktop,
      );
    },
  );

  testWidgets(
    "Given Search on the desktop, its agent's answer a table with a path of 150 letters in one cell, "
    'when it opens, '
    'then the table scrolls sideways, the path on one line (wide/p1 A).',
    (tester) async {
      await openOnDesktop(tester, [answerOf(pathTable)]);

      expect(
        (
          path: linesOf(longPath).length,
          scrolls:
              acrossOf(
                tester,
                wordsUnder(find.byType(ThreadView), longPath),
              ).maxScrollExtent >
              0,
        ),
        (path: 1, scrolls: true),
      );
    },
    variant: desktop,
  );

  testWidgets(
    "Given Search on the desktop, its agent's answer a table with a path of 150 letters in one cell, "
    'when the pointer comes to rest on the table, '
    'then it fades at its right alone, its own bar under its last row (wide/p1 A).',
    (tester) async {
      await openOnDesktop(tester, [answerOf(pathTable)]);
      final table = wideAround(wordsUnder(find.byType(ThreadView), longPath));

      await pointAt(tester, table);

      expect(
        (
          fades: fadesOf(tester, table),
          bar: _barIn(tester, table, foot: linesOf(longPath).last.bottom),
        ),
        (
          fades: (left: false, right: true),
          bar: (shows: true, under: true, inside: true),
        ),
      );
    },
    variant: desktop,
  );

  testWidgets(
    'Given P3 open in the side panel, its context a diagram wider than the panel, '
    'when the pointer comes to rest on the diagram, '
    'then it fades at its right alone, its own bar under it (wide/p1 A).',
    (tester) async {
      await showDecision(tester, _p3With(wideDiagram), DecisionsPage.p3.id);
      final drawn = inPanel(drawnDiagrams);
      final block = wideAround(drawn);

      await pointAt(tester, block);

      expect(
        (
          fades: fadesOf(tester, block),
          bar: _barIn(tester, block, foot: windowRect(tester, drawn).bottom),
        ),
        (
          fades: (left: false, right: true),
          bar: (shows: true, under: true, inside: true),
        ),
      );
    },
    variant: desktop,
  );

  testWidgets(
    'Given P3 open in the side panel, its context a table with a path of 150 letters in one cell, '
    'when the pointer comes to rest on the table, '
    'then it fades at its right alone, its own bar under its last row (wide/p1 A).',
    (tester) async {
      await showDecision(tester, _p3With(pathTable), DecisionsPage.p3.id);
      final words = inPanel(find.byType(DecisionTable));
      final table = wideAround(wordsUnder(words, longPath));

      await pointAt(tester, table);

      expect(
        (
          fades: fadesOf(tester, table),
          bar: _barIn(
            tester,
            table,
            foot: linesOf(longPath, within: words).last.bottom,
          ),
        ),
        (
          fades: (left: false, right: true),
          bar: (shows: true, under: true, inside: true),
        ),
      );
    },
    variant: desktop,
  );

  testWidgets(
    "Given Search on the phone, 412 wide, its agent's answer a quote holding the table of two parts, "
    'when it opens, '
    "then the table's columns share the quote, a part's name on one line and what changed in it over several (wide/p1 A).",
    (tester) async {
      await openFormattedOnPhone(
        tester,
        searchWith([answerOf('> ${partsTable.replaceAll('\n', '\n> ')}')]),
      );

      expect(
        _tableIn(
          tester,
          find.byType(ThreadView),
          part: 'search_field_windows',
          changed: _changed,
        ),
        (part: 1, goesOn: true, inside: true, scrolls: 0.0),
      );
    },
  );

  testWidgets(
    "Given Search on the phone, 412 wide, its agent's answer a quote holding a table with a path of 150 letters in one cell, "
    'when it opens and a finger drags the table to the left as far as it goes, '
    "then the path's end stands inside the thread (wide/p1 A).",
    (tester) async {
      final path = 'search_${'field_' * 24}';
      await openFormattedOnPhone(
        tester,
        searchWith([
          answerOf('> | Part | Where |\n> |---|---|\n> | Windows | $path |'),
        ]),
      );

      await tester.drag(
        wordsUnder(find.byType(ThreadView), 'Windows'),
        const Offset(-3000, 0),
      );
      await settle(tester);

      expect(
        linesOf(path).single.right,
        lessThanOrEqualTo(windowRect(tester, find.byType(ThreadView)).right),
      );
    },
  );

  testWidgets(
    "Given Search on the phone, 412 wide, its agent's answer a list with a table under its item, a path of 150 letters in one cell, "
    'when it opens and a finger drags the table to the left as far as it goes, '
    "then the path's end stands inside the thread (wide/p1 A).",
    (tester) async {
      final path = 'search_${'field_' * 24}';
      await openFormattedOnPhone(
        tester,
        searchWith([
          answerOf(
            '- Where they lie:\n\n'
            '  | Part | Where |\n  |---|---|\n  | Windows | $path |',
          ),
        ]),
      );

      await tester.drag(
        wordsUnder(find.byType(ThreadView), 'Windows'),
        const Offset(-3000, 0),
      );
      await settle(tester);

      expect(
        linesOf(path).single.right,
        lessThanOrEqualTo(windowRect(tester, find.byType(ThreadView)).right),
      );
    },
  );

  testWidgets(
    'Given Search on the desktop, your message the command that runs both tests, wider than your bubble can be, '
    'when it opens, '
    'then the command goes on in rows inside its block, two letters in (wide/p1 A).',
    (tester) async {
      await openOnDesktop(tester, [
        YourMessage(
          id: 'mine',
          at: DateTime(2026, 11, 6, 14),
          text: 'Run this:\n\n${fenced(wideCommand)}',
        ),
      ]);

      expect(standsIn(tester, _command), (
        goesOn: true,
        inside: true,
        after: 2,
      ));
    },
    variant: desktop,
  );

  group(
    "Given Search on the phone, 412 wide, its agent's answer a table of two parts, the command that runs their tests and a tree of where they lie, each wider than the thread,",
    () {
      late FakeBackend backend;

      setUp(() => backend = searchWith([answerOf(partsWords)]));

      testWidgets(
        'when it opens, '
        'then the command goes on in rows inside its block, two letters in (wide/p1 A).',
        (tester) async {
          await openFormattedOnPhone(tester, backend);

          expect(standsIn(tester, _command), (
            goesOn: true,
            inside: true,
            after: 2,
          ));
        },
      );

      testWidgets(
        'when it opens, '
        "then the table's columns share the thread, a part's name on one line and what changed in it over several (wide/p1 A).",
        (tester) async {
          await openFormattedOnPhone(tester, backend);

          expect(
            _tableIn(
              tester,
              find.byType(ThreadView),
              part: 'search_field_windows',
              changed: _changed,
            ),
            (part: 1, goesOn: true, inside: true, scrolls: 0.0),
          );
        },
      );

      testWidgets('when it opens and a finger drags the tree to the left, '
          'then the tree shows more of its lines (wide/p1 A).', (tester) async {
        await openFormattedOnPhone(tester, backend);

        await tester.drag(_tree, const Offset(-120, 0));
        await settle(tester);

        expect(acrossIn(tester, _tree).pixels, greaterThan(0));
      });

      testWidgets('when the message is tapped, and Wrap on the command, '
          'then the command stands on one row (wide/p1 A).', (tester) async {
        await openFormattedOnPhone(tester, backend);

        await tester.tap(find.text('Their tests run together:'));
        await settle(tester);
        await tester.tap(glyphOf(wrapOf(_command)));
        await settle(tester);

        expect(
          [for (final row in rowsIn(tester, _command)) row.words],
          [wideCommand],
        );
      });

      testWidgets(
        'when the message is tapped, and a finger lands 7 px left of Wrap on the command, '
        'then the command stands on one row (wide/p1 A).',
        (tester) async {
          await openFormattedOnPhone(tester, backend);

          await tester.tap(find.text('Their tests run together:'));
          await settle(tester);
          await tester.tapAt(
            windowRect(tester, wrapOf(_command)).centerLeft -
                const Offset(7, 0),
          );
          await settle(tester);

          expect(
            [for (final row in rowsIn(tester, _command)) row.words],
            [wideCommand],
          );
        },
      );
    },
  );

  testWidgets(
    "Given Design pages on the desktop, its thread A context with its agent's last reply the command that runs both tests, wider than its card, "
    'when its card opens, '
    'then the command goes on in rows inside its block, two letters in (wide/p1 A).',
    (tester) async {
      await startThreaded(
        tester,
        FakeBackend(
          chats: [Threaded.chat],
          projects: Projects.all,
          threads: {Threaded.chat.id: Threaded.items},
          chatThreads: {Threaded.chat.id: Threaded.threads},
          threadItems: {
            ...Threaded.threadItems,
            Threaded.context.id: [
              ...Threaded.threadItems[Threaded.context.id]!,
              AgentMessage(
                id: 'thread:1:m3',
                at: Threaded.at(15, 22),
                text: 'Run them:\n\n${fenced(wideCommand)}',
              ),
            ],
          },
        ),
      );

      await tapThenSettle(tester, lineOf(Threaded.context));

      expect(
        standsIn(
          tester,
          codeBlock(wideCommand, within: cardOf(Threaded.context)),
        ),
        (goesOn: true, inside: true, after: 2),
      );
    },
  );

  testWidgets(
    "Given v1 given the window on the desktop, your note n4's thread holding its agent's reply of the command that runs both tests, wider than its card, "
    'when its card is clicked open, '
    'then the command goes on in rows inside its block, two letters in (wide/p1 A).',
    (tester) async {
      await startWithPage(
        tester,
        PagesPage.backend(
          row: PagesPage.page.copyWith(seenVersion: 1),
          view: _n4Answered('Run them:\n\n${fenced(wideCommand)}'),
        ),
        webWith(),
        frame: FakeFrame(),
      );
      await openPageExpanded(tester);
      await openThreads(tester);

      await tester.tap(n4Card);
      await letPageSettle(tester);

      expect(standsIn(tester, codeBlock(wideCommand, within: pageMargin)), (
        goesOn: true,
        inside: true,
        after: 2,
      ));
    },
  );

  testWidgets(
    "Given v1 open on the phone, 412 wide, your note n4's thread holding its agent's reply of the table of two parts, wider than its sheet, "
    "when n4's row is tapped open in its sheet, "
    "then the table's columns share the sheet, a part's name on one line and what changed in it over several (wide/p1 A).",
    (tester) async {
      await startPhoneWithPage(
        tester,
        PagesPage.backend(
          row: PagesPage.page.copyWith(seenVersion: 1),
          view: _n4Answered(partsTable),
        ),
        webWith(n4: n4OnPhone),
      );
      await showChat(tester, PagesPage.chat.id);
      await tester.tap(find.text('Open page'));
      await letPageSettle(tester);
      await openThreads(tester);

      await tester.tap(n4Row);
      await letPageSettle(tester);

      expect(
        _tableIn(
          tester,
          theSheet,
          part: 'search_field_windows',
          changed: _changed,
        ),
        (part: 1, goesOn: true, inside: true, scrolls: 0.0),
      );
    },
  );

  group(
    'Given P3 open in the side panel, its context a table of two parts wider than the panel, and a reference to one line of a file wider than it too,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = _p3With(
          '$partsTable\n\n[[tool/run.md:7]]',
          code: const [
            DecisionCode(
              block: 'ctx',
              reference: 'tool/run.md:7',
              firstLine: 7,
              lines: [wideCommand],
            ),
          ],
        ),
      );

      testWidgets(
        'when it shows, '
        "then the table's columns share the panel, a part's name on one line and what changed in it over several (wide/p1 A).",
        (tester) async {
          await showDecision(tester, backend, DecisionsPage.p3.id);

          expect(
            _tableIn(
              tester,
              inPanel(find.byType(DecisionTable)),
              part: 'search_field_windows',
              changed: _changed,
            ),
            (part: 1, goesOn: true, inside: true, scrolls: 0.0),
          );
        },
      );

      testWidgets(
        'when it shows, '
        "then the reference's line goes on in rows inside its box, two letters in (wide/p1 A).",
        (tester) async {
          await showDecision(tester, backend, DecisionsPage.p3.id);

          expect(standsIn(tester, inPanel(_command)), (
            goesOn: true,
            inside: true,
            after: 2,
          ));
        },
      );

      testWidgets("when you drag across the reference's line and copy, "
          'then the clipboard holds the line without its number (wide/p1 A).', (
        tester,
      ) async {
        await showDecision(
          tester,
          backend,
          DecisionsPage.p3.id,
          frame: FakeFrame(),
        );
        final copied = clipboardOf(tester);
        final reference = inPanel(find.byType(CodeReference));

        await dragOver(
          tester,
          startOfWords('flutter test test/search', within: reference),
          endOfWords('--concurrency=2', within: reference),
        );
        await pressCopy(tester);

        expect(copied, [wideCommand]);
      }, variant: desktop);
    },
  );

  testWidgets(
    "Given P8 open in the side panel, its last reply the command that runs both tests, wider than the panel, "
    'when it shows, '
    'then the command goes on in rows inside its block, two letters in (wide/p1 A).',
    (tester) async {
      await showDecision(
        tester,
        DecisionsPage.backend(
          views: {
            DecisionsPage.p8.id: DecisionsPage.p8Thread.copyWith(
              thread: [
                ...DecisionsPage.p8Thread.thread,
                DecisionEntry(
                  kind: DecisionEntryKind.reply,
                  id: 'r1',
                  at: DateTime(2026, 11, 6, 16),
                  text: 'Run them:\n\n${fenced(wideCommand)}',
                ),
              ],
            ),
          },
        ),
        DecisionsPage.p8.id,
      );

      expect(standsIn(tester, codeBlock(wideCommand, within: decisionThread)), (
        goesOn: true,
        inside: true,
        after: 2,
      ));
    },
  );

  testWidgets(
    "Given P3 on the phone, 412 wide, its context the command that runs both tests, wider than the screen, "
    'when it opens, '
    'then the command goes on in rows inside its block, two letters in (wide/p1 A).',
    (tester) async {
      await showPhoneDecision(
        tester,
        _p3With('Run them:\n\n${fenced(wideCommand)}'),
        DecisionsPage.p3.id,
      );

      expect(standsIn(tester, _command), (
        goesOn: true,
        inside: true,
        after: 2,
      ));
    },
  );

  group(
    "Given PR #212's review given the window, a comment drafted on the picker's lines 42 to 43, its suggestion adding a comment to the first that makes it wider than its card,",
    () {
      late FakeBackend backend;

      setUp(() => backend = commentDrafted(suggestedWords));

      Finder draft() => inReviewCode(find.byType(PendingReply));

      testWidgets(
        'when it opens on the picker, '
        'then the line goes on in rows, the comment it adds marked and nothing else (wide/p1 A).',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');

          final lines = suggestedIn(tester, draft());
          expect(
            [
              for (final (:added, :rows, marked: _) in lines)
                '${added ? '+' : '-'}${rows.join(' ')}',
            ],
            [
              '-if (model == state) return;',
              '-state = model;',
              '+${suggestedReturn.trim()}',
              '+state = model;',
            ],
          );
          expect(lines[2].rows, hasLength(greaterThan(1)));
          expect(
            [for (final line in lines) line.marked],
            [
              '',
              '',
              '// a second pick of the same model writes nothing, and wakes no other window',
              '',
            ],
          );
        },
      );

      testWidgets(
        'when it opens on the picker, '
        "then the line's rows stand at its own indent, its sign on the first alone (wide/p1 A).",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');

          final line = suggestedLine(draft(), suggestedReturn);
          final rows = rowsIn(tester, line);
          final sign = windowRect(
            tester,
            find.descendant(of: line, matching: find.text('+')),
          );
          expect(
            (
              after: {
                for (final row in rows.skip(1)) lettersIn(row, rows[0]),
              }.single,
              sign:
                  sign.center.dy > rows[0].at.top &&
                  sign.center.dy < rows[0].at.bottom,
            ),
            (after: 4, sign: true),
          );
        },
      );

      testWidgets(
        'when you drag over the suggestion and copy, '
        'then the clipboard holds its lines as they were written, without their signs (wide/p1 A).',
        (tester) async {
          await startWithReview(tester, backend, frame: FakeFrame());
          await openReviewOnFile(tester, 'picker.dart');
          final copied = clipboardOf(tester);
          final first = rowsIn(
            tester,
            suggestedLine(draft(), suggestedReturn),
          ).first;
          final last = rowsIn(
            tester,
            suggestedLine(draft(), '    state = model;', added: true),
          ).last;

          await dragOver(
            tester,
            first.at.centerLeft + const Offset(1, 0),
            last.at.centerRight - const Offset(1, 0),
          );
          await pressCopy(tester);

          expect(copied, ['$suggestedReturn\n    state = model;']);
        },
        variant: desktop,
      );
    },
  );

  testWidgets(
    "Given PR #212's review open on the phone, 412 wide, a comment drafted on the picker's lines 42 to 43, its suggestion adding a comment to the first that makes it wider than its sheet, "
    "when its list's Threads and the note's row are tapped, "
    "then the line's rows stand inside the sheet at its own indent, its sign on the first alone (wide/p1 A).",
    (tester) async {
      await openReviewOnPhone(tester, commentDrafted(suggestedWords));

      await tester.tap(threadsKey);
      await letPageSettle(tester);
      await tester.tap(
        inReviewList(
          find.textContaining('Return before keeping it?', findRichText: true),
        ),
      );
      await letPageSettle(tester);

      final draft = inReviewSheet(find.byType(PendingReply));
      final line = suggestedLine(draft, suggestedReturn);
      final rows = rowsIn(tester, line);
      final sign = windowRect(
        tester,
        find.descendant(of: line, matching: find.text('+')),
      );
      expect(
        (
          line: standsIn(tester, line),
          signOnFirst:
              sign.center.dy > rows.first.at.top &&
              sign.center.dy < rows.first.at.bottom,
        ),
        (line: (goesOn: true, inside: true, after: 4), signOnFirst: true),
      );
    },
  );
}
