import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show YourImage;
import 'package:ruddr_flutter/src/shell/composer.dart' show SendButton;
import 'package:ruddr_flutter/src/shell/composer_images.dart' show ImageChips;
import 'package:ruddr_flutter/src/shell/decision_field.dart' show DecisionFoot;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show NewNoteCard, PagePhoneBar;
import 'package:ruddr_flutter/src/widgets/fold.dart' show Fold;
import 'package:ruddr_flutter/src/widgets/popover.dart' show SheetGrab;

import '../shell/page_margin_test.dart' show twoNotesBackend, webWith;
import '../support/app.dart';
import '../support/images.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneDrawing, setWindowSize;
import '../support/semantics.dart';
import '../support/system.dart';
import 'decision_foot_test.dart'
    show
        footButton,
        inFoot,
        p9B,
        pickInSheet,
        sheetBox,
        sheetBoxWhole,
        writeInSheet;
import 'page_screen_test.dart' show firstRulePressed, n1OnPhone, n4OnPhone;
import 'sideways_test.dart' show bars, setKeyboard;

// A page on a phone turned sideways, which keeps the phone's frame (L122):
// a question opened from its sheet opens whole there, the sheet taking up
// to three quarters of the page's room.

/// A phone turned sideways, as wide as a Pixel 7 is tall.
const sideways = Size(915, 412);

/// P9's box, at the foot of its question in the sheet: the phone's one
/// foot (A418).
Finder get p9Box => find.descendant(
  of: theSheet,
  matching: find.descendant(
    of: find.byType(DecisionFoot),
    matching: find.byType(EditableText),
  ),
);

/// The words of the new note being written in the sheet.
Finder get noteWords => find.descendant(
  of: theSheet,
  matching: find.descendant(
    of: find.byType(NewNoteCard),
    matching: find.byType(EditableText),
  ),
);

/// P9's row in the sheet's list of the page's threads.
Finder get p9Row =>
    find.descendant(of: theSheet, matching: find.textContaining('P9 · '));

/// The first of P9's options, in the sheet.
Finder get firstOption => find.descendant(
  of: theSheet,
  matching: find.text('An overlay with its own instance'),
);

/// Opens Design pages' page on a phone turned sideways, from its card, and
/// takes the sheet back to the page's threads, and waits out what that
/// moves; with what [overrides] give, as the images the clip picks.
Future<void> showThreadsSideways(
  WidgetTester tester, {
  List<Override> overrides = const [],
}) async {
  tester.view.padding = bars;
  tester.view.viewPadding = bars;
  await startPhoneWithPage(
    tester,
    twoNotesBackend(),
    webWith(n4: n4OnPhone, n1: n1OnPhone),
    size: sideways,
    overrides: overrides,
  );
  await showChat(tester, PagesPage.chat.id);
  await tester.tap(find.text('Open page'));
  await letPageSettle(tester);
  await backToTheList(tester);
}

/// Opens P9 from its row in the sheet of the page shown as
/// [showThreadsSideways] shows it, with what [overrides] give, and waits
/// out what that moves.
Future<void> openP9FromTheSheet(
  WidgetTester tester, {
  List<Override> overrides = const [],
}) async {
  await showThreadsSideways(tester, overrides: overrides);
  await tester.tap(p9Row);
  await letPageSettle(tester);
}

/// Opens P9 sideways from the sheet, as [openP9FromTheSheet] does, with
/// what [overrides] give, picks [p9B] in it, and puts the caret in P9's
/// box, the keyboard still down, and waits out what that moves.
Future<void> putTheCaretInB(
  WidgetTester tester, {
  List<Override> overrides = const [],
}) async {
  await openP9FromTheSheet(tester, overrides: overrides);
  await pickInSheet(tester, p9B);
  await tester.tap(sheetBox);
  await letPageSettle(tester);
}

/// Puts the caret in P9's box with [p9B] picked, as [putTheCaretInB]
/// does, with what [overrides] give, brings the keyboard up [keyboard] px
/// tall, and writes [words] there.
Future<void> writeOverTheKeyboard(
  WidgetTester tester, {
  required double keyboard,
  required String words,
  List<Override> overrides = const [],
}) async {
  await putTheCaretInB(tester, overrides: overrides);
  setKeyboard(tester, keyboard);
  await letPageSettle(tester);
  await writeInSheet(tester, words);
  await letPageSettle(tester);
}

/// Twenty lines of a draft.
final twentyLines = [
  for (var line = 1; line <= 20; line++) 'Draft line $line.',
].join('\n');

/// How many of the page's bars stand in sight.
int barsInSight() => find.byType(PagePhoneBar).evaluate().length;

/// The fold the page's bar stands in, which folds it away while you write
/// over the keyboard in a short window, and opens it again as the keyboard
/// goes (A418).
Finder get barFold => find
    .ancestor(of: find.byType(PagePhoneBar), matching: find.byType(Fold))
    .first;

/// How much of the page's bar its fold shows, of the bar's own height: 1
/// open, 0 folded away and out of sight.
double barShown(WidgetTester tester) => barsInSight() == 0
    ? 0
    : tester.getSize(barFold).height /
          tester.getSize(find.byType(PagePhoneBar)).height;

/// How many grabs the sheet holds.
int grabsInTheSheet() => find
    .descendant(of: theSheet, matching: find.byType(SheetGrab))
    .evaluate()
    .length;

/// Whether [finder]'s widget stands whole in sight in the sheet: inside it,
/// and inside each view that scrolls around it.
bool wholeInTheSheet(WidgetTester tester, Finder finder) {
  var sight = tester.getRect(theSheet);
  for (final view
      in find
          .ancestor(of: finder, matching: find.byType(Scrollable))
          .evaluate()) {
    final box = view.renderObject! as RenderBox;
    sight = sight.intersect(box.localToGlobal(Offset.zero) & box.size);
  }
  final rect = tester.getRect(finder);
  return rect.top >= sight.top - precisionErrorTolerance &&
      rect.bottom <= sight.bottom + precisionErrorTolerance;
}

void main() {
  readsSemantics();

  testWidgets(
    "Given Design pages' page on a phone turned sideways, its sheet on the page's threads, "
    "when P9's row in the sheet is tapped, "
    "then the sheet's head, P9's head, its question and its box show whole in it, nothing overflowing.",
    (tester) async {
      await showThreadsSideways(tester);

      await tester.tap(p9Row);
      await letPageSettle(tester);

      expect(tester.takeException(), isNull);
      expect(
        (
          nav: wholeInTheSheet(
            tester,
            find.descendant(of: theSheet, matching: find.text('1 of 1')),
          ),
          head: wholeInTheSheet(
            tester,
            find.descendant(of: theSheet, matching: find.text('Waits on you')),
          ),
          question: wholeInTheSheet(
            tester,
            find.descendant(
              of: theSheet,
              matching: find.text(PagesPage.p9Question),
            ),
          ),
          box: wholeInTheSheet(tester, p9Box),
        ),
        (nav: true, head: true, question: true, box: true),
      );
    },
  );

  testWidgets(
    "Given P9 opened from the sheet of Design pages' page on a phone turned sideways, "
    'when its body is scrolled to its first option, '
    'then that option shows whole in the sheet.',
    (tester) async {
      await openP9FromTheSheet(tester);

      await tester.ensureVisible(firstOption);
      await letPageSettle(tester);

      expect(wholeInTheSheet(tester, firstOption), isTrue);
    },
  );

  testWidgets(
    "Given P9 opened from the sheet of Design pages' page on a phone turned sideways, "
    'when the keyboard comes up 200 px tall, '
    'then its box stands whole above the keyboard, nothing overflowing.',
    (tester) async {
      await openP9FromTheSheet(tester);

      setKeyboard(tester, 200);
      await letPageSettle(tester);

      expect(tester.takeException(), isNull);
      final box = tester.getRect(p9Box);
      expect(box.bottom, lessThanOrEqualTo(sideways.height - 200));
      expect(wholeInTheSheet(tester, p9Box), isTrue);
    },
  );

  testWidgets(
    "Given P9 opened from the sheet of Design pages' page on a phone turned sideways, B picked, and the keyboard up 200 px tall, "
    'when twenty lines are written in its box, '
    "then its box stands whole over Answer B above the keyboard, the page's bar and the sheet's grab out of sight, nothing overflowing (L122, A418).",
    (tester) async {
      await writeOverTheKeyboard(tester, keyboard: 200, words: twentyLines);

      expect(tester.takeException(), isNull);
      final box = tester.getRect(sheetBoxWhole);
      final answer = tester.getRect(footButton('Answer B'));
      expect(
        (
          box: wholeInTheSheet(tester, sheetBoxWhole),
          overAnswer: box.bottom <= answer.top + precisionErrorTolerance,
          aboveKeyboard: answer.bottom <= sideways.height - 200,
          bars: barsInSight(),
          grabs: grabsInTheSheet(),
        ),
        (box: true, overAnswer: true, aboveKeyboard: true, bars: 0, grabs: 0),
      );
    },
  );

  testWidgets(
    "Given P9 opened from the sheet of Design pages' page on a phone turned sideways, B picked, the keyboard up 200 px tall, and twenty lines written in its box, "
    "when a screenshot is attached with its box's clip, "
    "then its box stands whole over Answer B, the screenshot's row in sight in it, nothing overflowing (L122, A418).",
    (tester) async {
      final screenshot = YourImage(
        name: 'search-today.png',
        bytes: searchScreen(),
      );
      await writeOverTheKeyboard(
        tester,
        keyboard: 200,
        words: twentyLines,
        overrides: [
          GivenImages(files: [screenshot]).override,
        ],
      );

      await tester.tap(inFoot(find.bySemanticsLabel('Attach an image')));
      // Its row opens over the words, and the box glides to the lines its
      // room then holds.
      await letPageSettle(tester);
      await letPageSettle(tester);

      expect(tester.takeException(), isNull);
      final box = tester.getRect(sheetBoxWhole);
      final answer = tester.getRect(footButton('Answer B'));
      expect(
        (
          box: wholeInTheSheet(tester, sheetBoxWhole),
          row: wholeInTheSheet(tester, inFoot(find.byType(ImageChips))),
          overAnswer: box.bottom <= answer.top + precisionErrorTolerance,
          aboveKeyboard: answer.bottom <= sideways.height - 200,
        ),
        (box: true, row: true, overAnswer: true, aboveKeyboard: true),
      );
    },
  );

  testWidgets(
    "Given P9 opened from the sheet of Design pages' page on a phone turned sideways, B picked, and Keep the bar. written in its box over the keyboard, 200 px tall, "
    'when the keyboard goes down, '
    "then the page's bar, the sheet's grab and its nav stand in sight again (A418).",
    (tester) async {
      await writeOverTheKeyboard(tester, keyboard: 200, words: 'Keep the bar.');

      setKeyboard(tester, 0);
      await letPageSettle(tester);

      expect(
        (
          bars: barsInSight(),
          underTheBar:
              tester.getRect(theSheet).top >=
              tester.getRect(find.byType(PagePhoneBar)).bottom -
                  precisionErrorTolerance,
          grabs: grabsInTheSheet(),
          nav: wholeInTheSheet(
            tester,
            find.descendant(of: theSheet, matching: find.text('1 of 1')),
          ),
        ),
        (bars: 1, underTheBar: true, grabs: 1, nav: true),
      );
    },
  );

  testWidgets(
    "Given P9 opened from the sheet of Design pages' page on a phone turned sideways, B picked, and Keep the bar. written in its box over the keyboard, 200 px tall, "
    'when the phone turns upright with the keyboard still up, 300 px tall, '
    "then the page's bar and the sheet's grab stand in sight again (A418).",
    (tester) async {
      await writeOverTheKeyboard(tester, keyboard: 200, words: 'Keep the bar.');

      setWindowSize(tester, phoneDrawing);
      tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 20);
      setKeyboard(tester, 300);
      await letPageSettle(tester);

      expect(
        (bars: barsInSight(), grabs: grabsInTheSheet()),
        (bars: 1, grabs: 1),
      );
    },
  );

  testWidgets(
    "Given P9 opened from the sheet of Design pages' page on a phone turned sideways, B picked, the caret in its box, and the phone turned upright with the keyboard up, 300 px tall, "
    'when the phone turns sideways again with the keyboard still up, 200 px tall, '
    "then the page's bar and the sheet's grab go out of sight (A418).",
    (tester) async {
      await putTheCaretInB(tester);
      setWindowSize(tester, phoneDrawing);
      tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 20);
      setKeyboard(tester, 300);
      await letPageSettle(tester);

      setWindowSize(tester, sideways);
      tester.view.viewPadding = bars;
      setKeyboard(tester, 200);
      await letPageSettle(tester);

      expect(
        (bars: barsInSight(), grabs: grabsInTheSheet()),
        (bars: 0, grabs: 0),
      );
    },
  );

  testWidgets(
    "Given P9 opened from the sheet of Design pages' page on a phone turned sideways, B picked, and the caret in its box, "
    'when the keyboard comes up 200 px tall, '
    "then the page's bar starts folding away (A418).",
    (tester) async {
      await putTheCaretInB(tester);

      setKeyboard(tester, 200);
      final shown = await eachFrame(tester, midMotion, () => barShown(tester));

      expect(shown.last, inExclusiveRange(0, 1));
    },
  );

  testWidgets(
    "Given P9 opened from the sheet of Design pages' page on a phone turned sideways, B picked, and the caret in its box, "
    'when the keyboard comes up 200 px tall, '
    "then within motion.md's limit the page's bar and the sheet's grab are out of sight, nothing moving (A418).",
    (tester) async {
      await putTheCaretInB(tester);

      setKeyboard(tester, 200);
      final frames = await eachFrame(
        tester,
        motionLimit,
        () => (
          bars: barsInSight(),
          grabs: grabsInTheSheet(),
          moving: moving(tester),
        ),
      );

      expect(frames.last, (bars: 0, grabs: 0, moving: false));
    },
  );

  testWidgets(
    "Given P9 opened from the sheet of Design pages' page on a phone turned sideways, B picked, and Keep the bar. written in its box over the keyboard, 200 px tall, "
    'when the keyboard goes down, '
    "then the page's bar starts opening again (A418).",
    (tester) async {
      await writeOverTheKeyboard(tester, keyboard: 200, words: 'Keep the bar.');

      setKeyboard(tester, 0);
      final shown = await eachFrame(tester, midMotion, () => barShown(tester));

      expect(shown.last, inExclusiveRange(0, 1));
    },
  );

  testWidgets(
    "Given P9 opened from the sheet of Design pages' page on a phone turned sideways, B picked, and Keep the bar. written in its box over the keyboard, 200 px tall, "
    'when the keyboard goes down, '
    "then within motion.md's limit the page's bar and the sheet's grab stand whole, nothing moving (A418).",
    (tester) async {
      await writeOverTheKeyboard(tester, keyboard: 200, words: 'Keep the bar.');

      setKeyboard(tester, 0);
      final frames = await eachFrame(
        tester,
        motionLimit,
        () => (
          bar: barShown(tester),
          grabs: grabsInTheSheet(),
          moving: moving(tester),
        ),
      );

      expect(frames.last, (bar: 1.0, grabs: 1, moving: false));
    },
  );

  testWidgets(
    "Given P9 opened from the sheet of Design pages' page on a phone turned sideways under reduced motion, B picked, and the caret in its box, "
    'when the keyboard comes up 200 px tall, '
    "then by the next frame the page's bar and the sheet's grab are out of sight, nothing moving (A418).",
    (tester) async {
      setReducedMotion(tester);
      await putTheCaretInB(tester);

      setKeyboard(tester, 200);
      // The keyboard's frame finds the box's room short, and the next takes
      // what stands over the foot out of sight.
      await tester.pump();
      await tester.pump();

      expect(
        (bars: barsInSight(), grabs: grabsInTheSheet(), moving: moving(tester)),
        (bars: 0, grabs: 0, moving: false),
      );
    },
  );

  testWidgets(
    "Given a new note begun on the first rule of Design pages' page on a phone turned sideways, the keyboard up 200 px tall, "
    'when twenty lines are written in it, '
    'then its words and their Send stand over the keyboard, nothing overflowing (A473).',
    (tester) async {
      final web = webWith(n4: n4OnPhone, n1: n1OnPhone);
      tester.view.padding = bars;
      tester.view.viewPadding = bars;
      await startPhoneWithPage(tester, twoNotesBackend(), web, size: sideways);
      await openPageIn(tester, id: PagesPage.id);
      web.shown.tell(firstRulePressed(web.shown.sizes.last));
      await letPageSettle(tester);
      setKeyboard(tester, 200);
      await letPageSettle(tester);

      await tester.enterText(noteWords, twentyLines);
      await letPageSettle(tester);

      expect(tester.takeException(), isNull);
      final send = find.descendant(
        of: theSheet,
        matching: find.byType(SendButton),
      );
      expect(
        (
          words: tester.getRect(noteWords).bottom <= sideways.height - 200,
          send: tester.getRect(send).bottom <= sideways.height - 200,
        ),
        (words: true, send: true),
      );
    },
  );
}
