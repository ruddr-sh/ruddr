import 'package:flutter/gestures.dart'
    show PointerDeviceKind, kDoubleTapTimeout, kSecondaryMouseButton;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadCardLook;
import 'package:ruddr_flutter/src/shell/composer.dart' show Composer;
import 'package:ruddr_flutter/src/shell/copy_button.dart'
    show CopyButton, copiedFor;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageNoteShows, PanelKind;
import 'package:ruddr_flutter/src/shell/read_selection.dart' show SelectionBar;
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart' show Glyphs;

import '../support/app.dart';
import '../support/captures.dart' show desktopDrawing;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' as decision show inThread, showDecision;
import '../support/fixtures.dart';
import '../support/keys.dart';
import '../support/long_turn.dart' show inThread;
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/selected_words_fixtures.dart';
import '../support/selection.dart';
import '../support/system.dart' show setReducedMotion;
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'page_margin_test.dart' show webWith;
import 'page_notes_test.dart' show waitingBackend, wordsIn;
import 'team_lines_test.dart' show clipboardOf;
import 'thread_words_test.dart' show menuLabels;

// Copy and Start a thread where you let go of words you selected (design
// page 108, *Words you select in a chat*; the owner, 2026-12-22: "After
// selecting a text on the chat, immediately show the copy/start thread
// options on the landing place of the cursor"): what the bar offers, by the
// menu's own rule, where it stands, what sends it away and what each of its
// two does.

/// Where Copy leaves what you selected, as every desktop does; Android,
/// where tests run, clears it.
final windows = TargetPlatformVariant.only(TargetPlatform.windows);

/// A word of [SelectedWords.shadow]'s, in the middle of the window's chat.
const word = 'shadow';

/// Whether the paragraph [text] finds draws words selected in it.
bool drawsSelection(WidgetTester tester, Finder text) {
  final paragraph = paragraphOf(tester, text);
  return selectionPaintedBy(
    paragraph,
    Palette.of(tester.element(find.byType(Composer))).accentSoft,
  ).isNotEmpty;
}

void main() {
  group('Given your ask in Design pages and two messages of its agent under it,', () {
    late FakeBackend backend;

    setUp(() => backend = SelectedWords.backend());

    testWidgets(
      "when a sentence of the agent's is selected by a drag, "
      'then Copy, then Start a thread stand where you let go.',
      variant: windows,
      (tester) async {
        await startThreaded(tester, backend);

        await dragOver(
          tester,
          inThread(SelectedWords.shadow),
          SelectedWords.shadow,
        );
        await settle(tester);

        expect(barLabels(tester), ['Copy', 'Start a thread']);
      },
    );

    testWidgets(
      "when a sentence of the agent's is selected by a drag, the window drawing larger than its points, "
      'then the bar stands just under and right of where the pointer landed.',
      variant: windows,
      (tester) async {
        await startThreaded(tester, backend, frame: FakeFrame());

        final landed = await dragOver(
          tester,
          inThread(SelectedWords.shadow),
          SelectedWords.shadow,
        );
        await settle(tester);

        final bar = tester.getRect(selectionBar);
        final from = bar.topLeft - landed;
        expect([
          from.dx,
          from.dy,
        ], everyElement(allOf(greaterThan(0), lessThan(bar.height))));
      },
    );

    testWidgets(
      'when words of your ask are selected by a drag, '
      'then Copy, then Start a thread stand where you let go.',
      variant: windows,
      (tester) async {
        await startThreaded(tester, backend);

        await dragOver(
          tester,
          inThread(SelectedWords.ask.text),
          'behind the sheet',
        );
        await settle(tester);

        expect(barLabels(tester), ['Copy', 'Start a thread']);
      },
    );

    testWidgets(
      "when a drag runs from one message's last sentence into the next's first, "
      'then Copy stands alone where you let go.',
      variant: windows,
      (tester) async {
        await startThreaded(tester, backend);
        final next = wordsRectIn(
          tester,
          inThread(SelectedWords.three),
          SelectedWords.three,
        );

        await dragOver(
          tester,
          inThread(SelectedWords.line),
          SelectedWords.line,
          lands: next.centerRight,
        );
        await settle(tester);

        expect(barLabels(tester), ['Copy']);
      },
    );

    testWidgets(
      'when a word is double-clicked and Copy clicked where the pointer is, '
      'then the clipboard holds the word.',
      variant: windows,
      (tester) async {
        await startThreaded(tester, backend);
        final copied = clipboardOf(tester);
        final at = wordsRectIn(tester, inThread(word), word).center;

        await clickAt(tester, at, times: 2);
        await settle(tester);
        await tester.tap(inBar('Copy'));
        await tester.pump();

        expect(copied, [word]);
      },
    );

    testWidgets(
      'when a word is clicked three times and Copy clicked where the pointer is, '
      'then the clipboard holds its whole paragraph, to the end of its line.',
      variant: windows,
      (tester) async {
        await startThreaded(tester, backend);
        final copied = clipboardOf(tester);
        final at = wordsRectIn(tester, inThread(word), word).center;

        await clickAt(tester, at, times: 3);
        await settle(tester);
        await tester.tap(inBar('Copy'));
        await tester.pump();

        expect(copied, ['${SelectedWords.holds.text}\n']);
      },
    );

    testWidgets(
      'when a word is double-clicked and clicked again once the bar has come, '
      'then the third click lands on the words, not on the bar.',
      variant: windows,
      (tester) async {
        await startThreaded(tester, backend);
        final copied = clipboardOf(tester);
        final at = wordsRectIn(tester, inThread(word), word).center;

        await clickAt(tester, at, times: 2);
        await tester.pump(midMotion);
        final bar = tester.getRect(selectionBar);
        await clickAt(tester, at, times: 1);

        expect(bar.contains(at), isFalse);
        expect(copied, isEmpty);
      },
    );

    testWidgets(
      'when a drag that starts in the thread is let go over the message box, '
      'then the bar stands by the pointer there.',
      variant: windows,
      (tester) async {
        await startThreaded(tester, backend);
        final box = tester.getRect(find.byType(Composer));

        await dragOver(
          tester,
          inThread(SelectedWords.shadow),
          SelectedWords.shadow,
          lands: box.topLeft + const Offset(40, 8),
        );
        await settle(tester);

        final bar = tester.getRect(selectionBar);
        final from = bar.topLeft - (box.topLeft + const Offset(40, 8));
        expect([
          from.dx,
          from.dy,
        ], everyElement(allOf(greaterThan(0), lessThan(bar.height))));
      },
    );

    testWidgets(
      "when a drag is let go at the window's foot, "
      'then the bar stands over the pointer, inside the window.',
      variant: windows,
      (tester) async {
        await startThreaded(tester, backend);
        final foot = Offset(
          desktopDrawing.width / 2,
          desktopDrawing.height - 20,
        );

        await dragOver(
          tester,
          inThread(SelectedWords.shadow),
          SelectedWords.shadow,
          lands: foot,
        );
        await settle(tester);

        final bar = tester.getRect(selectionBar);
        expect(
          [bar.bottom, bar.left],
          [lessThan(foot.dy), greaterThan(foot.dx)],
        );
      },
    );

    testWidgets(
      "when a drag is let go at the window's right edge, "
      'then the bar stands whole inside it, under the pointer.',
      variant: windows,
      (tester) async {
        await startThreaded(tester, backend);
        final words = wordsRectIn(
          tester,
          inThread(SelectedWords.shadow),
          SelectedWords.shadow,
        );
        final edge = Offset(desktopDrawing.width - 4, words.center.dy);

        await dragOver(
          tester,
          inThread(SelectedWords.shadow),
          SelectedWords.shadow,
          lands: edge,
        );
        await settle(tester);

        final bar = tester.getRect(selectionBar);
        expect(
          [bar.right, bar.top],
          [lessThan(desktopDrawing.width), greaterThan(edge.dy)],
        );
      },
    );

    testWidgets(
      'when the thread is clicked and Ctrl+A selects it all, '
      'then no bar stands.',
      variant: windows,
      (tester) async {
        await startThreaded(tester, backend);
        final at = wordsRectIn(tester, inThread(word), word).center;

        await clickAt(tester, at, times: 1);
        await pressKey(tester, LogicalKeyboardKey.keyA, ctrl: true);
        await settle(tester);

        expect(
          (
            drawsSelection(tester, inThread(word)),
            find.byType(SelectionBar).evaluate().length,
          ),
          (true, 0),
        );
      },
    );

    testWidgets(
      'when a word is clicked and the last of its sentence clicked with Shift, '
      'then Copy, then Start a thread stand where you let go.',
      variant: windows,
      (tester) async {
        await startThreaded(tester, backend);
        final words = wordsLinesIn(
          tester,
          inThread(SelectedWords.shadow),
          SelectedWords.shadow,
        );

        await clickAt(tester, words.first.centerLeft, times: 1);
        // Past a double click's time, so that it counts as one of its own.
        await tester.pump(kDoubleTapTimeout);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await clickAt(tester, words.last.centerRight, times: 1);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await settle(tester);

        expect(barLabels(tester), ['Copy', 'Start a thread']);
      },
    );

    testWidgets(
      'when a sentence is selected on a Mac, Escape pressed, and a word of the next message right-clicked, which selects it, '
      'then its menu opens, and no bar before it.',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        await startThreaded(tester, backend);

        await dragOver(
          tester,
          inThread(SelectedWords.shadow),
          SelectedWords.shadow,
        );
        await pressKey(tester, LogicalKeyboardKey.escape);
        await settle(tester);
        final mouse = await tester.startGesture(
          wordsRectIn(tester, inThread(SelectedWords.three), 'measure').center,
          kind: PointerDeviceKind.mouse,
          buttons: kSecondaryMouseButton,
        );
        await mouse.up();
        await tester.pump();
        final before = barLabels(tester);
        await settle(tester);

        expect(before, isEmpty);
        expect(menuLabels(tester), ['Copy', 'Search', 'Start a thread']);
      },
    );

    testWidgets(
      "when a word is clicked, then a message's Copy, and Ctrl+A selects the thread, "
      'then no bar stands.',
      variant: windows,
      (tester) async {
        await startThreaded(tester, backend);
        final at = wordsRectIn(tester, inThread(word), word).center;

        await clickAt(tester, at, times: 1);
        await clickAt(
          tester,
          tester.getCenter(
            find
                .byWidgetPredicate(
                  (widget) =>
                      widget is CopyButton &&
                      widget.text == SelectedWords.holds.text,
                )
                .hitTestable(),
          ),
          times: 1,
        );
        await pressKey(tester, LogicalKeyboardKey.keyA, ctrl: true);
        await settle(tester);

        expect(
          (
            drawsSelection(tester, inThread(word)),
            find.byType(SelectionBar).evaluate().length,
          ),
          (true, 0),
        );
      },
    );

    testWidgets(
      'when a word is clicked once, '
      'then no bar stands.',
      variant: windows,
      (tester) async {
        await startThreaded(tester, backend);
        final at = wordsRectIn(tester, inThread(word), word).center;

        await clickAt(tester, at, times: 1);
        await settle(tester);

        expect(find.byType(SelectionBar), findsNothing);
      },
    );
  });

  group(
    'Given a message of the agent with `dart test` and a block of code in it,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = SelectedWords.backend([
          AgentMessage(
            id: 'run',
            at: Threaded.at(14, 5),
            text:
                'Run `dart test` first, then:\n\n'
                '```sh\nflutter test --no-pub\n```',
          ),
        ]),
      );

      testWidgets(
        'when words are selected across its code span, '
        'then Copy, then Start a thread stand where you let go.',
        variant: windows,
        (tester) async {
          await startThreaded(tester, backend);

          await dragOver(tester, inThread('first, then'), 'dart test first');
          await settle(tester);

          expect(barLabels(tester), ['Copy', 'Start a thread']);
        },
      );

      testWidgets(
        'when words are selected in its block of code, '
        'then Copy, then Start a thread stand where you let go.',
        variant: windows,
        (tester) async {
          await startThreaded(tester, backend);

          await dragOver(tester, inThread('flutter test'), 'flutter test');
          await settle(tester);

          expect(barLabels(tester), ['Copy', 'Start a thread']);
        },
      );
    },
  );

  group(
    "Given a sentence of the agent's selected in Design pages beside its Threads,",
    () {
      late FakeBackend backend;

      setUp(() => backend = SelectedWords.backend());

      Future<void> select(WidgetTester tester) async {
        await startThreaded(tester, backend);
        await goThrough(tester, PanelKind.threads);
        await dragOver(
          tester,
          inThread(SelectedWords.shadow),
          SelectedWords.shadow,
        );
        await settle(tester);
      }

      testWidgets(
        'when the chat is pressed beside the words, '
        'then the bar goes.',
        variant: windows,
        (tester) async {
          await select(tester);

          await clickAt(
            tester,
            tester.getRect(inThread(SelectedWords.three)).bottomRight,
            times: 1,
          );
          await settle(tester);

          expect(find.byType(SelectionBar), findsNothing);
        },
      );

      testWidgets(
        "when the mouse's wheel turns over the thread, "
        'then the bar goes, the words still selected.',
        variant: windows,
        (tester) async {
          await select(tester);

          await turnWheel(
            tester,
            tester.getCenter(inThread(SelectedWords.three)),
            -40,
          );
          await settle(tester);

          expect(
            (
              find.byType(SelectionBar).evaluate().length,
              drawsSelection(tester, inThread(SelectedWords.shadow)),
            ),
            (0, true),
          );
        },
      );

      testWidgets(
        'when two fingers on a trackpad start to scroll the thread, '
        'then the bar goes.',
        variant: windows,
        (tester) async {
          await select(tester);

          final fingers = await tester.createGesture(
            kind: PointerDeviceKind.trackpad,
          );
          await fingers.panZoomStart(
            tester.getCenter(inThread(SelectedWords.three)),
          );
          await fingers.panZoomEnd();
          await settle(tester);

          expect(find.byType(SelectionBar), findsNothing);
        },
      );

      testWidgets(
        'when the window is made as narrow as the phone, '
        'then the bar goes.',
        variant: windows,
        (tester) async {
          await select(tester);

          tester.view.physicalSize = const Size(480, 800);
          await tester.pump();
          await settle(tester);

          expect(find.byType(SelectionBar), findsNothing);
        },
      );

      testWidgets(
        'when a letter is typed, '
        'then the bar goes.',
        variant: windows,
        (tester) async {
          await select(tester);

          await pressKey(tester, LogicalKeyboardKey.keyN);
          await settle(tester);

          expect(find.byType(SelectionBar), findsNothing);
        },
      );

      testWidgets(
        'when Ctrl is pressed alone, '
        'then the bar stays.',
        variant: windows,
        (tester) async {
          await select(tester);

          await pressKey(tester, LogicalKeyboardKey.controlLeft);
          await settle(tester);

          expect(barLabels(tester), ['Copy', 'Start a thread']);
        },
      );

      testWidgets(
        'when Escape is pressed, '
        'then the bar alone goes: the words stay selected and Threads open.',
        variant: windows,
        (tester) async {
          await select(tester);

          await pressKey(tester, LogicalKeyboardKey.escape);
          await settle(tester);

          expect(
            (
              find.byType(SelectionBar).evaluate().length,
              drawsSelection(tester, inThread(SelectedWords.shadow)),
              panelOf(tester).threadsShown,
            ),
            (0, true, Threaded.chat.id),
          );
        },
      );

      testWidgets(
        'when the message they are in leaves the thread, '
        'then the bar goes.',
        variant: windows,
        (tester) async {
          await select(tester);

          backend.write(
            Threaded.chat.id,
            const [],
            gone: [SelectedWords.holds.id],
          );
          await deliver(tester);
          await settle(tester);

          expect(find.byType(SelectionBar), findsNothing);
        },
      );

      testWidgets(
        'when Copy is clicked, '
        'then the clipboard holds the words, and Copy says Copied.',
        variant: windows,
        (tester) async {
          await select(tester);
          final copied = clipboardOf(tester);

          await tester.tap(inBar('Copy'));
          await settle(tester);

          expect(copied, [SelectedWords.shadow]);
          expect(barLabels(tester), ['Copied', 'Start a thread']);
        },
      );

      testWidgets(
        'when Copy is clicked and its moment has passed, '
        'then the bar is gone, the words still selected.',
        variant: windows,
        (tester) async {
          await select(tester);

          await tester.tap(inBar('Copy'));
          await tester.pump();
          await tester.pump(copiedFor);
          await settle(tester);

          expect(
            (
              find.byType(SelectionBar).evaluate().length,
              drawsSelection(tester, inThread(SelectedWords.shadow)),
            ),
            (0, true),
          );
        },
      );

      testWidgets(
        'when Start a thread is clicked, '
        "then Threads shows a new thread's card on the words, the bar gone.",
        variant: windows,
        (tester) async {
          await select(tester);

          await tester.tap(inBar('Start a thread'));
          await settle(tester);

          expect(
            (
              find
                  .descendant(
                    of: replyCard,
                    matching: find.text('On “${SelectedWords.shadow}”'),
                  )
                  .evaluate()
                  .length,
              find.byType(SelectionBar).evaluate().length,
            ),
            (1, 0),
          );
        },
      );
    },
  );

  group("Given a sentence of the agent's in Design pages,", () {
    late FakeBackend backend;

    setUp(() => backend = SelectedWords.backend());

    testWidgets(
      'when it is selected by a drag and right-clicked, '
      "then the whole menu stands in the bar's place.",
      variant: windows,
      (tester) async {
        await startThreaded(tester, backend);

        await selectThenRightClick(
          tester,
          inThread(SelectedWords.shadow),
          SelectedWords.shadow,
        );

        expect(menuLabels(tester), ['Copy', 'Search', 'Start a thread']);
        expect(find.byType(SelectionBar), findsNothing);
      },
    );

    testWidgets(
      'when it is selected by a drag, '
      'then the bar grows and fades in from its corner by the pointer.',
      variant: windows,
      (tester) async {
        await startThreaded(tester, backend);

        await dragOver(
          tester,
          inThread(SelectedWords.shadow),
          SelectedWords.shadow,
        );
        await tester.pump(midMotion);
        final midway = tester.getRect(selectionBar);
        final fading = opacityOf(tester, selectionBar);
        await tester.pump(motionLimit);
        final whole = tester.getRect(selectionBar);

        expect(
          [
            midway.width / whole.width,
            (midway.topLeft - whole.topLeft).distance,
            fading,
            opacityOf(tester, selectionBar),
          ],
          [
            allOf(greaterThan(0), lessThan(1)),
            lessThan(.5),
            allOf(greaterThan(0), lessThan(1)),
            1,
          ],
        );
      },
    );

    testWidgets(
      'when a word of it is double-clicked and clicked again as the bar grows, '
      'then the bar turns back from where it stood, rather than growing anew.',
      variant: windows,
      (tester) async {
        await startThreaded(tester, backend);
        final at = wordsRectIn(tester, inThread(word), word).center;
        await clickAt(tester, at, times: 2);
        await tester.pump(midMotion);
        final grown = tester.getRect(selectionBar).width;

        final third = await tester.startGesture(
          at,
          kind: PointerDeviceKind.mouse,
        );
        await third.up();
        await tester.pump();

        expect(
          tester.getRect(selectionBar).width,
          moreOrLessEquals(grown, epsilon: 1),
        );
      },
    );

    testWidgets(
      'when it is selected and Escape pressed, '
      "then the bar fades and folds back into its corner by the pointer, and is gone by motion.md's limit.",
      variant: windows,
      (tester) async {
        await startThreaded(tester, backend);
        await dragOver(
          tester,
          inThread(SelectedWords.shadow),
          SelectedWords.shadow,
        );
        await settle(tester);
        final whole = tester.getRect(selectionBar);

        await pressKey(tester, LogicalKeyboardKey.escape);
        await tester.pump();
        await tester.pump(midMotion);
        final midway = tester.getRect(selectionBar);
        final fading = opacityOf(tester, selectionBar);
        await tester.pump(motionLimit);

        expect(
          [
            midway.width / whole.width,
            (midway.topLeft - whole.topLeft).distance,
            fading,
            find.byType(SelectionBar).evaluate().length,
          ],
          [
            allOf(greaterThan(0), lessThan(1)),
            lessThan(.5),
            allOf(greaterThan(0), lessThan(1)),
            0,
          ],
        );
      },
    );

    testWidgets(
      'when it is selected by a drag under reduced motion, '
      'then the bar stands whole and clear at once, and nothing moves.',
      variant: windows,
      (tester) async {
        setReducedMotion(tester);
        await startThreaded(tester, backend);

        await dragOver(
          tester,
          inThread(SelectedWords.shadow),
          SelectedWords.shadow,
        );
        await tester.pump();
        final atOnce = tester.getRect(selectionBar);
        final clear = opacityOf(tester, selectionBar);
        final still = !moving(tester);
        await tester.pump(motionLimit);

        expect(
          (atOnce: atOnce, clear: clear, still: still),
          (atOnce: tester.getRect(selectionBar), clear: 1.0, still: true),
        );
      },
    );

    testWidgets(
      'when it is selected and Escape pressed under reduced motion, '
      'then the bar is gone at once.',
      variant: windows,
      (tester) async {
        setReducedMotion(tester);
        await startThreaded(tester, backend);
        await dragOver(
          tester,
          inThread(SelectedWords.shadow),
          SelectedWords.shadow,
        );
        await tester.pump();

        await pressKey(tester, LogicalKeyboardKey.escape);
        await tester.pump();

        expect(find.byType(SelectionBar), findsNothing);
      },
    );
  });

  group('Given Design pages in a desktop window as narrow as the phone,', () {
    Future<void> show(WidgetTester tester) => startThreaded(
      tester,
      SelectedWords.backend(),
      size: const Size(480, 800),
      onPhone: false,
    );

    testWidgets(
      "when a sentence of the agent's is selected by a drag of the mouse, "
      'then it is selected and no bar stands.',
      variant: windows,
      (tester) async {
        await show(tester);

        await dragOver(
          tester,
          inThread(SelectedWords.shadow),
          SelectedWords.shadow,
        );
        await settle(tester);

        expect(
          (
            drawsSelection(tester, inThread(SelectedWords.shadow)),
            find.byType(SelectionBar).evaluate().length,
          ),
          (true, 0),
        );
      },
    );

    testWidgets(
      "when a sentence of the agent's is selected by a drag of the mouse and right-clicked, "
      "then the platform's toolbar stands with Copy and Start a thread among its items, and no bar.",
      variant: windows,
      (tester) async {
        await show(tester);

        await dragOver(
          tester,
          inThread(SelectedWords.shadow),
          SelectedWords.shadow,
        );
        await rightClickAt(
          tester,
          wordsRectIn(tester, inThread(word), word).center,
        );

        expect(
          (
            toolbar: toolbarLabels(tester).join(', '),
            bars: find.byType(SelectionBar).evaluate().length,
          ),
          (toolbar: 'Search, Copy, Select all, Start a thread', bars: 0),
        );
      },
    );
  });

  testWidgets('Given Design pages on the phone, '
      'when a word is held until it is selected and let go, '
      "then the platform's toolbar stands alone, with no bar.", (tester) async {
    await startThreadedPhone(tester, SelectedWords.backend());
    final at = wordsRectIn(tester, inThread(word), word).center;

    await longPressAcross(tester, from: at, to: at);

    expect(
      (
        toolbarLabels(tester).first,
        find.byType(SelectionBar).evaluate().length,
      ),
      ('Start a thread', 0),
    );
  });

  testWidgets(
    'Given A context with no window whole in Threads, '
    "when words of its agent's reply are selected by a drag, "
    'then Copy stands alone where you let go.',
    variant: windows,
    (tester) async {
      await startThreaded(tester, Threaded.backend());
      await openContextCard(tester);
      final reply = find.descendant(
        of: cardOf(Threaded.context),
        matching: find.textContaining('212k beside Send', findRichText: true),
      );

      await dragOver(tester, reply, '212k beside Send');
      await settle(tester);

      expect(barLabels(tester), ['Copy']);
    },
  );

  testWidgets(
    'Given A context with no window whole in Threads, '
    "when words of its agent's reply are selected and Copy clicked where you let go, "
    'then its card stays whole.',
    variant: windows,
    (tester) async {
      await startThreaded(tester, Threaded.backend());
      await openContextCard(tester);
      final reply = find.descendant(
        of: cardOf(Threaded.context),
        matching: find.textContaining('212k beside Send', findRichText: true),
      );

      await dragOver(tester, reply, '212k beside Send');
      await settle(tester);
      await tester.tap(inBar('Copy'));
      await settle(tester);

      expect(lookOf(tester, Threaded.context), ThreadCardLook.whole);
    },
  );

  testWidgets(
    "Given the decisions page beside its Threads, your note n4 whole in the page's margin, "
    'when its words are selected by a drag, '
    'then Copy stands alone where you let go.',
    variant: windows,
    (tester) async {
      await startWithPage(tester, waitingBackend(), webWith());
      await openPageExpanded(tester, shows: const PageNoteShows('n4'));
      final words = wordsIn(PagesPage.n4.words!);

      await dragAcross(tester, from: words, to: words);
      await settle(tester);

      expect(barLabels(tester), ['Copy']);
    },
  );

  testWidgets(
    'Given P8 in the side panel with its thread, '
    "when words of its agent's reply are selected by a drag, "
    'then Copy stands alone where you let go.',
    variant: windows,
    (tester) async {
      await decision.showDecision(
        tester,
        DecisionsPage.backend(
          views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
        ),
        DecisionsPage.p8.id,
      );
      final reply = decision.inThread(find.text(DecisionsPage.p8Reply.text!));
      await tester.ensureVisible(reply);
      await settle(tester);

      await dragAcross(tester, from: reply, to: reply);
      await settle(tester);

      expect(barLabels(tester), ['Copy']);
    },
  );

  group('Given This PC open over the status bar, on its Disk,', () {
    Future<Finder> openDisk(WidgetTester tester) async {
      await showDesktop(
        tester,
        FakeBackend(
          chats: ChatState.atRest,
          projects: Projects.all,
          machine: MachineDrawn.pc,
          disk: MachineDrawn.pcDisk,
        ),
      );
      await openMachinePanel(tester, findGlyph(Glyphs.disk));
      return inMachinePanel(find.text("Where it's kept"));
    }

    testWidgets(
      "when Where it's kept is selected and Copy clicked where you let go, "
      'then the clipboard holds it, and This PC stays open.',
      variant: windows,
      (tester) async {
        final head = await openDisk(tester);
        final copied = clipboardOf(tester);

        await dragAcross(tester, from: head, to: head);
        await settle(tester);
        await tester.tap(inBar('Copy'));
        await settle(tester);

        expect(copied, ["Where it's kept"]);
        expect(machinePanel, findsOneWidget);
      },
    );

    testWidgets(
      "when Where it's kept is selected and Copy clicked in its menu, "
      'then This PC stays open.',
      variant: windows,
      (tester) async {
        final head = await openDisk(tester);

        await dragAcross(tester, from: head, to: head);
        await rightClick(tester, head);
        await tester.tap(inMenu('Copy'));
        await settle(tester);

        expect(machinePanel, findsOneWidget);
      },
    );
  });
}
