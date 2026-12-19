import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/decision_thread.dart';

import '../support/decision_fixtures.dart';
import '../support/images.dart';
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';
import '../support/semantics.dart';

// A decision's own boxes take images on the phone too (S192): its screen's
// note field and its answer sheet's, each its clip attaching an image that
// goes with what it gives, kept with the decision's chat's (S84).

/// A screenshot of Search's empty state, as the clip picks it.
final screen = searchScreen();

/// The screenshot the clip picks, by its file's name.
final picked = YourImage(name: 'search-today.png', bytes: screen);

/// Taps [clip], a box's, and lets the image it picks come in.
Future<void> attachWith(WidgetTester tester, Finder clip) async {
  await tester.tap(clip);
  await tester.pump();
  await tester.pump();
}

void main() {
  readsSemantics();

  group(
    'Given P13 the one decision waiting on you, open on its own screen, the clip picking a screenshot,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PhoneDecisionPage.backend(
          decisions: PhoneDecisionPage.p13Alone,
        ),
      );

      testWidgets(
        "when Which tab first? is written in its note field, the screenshot attached with the field's clip and Send tapped, "
        'then the server keeps your note on the question with the screenshot, by its name, its marker a token where it stood, the space after it kept.',
        (tester) async {
          await showPhoneDecision(
            tester,
            backend,
            PhoneDecisionPage.p13.id,
            overrides: [
              GivenImages(files: [picked]).override,
            ],
          );

          await tester.enterText(
            onDecision(find.byType(EditableText)),
            'Which tab first?',
          );
          await tester.pump();
          await attachWith(
            tester,
            onDecision(find.bySemanticsLabel('Attach an image')),
          );
          await tapAndSettle(tester, onDecision(find.bySemanticsLabel('Send')));

          final (decision, note) = backend.decided.single;
          expect(
            (decision, note.kind, note.text),
            (
              PhoneDecisionPage.p13.id,
              DecisionEntryKind.note,
              'Which tab first? [image 1] ',
            ),
          );
          expect(backend.sentImages, [(DecisionsPage.designPages.id, picked)]);
        },
      );

      testWidgets(
        "when Which tab first? is written in its note field, the screenshot attached with the field's clip and Send tapped, "
        "then P13's thread shows the screenshot under your words.",
        (tester) async {
          await showPhoneDecision(
            tester,
            backend,
            PhoneDecisionPage.p13.id,
            overrides: [
              GivenImages(files: [picked]).override,
            ],
          );

          await tester.enterText(
            onDecision(find.byType(EditableText)),
            'Which tab first?',
          );
          await tester.pump();
          await attachWith(
            tester,
            onDecision(find.bySemanticsLabel('Attach an image')),
          );
          await tapAndSettle(tester, onDecision(find.bySemanticsLabel('Send')));

          expect(
            imageOf(screen, within: onDecision(find.byType(DecisionThread))),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when A is chosen, As drawn. written in the answer sheet, the screenshot attached with the sheet's clip and Answer tapped, "
        'then the server keeps your answer of A with your words and the screenshot, by its name, the space after its token kept.',
        (tester) async {
          await showPhoneDecision(
            tester,
            backend,
            PhoneDecisionPage.p13.id,
            overrides: [
              GivenImages(files: [picked]).override,
            ],
          );

          await chooseOn(tester, option: 'A', pages: 1);
          await tester.enterText(
            inSheet(find.byType(EditableText)),
            'As drawn.',
          );
          await tester.pump();
          await attachWith(
            tester,
            inSheet(find.bySemanticsLabel('Attach an image')),
          );
          await tapAndSettle(tester, inSheet(find.text('Answer')));

          final (_, answer) = backend.decided.single;
          expect(
            (answer.kind, answer.options.single, answer.text),
            (DecisionEntryKind.answer, 'A', 'As drawn. [image 1] '),
          );
          expect(backend.sentImages, [(DecisionsPage.designPages.id, picked)]);
        },
      );

      testWidgets(
        "when A is chosen, As drawn. written in the answer sheet, the screenshot attached with the sheet's clip, Answer tapped and P13 opened again, "
        "then P13's thread shows the screenshot under your answer's words.",
        (tester) async {
          await showPhoneDecision(
            tester,
            backend,
            PhoneDecisionPage.p13.id,
            overrides: [
              GivenImages(files: [picked]).override,
            ],
          );

          await chooseOn(tester, option: 'A', pages: 1);
          await tester.enterText(
            inSheet(find.byType(EditableText)),
            'As drawn.',
          );
          await tester.pump();
          await attachWith(
            tester,
            inSheet(find.bySemanticsLabel('Attach an image')),
          );
          await tapAndSettle(tester, inSheet(find.text('Answer')));
          // Your answer takes P13's screen away, as it passes on.
          await openPhoneDecision(tester, PhoneDecisionPage.p13.id);

          expect(
            imageOf(screen, within: onDecision(find.byType(DecisionThread))),
            findsOneWidget,
          );
        },
      );
    },
  );
}
