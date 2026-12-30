import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/motion.dart';
import '../support/wide_blocks.dart' show answerOf, codeBlock, fenced, wideTree;
import '../widgets/quiet_scrollbar_test.dart' show thumbRect;
import 'copy_test.dart' show aMouse, pressCopy;
import 'formatted_bubble_test.dart' show linesOf, scrollerOf;
import 'selection_drag_test.dart'
    show desktop, openOnDesktop, pressMouseAt, threadScroll;
import 'team_lines_test.dart' show clipboardOf;

// A selection in a chat's thread leaves the thread where it is, however
// far up it's scrolled, and takes the words you press and drag over, at
// the thread's top as at its foot (A226): the window's zoom no longer
// takes a press under the thread's top for one above it. A tree wider than
// the thread, its lines whole, takes them so too wherever it's scrolled
// sideways, its last line's as its others', its bar in a lane under it
// (wide/p1 A).

/// Search's agent's answer that two parts are copied in, with a table of
/// them.
const tableAnswer =
    'Two parts are copied in, each under its own name:\n\n'
    '| Part | Copy of | What we changed |\n'
    '|---|---|---|\n'
    '| search_field_windows | 0.6.0 | the field keeps its hint while you '
    'type |\n'
    '| search_field_android | 1.1.3 | it builds with the newer build tools |';

/// Search's agent's answer of where the two parts lie, a tree drawn with
/// letters, wider than the thread.
final treeAnswer = <ThreadItem>[
  answerOf('This is where they lie:\n\n${fenced(wideTree)}'),
];

/// Search's agent's afternoon: forty answers a minute apart from 14:00,
/// each a step of the filters, its cap on a line of its own, the command
/// that tests it and a line after, but the seventh, at 14:06, the table's
/// ([tableAnswer]).
final afternoon = <ThreadItem>[
  for (var n = 0; n < 40; n++)
    AgentMessage(
      id: 'step-$n',
      at: DateTime(2026, 11, 6, 14, n),
      messageId: 'step-$n',
      text: n == 6
          ? tableAnswer
          : 'Filters step $n is in: the kind and the date stay under the '
                'field while you type.\n\n'
                'It still reads the old cap $n.\n\n'
                '```\nflutter test test/search/filters_${n}_test.dart\n```\n\n'
                'That keeps the field above the keyboard.',
    ),
];

/// Opens Search on [thread] on the desktop, its thread scrolled [up] px up
/// from its foot, and waits out what that moves.
Future<ScrollPosition> openScrolledUp(
  WidgetTester tester,
  List<ThreadItem> thread, {
  required double up,
}) async {
  await openOnDesktop(tester, thread);
  final scroll = threadScroll(tester);
  scroll.jumpTo(up);
  await settle(tester);
  return scroll;
}

/// Where the open chat's thread draws [words] begin, or [within] draws
/// them, a point into their first letter.
Offset startOfWords(String words, {Finder? within}) =>
    linesOf(words, within: within).first.centerLeft + const Offset(1, 0);

/// Where the open chat's thread draws [words] end, or [within] draws them,
/// a point short of their last letter's far edge.
Offset endOfWords(String words, {Finder? within}) =>
    linesOf(words, within: within).last.centerRight - const Offset(1, 0);

/// The answer of the open chat's thread whose words hold [words].
Finder answerHolding(String words) => find
    .ancestor(
      of: find.textContaining(words, findRichText: true),
      matching: find.byType(BubbleView),
    )
    .first;

/// Drags a mouse from [from] to [to] over four moves a frame apart, as a
/// hand does, lets go, and waits out what that moves.
Future<void> dragOver(WidgetTester tester, Offset from, Offset to) async {
  final mouse = await pressMouseAt(tester, from);
  for (var step = 1; step <= 4; step++) {
    await mouse.moveTo(Offset.lerp(from, to, step / 4)!);
    await tester.pump(frame);
  }
  await mouse.up();
  await settle(tester);
}

/// A frame's time.
const frame = Duration(milliseconds: 16);

/// The scroll of the wide block that holds [words], sideways.
ScrollPosition wideScroll(WidgetTester tester, String words) => tester
    .state<ScrollableState>(
      find
          .descendant(of: scrollerOf(words), matching: find.byType(Scrollable))
          .first,
    )
    .position;

void main() {
  group(
    'Given Search on the desktop, scrolled 3,485 px up its afternoon of forty answers, a table in the seventh,',
    () {
      testWidgets(
        "when you press at the end of step 5's cap line, just under the thread's top, hold it still, then drag to the line's start and copy, "
        "then the thread stands where it was, and the clipboard holds that line's words.",
        (tester) async {
          final scroll = await openScrolledUp(tester, afternoon, up: 3485);
          final before = scroll.pixels;
          final copied = clipboardOf(tester);

          final mouse = await pressMouseAt(
            tester,
            endOfWords('the old cap 5.'),
          );
          await tester.pump(midMotion);
          await tester.pump(midMotion);
          await mouse.moveTo(startOfWords('It still reads the old cap 5.'));
          await tester.pump(frame);
          await mouse.up();
          await settle(tester);
          await pressCopy(tester);

          expect(
            (thread: scroll.pixels, copied: copied.singleOrNull),
            (thread: before, copied: 'It still reads the old cap 5.'),
          );
        },
        variant: desktop,
      );

      testWidgets(
        "when you drag from the end of step 8's cap line, at the thread's foot, to the line's start and copy, "
        "then the thread stands where it was, and the clipboard holds that line's words.",
        (tester) async {
          final scroll = await openScrolledUp(tester, afternoon, up: 3485);
          final before = scroll.pixels;
          final copied = clipboardOf(tester);

          await dragOver(
            tester,
            endOfWords('the old cap 8.'),
            startOfWords('It still reads the old cap 8.'),
          );
          await pressCopy(tester);

          expect(
            (thread: scroll.pixels, copied: copied.singleOrNull),
            (thread: before, copied: 'It still reads the old cap 8.'),
          );
        },
        variant: desktop,
      );

      testWidgets(
        "when you drag across the first words of its table's first row's last cell and copy, "
        'then the thread stands where it was, and the clipboard holds those words.',
        (tester) async {
          final scroll = await openScrolledUp(tester, afternoon, up: 3485);
          final before = scroll.pixels;
          final copied = clipboardOf(tester);

          await dragOver(
            tester,
            startOfWords('the field keeps its hint'),
            startOfWords('hint while you type'),
          );
          await pressCopy(tester);

          expect(
            (thread: scroll.pixels, copied: copied.singleOrNull),
            (thread: before, copied: 'the field keeps its '),
          );
        },
        variant: desktop,
      );

      testWidgets(
        "when you drag from the start of step 8's first line to the start of step 7's last line, "
        'and take the thread back to its foot and copy, '
        "then the clipboard holds step 7's last line and step 8's time (row-wrappers map, Q4).",
        (tester) async {
          final scroll = await openScrolledUp(tester, afternoon, up: 3485);
          final copied = clipboardOf(tester);

          await dragOver(
            tester,
            startOfWords('Filters step 8 is in'),
            startOfWords(
              'That keeps the field above the keyboard.',
              within: answerHolding('Filters step 7 is in'),
            ),
          );
          scroll.jumpTo(0);
          await settle(tester);
          await pressCopy(tester);

          expect(copied, ['That keeps the field above the keyboard.\n14:08']);
        },
        variant: desktop,
      );

      testWidgets(
        'when you drag across the words in the middle of the line over its table and copy, '
        'then the thread stands where it was, and the clipboard holds those words.',
        (tester) async {
          final scroll = await openScrolledUp(tester, afternoon, up: 3485);
          final before = scroll.pixels;
          final copied = clipboardOf(tester);

          await dragOver(
            tester,
            startOfWords('parts are copied in'),
            startOfWords('copied in, each'),
          );
          await pressCopy(tester);

          expect(
            (thread: scroll.pixels, copied: copied.singleOrNull),
            (thread: before, copied: 'parts are '),
          );
        },
        variant: desktop,
      );

      testWidgets(
        "when you press on step 5's cap line and drag up past the thread's top, holding there, "
        'then the thread scrolls up.',
        (tester) async {
          final scroll = await openScrolledUp(tester, afternoon, up: 3485);
          final before = scroll.pixels;
          final top = tester.getRect(find.byType(ThreadView)).top;

          final mouse = await pressMouseAt(
            tester,
            startOfWords('It still reads the old cap 5.'),
          );
          await mouse.moveTo(
            Offset(startOfWords('It still reads the old cap 5.').dx, top - 20),
          );
          await tester.pump(midMotion);
          await tester.pump(midMotion);
          await mouse.up();
          await settle(tester);

          expect(scroll.pixels, greaterThan(before));
        },
        variant: desktop,
      );

      testWidgets(
        "when you double-click step 5's word cap and copy, "
        'then the thread stands where it was, and the clipboard holds that word.',
        (tester) async {
          final scroll = await openScrolledUp(tester, afternoon, up: 3485);
          final before = scroll.pixels;
          final copied = clipboardOf(tester);
          final cap = linesOf('cap 5.').first.centerLeft + const Offset(4, 0);

          final mouse = await aMouse(tester);
          await mouse.moveTo(cap);
          await tester.pump();
          await mouse.down(cap);
          await mouse.up();
          await tester.pump(frame);
          await mouse.down(cap);
          await mouse.up();
          await settle(tester);
          await pressCopy(tester);

          expect(
            (thread: scroll.pixels, copied: copied.singleOrNull),
            (thread: before, copied: 'cap'),
          );
        },
        variant: desktop,
      );

      testWidgets(
        "when you click before step 5's word old, press Shift+Right seven times and copy, "
        'then the thread stands where it was, and the clipboard holds old cap.',
        (tester) async {
          final scroll = await openScrolledUp(tester, afternoon, up: 3485);
          final before = scroll.pixels;
          final copied = clipboardOf(tester);

          final mouse = await pressMouseAt(tester, startOfWords('old cap 5.'));
          await mouse.up();
          await tester.pump(frame);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          for (var press = 0; press < 7; press++) {
            await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
          }
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await settle(tester);
          await pressCopy(tester);

          expect(
            (thread: scroll.pixels, copied: copied.singleOrNull),
            (thread: before, copied: 'old cap'),
          );
        },
        variant: desktop,
      );

      testWidgets(
        'when you select all and copy, '
        "then the thread stands where it was, and the clipboard holds step 5's cap line and step 8's among the rest.",
        (tester) async {
          final scroll = await openScrolledUp(tester, afternoon, up: 3485);
          final before = scroll.pixels;
          final copied = clipboardOf(tester);

          final mouse = await pressMouseAt(
            tester,
            startOfWords('It still reads the old cap 5.'),
          );
          await mouse.up();
          await tester.pump(frame);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          await settle(tester);
          await pressCopy(tester);

          expect(
            (
              thread: scroll.pixels,
              fifth: copied.single.contains('It still reads the old cap 5.'),
              eighth: copied.single.contains('It still reads the old cap 8.'),
            ),
            (thread: before, fifth: true, eighth: true),
          );
        },
        variant: desktop,
      );
    },
  );

  testWidgets(
    'Given Search on the desktop, its latest answer a tree drawn with letters wider than the thread, scrolled 300 px across, '
    'when you drag across words of its second line now in view and copy, '
    'then the clipboard holds those words.',
    (tester) async {
      await openOnDesktop(tester, treeAnswer);
      wideScroll(tester, 'the copy of 1.1.3').jumpTo(300);
      await settle(tester);
      final copied = clipboardOf(tester);

      await dragOver(
        tester,
        startOfWords('its clear button drawn'),
        startOfWords('drawn by us'),
      );
      await pressCopy(tester);

      expect(copied.singleOrNull, 'its clear button ');
    },
    variant: desktop,
  );

  group(
    'Given Search on the desktop, its latest answer a tree drawn with letters wider than the thread,',
    () {
      testWidgets(
        'when you drag across the words "the copy of" of its last line and copy, '
        'then the clipboard holds those words, and the tree stands where it was.',
        (tester) async {
          await openOnDesktop(tester, treeAnswer);
          final tree = wideScroll(tester, 'the copy of 1.1.3');
          final copied = clipboardOf(tester);

          await dragOver(
            tester,
            startOfWords('the copy of 1.1.3'),
            startOfWords('1.1.3'),
          );
          await pressCopy(tester);

          expect(
            (copied: copied.singleOrNull, tree: tree.pixels),
            (copied: 'the copy of ', tree: 0.0),
          );
        },
        variant: desktop,
      );

      testWidgets(
        "when you press on its sideways bar's thumb and drag it right, "
        'then the tree slides across.',
        (tester) async {
          await openOnDesktop(tester, treeAnswer);
          final tree = wideScroll(tester, 'the copy of 1.1.3');
          final mouse = await aMouse(tester);
          await mouse.moveTo(startOfWords('the copy of 1.1.3'));
          await tester.pump(midMotion);
          final thumb = thumbRect(tester, codeBlock('lib/src/search')).center;

          await mouse.moveTo(thumb);
          await tester.pump(midMotion);
          await mouse.down(thumb);
          for (var step = 1; step <= 4; step++) {
            await mouse.moveTo(thumb + Offset(15.0 * step, 0));
            await tester.pump(frame);
          }
          await mouse.up();
          await settle(tester);

          expect(tree.pixels, greaterThan(0));
        },
        variant: desktop,
      );
    },
  );
}
