import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/quoted_words.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart';
import 'package:ruddr_flutter/src/shell/read_selection.dart';
import 'package:ruddr_flutter/src/widgets/marked_words.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart'
    show MenuItem, MenuPanel;

import '../support/app.dart';
import '../support/keys.dart';
import '../support/motion.dart';
import '../support/selection.dart';
import '../support/system.dart' show setReducedMotion;
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'chat_threads_test.dart' show fieldIn, headingOf;
import 'reply_card_test.dart' show replyBoxFocused;

// Words you select in a chat's message start a thread on them (docs.md,
// *A note on words*; design page 73, #chat-b and #chat-c): the selection's
// menu offers Start a thread after Copy and Search, the new card quotes
// the words under New with its box ready, the words stay marked in the
// message while the thread is open, and once sent, its chip sits under
// the message.

/// The words the tests select, in the coordinator's "On it: page 11, a
/// chat's threads and a page's levels."
const levels = "a chat's threads and a page's levels";

/// Where they start in the message, as the chat draws it.
const levelsAt = QuotedWords(text: levels, start: 'On it: page 11, '.length);

/// The coordinator's message in the chat.
Finder get onItMessage => messageOf(Threaded.onIt.text);

/// The coordinator's message's words in the chat, which a selection in
/// them starts a thread on: there under the phone's Threads screen too.
Finder get onItWords => find.byWidgetPredicate(
  (widget) => widget is QuotableWords && widget.item == Threaded.onIt.id,
  skipOffstage: false,
);

/// The labels of the selection's menu's items, in order.
List<String> menuLabels(WidgetTester tester) => [
  for (final item in tester.widgetList<MenuItem>(
    find.descendant(
      of: find.byType(SelectionMenu),
      matching: find.byType(MenuItem),
    ),
  ))
    item.label,
];

/// The mark the coordinator's message draws: the words it marks, in the
/// window, and how strong it is.
({List<Rect> marked, double shown}) markOf(WidgetTester tester) {
  final mark = tester.renderObject<RenderMarkedWords>(
    find.descendant(
      of: onItWords,
      matching: find.byType(MarkedWords, skipOffstage: false),
      skipOffstage: false,
    ),
  );
  return (
    marked: [
      for (final rect in mark.marked)
        Rect.fromPoints(
          mark.localToGlobal(rect.topLeft),
          mark.localToGlobal(rect.bottomRight),
        ),
    ],
    shown: mark.shown,
  );
}

/// Marks the [lines] the words run over and nothing else, line for line,
/// to the pixel the window lays text out in.
Matcher marksLines(List<Rect> lines) => predicate<List<Rect>>(
  (marked) =>
      marked.length == lines.length &&
      [
        for (final (index, line) in lines.indexed)
          for (final (edge, at) in [
            (line.left, marked[index].left),
            (line.top, marked[index].top),
            (line.right, marked[index].right),
            (line.bottom, marked[index].bottom),
          ])
            (edge - at).abs() <= .5,
      ].every((same) => same),
  'marks $lines and no more',
);

/// Starts Design pages on [backend], selects "$levels" in the
/// coordinator's "On it", starts a thread on them, and sends [text] from
/// its card.
Future<void> sendOnLevels(
  WidgetTester tester,
  FakeBackend backend,
  String text,
) async {
  await startThreaded(tester, backend);
  await selectThenRightClick(tester, onItMessage, levels);
  await tester.tap(inMenu('Start a thread'));
  await settle(tester);
  await tester.enterText(fieldIn(replyCard), text);
  await ctrlEnter(tester);
  await settle(tester);
}

/// The selection's menu's panel.
final selectionMenu = find.descendant(
  of: find.byType(SelectionMenu),
  matching: find.byType(MenuPanel),
);

/// The thread its server started last in Design pages.
ChatThread startedLast(FakeBackend backend) =>
    backend.threadsOf(Threaded.chat.id).last;

void main() {
  group('Given Design pages with its threads, on the desktop,', () {
    late FakeBackend backend;

    setUp(() => backend = Threaded.backend());

    testWidgets(
      'when "$levels" in the coordinator\'s "On it" is selected and right-clicked, '
      'then its menu offers Copy, Search, then Start a thread.',
      (tester) async {
        await startThreaded(tester, backend);

        await selectThenRightClick(tester, onItMessage, levels);

        expect(menuLabels(tester), ['Copy', 'Search', 'Start a thread']);
      },
    );

    testWidgets(
      "when your ask's words and the coordinator's are selected together and right-clicked, "
      'then its menu offers Copy and Search, with no Start a thread.',
      (tester) async {
        await startThreaded(tester, backend);
        final ask = find.descendant(
          of: messageOf(Threaded.askThreads.text),
          matching: find.text(Threaded.askThreads.text, findRichText: true),
        );
        final onIt = find.descendant(
          of: onItMessage,
          matching: find.text(Threaded.onIt.text, findRichText: true),
        );

        await dragAcross(tester, from: ask, to: onIt);
        await rightClick(tester, onIt);

        expect(menuLabels(tester), ['Copy', 'Search']);
      },
    );

    group(
      'when "$levels" in the coordinator\'s "On it" is selected and Start a thread clicked,',
      () {
        Future<void> startOnWords(WidgetTester tester) async {
          await startThreaded(tester, backend);
          await selectThenRightClick(tester, onItMessage, levels);
          await tester.tap(inMenu('Start a thread'));
          await settle(tester);
        }

        testWidgets(
          "then Threads shows a new card under New, its head quoting the words.",
          (tester) async {
            await startOnWords(tester);

            expect(
              (
                headingOf('New').evaluate().length,
                find
                    .descendant(
                      of: replyCard,
                      matching: find.text('On “$levels”'),
                    )
                    .evaluate()
                    .length,
              ),
              (1, 1),
            );
          },
        );

        testWidgets(
          'then its box has the cursor, asking for your thread on these words.',
          (tester) async {
            await startOnWords(tester);

            expect(
              (
                replyBoxFocused(tester),
                find
                    .descendant(
                      of: replyCard,
                      matching: find.text('Your thread on these words…'),
                    )
                    .evaluate()
                    .length,
              ),
              (true, 1),
            );
          },
        );

        testWidgets('then the words are marked in the message.', (
          tester,
        ) async {
          await startOnWords(tester);

          final mark = markOf(tester);
          expect(
            mark.marked,
            marksLines(wordsLinesIn(tester, onItMessage, levels)),
          );
          expect(mark.shown, 1);
        });

        testWidgets(
          'then A context with no window, waiting on you, folds to its line while you write.',
          (tester) async {
            await startOnWords(tester);

            expect(lookOf(tester, Threaded.context), ThreadCardLook.line);
          },
        );
      },
    );

    testWidgets(
      'when "$levels" in the coordinator\'s "On it" is selected and Start a thread clicked, '
      "then the mark comes in over motion's short time.",
      (tester) async {
        await startThreaded(tester, backend);
        await selectThenRightClick(tester, onItMessage, levels);

        await tester.tap(inMenu('Start a thread'));
        await tester.pump();
        await tester.pump(midMotion);
        final midway = markOf(tester).shown;
        await tester.pump(midMotion);

        expect((midway > 0 && midway < 1, markOf(tester).shown), (true, 1));
      },
    );

    testWidgets(
      'when "$levels" in the coordinator\'s "On it" is selected, Start a thread clicked and Escape pressed, '
      "then the mark goes out as its card closes, on its way midway and gone by motion.md's limit (A304).",
      (tester) async {
        await startThreaded(tester, backend);
        await selectThenRightClick(tester, onItMessage, levels);
        await tester.tap(inMenu('Start a thread'));
        await settle(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        await tester.pump(midMotion);
        final midway = markOf(tester).shown;
        await tester.pump(motionLimit - midMotion);

        expect((midway > 0 && midway < 1, markOf(tester).shown), (true, 0));
      },
    );

    group(
      'when "$levels" in the coordinator\'s "On it" is selected, Start a thread clicked, '
      'and "Which levels first?" sent from its card,',
      () {
        Future<void> sendOnWords(WidgetTester tester) =>
            sendOnLevels(tester, backend, 'Which levels first?');

        testWidgets(
          'then the server starts a thread from the message, on the words, titled by your first words.',
          (tester) async {
            await sendOnWords(tester);

            final started = startedLast(backend);
            expect(
              (started.fromItem, started.words, started.topic),
              (Threaded.onIt.id, levelsAt, 'Which levels first?'),
            );
          },
        );

        testWidgets('then its chip sits under the message.', (tester) async {
          await sendOnWords(tester);

          expect(
            tester.getTopLeft(lineOf(startedLast(backend))).dy,
            greaterThan(tester.getBottomLeft(onItMessage).dy),
          );
        });

        testWidgets("then its card shows whole, its head quoting the words.", (
          tester,
        ) async {
          await sendOnWords(tester);

          expect(
            find
                .descendant(
                  of: cardOf(startedLast(backend)),
                  matching: find.text('On “$levels”'),
                )
                .evaluate()
                .length,
            1,
          );
        });

        testWidgets(
          'then the words stay marked in the message while its card is open.',
          (tester) async {
            await sendOnWords(tester);

            final mark = markOf(tester);
            expect(
              mark.marked,
              marksLines(wordsLinesIn(tester, onItMessage, levels)),
            );
            expect(mark.shown, 1);
          },
        );
      },
    );

    testWidgets(
      'when "$levels" in the coordinator\'s "On it" is selected and right-clicked, '
      'and your ask clicked, '
      "then the menu folds back into its corner over motion's short time.",
      (tester) async {
        await startThreaded(tester, backend);
        await selectThenRightClick(tester, onItMessage, levels);

        await tester.tap(messageOf(Threaded.askThreads.text));
        // The frame the selection's toolbar goes in, which tells the menu.
        await tester.pump();
        final grown = await eachFrame(
          tester,
          motionLimit,
          () => selectionMenu.evaluate().isEmpty
              ? 0.0
              : grownOf(tester, selectionMenu),
        );

        expect(grown, stepsEachFrameTo(0));
      },
    );

    group(
      'when Start a thread is clicked on "$levels" in the coordinator\'s "On it", '
      'then on "page 11" in it,',
      () {
        Future<void> startOnBoth(WidgetTester tester) async {
          await startThreaded(tester, backend);
          await selectThenRightClick(tester, onItMessage, levels);
          await tester.tap(inMenu('Start a thread'));
          await settle(tester);
          await selectThenRightClick(tester, onItMessage, 'page 11');
          await tester.tap(inMenu('Start a thread'));
          await settle(tester);
        }

        testWidgets('then the new card quotes "page 11".', (tester) async {
          await startOnBoth(tester);

          expect(
            find.descendant(of: replyCard, matching: find.text('On “page 11”')),
            findsOneWidget,
          );
        });

        testWidgets('then its box has the keyboard.', (tester) async {
          await startOnBoth(tester);

          expect(replyBoxFocused(tester), isTrue);
        });
      },
    );

    testWidgets(
      'when a thread on "$levels" is started from the coordinator\'s "On it" and sent, '
      'and Open in the panel clicked on its card, '
      "then the panel's head quotes the words.",
      (tester) async {
        await sendOnLevels(tester, backend, 'Which levels first?');

        await tester.tap(iconNamed('Open in the panel'));
        await settle(tester);

        expect(
          find.descendant(
            of: find.byType(ThreadWhole),
            matching: find.text('On “$levels”'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'when a thread on "$levels" is started from the coordinator\'s "On it" and sent, its box clicked, and F2 pressed, '
      'then its title opens in its card as a field holding its topic.',
      (tester) async {
        await sendOnLevels(tester, backend, 'Which levels first?');

        await tester.tap(fieldIn(cardOf(startedLast(backend))));
        await tester.pump();
        await pressKey(tester, LogicalKeyboardKey.f2);
        await settle(tester);

        expect(
          find.descendant(
            of: cardOf(startedLast(backend)),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is EditableText &&
                  widget.controller.text == 'Which levels first?',
            ),
          ),
          findsOneWidget,
        );
      },
    );
  });

  group(
    'Given Design pages with its threads, on the desktop, under reduced motion,',
    () {
      late FakeBackend backend;

      setUp(() => backend = Threaded.backend());

      testWidgets(
        'when "$levels" in the coordinator\'s "On it" is selected and Start a thread clicked, '
        'then one frame marks the words whole (A304).',
        (tester) async {
          setReducedMotion(tester);
          await startThreaded(tester, backend);
          await selectThenRightClick(tester, onItMessage, levels);

          await tester.tap(inMenu('Start a thread'));
          await tester.pump();

          expect(markOf(tester).shown, 1);
        },
      );

      testWidgets(
        'when "$levels" in the coordinator\'s "On it" is selected, Start a thread clicked and Escape pressed, '
        'then one frame takes the mark away (A304).',
        (tester) async {
          setReducedMotion(tester);
          await startThreaded(tester, backend);
          await selectThenRightClick(tester, onItMessage, levels);
          await tester.tap(inMenu('Start a thread'));
          await settle(tester);

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pump();

          expect(markOf(tester).shown, 0);
        },
      );
    },
  );
}
