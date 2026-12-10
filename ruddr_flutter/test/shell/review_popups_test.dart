import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart'
    show CodeSide, ReviewPosition;
import 'package:ruddr_flutter/src/shell/on_its_way.dart'
    show OnItsWayFace, WaitFace;
import 'package:ruddr_flutter/src/shell/review_code.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/app.dart' show deliver;
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import 'review_language_test.dart'
    show line10, line12, line42, modelAt, openPicker, watchAt;

// The code's popups, one at a time (A133; the review's speed page, causes
// 11 and 12): a definition takes the tip's place, and no tip opens while it
// stands; a click outside closes either, as the app's popovers do; and a
// definition opens at once under its line, still bars standing where its
// lines will come, its lines fading in over them as they come, as a tip's
// words do over its own (L258; loading.md, *Motion*).

/// The picker's line 43, whose `state` has no definition its language
/// finds.
const line43 = '    state = model;';

/// Where `state`, on line 43, stands, as its language is asked of it.
const stateAt = (
  page: ReviewPage.id,
  path: ReviewPage.picker,
  side: CodeSide.head,
  line: 43,
  start: 4,
);

/// What the definition's card says of `state`, which has none (A251).
const stateHasNone = 'state has no definition';

/// The definition card's line [number], as its text is drawn.
Finder definitionLineText(int number) => find.descendant(
  of: find.descendant(
    of: theDefinition,
    matching: find.byWidgetPredicate(
      (widget) => widget is ReviewPeekLine && widget.number == number,
    ),
  ),
  matching: find.byType(RichText),
);

/// Where `Widget`, on line 10, stands, as its language is asked of it.
const widgetAt = (
  page: ReviewPage.id,
  path: ReviewPage.picker,
  side: CodeSide.head,
  line: 10,
  start: 2,
);

/// What the picker's language says of `model`, on line 42.
const modelSaid = 'The model picked.';

/// The review's picker, its code read by its language, which says
/// [hovers] of its names.
FakeBackend pickerBackend({Map<ReviewPosition, String>? hovers}) =>
    ReviewPage.backend(
      review: ReviewPage.reviewOf().withCode(
        ReviewPage.picker,
        ReviewPage.pickerCode,
      ),
      hovers: hovers,
    );

/// Clicks [word] of the line reading [text] with Ctrl held, and lets a
/// frame pass, the code's motions left to go.
Future<void> ctrlClickOnly(
  WidgetTester tester,
  String text,
  String word,
) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.tapAt(wordIn(tester, codeTextOf(text), word));
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

/// A point at the end of the line reading [text], past its words: a
/// click there is on the code, outside every popup.
Offset pastTheEndOf(WidgetTester tester, String text) {
  final line = tester.getRect(codeLine(text));
  return Offset(line.right - 24, line.center.dy);
}

/// How many times [text] stands in the definition's card.
int inDefinition(String text) => find
    .descendant(of: theDefinition, matching: find.text(text))
    .evaluate()
    .length;

/// How many times [text] stands in the tip.
int inHover(String text) =>
    find.descendant(of: theHover, matching: find.text(text)).evaluate().length;

/// Lets frames pass until the definition's lines have come, a few at most.
Future<void> untilItsLinesCome(WidgetTester tester) async {
  for (var frame = 0; frame < 10; frame++) {
    if (definitionLines(tester).isNotEmpty) return;
    await tester.pump();
  }
}

/// How opaque the definition's first line is drawn, through every fade
/// between it and the definition.
double definitionLineOpacityOf(WidgetTester tester) {
  var opacity = 1.0;
  tester
      .element(
        find
            .descendant(
              of: theDefinition,
              matching: find.byType(ReviewPeekLine),
            )
            .first,
      )
      .visitAncestorElements((ancestor) {
        final widget = ancestor.widget;
        if (widget is Opacity) opacity *= widget.opacity;
        if (widget is FadeTransition) opacity *= widget.opacity.value;
        return widget is! ReviewPeek;
      });
  return opacity;
}

void main() {
  group(
    "Given the review given the window, the picker picked, its code read by its language, which says of model on line 42 what it is,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = pickerBackend(
          hovers: {...ReviewPage.hovers, modelAt: modelSaid},
        ),
      );

      testWidgets(
        'when the pointer rests on model for less than the hover delay, model is clicked with Ctrl held, and the hover delay passes, '
        'then its definition stands, and no tip.',
        (tester) async {
          await openPicker(tester, backend);
          final mouse = await restOnWord(tester, line42, 'model');
          addTearDown(mouse.removePointer);
          await tester.pump(Motion.hoverDelay ~/ 2);

          await ctrlClickWord(tester, line42, 'model');
          await tester.pump(Motion.hoverDelay);
          await letPageSettle(tester);

          expect(
            (
              definition: theDefinition.evaluate().length,
              tip: theHover.evaluate().length,
            ),
            (definition: 1, tip: 0),
          );
        },
      );

      testWidgets(
        'when the pointer rests on model until its tip shows, and model is clicked with Ctrl held, '
        'then in the next frame its definition stands, and the tip has gone.',
        (tester) async {
          await openPicker(tester, backend);
          final mouse = await restOnWord(tester, line42, 'model');
          addTearDown(mouse.removePointer);
          await tester.pump(Motion.hoverDelay);
          await letPageSettle(tester);
          final shown = theHover.evaluate().length;

          await ctrlClickOnly(tester, line42, 'model');

          expect(
            (
              shown: shown,
              definition: theDefinition.evaluate().length,
              tip: theHover.evaluate().length,
            ),
            (shown: 1, definition: 1, tip: 0),
          );
        },
      );

      testWidgets(
        'when model is clicked with Ctrl held, and the pointer rests on watch on line 12 for the hover delay, '
        'then its definition stands, and no tip opens over it.',
        (tester) async {
          await openPicker(tester, backend);
          await ctrlClickWord(tester, line42, 'model');

          final mouse = await restOnWord(tester, line12, 'watch');
          addTearDown(mouse.removePointer);
          await tester.pump(Motion.hoverDelay);
          await letPageSettle(tester);

          expect(
            (
              definition: theDefinition.evaluate().length,
              tip: theHover.evaluate().length,
            ),
            (definition: 1, tip: 0),
          );
        },
      );

      testWidgets(
        'when model is clicked with Ctrl held, and the code is clicked past the end of line 10, '
        'then its definition folds away.',
        (tester) async {
          await openPicker(tester, backend);
          await ctrlClickWord(tester, line42, 'model');
          final shown = theDefinition.evaluate().length;

          await tester.tapAt(pastTheEndOf(tester, line10));
          await letPageSettle(tester);

          expect(
            (shown: shown, definition: theDefinition.evaluate().length),
            (shown: 1, definition: 0),
          );
        },
      );

      testWidgets(
        'when the pointer rests on watch on line 12 until its tip shows, and the code is clicked past the end of line 10, '
        'then the tip folds away.',
        (tester) async {
          await openPicker(tester, backend);
          final mouse = await restOnWord(tester, line12, 'watch');
          addTearDown(mouse.removePointer);
          await tester.pump(Motion.hoverDelay);
          await letPageSettle(tester);
          final shown = theHover.evaluate().length;

          await tester.tapAt(pastTheEndOf(tester, line10));
          await letPageSettle(tester);

          expect(
            (shown: shown, tip: theHover.evaluate().length),
            (shown: 1, tip: 0),
          );
        },
      );
    },
  );

  group(
    'Given the review given the window, the picker picked, its code read by its language, which answers as slowly as each test holds it,',
    () {
      late FakeBackend backend;

      setUp(() => backend = pickerBackend());

      testWidgets(
        'when model on line 42 is clicked with Ctrl held while its definition is on its way, '
        'then its card stands under line 42 once it has grown, Definition its head, with no lines yet.',
        (tester) async {
          final held = Completer<void>();
          addTearDown(held.complete);
          backend.reviewLanguageHeld[modelAt] = held.future;
          await openPicker(tester, backend);

          await ctrlClickOnly(tester, line42, 'model');
          await tester.pump(motionLimit);

          expect(
            (
              head: find
                  .descendant(
                    of: theDefinition,
                    matching: find.text('Definition'),
                  )
                  .evaluate()
                  .length,
              lines: definitionLines(tester).length,
              under:
                  tester.getRect(theDefinition).top >=
                  tester.getBottomLeft(codeLine(line42)).dy,
            ),
            (head: 1, lines: 0, under: true),
          );
        },
      );

      testWidgets(
        'when model on line 42 is clicked with Ctrl held while its definition is on its way, '
        "then its card holds still bars under its head, as many as a definition in the review's repository shows, and no line.",
        (tester) async {
          final held = Completer<void>();
          addTearDown(held.complete);
          backend.reviewLanguageHeld[modelAt] = held.future;
          await openPicker(tester, backend);

          await ctrlClickOnly(tester, line42, 'model');
          await tester.pump(motionLimit);

          final bars = barsIn(theDefinition);
          expect(
            (
              bars: bars.evaluate().length,
              lines: definitionLines(tester).length,
              under:
                  tester.getTopLeft(bars.first).dy >
                  tester
                      .getBottomLeft(
                        find.descendant(
                          of: theDefinition,
                          matching: find.text('Definition'),
                        ),
                      )
                      .dy,
            ),
            (bars: peekLines, lines: 0, under: true),
          );
        },
      );

      testWidgets(
        'when model on line 42 is clicked with Ctrl held while its definition is on its way, and it comes, '
        'then midway its bars are fading out under its lines, its first line where its first bar stood.',
        (tester) async {
          final held = Completer<void>();
          backend.reviewLanguageHeld[modelAt] = held.future;
          await openPicker(tester, backend);
          await ctrlClickOnly(tester, line42, 'model');
          await tester.pump(motionLimit);

          held.complete();
          await untilItsLinesCome(tester);
          await tester.pump(midMotion);

          final bar = barsIn(theDefinition).first;
          final fading = opacityOf(tester, bar);
          expect(
            (
              fading: fading > 0 && fading < 1,
              where: tester
                  .getRect(
                    find
                        .descendant(
                          of: theDefinition,
                          matching: find.byType(ReviewPeekLine),
                        )
                        .first,
                  )
                  .contains(tester.getCenter(bar)),
            ),
            (fading: true, where: true),
          );
        },
      );

      testWidgets(
        'when model on line 42 is clicked with Ctrl held while its definition is on its way, and it comes, '
        'then midway its lines are fading in.',
        (tester) async {
          final held = Completer<void>();
          backend.reviewLanguageHeld[modelAt] = held.future;
          await openPicker(tester, backend);
          await ctrlClickOnly(tester, line42, 'model');
          await tester.pump(motionLimit);

          held.complete();
          await untilItsLinesCome(tester);
          await tester.pump(midMotion);
          final fading = definitionLineOpacityOf(tester);

          expect(fading, inExclusiveRange(0, 1));
        },
      );

      testWidgets(
        'when Widget on line 10 is clicked with Ctrl held while its definition in the SDK is on its way, and it comes, '
        "then midway its card is gliding from its room to its one line's height.",
        (tester) async {
          final held = Completer<void>();
          backend.reviewLanguageHeld[widgetAt] = held.future;
          await openPicker(tester, backend);
          await ctrlClickOnly(tester, line10, 'Widget');
          await tester.pump(motionLimit);
          final room = tester.getSize(theDefinition).height;

          held.complete();
          await untilItsLinesCome(tester);
          await tester.pump(midMotion);
          final midway = tester.getSize(theDefinition).height;
          await letPageSettle(tester);
          final settled = tester.getSize(theDefinition).height;

          expect(midway, inExclusiveRange(settled, room));
        },
      );

      testWidgets(
        'when state on line 43, which has no definition, is clicked with Ctrl held while its language looks, and it finds none, '
        'then the card that stood says state has no definition, with no Try again (A251).',
        (tester) async {
          final held = Completer<void>();
          backend.reviewLanguageHeld[stateAt] = held.future;
          await openPicker(tester, backend);
          await ctrlClickOnly(tester, line43, 'state');
          await tester.pump(motionLimit);
          final stood = theDefinition.evaluate().length;

          held.complete();
          await letPageSettle(tester);

          expect(
            (
              stood: stood,
              definition: theDefinition.evaluate().length,
              none: inDefinition(stateHasNone),
              again: find
                  .descendant(
                    of: theDefinition,
                    matching: find.byTooltip('Try again'),
                  )
                  .evaluate()
                  .length,
            ),
            (stood: 1, definition: 1, none: 1, again: 0),
          );
        },
      );

      testWidgets(
        'when state on line 43, which has no definition, is clicked with Ctrl held, and the server is then lost, '
        'then the card still says state has no definition, not that it waits for the server (A251).',
        (tester) async {
          await openPicker(tester, backend);
          await ctrlClickWord(tester, line43, 'state');

          backend.loseServer(after: const Duration(seconds: 3));
          await deliver(tester);

          expect(
            (
              none: inDefinition(stateHasNone),
              waiting: inDefinition('Waiting for the server'),
            ),
            (none: 1, waiting: 0),
          );
        },
      );

      testWidgets(
        'when state on line 43, which has no definition, is clicked with Ctrl held, '
        "then in its card Ruddr's face stands still at its size, over the words saying state has no definition, with no Try again (L373).",
        (tester) async {
          await openPicker(tester, backend);

          await ctrlClickWord(tester, line43, 'state');

          final face = find.descendant(
            of: theDefinition,
            matching: find.byType(WaitFace),
          );
          expect(
            (
              chat: tester.widget<WaitFace>(face).chat,
              working: tester.widget<WaitFace>(face).working,
              size: tester.widget<WaitFace>(face).size,
              over:
                  tester.getBottomLeft(face).dy <=
                  tester
                      .getTopLeft(
                        find.descendant(
                          of: theDefinition,
                          matching: find.text(stateHasNone),
                        ),
                      )
                      .dy,
              again: find
                  .descendant(
                    of: theDefinition,
                    matching: find.byTooltip('Try again'),
                  )
                  .evaluate()
                  .length,
            ),
            (
              chat: null,
              working: false,
              size: OnItsWayFace.sizeOn(phone: false),
              over: true,
              again: 0,
            ),
          );
        },
      );

      testWidgets(
        'when the pointer rests on state on line 43, Ctrl goes down until its language has found it no definition, and state is clicked, '
        'then its card says state has no definition from the first frame it stands (A251).',
        (tester) async {
          await openPicker(tester, backend);
          final mouse = await restOnWord(tester, line43, 'state');
          addTearDown(mouse.removePointer);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await letPageSettle(tester);
          final asked = backend.reviewDefinitionsAsked.toList();

          await mouse.down(wordIn(tester, codeTextOf(line43), 'state'));
          await mouse.up();
          await tester.pump();
          final first = inDefinition(stateHasNone);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);

          expect(
            (asked: asked.length, at: asked.firstOrNull, first: first),
            (asked: 1, at: stateAt, first: 1),
          );
        },
      );

      testWidgets(
        "when model on line 42 is clicked with Ctrl held, then state on line 43 of its definition, which has none, "
        'then the card says state has no definition, with Back (A251).',
        (tester) async {
          await openPicker(tester, backend);
          await ctrlClickWord(tester, line42, 'model');

          await tester.tapAt(
            wordIn(tester, definitionLineText(43).last, 'state'),
          );
          await letPageSettle(tester);

          expect(
            (
              none: inDefinition(stateHasNone),
              back: find
                  .descendant(
                    of: theDefinition,
                    matching: find.bySemanticsLabel('Back'),
                  )
                  .evaluate()
                  .length,
            ),
            (none: 1, back: 1),
          );
        },
      );

      testWidgets(
        "when model on line 42 is clicked with Ctrl held, then state on line 43 of its definition, which has none, and then Back, "
        "then the card shows model's definition again, picker.dart's line 41 marked (A251).",
        (tester) async {
          await openPicker(tester, backend);
          await ctrlClickWord(tester, line42, 'model');
          await tester.tapAt(
            wordIn(tester, definitionLineText(43).last, 'state'),
          );
          await letPageSettle(tester);

          await tester.tap(
            find.descendant(
              of: theDefinition,
              matching: find.bySemanticsLabel('Back'),
            ),
          );
          await letPageSettle(tester);

          expect(inDefinition(stateHasNone), 0);
          expect(
            definitionLines(tester),
            contains('@41 void pick(Model model) {'),
          );
        },
      );

      testWidgets(
        'when the pointer rests on watch on line 12 for the hover delay while what its language says is on its way, '
        'then its tip stands, still bars in it where its words will be, which a screen reader reads as reading watch.',
        (tester) async {
          final held = Completer<void>();
          addTearDown(held.complete);
          backend.reviewLanguageHeld[watchAt] = held.future;
          await openPicker(tester, backend);

          final mouse = await restOnWord(tester, line12, 'watch');
          addTearDown(mouse.removePointer);
          await tester.pump(Motion.hoverDelay);
          await tester.pump(motionLimit);

          expect(
            (
              bars: barsIn(theHover).evaluate().isNotEmpty,
              said: find
                  .descendant(
                    of: theHover,
                    matching: find.bySemanticsLabel('Reading watch'),
                  )
                  .evaluate()
                  .length,
            ),
            (bars: true, said: 1),
          );
        },
      );
      testWidgets(
        "when model on line 42 is clicked with Ctrl held while its definition is on its way, and the server doesn't answer in 20 s, "
        "then its card stands, saying it couldn't read model's definition, and why.",
        (tester) async {
          final held = Completer<void>();
          backend.reviewLanguageHeld[modelAt] = held.future;
          await openPicker(tester, backend);
          await ctrlClickOnly(tester, line42, 'model');
          await tester.pump(motionLimit);

          held.completeError(
            TimeoutException('Not answered', const Duration(seconds: 20)),
          );
          await letPageSettle(tester);

          expect(
            (
              definition: theDefinition.evaluate().length,
              failed: inDefinition("Couldn't read model's definition"),
              why: inDefinition("The server didn't answer in 20 s"),
            ),
            (definition: 1, failed: 1, why: 1),
          );
        },
      );

      testWidgets(
        "when model on line 42 is clicked with Ctrl held, the server doesn't answer in 20 s, and the line saying so is clicked, "
        'then its definition is read again, and its lines come.',
        (tester) async {
          final held = Completer<void>();
          backend.reviewLanguageHeld[modelAt] = held.future;
          await openPicker(tester, backend);
          await ctrlClickOnly(tester, line42, 'model');
          await tester.pump(motionLimit);
          held.completeError(
            TimeoutException('Not answered', const Duration(seconds: 20)),
          );
          await letPageSettle(tester);
          backend.reviewLanguageHeld.remove(modelAt);

          await tester.tap(
            find.descendant(
              of: theDefinition,
              matching: find.text("Couldn't read model's definition"),
            ),
          );
          await letPageSettle(tester);

          expect(
            definitionLines(tester),
            contains('@41 void pick(Model model) {'),
          );
        },
      );

      testWidgets(
        "when the pointer rests on watch on line 12 for the hover delay, and the server doesn't answer in 20 s what its language says, "
        "then its tip says it couldn't read watch, and why.",
        (tester) async {
          final held = Completer<void>();
          backend.reviewLanguageHeld[watchAt] = held.future;
          await openPicker(tester, backend);
          final mouse = await restOnWord(tester, line12, 'watch');
          addTearDown(mouse.removePointer);
          await tester.pump(Motion.hoverDelay);
          await tester.pump(motionLimit);

          held.completeError(
            TimeoutException('Not answered', const Duration(seconds: 20)),
          );
          await letPageSettle(tester);

          expect(
            (
              failed: inHover("Couldn't read watch"),
              why: inHover("The server didn't answer in 20 s"),
            ),
            (failed: 1, why: 1),
          );
        },
      );

      testWidgets(
        "when model on line 42 is clicked with Ctrl held while its definition is on its way, and the server doesn't answer in 20 s, "
        "then in its card Ruddr's face stands still at its size, over the words saying it couldn't read model's definition.",
        (tester) async {
          final held = Completer<void>();
          backend.reviewLanguageHeld[modelAt] = held.future;
          await openPicker(tester, backend);
          await ctrlClickOnly(tester, line42, 'model');
          await tester.pump(motionLimit);

          held.completeError(
            TimeoutException('Not answered', const Duration(seconds: 20)),
          );
          await letPageSettle(tester);

          final face = find.descendant(
            of: theDefinition,
            matching: find.byType(WaitFace),
          );
          expect(
            (
              chat: tester.widget<WaitFace>(face).chat,
              working: tester.widget<WaitFace>(face).working,
              size: tester.widget<WaitFace>(face).size,
              over:
                  tester.getBottomLeft(face).dy <=
                  tester
                      .getTopLeft(
                        find.descendant(
                          of: theDefinition,
                          matching: find.text(
                            "Couldn't read model's definition",
                          ),
                        ),
                      )
                      .dy,
            ),
            (
              chat: null,
              working: false,
              size: OnItsWayFace.sizeOn(phone: false),
              over: true,
            ),
          );
        },
      );

      testWidgets(
        "when the pointer rests on watch on line 12 for the hover delay, and the server doesn't answer in 20 s what its language says, "
        "then in its tip Ruddr's face stands still at its size, over the words saying it couldn't read watch.",
        (tester) async {
          final held = Completer<void>();
          backend.reviewLanguageHeld[watchAt] = held.future;
          await openPicker(tester, backend);
          final mouse = await restOnWord(tester, line12, 'watch');
          addTearDown(mouse.removePointer);
          await tester.pump(Motion.hoverDelay);
          await tester.pump(motionLimit);

          held.completeError(
            TimeoutException('Not answered', const Duration(seconds: 20)),
          );
          await letPageSettle(tester);

          final face = find.descendant(
            of: theHover,
            matching: find.byType(WaitFace),
          );
          expect(
            (
              chat: tester.widget<WaitFace>(face).chat,
              working: tester.widget<WaitFace>(face).working,
              size: tester.widget<WaitFace>(face).size,
              over:
                  tester.getBottomLeft(face).dy <=
                  tester
                      .getTopLeft(
                        find.descendant(
                          of: theHover,
                          matching: find.text("Couldn't read watch"),
                        ),
                      )
                      .dy,
            ),
            (
              chat: null,
              working: false,
              size: OnItsWayFace.sizeOn(phone: false),
              over: true,
            ),
          );
        },
      );

      testWidgets(
        "when the pointer rests on watch on line 12 for the hover delay, leaves, comes back for its words, which come, and the first read then fails, "
        'then its tip stays, with its words.',
        (tester) async {
          final first = Completer<void>();
          backend.reviewLanguageHeld[watchAt] = first.future;
          await openPicker(tester, backend);
          final mouse = await restOnWord(tester, line12, 'watch');
          addTearDown(mouse.removePointer);
          await tester.pump(Motion.hoverDelay);
          await tester.pump(const Duration(milliseconds: 500));
          await mouse.moveTo(Offset.zero);
          await tester.pump(const Duration(milliseconds: 120));
          await letPageSettle(tester);
          backend.reviewLanguageHeld.remove(watchAt);
          await mouse.moveTo(wordIn(tester, codeTextOf(line12), 'watch'));
          await tester.pump(Motion.hoverDelay);
          await letPageSettle(tester);

          first.completeError(
            TimeoutException('Not answered', const Duration(seconds: 20)),
          );
          await letPageSettle(tester);

          expect(
            (
              tip: theHover.evaluate().length,
              words: find
                  .descendant(
                    of: theHover,
                    matching: find.textContaining(
                      'Returns the value of a provider',
                      findRichText: true,
                    ),
                  )
                  .evaluate()
                  .length,
            ),
            (tip: 1, words: 1),
          );
        },
      );
    },
  );

  group(
    "Given the review given the window, the picker picked, its code read by its language, and a server that gives its files' texts by their blobs,",
    () {
      late FakeBackend backend;

      setUp(() => backend = pickerBackend()..sendsTexts = true);

      testWidgets(
        'when model on line 42 is clicked with Ctrl held, '
        "then its definition's lines stand, none of them read from the server.",
        (tester) async {
          await openPicker(tester, backend);

          await ctrlClickWord(tester, line42, 'model');

          expect(
            (
              defined: definitionLines(
                tester,
              ).contains('@41 void pick(Model model) {'),
              read: backend.reviewLinesRead.length,
            ),
            (defined: true, read: 0),
          );
        },
      );
    },
  );
}
