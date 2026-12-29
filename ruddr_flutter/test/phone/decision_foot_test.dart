import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/composer.dart'
    show MessageBox, SendButton;
import 'package:ruddr_flutter/src/shell/decision_field.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../shell/page_answers_test.dart' show p9A, p9Answered;
import '../shell/page_margin_test.dart' show webWith;
import '../shell/page_one_margin_test.dart' show marginBackend;
import '../shell/page_settled_questions_test.dart' show p9Settled;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart' as phone;
import '../support/phone_decision_fixtures.dart';
import '../support/semantics.dart';
import 'page_answers_test.dart' show openP9InItsSheet, startOnPhone;
import 'page_notes_test.dart' show inSheet, n1OnPhone, n4OnPhone;
import 'page_settled_questions_test.dart' show openList, p9Row, resolvedInSheet;

// A decision has one foot on the phone (A418; design page 108, small-r3's
// foot): in a page's sheet as on its own screen, the box takes the whole
// width for your words, its ↑ sends them as a note on the question, and
// what answers stands under it, wide: Answer with what you picked, which
// takes your words with it, or a check's Approve. The pin's chip and the
// line of who waits go from the sheet: its head says it.

/// P9's option B, as the sheet lists it.
const p9B = 'In the App tab';

/// What you write on P9 in these tests.
const overlaySized = 'Overlay, sized as the window.';

/// A phone 360 points wide, and how tall its keyboard rises.
const narrowPhone = Size(360, 800);
const keyboard = 300.0;

/// The decisions page with [question] open on it, its view [view], as
/// the page's card opens it.
FakeBackend pageWith(Decision question, {DecisionView? view}) =>
    PagesPage.backend(
      row: PagesPage.page.copyWith(seenVersion: 1),
      questions: [question],
    )..tellView(question.id, view ?? PagesPage.p9View);

/// P9 as a check, its question and context alone, answered with
/// [answer].
Decision p9CheckOf(CheckAnswer answer) => Decision(
  id: PagesPage.p9.id,
  project: PagesPage.p9.project,
  topic: PagesPage.p9.topic,
  code: PagesPage.p9.code,
  chat: PagesPage.p9.chat,
  state: DecisionState.waiting,
  kind: DecisionKind.check,
  checkAnswer: answer,
  latestVersion: 1,
  openedAt: PagesPage.p9.openedAt,
  pageAt: PagesPage.p9.pageAt,
  pageOn: PagesPage.p9.pageOn,
  fromNote: PagesPage.p9.fromNote,
  watchedUpTo: 1,
);

/// A check's view: P9's question and context, and no options.
final p9CheckView = DecisionView(
  version: 1,
  thread: PagesPage.p9View.thread,
  blocks: [
    for (final block in PagesPage.p9View.blocks)
      if (block.id == 'q' || block.id == 'ctx') block,
  ],
);

/// The foot of the question the sheet shows.
Finder get sheetFoot => inSheet(find.byType(DecisionFoot));

/// What [finder] finds in [sheetFoot].
Finder inFoot(Finder finder) =>
    find.descendant(of: sheetFoot, matching: finder);

/// The box's field in the sheet's foot.
Finder get sheetBox => inFoot(find.byType(EditableText));

/// The box's ↑ in the sheet's foot.
Finder get sheetArrow => inFoot(find.byType(SendButton));

/// The button [label] in the sheet's foot.
Finder footButton(String label) => inFoot(find.widgetWithText(Button, label));

/// The box itself in the sheet's foot, round its field.
Finder get sheetBoxWhole => inFoot(find.byType(MessageBox));

/// Taps the option titled [title] in the sheet, brought into sight.
Future<void> pickInSheet(WidgetTester tester, String title) async {
  final option = inSheet(find.text(title));
  await tester.ensureVisible(option);
  await settle(tester);
  await tester.tap(option);
  await letPageSettle(tester);
}

/// Writes [words] in the sheet's box.
Future<void> writeInSheet(WidgetTester tester, String words) async {
  await tester.enterText(sheetBox, words);
  await tester.pump();
}

/// What the sheet's box holds.
String boxWords(WidgetTester tester) =>
    tester.widget<EditableText>(sheetBox).controller.text;

void main() {
  readsSemantics();

  group(
    'Given Design pages open on the phone, P9 whole in its sheet, a question of one choice, A or B,',
    () {
      late FakeBackend backend;

      setUp(() => backend = pageWith(PagesPage.p9));

      Future<void> show(WidgetTester tester) async {
        await startOnPhone(tester, backend);
        await openP9InItsSheet(tester);
      }

      testWidgets(
        'when nothing is picked, '
        'then its foot is the box with its ↑, nothing answering under it, with no chip and no line of who waits (design page 108, 1).',
        (tester) async {
          await show(tester);

          expect(
            (
              arrows: sheetArrow.evaluate().length,
              answers: inFoot(find.textContaining('Answer')).evaluate().length,
              chips: inSheet(find.text('question')).evaluate().length,
              waits: inSheet(
                find.textContaining('waits for it'),
              ).evaluate().length,
            ),
            (arrows: 1, answers: 0, chips: 0, waits: 0),
          );
        },
      );

      testWidgets('when "$overlaySized" is written and its ↑ tapped, '
          'then the server takes it as a note on the question.', (
        tester,
      ) async {
        await show(tester);

        await writeInSheet(tester, overlaySized);
        await phone.tapAndSettle(tester, sheetArrow);

        final (id, note) = backend.decided.single;
        expect(
          (id: id, kind: note.kind, pin: note.pin, text: note.text),
          (
            id: PagesPage.p9.id,
            kind: DecisionEntryKind.note,
            pin: 'q',
            text: overlaySized,
          ),
        );
      });

      testWidgets(
        'when B is picked, '
        'then the ↑ goes, and Answer B stands under the box, as wide as it (design page 108, 2).',
        (tester) async {
          await show(tester);

          await pickInSheet(tester, p9B);

          final box = tester.getRect(sheetBoxWhole);
          final answer = tester.getRect(footButton('Answer B'));
          expect(
            (
              arrows: sheetArrow.evaluate().length,
              under: answer.top >= box.bottom,
              left: answer.left,
              right: answer.right,
            ),
            (arrows: 0, under: true, left: box.left, right: box.right),
          );
        },
      );

      testWidgets('when "$overlaySized" is written, then B picked, '
          'then the box still holds the words, over Answer B.', (tester) async {
        await show(tester);

        await writeInSheet(tester, overlaySized);
        await pickInSheet(tester, p9B);

        expect(
          (
            words: boxWords(tester),
            answers: footButton('Answer B').evaluate().length,
          ),
          (words: overlaySized, answers: 1),
        );
      });

      testWidgets(
        'when B is picked, "$overlaySized" written, then B picked again, '
        'then the ↑ is back, nothing answers under the box, and it still holds the words.',
        (tester) async {
          await show(tester);

          await pickInSheet(tester, p9B);
          await writeInSheet(tester, overlaySized);
          await pickInSheet(tester, p9B);

          expect(
            (
              words: boxWords(tester),
              arrows: sheetArrow.evaluate().length,
              answers: inFoot(find.textContaining('Answer')).evaluate().length,
            ),
            (words: overlaySized, arrows: 1, answers: 0),
          );
        },
      );

      testWidgets(
        'when B is picked, "$overlaySized" written, and Answer B tapped, '
        'then the server takes P9 answered B, with the words.',
        (tester) async {
          await show(tester);

          await pickInSheet(tester, p9B);
          await writeInSheet(tester, overlaySized);
          await phone.tapAndSettle(tester, footButton('Answer B'));

          final (_, answer) = backend.decided.single;
          expect(
            (answered: p9Answered(backend).join(', '), words: answer.text),
            (answered: 'B', words: overlaySized),
          );
        },
      );

      testWidgets(
        'when B is picked, and Answer B tapped while the server holds it, '
        'then Answer B stands under the box as it gave it, and takes no tap (L197).',
        (tester) async {
          final takes = Completer<void>();
          backend.decidedAfter = takes.future;
          addTearDown(takes.complete);
          await show(tester);

          await pickInSheet(tester, p9B);
          await tester.tap(footButton('Answer B'));
          await tester.pump();

          expect(
            tester.widget<Button>(footButton('Answer B')).onPressed,
            isNull,
          );
        },
      );
    },
  );

  testWidgets(
    'Given Design pages open on the phone, P9 whole in its sheet, and a server that refuses answers to P9 as settled already, '
    'when B is picked, "$overlaySized" written, and Answer B tapped, '
    'then why it was not sent stands under the box, which holds the words again.',
    (tester) async {
      final backend = pageWith(PagesPage.p9);
      backend.refusals[PagesPage.p9.id] = 'P9 is settled already';
      await startOnPhone(tester, backend);
      await openP9InItsSheet(tester);

      await pickInSheet(tester, p9B);
      await writeInSheet(tester, overlaySized);
      await phone.tapAndSettle(tester, footButton('Answer B'));

      final notSent = inFoot(find.text('Not sent · P9 is settled already'));
      expect(
        (
          under: tester.getRect(notSent).top >= tester.getRect(sheetBox).bottom,
          words: boxWords(tester),
        ),
        (under: true, words: overlaySized),
      );
    },
  );

  testWidgets(
    'Given Design pages open on the phone, P9 whole in its sheet, a question of several choices, '
    'when A and B are picked, '
    'then Answer A, B stands under the box (design page 108, 2).',
    (tester) async {
      await startOnPhone(tester, pageWith(PagesPage.p9Several));
      await openP9InItsSheet(tester);

      await pickInSheet(tester, p9A);
      await pickInSheet(tester, p9B);

      expect(
        (
          answers: footButton('Answer A, B').evaluate().length,
          arrows: sheetArrow.evaluate().length,
        ),
        (answers: 1, arrows: 0),
      );
    },
  );

  testWidgets(
    'Given Design pages open on the phone, P9 whole in its sheet, a question of several choices, '
    'when A and B are picked, "$overlaySized" written, and Answer A, B tapped, '
    'then the server takes P9 answered A and B, with the words (design page 108, 2).',
    (tester) async {
      final backend = pageWith(PagesPage.p9Several);
      await startOnPhone(tester, backend);
      await openP9InItsSheet(tester);

      await pickInSheet(tester, p9A);
      await pickInSheet(tester, p9B);
      await writeInSheet(tester, overlaySized);
      await phone.tapAndSettle(tester, footButton('Answer A, B'));

      final (_, answer) = backend.decided.single;
      expect(
        (answered: p9Answered(backend).join(', '), words: answer.text),
        (answered: 'A, B', words: overlaySized),
      );
    },
  );

  testWidgets(
    'Given Design pages open on the phone, P9 a check to approve, '
    'when it shows whole in its sheet, '
    'then its box with its ↑ stands over Approve, as wide as the box (design page 108, 1).',
    (tester) async {
      await startOnPhone(
        tester,
        pageWith(p9CheckOf(CheckAnswer.approve), view: p9CheckView),
      );

      await openP9InItsSheet(tester);

      final box = tester.getRect(sheetBoxWhole);
      final approve = tester.getRect(footButton('Approve'));
      expect(
        (
          arrows: sheetArrow.evaluate().length,
          under: approve.top >= box.bottom,
          left: approve.left,
          right: approve.right,
        ),
        (arrows: 1, under: true, left: box.left, right: box.right),
      );
    },
  );

  testWidgets(
    "Given Design pages open on the phone, P9 settled on A, its page's sheet at its Resolved, "
    "when P9's row is tapped, "
    'then its foot is the box alone, to write to reopen it, its ↑ in it (A383).',
    (tester) async {
      final backend = marginBackend();
      backend.decisions = [
        for (final each in backend.decisions)
          each.id == PagesPage.p9.id ? p9Settled : each,
      ];
      await openList(tester, backend);
      await tester.tap(resolvedInSheet);
      await letPageSettle(tester);

      await tester.tap(p9Row);
      await letPageSettle(tester);

      expect(
        (
          hint: inFoot(find.text('Write to reopen it')).evaluate().length,
          arrows: sheetArrow.evaluate().length,
          buttons: inFoot(find.byType(Button)).evaluate().length,
        ),
        (hint: 1, arrows: 1, buttons: 0),
      );
    },
  );

  testWidgets(
    'Given Design pages open on the phone 360 points wide, P9 whole in its sheet, B picked, '
    'when a note of twenty lines is written with the keyboard up 300 points, '
    'then the box grew, standing whole in the sheet above the keyboard over Answer B, and its words scroll in it (L122).',
    (tester) async {
      await startPhoneWithPage(
        tester,
        pageWith(PagesPage.p9),
        webWith(n4: n4OnPhone, n1: n1OnPhone),
        size: narrowPhone,
      );
      await openP9InItsSheet(tester);
      await pickInSheet(tester, p9B);
      final empty = tester.getRect(sheetBoxWhole);

      await tester.tap(sheetBox);
      await raiseKeyboard(tester, keyboard);
      await writeInSheet(
        tester,
        [for (var line = 1; line <= 20; line++) 'Line $line.'].join('\n'),
      );
      await settle(tester);

      final box = tester.getRect(sheetBoxWhole);
      final answer = tester.getRect(footButton('Answer B'));
      final sheet = tester.getRect(theSheet);
      final words = tester
          .state<ScrollableState>(
            find.descendant(of: sheetBox, matching: find.byType(Scrollable)),
          )
          .position;
      expect(
        (
          grew: box.height > empty.height,
          inSheet: box.top >= sheet.top,
          aboveKeyboard: answer.bottom <= narrowPhone.height - keyboard,
          scrolls: words.maxScrollExtent > 0,
        ),
        (grew: true, inSheet: true, aboveKeyboard: true, scrolls: true),
      );
    },
  );

  testWidgets(
    "Given P13 on its own screen on the phone, at its question's page, "
    'when its foot shows, '
    "then it is the phone's one foot, as a page's sheet has it (design page 108, 1).",
    (tester) async {
      await phone.showPhoneDecision(
        tester,
        PhoneDecisionPage.backend(),
        PhoneDecisionPage.p13.id,
      );

      await settle(tester);

      expect(phone.onDecision(find.byType(DecisionFoot)), findsOneWidget);
    },
  );

  testWidgets(
    'Given Design pages open on the phone, P9 whole in its sheet, a question of several choices, '
    'when nothing is picked, '
    "then Answer none stands under the box, as wide as it, the box's ↑ off (A424).",
    (tester) async {
      await startOnPhone(tester, pageWith(PagesPage.p9Several));

      await openP9InItsSheet(tester);

      final box = tester.getRect(sheetBoxWhole);
      final none = tester.getRect(footButton('Answer none'));
      expect(
        (
          under: none.top >= box.bottom,
          left: none.left,
          right: none.right,
          sends: tester.widget<SendButton>(sheetArrow).onPressed,
        ),
        (under: true, left: box.left, right: box.right, sends: null),
      );
    },
  );

  testWidgets(
    "Given P13 on its own screen on the phone, at its question's page, "
    'when words are written, '
    'then its ↑, off until then, is on (A424).',
    (tester) async {
      await phone.showPhoneDecision(
        tester,
        PhoneDecisionPage.backend(),
        PhoneDecisionPage.p13.id,
      );
      bool on() =>
          tester
              .widget<SendButton>(phone.onDecision(find.byType(SendButton)))
              .onPressed !=
          null;
      final empty = on();

      await tester.enterText(phone.decisionField, overlaySized);
      await tester.pump();

      expect((empty: empty, written: on()), (empty: false, written: true));
    },
  );

  testWidgets(
    'Given Design pages open in a desktop window narrowed to 500 points, P9 whole in its sheet, '
    'when B is picked, '
    "then its foot is as the phone's, as the window's frame is: Answer B as wide as the box, no pin and no line of who waits.",
    (tester) async {
      await startPhoneWithPage(
        tester,
        pageWith(PagesPage.p9),
        webWith(n4: n4OnPhone, n1: n1OnPhone),
        size: const Size(500, 800),
      );
      await openP9InItsSheet(tester);

      await pickInSheet(tester, p9B);

      expect(
        (
          wide: tester.getSize(footButton('Answer B')).width,
          pins: inFoot(find.bySemanticsLabel(_pinSays)).evaluate().length,
          waits: inFoot(find.textContaining('waits for it')).evaluate().length,
        ),
        (wide: tester.getSize(sheetBoxWhole).width, pins: 0, waits: 0),
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given P13's screen on A's page, "
    'when you tap the dot of its question, '
    "then by motion.md's limit from its page turning its box rests at the foot, Answer gone.",
    (tester) async {
      await phone.showPhoneDecision(
        tester,
        PhoneDecisionPage.backend(),
        PhoneDecisionPage.p13.id,
      );
      await phone.swipeLeft(tester);
      double box() => tester.getRect(phone.decisionField).bottom;
      final overAnswer = box();

      await tester.tap(phone.onDecision(find.bySemanticsLabel('The question')));
      await phone.pumpUntilPagesTurn(tester);
      await tester.pump(motionLimit);
      final atLimit = box();
      await settle(tester);

      expect(box(), greaterThan(overAnswer));
      expect(atLimit, box());
    },
  );
}

/// What the desktop's pin says of itself.
final _pinSays = RegExp('^(Pinned to|Your words go with)');
