import 'dart:async';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/code_blame.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/hover_rest.dart';

import '../support/code_cursor.dart';
import '../support/files_fixtures.dart';
import '../support/motion.dart';
import '../support/nested_code.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/work_fixtures.dart' show CodeWork;
import 'files_cursor_test.dart' show showNestedFile;
import 'need_card_test.dart' show designPagesRow, inCard, needOf;
import 'review_language_test.dart' show line12, line42, modelAt, openPicker;
import 'review_popups_test.dart' show modelSaid, pastTheEndOf, pickerBackend;

// What a hover opens shows only once the pointer rests on its element, by
// one rule everywhere (A259; the owner, 2026-12-07: "Hover is showing too
// fast, everywhere. It makes a passing mouse sometimes show unexpected
// content"): the pointer stays within HoverRest.slop of where its wait
// began for Motion.hoverDelay, each move past that beginning the wait
// again, so that a pointer passing over opens nothing; and moving into what
// opened keeps it. A chat row's card of what waits, a review's blame and a
// code name's definition alike.

/// A mouse brought onto [at] from nowhere.
Future<TestGesture> mouseAt(WidgetTester tester, Offset at) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(at);
  return mouse;
}

/// The clicks' mouse, there since their first click, moved onto [at].
Future<TestGesture> clicksMouseTo(WidgetTester tester, Offset at) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.moveTo(at);
  return mouse;
}

/// Moves [mouse] [moves] times, [every] apart, between [by] left and [by]
/// right of [around], as a hand does on its way or as it trembles.
Future<void> moveAbout(
  WidgetTester tester,
  TestGesture mouse,
  Offset around, {
  required double by,
  required Duration every,
  required int moves,
}) async {
  for (var move = 0; move < moves; move++) {
    await mouse.moveTo(around.translate(move.isEven ? by : -by, 0));
    await tester.pump(every);
  }
}

/// The chat of the row right under the one whose first line reads [line].
ChatId chatUnder(WidgetTester tester, String line) {
  final above = tester.getRect(needOf(line));
  final under =
      [
          for (final element in find.byType(ChatRow).evaluate())
            (
              chat: (element.widget as ChatRow).chat.id,
              top: (element.renderObject! as RenderBox)
                  .localToGlobal(Offset.zero)
                  .dy,
            ),
        ].where((row) => row.top >= above.bottom - 1).toList()
        ..sort((a, b) => a.top.compareTo(b.top));
  return under.first.chat;
}

/// The chat row of [chat].
Finder rowOf(ChatId chat) => find.byWidgetPredicate(
  (widget) => widget is ChatRow && widget.chat.id == chat,
);

void main() {
  group(
    "Given Design pages waiting on you with P8 and the decisions page's P9 and P10, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
          view: PagesPage.v2,
          questions: [PagesPage.p10, PagesPage.p9],
        ),
      );

      testWidgets(
        'when the mouse moves across its row for longer than the wait, 20 px a move every 100 ms, '
        'and then onto the row under it and clicks there, '
        "then no card showed Design pages on the way, and the click opens that row's chat.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          final under = chatUnder(tester, designPagesRow);
          final mouse = await mouseAt(
            tester,
            tester.getCenter(needOf(designPagesRow)),
          );

          await moveAbout(
            tester,
            mouse,
            tester.getCenter(needOf(designPagesRow)),
            by: 10,
            every: const Duration(milliseconds: 100),
            moves: Motion.hoverDelay.inMilliseconds ~/ 100 + 3,
          );
          final carded = inCard(find.text('Design pages')).evaluate().length;
          await mouse.moveTo(tester.getCenter(rowOf(under)));
          await tester.pump();
          await tester.tapAt(tester.getCenter(rowOf(under)));
          await settle(tester);

          final container = ProviderScope.containerOf(
            tester.element(find.byType(ChatRow).first),
          );
          expect(
            (card: carded, open: container.read(openChatIdProvider)),
            (card: 0, open: under),
          );
        },
      );

      testWidgets(
        'when the mouse rests on its row for the wait, trembling 3 px a move every 100 ms, '
        'then a card beside it says Design pages.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          final mouse = await mouseAt(
            tester,
            tester.getCenter(needOf(designPagesRow)),
          );

          await moveAbout(
            tester,
            mouse,
            tester.getCenter(needOf(designPagesRow)),
            by: 1.5,
            every: const Duration(milliseconds: 100),
            moves: Motion.hoverDelay.inMilliseconds ~/ 100 + 1,
          );
          await settle(tester);

          expect(inCard(find.text('Design pages')), findsOneWidget);
        },
      );
    },
  );

  group(
    "Given kestrel's Files with the nested picker open, git blaming it, the cursor on line 3,",
    () {
      testWidgets(
        "when the pointer moves along line 3's blame for longer than the wait, 16 px a move every 100 ms, "
        'then no card shows.',
        (tester) async {
          await showNestedFile(
            tester,
            NestedCode.filesBackend(blame: NestedCode.blameAt(CodeWork.now)),
          );
          await clickWord(tester, filesCode, NestedCode.line(3), 'picked');
          final mouse = await clicksMouseTo(
            tester,
            tester.getCenter(blameEndIn(filesCode)),
          );

          await moveAbout(
            tester,
            mouse,
            tester.getCenter(blameEndIn(filesCode)),
            by: 8,
            every: const Duration(milliseconds: 100),
            moves: Motion.hoverDelay.inMilliseconds ~/ 100 + 3,
          );
          await letPageSettle(tester);

          expect(find.byType(CodeBlameCard), findsNothing);
        },
      );

      testWidgets("when the pointer rests on line 3's blame for the wait, "
          'then its card shows.', (tester) async {
        await showNestedFile(
          tester,
          NestedCode.filesBackend(blame: NestedCode.blameAt(CodeWork.now)),
        );
        await clickWord(tester, filesCode, NestedCode.line(3), 'picked');
        await clicksMouseTo(tester, tester.getCenter(blameEndIn(filesCode)));

        await tester.pump(Motion.hoverDelay);
        await letPageSettle(tester);

        expect(find.byType(CodeBlameCard), findsOneWidget);
      });

      testWidgets(
        "when the pointer rests on line 3's blame for less than the wait, and leaves, "
        'then no card shows.',
        (tester) async {
          await showNestedFile(
            tester,
            NestedCode.filesBackend(blame: NestedCode.blameAt(CodeWork.now)),
          );
          await clickWord(tester, filesCode, NestedCode.line(3), 'picked');
          final mouse = await clicksMouseTo(
            tester,
            tester.getCenter(blameEndIn(filesCode)),
          );

          await tester.pump(Motion.hoverDelay ~/ 2);
          await mouse.moveTo(Offset.zero);
          await tester.pump(Motion.hoverDelay);
          await letPageSettle(tester);

          expect(find.byType(CodeBlameCard), findsNothing);
        },
      );

      testWidgets(
        "when the pointer rests on line 3's blame until its card shows, and moves into the card, "
        'then after the wait for leaving the card stays.',
        (tester) async {
          await showNestedFile(
            tester,
            NestedCode.filesBackend(blame: NestedCode.blameAt(CodeWork.now)),
          );
          await clickWord(tester, filesCode, NestedCode.line(3), 'picked');
          final mouse = await clicksMouseTo(
            tester,
            tester.getCenter(blameEndIn(filesCode)),
          );
          await tester.pump(Motion.hoverDelay);
          await letPageSettle(tester);

          await mouse.moveTo(tester.getCenter(find.byType(CodeBlameCard)));
          await tester.pump(HoverRest.leaveAfter * 2);
          await letPageSettle(tester);

          expect(find.byType(CodeBlameCard), findsOneWidget);
        },
      );
    },
  );

  group(
    'Given the review given the window, the picker picked, its code read by its language, which says of model on line 42 what it is,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = pickerBackend(
          hovers: {...ReviewPage.hovers, modelAt: modelSaid},
        ),
      );

      testWidgets(
        'when the pointer moves along model for longer than the wait, 16 px a move every 100 ms, '
        'then no tip shows.',
        (tester) async {
          await openPicker(tester, backend);
          final model = wordIn(tester, codeTextOf(line42), 'model');
          final mouse = await mouseAt(tester, model);

          await moveAbout(
            tester,
            mouse,
            model,
            by: 8,
            every: const Duration(milliseconds: 100),
            moves: Motion.hoverDelay.inMilliseconds ~/ 100 + 3,
          );
          await letPageSettle(tester);

          expect(theHover, findsNothing);
        },
      );

      testWidgets(
        'when the pointer rests on model for the wait, trembling 3 px a move every 100 ms, '
        'then its tip shows.',
        (tester) async {
          await openPicker(tester, backend);
          final model = wordIn(tester, codeTextOf(line42), 'model');
          final mouse = await mouseAt(tester, model);

          await moveAbout(
            tester,
            mouse,
            model,
            by: 1.5,
            every: const Duration(milliseconds: 100),
            moves: Motion.hoverDelay.inMilliseconds ~/ 100 + 1,
          );
          await letPageSettle(tester);

          expect(theHover, findsOneWidget);
        },
      );

      testWidgets('when the pointer rests on model until its tip shows, '
          'and then moves on over blank code, 1 px a move every 50 ms, for the wait for leaving and the fold, '
          'then its tip is gone.', (tester) async {
        await openPicker(tester, backend);
        final mouse = await mouseAt(
          tester,
          wordIn(tester, codeTextOf(line42), 'model'),
        );
        await tester.pump(Motion.hoverDelay);
        await letPageSettle(tester);

        final blank = pastTheEndOf(tester, line42);
        final moves = (HoverRest.leaveAfter + motionLimit).inMilliseconds ~/ 50;
        for (var move = 0; move <= moves; move++) {
          await mouse.moveTo(blank.translate(move.toDouble(), 0));
          await tester.pump(const Duration(milliseconds: 50));
        }

        expect(theHover, findsNothing);
      });

      testWidgets(
        'when the pointer rests on model until its tip shows, and moves into the tip, '
        'then after the wait for leaving the tip stays.',
        (tester) async {
          await openPicker(tester, backend);
          final mouse = await mouseAt(
            tester,
            wordIn(tester, codeTextOf(line42), 'model'),
          );
          await tester.pump(Motion.hoverDelay);
          await letPageSettle(tester);

          await mouse.moveTo(tester.getCenter(theHover));
          await tester.pump(HoverRest.leaveAfter * 2);
          await letPageSettle(tester);

          expect(theHover, findsOneWidget);
        },
      );
    },
  );

  testWidgets(
    'Given the review given the window, the picker picked, its code read by its language, which holds back its answer for model on line 42, an empty one, and says of watch on line 12 what it is, '
    'when the pointer rests on model until its tip opens, moves onto watch, '
    "and model's empty answer comes as the pointer rests on watch for the wait, "
    "then watch's tip says what it is.",
    (tester) async {
      final backend = pickerBackend(
        hovers: {...ReviewPage.hovers}..remove(modelAt),
      );
      final nothingSaid = Completer<void>();
      backend.reviewLanguageHeld[modelAt] = nothingSaid.future;
      await openPicker(tester, backend);
      final mouse = await mouseAt(
        tester,
        wordIn(tester, codeTextOf(line42), 'model'),
      );
      await tester.pump(Motion.hoverDelay);
      await letPageSettle(tester);

      await mouse.moveTo(wordIn(tester, codeTextOf(line12), 'watch'));
      nothingSaid.complete();
      await tester.pump();
      await tester.pump(Motion.hoverDelay);
      await letPageSettle(tester);

      expect(
        find.descendant(
          of: theHover,
          matching: find.textContaining(
            'Returns the value of a provider',
            findRichText: true,
          ),
        ),
        findsOneWidget,
      );
    },
  );
}
