import 'dart:math' as math;

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart' show ChatRow;
import 'package:ruddr_flutter/src/shell/draft_in_place.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show ReviewThreadCards;

import '../support/chat_menu.dart' show chatMenu, rightClick;
import '../support/code_read.dart' show wheelBy;
import '../support/drafts_in_place.dart';
import '../support/motion.dart' show settle;
import '../support/pages.dart';
import '../support/system.dart' show moveAppTo;
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/thread_cards.dart' show gitHubCardOfNote;
import 'review_note_in_sight_test.dart'
    show helpers, noteOnLine, reviewOfLines, standsOf;

// Your caret stays in the box you put it in, and the code goes only where the
// wheel takes it (A716; the owner, 2026-12-29: "When I scroll down past this
// point, the scroll accelerates automatically to [the next thread's card]"): an
// ask to put you in a box is answered once, though its thread's card is built
// again as the code scrolls back to it, and the caret coming back by itself
// moves nothing. The phone's: test/phone/caret_stays_test.dart.

/// Your note [id] on line [line] of [helpers], asking its agent for a comment
/// for GitHub, and the one it drafted, [draft].
List<PageEntry> _drafted(String id, int line, {required String draft}) => [
  PageEntry(
    kind: PageEntryKind.note,
    at: DateTime(2026, 11, 23, 11),
    id: id,
    note: id,
    words: '',
    path: '$helpers:$line',
    text: 'line$line',
    address: ReviewPage.second,
    asksDraft: true,
  ),
  PageEntry(
    kind: PageEntryKind.draft,
    at: DateTime(2026, 11, 23, 11, 2),
    id: draft,
    note: id,
    words: 'Keep these together.',
  ),
];

/// PR #212's review of [helpers], two hundred lines long, with a draft for
/// GitHub in n1's thread, on line 20, and in n3's, on line 150.
FakeBackend _twoDrafts() => ReviewPage.backend(
  view: ReviewPage.viewOf([
    ..._drafted('n1', 20, draft: 'n2'),
    ..._drafted('n3', 150, draft: 'n4'),
  ]),
  review: ReviewPage.reviewOf(
    source: ReviewSource.pr,
    url: PullReview.url,
    title: PullReview.title,
    github: PullReview.githubOf(threads: const []),
    files: [ReviewPage.addedLines(helpers, 200)],
  ),
);

Future<void> _open(WidgetTester tester) async {
  await startWithReview(tester, _twoDrafts());
  await openReviewOnFile(tester, 'helpers.dart');
}

/// Puts [line], and what stands under it, in the code's view, from the file's
/// head down.
Future<void> _bringIn(WidgetTester tester, String line) async {
  final scroll = codeScrollOf(tester);
  scroll.jumpTo(0);
  await letPageSettle(tester);
  bool shows() => codeLine(line).hitTestable().evaluate().isNotEmpty;
  for (var turn = 0; turn < 40 && !shows(); turn++) {
    await wheelBy(tester, reviewCode, 200);
  }
  expect(codeLine(line).hitTestable(), findsOneWidget);
}

/// Clicks Edit on [note]'s draft, in GitHub's card of its thread, which stands on
/// line [line].
Future<void> _edit(
  WidgetTester tester,
  String note, {
  required int line,
}) async {
  await _bringIn(tester, 'line${line + 2}');
  final edit = find
      .descendant(
        of: gitHubCardOfNote(note),
        matching: find.bySemanticsLabel('Edit'),
      )
      .hitTestable();
  expect(edit, findsOneWidget);
  await tester.tap(edit);
  await letPageSettle(tester);
}

/// Whether GitHub's card of [note]'s thread ends in the code's view, over the
/// pill.
bool _endsInSight(WidgetTester tester, String note) {
  final foot = tester.getRect(gitHubCardOfNote(note)).bottom;
  return foot > tester.getRect(reviewCode).top &&
      foot <= tester.getRect(reviewPill).top;
}

/// The note whose thread has your caret, in its draft's box or its own; null
/// for none.
String? _caretIn() {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context?.findAncestorWidgetOfExactType<EditableText>() == null) {
    return null;
  }
  return context!
      .findAncestorWidgetOfExactType<ReviewThreadCards>()
      ?.thread
      .note
      ?.id;
}

/// Whether the box [note]'s draft is edited in stands open in the code's view.
bool _editing(String note) =>
    draftFieldIn(gitHubCardOfNote(note)).evaluate().isNotEmpty;

/// Turns the wheel [times] over the code, [by] px down each, and gives how far
/// the code ended from where one of them took it, at the most.
Future<double> _wheels(WidgetTester tester, double by, int times) async {
  final scroll = codeScrollOf(tester);
  var strays = 0.0;
  for (var turn = 0; turn < times; turn++) {
    final to = (scroll.pixels + by).clamp(
      scroll.minScrollExtent,
      scroll.maxScrollExtent,
    );
    await wheelBy(tester, reviewCode, by);
    await letPageSettle(tester);
    strays = math.max(strays, (scroll.pixels - to).abs());
  }
  return strays;
}

/// Turns the wheel over the code until GitHub's card of [note]'s thread has just
/// gone over its view's top.
Future<void> _wheelPast(WidgetTester tester, String note) => wheelBy(
  tester,
  reviewCode,
  tester.getRect(gitHubCardOfNote(note)).bottom -
      tester.getRect(reviewCode).top +
      40,
);

/// Puts your caret in the empty box of [note]'s thread, on line [line], and
/// turns the wheel until its buttons, which fold as you leave it, stand half
/// under the pill: its foot over it without them. Gives how tall its card is
/// with them.
Future<double> _writeHalfUnderPill(
  WidgetTester tester,
  String note, {
  required int line,
}) async {
  await _bringIn(tester, 'line${line + 2}');
  final card = noteCardOf(note);
  final atRest = tester.getSize(card).height;
  await tester.tap(
    find.descendant(
      of: card,
      matching: find.text('Write a note for Design pages'),
    ),
  );
  // The card glides to its height once its buttons have opened in it.
  await letPageSettle(tester);
  await settle(tester);
  final open = tester.getSize(card).height;
  final foot = tester.getRect(reviewPill).top + (open - atRest) / 2;
  await wheelBy(tester, reviewCode, tester.getRect(card).bottom - foot);
  await letPageSettle(tester);
  return open;
}

/// The window goes behind another, and comes back in front, as Alt+Tab does.
Future<void> _altTab(WidgetTester tester) async {
  await moveAppTo(tester, AppLifecycleState.inactive);
  await letPageSettle(tester);
  await settle(tester);
  await moveAppTo(tester, AppLifecycleState.resumed);
  await letPageSettle(tester);
  await settle(tester);
}

const _onWindows = TargetPlatformVariant({TargetPlatform.windows});

void main() {
  readsSemantics();

  group(
    "Given a PR's file two hundred lines long, Edit clicked on the draft in the thread on line 150, then on the one in the thread on line 20, your caret in this one,",
    () {
      Future<void> given(WidgetTester tester) async {
        await _open(tester);
        await _edit(tester, 'n3', line: 150);
        await _edit(tester, 'n1', line: 20);
      }

      testWidgets(
        'when the wheel turns down until the thread on line 150 is in sight, '
        'then your caret is where you left it, and the code only as far as the wheel took it.',
        (tester) async {
          await given(tester);

          var strays = 0.0;
          for (var turns = 0; turns < 20 && !_editing('n3'); turns++) {
            strays = math.max(strays, await _wheels(tester, 200, 1));
          }

          expect(
            (caret: _caretIn(), next: _editing('n3'), strays: strays < 1),
            (caret: 'n1', next: true, strays: true),
          );
        },
      );

      testWidgets(
        'when the wheel turns down past both threads and up past both again, '
        'then your caret is where you left it, and the code only as far as the wheel took it.',
        (tester) async {
          await given(tester);

          final down = await _wheels(tester, 400, 12);
          final up = await _wheels(tester, -400, 12);

          expect(
            (caret: _caretIn(), its: _editing('n1'), strays: down + up < 1),
            (caret: 'n1', its: true, strays: true),
          );
        },
      );
    },
  );

  testWidgets(
    "Given a PR's file two hundred lines long, Edit clicked on the draft in the thread on line 20, then on the one in the thread on line 150, your caret in this one, "
    'when the wheel turns up past the thread on line 20, '
    'then your caret is where you left it, and the code only as far as the wheel took it.',
    (tester) async {
      await _open(tester);
      await _edit(tester, 'n1', line: 20);
      await _edit(tester, 'n3', line: 150);

      final strays = await _wheels(tester, -400, 12);

      expect(
        (caret: _caretIn(), other: _editing('n1'), strays: strays < 1),
        (caret: 'n3', other: true, strays: true),
      );
    },
  );

  testWidgets(
    'Given Edit clicked on the draft in the thread on line 20, and a click on line 10 after it, which leaves its box open, '
    'when the wheel turns down until it is out of sight and up to it again, '
    'then its box is open still, and your caret in none.',
    (tester) async {
      await _open(tester);
      await _edit(tester, 'n1', line: 20);
      await _bringIn(tester, 'line10');
      await tester.tap(codeLine('line10'));
      await letPageSettle(tester);

      final down = await _wheels(tester, 400, 6);
      final up = await _wheels(tester, -400, 6);

      expect(
        (caret: _caretIn(), its: _editing('n1'), strays: down + up < 1),
        (caret: null, its: true, strays: true),
      );
    },
    variant: _onWindows,
  );

  testWidgets('Given Edit clicked on the draft in the thread on line 20, '
      'when Cancel is clicked, then its Edit again, '
      'then its box is open again, over the pill, with your caret in it.', (
    tester,
  ) async {
    await _open(tester);
    await _edit(tester, 'n1', line: 20);

    await pressInDraft(
      tester,
      gitHubCardOfNote('n1'),
      DraftInPlace.cancelLabel,
    );
    await _edit(tester, 'n1', line: 20);

    expect(
      (
        caret: _caretIn(),
        overPill: standsOf(tester, gitHubCardOfNote('n1'), 'line20').overPill,
      ),
      (caret: 'n1', overPill: true),
    );
  });

  group(
    'Given Edit clicked on the draft in the thread on line 20, your caret in its box, on Windows,',
    () {
      Future<void> given(WidgetTester tester) async {
        await _open(tester);
        await _edit(tester, 'n1', line: 20);
      }

      testWidgets(
        'when the wheel turns down until it is just out of sight, and the window goes behind another and comes back, '
        'then your caret is in it again, and the code where the wheel left it.',
        (tester) async {
          await given(tester);
          await _wheelPast(tester, 'n1');
          final before = codeScrollOf(tester).pixels;

          await _altTab(tester);

          expect(
            (
              caret: _caretIn(),
              moved: (codeScrollOf(tester).pixels - before).abs() >= 1,
            ),
            (caret: 'n1', moved: false),
          );
        },
        variant: _onWindows,
      );

      testWidgets(
        'when the wheel turns down until it is far out of sight, the window goes behind another and comes back, and Why? is typed, '
        'then its box holds what you typed, back in sight over the pill.',
        (tester) async {
          await given(tester);
          await _wheels(tester, 400, 7);

          await _altTab(tester);
          tester.testTextInput.enterText('Why?');
          await letPageSettle(tester);

          expect(
            (
              caret: _caretIn(),
              holds: draftHolds(tester, gitHubCardOfNote('n1')),
              endsInSight: _endsInSight(tester, 'n1'),
            ),
            (caret: 'n1', holds: 'Why?', endsInSight: true),
          );
        },
        variant: _onWindows,
      );
    },
  );

  testWidgets(
    'Given the review beside its chat, on Windows, Edit clicked on the draft in the thread on line 20, your caret in its box, '
    "when the wheel turns down until it is just out of sight, a chat's menu is opened by a right-click and closed by Escape, "
    'then your caret is in it again, and the code where the wheel left it.',
    (tester) async {
      await startWithReview(tester, _twoDrafts());
      await openReviewDockedOnFile(tester, 'helpers.dart');
      await _edit(tester, 'n1', line: 20);
      await _wheelPast(tester, 'n1');
      final before = codeScrollOf(tester).pixels;

      await rightClick(tester, find.byType(ChatRow).first);
      await letPageSettle(tester);
      final menus = chatMenu.evaluate().length;
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await letPageSettle(tester);

      expect(
        (
          menus: (menus, chatMenu.evaluate().length),
          caret: _caretIn(),
          moved: (codeScrollOf(tester).pixels - before).abs() >= 1,
        ),
        (menus: (1, 0), caret: 'n1', moved: false),
      );
    },
    variant: _onWindows,
  );

  group(
    "Given your note on line 30 of a file sixty lines long, your caret in its thread's empty box, whose buttons stand half under the pill, on Windows,",
    () {
      Future<double> given(WidgetTester tester) async {
        await startWithReview(
          tester,
          reviewOfLines(60, notes: [noteOnLine(30)]),
        );
        await openReviewOnFile(tester, 'helpers.dart');
        return _writeHalfUnderPill(tester, 'n1', line: 30);
      }

      testWidgets(
        'when the window goes behind another, which folds them, and comes back, '
        'then they are open again, and the code where the wheel left it.',
        (tester) async {
          final open = await given(tester);
          final before = codeScrollOf(tester).pixels;

          await moveAppTo(tester, AppLifecycleState.inactive);
          await letPageSettle(tester);
          await settle(tester);
          final folded = tester.getSize(noteCardOf('n1')).height < open;
          await moveAppTo(tester, AppLifecycleState.resumed);
          await letPageSettle(tester);
          await settle(tester);

          expect(
            (
              folded: folded,
              open: tester.getSize(noteCardOf('n1')).height == open,
              moved: (codeScrollOf(tester).pixels - before).abs() >= 1,
            ),
            (folded: true, open: true, moved: false),
          );
        },
        variant: _onWindows,
      );

      testWidgets(
        'when the window goes behind another and comes back, and Why? is typed, '
        'then its card stands whole over the pill.',
        (tester) async {
          await given(tester);
          final before = standsOf(tester, noteCardOf('n1'), 'line30').overPill;

          await _altTab(tester);
          tester.testTextInput.enterText('Why?');
          await letPageSettle(tester);

          expect(
            (
              before: before,
              after: standsOf(tester, noteCardOf('n1'), 'line30').overPill,
            ),
            (before: false, after: true),
          );
        },
        variant: _onWindows,
      );
    },
  );
}
