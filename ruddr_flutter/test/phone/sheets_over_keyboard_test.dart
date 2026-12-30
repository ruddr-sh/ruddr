import 'package:flutter_test/flutter_test.dart';

import '../support/boxes_on_phone.dart';
import '../support/phone.dart';
import '../support/semantics.dart';

// The sheets where you write keep the line you write and their button whole
// over the phone's keyboard with it on its side, down to what a 300 px one
// leaves (L686; phone.md, *While you write, your words and their button come
// first*). boxes_over_keyboard_test.dart holds them upright.

void main() {
  readsSemantics();

  group(
    "Given a new note on a review's line open in its sheet on the phone, its status bar 24 px tall,",
    () {
      testWidgets(
        'when you write ten lines in its box with the phone on its side, 915 wide and 412 tall, over a keyboard 200 px tall and then with it down, '
        'then its box, the line you write, its Add note and its Cancel stay whole in sight.',
        (tester) async {
          final box = await openReviewNote(tester);

          final gone = await writeTen(
            tester,
            box,
            size: phoneSideways,
            keyboard: 200,
            statusBar: 24,
          );

          expect(gone, isEmpty);
        },
      );

      testWidgets(
        'when you write ten lines in its box with the phone on its side, 915 wide and 412 tall, over a keyboard 263 px tall and then with it down, '
        'then its box, the line you write, its Add note and its Cancel stay whole in sight.',
        (tester) async {
          final box = await openReviewNote(tester);

          final gone = await writeTen(
            tester,
            box,
            size: phoneSideways,
            keyboard: 263,
            statusBar: 24,
          );

          expect(gone, isEmpty);
        },
      );

      testWidgets(
        'when you write ten lines in its box with the phone on its side, 915 wide and 412 tall, over a keyboard 300 px tall and then with it down, '
        'then its box, the line you write, its Add note and its Cancel stay whole in sight.',
        (tester) async {
          final box = await openReviewNote(tester);

          final gone = await writeTen(
            tester,
            box,
            size: phoneSideways,
            keyboard: 300,
            statusBar: 24,
          );

          expect(gone, isEmpty);
        },
      );
    },
  );

  group("Given Post review's sheet open on the phone, its status bar 24 px tall,", () {
    testWidgets(
      'when you write ten lines in its box with the phone on its side, 915 wide and 412 tall, over a keyboard 200 px tall and then with it down, '
      'then its box, the line you write and its Post review stay whole in sight.',
      (tester) async {
        final box = await openSummary(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneSideways,
          keyboard: 200,
          statusBar: 24,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box with the phone on its side, 915 wide and 412 tall, over a keyboard 263 px tall and then with it down, '
      'then its box, the line you write and its Post review stay whole in sight.',
      (tester) async {
        final box = await openSummary(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneSideways,
          keyboard: 263,
          statusBar: 24,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box with the phone on its side, 915 wide and 412 tall, over a keyboard 300 px tall and then with it down, '
      'then the line you write and its Post review stay whole in sight.',
      (tester) async {
        final box = await openSummary(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneSideways,
          keyboard: 300,
          statusBar: 24,
          // The two take more than that leaves: the ground over the box's
          // line goes.
          ground: false,
        );

        expect(gone, isEmpty);
      },
    );
  });

  group(
    "Given an issue's reply open in its sheet on the phone, its status bar 24 px tall,",
    () {
      testWidgets(
        'when you write ten lines in its box with the phone on its side, 915 wide and 412 tall, over a keyboard 200 px tall and then with it down, '
        'then its box, the line you write and its Post reply stay whole in sight.',
        (tester) async {
          final box = await openIssueReply(tester);

          final gone = await writeTen(
            tester,
            box,
            size: phoneSideways,
            keyboard: 200,
            statusBar: 24,
          );

          expect(gone, isEmpty);
        },
      );

      testWidgets(
        'when you write ten lines in its box with the phone on its side, 915 wide and 412 tall, over a keyboard 263 px tall and then with it down, '
        'then its box, the line you write and its Post reply stay whole in sight.',
        (tester) async {
          final box = await openIssueReply(tester);

          final gone = await writeTen(
            tester,
            box,
            size: phoneSideways,
            keyboard: 263,
            statusBar: 24,
          );

          expect(gone, isEmpty);
        },
      );

      testWidgets(
        'when you write ten lines in its box with the phone on its side, 915 wide and 412 tall, over a keyboard 300 px tall and then with it down, '
        'then its box, the line you write and its Post reply stay whole in sight.',
        (tester) async {
          final box = await openIssueReply(tester);

          final gone = await writeTen(
            tester,
            box,
            size: phoneSideways,
            keyboard: 300,
            statusBar: 24,
          );

          expect(gone, isEmpty);
        },
      );
    },
  );

  group("Given Ask an agent's sheet open on the phone, its status bar 24 px tall,", () {
    testWidgets(
      'when you write ten lines in its box with the phone on its side, 915 wide and 412 tall, over a keyboard 200 px tall and then with it down, '
      'then its box, the line you write and its New reviewer stay whole in sight.',
      (tester) async {
        final box = await openAsk(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneSideways,
          keyboard: 200,
          statusBar: 24,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box with the phone on its side, 915 wide and 412 tall, over a keyboard 263 px tall and then with it down, '
      'then its box, the line you write and its New reviewer stay whole in sight.',
      (tester) async {
        final box = await openAsk(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneSideways,
          keyboard: 263,
          statusBar: 24,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box with the phone on its side, 915 wide and 412 tall, over a keyboard 300 px tall and then with it down, '
      'then the line you write and its New reviewer stay whole in sight.',
      (tester) async {
        final box = await openAsk(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneSideways,
          keyboard: 300,
          statusBar: 24,
          // The two take more than that leaves: the ground over the box's
          // line goes.
          ground: false,
        );

        expect(gone, isEmpty);
      },
    );
  });

  testWidgets(
    "Given Start's sheet open over a project's issues on the phone, its status bar 24 px tall, "
    'when you write ten lines in its box with the phone on its side, 915 wide and 412 tall, over a keyboard 300 px tall, '
    'then the issues under it give way to what the keyboard leaves, nothing overflowing.',
    (tester) async {
      final box = await openStartBox(tester);

      await writeOverKeyboard(
        tester,
        box,
        size: phoneSideways,
        keyboard: 300,
        statusBar: 24,
      );

      expect(tester.takeException(), isNull);
    },
  );
}
