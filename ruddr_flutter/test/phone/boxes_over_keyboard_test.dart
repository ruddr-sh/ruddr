import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart'
    show ChatThreads, NewThreadBox;
import 'package:ruddr_flutter/src/shell/composer.dart';

import '../support/boxes_on_phone.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import 'sideways_test.dart' show setKeyboard;

// Every box you write in on the phone stands whole over its keyboard, both
// ways up (L647): it takes the lines its room has and scrolls the rest, what
// sends its words and its thread's Resolve in sight. The quick note has none
// on the phone.

/// A small phone's window, upright.
const smallPhone = Size(360, 640);

void main() {
  readsSemantics();

  group('Given a chat open on the phone,', () {
    testWidgets(
      'when you write ten lines in its box on a phone 412 wide and 915 tall, over a keyboard 300 px tall and then with it down, '
      'then its box and its Send stay whole in sight.',
      (tester) async {
        final box = await openChatBox(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneDrawing,
          keyboard: 300,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box on a phone 360 wide and 640 tall, over a keyboard 260 px tall and then with it down, '
      'then its box and its Send stay whole in sight.',
      (tester) async {
        final box = await openChatBox(tester);

        final gone = await writeTen(
          tester,
          box,
          size: smallPhone,
          keyboard: 260,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box on a phone on its side, 915 wide and 412 tall, over a keyboard 200 px tall and then with it down, '
      'then its box and its Send stay whole in sight.',
      (tester) async {
        final box = await openChatBox(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneSideways,
          keyboard: 200,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you turn the phone on its side as you write ten lines in its box, with its keyboard up and as that goes and comes back, '
      'then its box and its Send stay whole in sight.',
      (tester) async {
        final box = await openChatBox(tester);

        final gone = await turnAsYouWrite(tester, box);

        expect(gone, isEmpty);
      },
    );
  });

  group("Given a thread's card open in a chat's Threads on the phone,", () {
    testWidgets(
      'when you write ten lines in its box on a phone 412 wide and 915 tall, over a keyboard 300 px tall and then with it down, '
      'then its box and its Send stay whole in sight.',
      (tester) async {
        final box = await openThreadCard(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneDrawing,
          keyboard: 300,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box on a phone 360 wide and 640 tall, over a keyboard 260 px tall and then with it down, '
      'then its box and its Send stay whole in sight.',
      (tester) async {
        final box = await openThreadCard(tester);

        final gone = await writeTen(
          tester,
          box,
          size: smallPhone,
          keyboard: 260,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box on a phone on its side, 915 wide and 412 tall, over a keyboard 200 px tall and then with it down, '
      'then its box and its Send stay whole in sight.',
      (tester) async {
        final box = await openThreadCard(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneSideways,
          keyboard: 200,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you turn the phone on its side as you write ten lines in its box, with its keyboard up and as that goes and comes back, '
      'then its box and its Send stay whole in sight.',
      (tester) async {
        final box = await openThreadCard(tester);

        final gone = await turnAsYouWrite(tester, box);

        expect(gone, isEmpty);
      },
    );
  });

  group("Given a chat's Threads open on the phone,", () {
    testWidgets(
      'when you write ten lines in its box on a phone 412 wide and 915 tall, over a keyboard 300 px tall and then with it down, '
      "then Start a thread's box and its Send stay whole in sight.",
      (tester) async {
        final box = await openStartThread(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneDrawing,
          keyboard: 300,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box on a phone 360 wide and 640 tall, over a keyboard 260 px tall and then with it down, '
      "then Start a thread's box and its Send stay whole in sight.",
      (tester) async {
        final box = await openStartThread(tester);

        final gone = await writeTen(
          tester,
          box,
          size: smallPhone,
          keyboard: 260,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box on a phone on its side, 915 wide and 412 tall, over a keyboard 200 px tall and then with it down, '
      "then Start a thread's box and its Send stay whole in sight.",
      (tester) async {
        final box = await openStartThread(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneSideways,
          keyboard: 200,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you turn the phone on its side as you write ten lines in its box, with its keyboard up and as that goes and comes back, '
      "then Start a thread's box and its Send stay whole in sight.",
      (tester) async {
        final box = await openStartThread(tester);

        final gone = await turnAsYouWrite(tester, box);

        expect(gone, isEmpty);
      },
    );
  });

  group("Given a chat's thread open on its own screen on the phone,", () {
    testWidgets(
      'when you write ten lines in its box on a phone 412 wide and 915 tall, over a keyboard 300 px tall and then with it down, '
      'then its box, its Send and its Resolve stay whole in sight.',
      (tester) async {
        final box = await openThreadScreen(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneDrawing,
          keyboard: 300,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box on a phone 360 wide and 640 tall, over a keyboard 260 px tall and then with it down, '
      'then its box, its Send and its Resolve stay whole in sight.',
      (tester) async {
        final box = await openThreadScreen(tester);

        final gone = await writeTen(
          tester,
          box,
          size: smallPhone,
          keyboard: 260,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box on a phone on its side, 915 wide and 412 tall, over a keyboard 200 px tall and then with it down, '
      'then its box, its Send and its Resolve stay whole in sight.',
      (tester) async {
        final box = await openThreadScreen(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneSideways,
          keyboard: 200,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you turn the phone on its side as you write ten lines in its box, with its keyboard up and as that goes and comes back, '
      'then its box, its Send and its Resolve stay whole in sight.',
      (tester) async {
        final box = await openThreadScreen(tester);

        final gone = await turnAsYouWrite(tester, box);

        expect(gone, isEmpty);
      },
    );
  });

  group('Given a decision open on its own screen on the phone,', () {
    testWidgets(
      'when you write ten lines in its box on a phone 412 wide and 915 tall, over a keyboard 300 px tall and then with it down, '
      'then its box and its Send stay whole in sight.',
      (tester) async {
        final box = await openDecision(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneDrawing,
          keyboard: 300,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box on a phone 360 wide and 640 tall, over a keyboard 260 px tall and then with it down, '
      'then its box and its Send stay whole in sight.',
      (tester) async {
        final box = await openDecision(tester);

        final gone = await writeTen(
          tester,
          box,
          size: smallPhone,
          keyboard: 260,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box on a phone on its side, 915 wide and 412 tall, over a keyboard 200 px tall and then with it down, '
      'then its box and its Send stay whole in sight.',
      (tester) async {
        final box = await openDecision(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneSideways,
          keyboard: 200,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you turn the phone on its side as you write ten lines in its box, with its keyboard up and as that goes and comes back, '
      'then its box and its Send stay whole in sight.',
      (tester) async {
        final box = await openDecision(tester);

        final gone = await turnAsYouWrite(tester, box);

        expect(gone, isEmpty);
      },
    );
  });

  group("Given an option's page of a decision open on the phone,", () {
    testWidgets(
      'when you write ten lines in its box on a phone 412 wide and 915 tall, over a keyboard 300 px tall and then with it down, '
      'then its box and its Answer stay whole in sight.',
      (tester) async {
        final box = await openOption(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneDrawing,
          keyboard: 300,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box on a phone 360 wide and 640 tall, over a keyboard 260 px tall and then with it down, '
      'then its box and its Answer stay whole in sight.',
      (tester) async {
        final box = await openOption(tester);

        final gone = await writeTen(
          tester,
          box,
          size: smallPhone,
          keyboard: 260,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box on a phone on its side, 915 wide and 412 tall, over a keyboard 200 px tall and then with it down, '
      'then its box and its Answer stay whole in sight.',
      (tester) async {
        final box = await openOption(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneSideways,
          keyboard: 200,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you turn the phone on its side as you write ten lines in its box, with its keyboard up and as that goes and comes back, '
      'then its box and its Answer stay whole in sight.',
      (tester) async {
        final box = await openOption(tester);

        final gone = await turnAsYouWrite(tester, box);

        expect(gone, isEmpty);
      },
    );
  });

  group(
    "Given a page's thread of thirty paragraphs open in its sheet on the phone,",
    () {
      testWidgets(
        'when you write ten lines in its box on a phone 412 wide and 915 tall, over a keyboard 300 px tall and then with it down, '
        'then its box, its Send and its Resolve stay whole in sight.',
        (tester) async {
          final box = await openPageThread(tester);

          final gone = await writeTen(
            tester,
            box,
            size: phoneDrawing,
            keyboard: 300,
          );

          expect(gone, isEmpty);
        },
      );

      testWidgets(
        'when you write ten lines in its box on a phone 360 wide and 640 tall, over a keyboard 260 px tall and then with it down, '
        'then its box, its Send and its Resolve stay whole in sight.',
        (tester) async {
          final box = await openPageThread(tester);

          final gone = await writeTen(
            tester,
            box,
            size: smallPhone,
            keyboard: 260,
          );

          expect(gone, isEmpty);
        },
      );

      testWidgets(
        'when you write ten lines in its box on a phone on its side, 915 wide and 412 tall, over a keyboard 200 px tall and then with it down, '
        'then its box, its Send and its Resolve stay whole in sight.',
        (tester) async {
          final box = await openPageThread(tester);

          final gone = await writeTen(
            tester,
            box,
            size: phoneSideways,
            keyboard: 200,
          );

          expect(gone, isEmpty);
        },
      );

      testWidgets(
        'when you turn the phone on its side as you write ten lines in its box, with its keyboard up and as that goes and comes back, '
        'then its box, its Send and its Resolve stay whole in sight.',
        (tester) async {
          final box = await openPageThread(tester);

          final gone = await turnAsYouWrite(tester, box);

          expect(gone, isEmpty);
        },
      );
    },
  );

  group("Given a thread on a file's lines open in its sheet on the phone,", () {
    testWidgets(
      'when you write ten lines in its box on a phone 412 wide and 915 tall, over a keyboard 300 px tall and then with it down, '
      'then its box, its Send and its Resolve stay whole in sight.',
      (tester) async {
        final box = await openFileThread(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneDrawing,
          keyboard: 300,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box on a phone 360 wide and 640 tall, over a keyboard 260 px tall and then with it down, '
      'then its box, its Send and its Resolve stay whole in sight.',
      (tester) async {
        final box = await openFileThread(tester);

        final gone = await writeTen(
          tester,
          box,
          size: smallPhone,
          keyboard: 260,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box on a phone on its side, 915 wide and 412 tall, over a keyboard 200 px tall and then with it down, '
      'then its box, its Send and its Resolve stay whole in sight.',
      (tester) async {
        final box = await openFileThread(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneSideways,
          keyboard: 200,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you turn the phone on its side as you write ten lines in its box, with its keyboard up and as that goes and comes back, '
      'then its box, its Send and its Resolve stay whole in sight.',
      (tester) async {
        final box = await openFileThread(tester);

        final gone = await turnAsYouWrite(tester, box);

        expect(gone, isEmpty);
      },
    );
  });

  group('Given a new note on a page open in its sheet on the phone,', () {
    testWidgets(
      'when you write ten lines in its box on a phone 412 wide and 915 tall, over a keyboard 300 px tall and then with it down, '
      'then its box and its Send stay whole in sight.',
      (tester) async {
        final box = await openPageNote(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneDrawing,
          keyboard: 300,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box on a phone 360 wide and 640 tall, over a keyboard 260 px tall and then with it down, '
      'then its box and its Send stay whole in sight.',
      (tester) async {
        final box = await openPageNote(tester);

        final gone = await writeTen(
          tester,
          box,
          size: smallPhone,
          keyboard: 260,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box on a phone on its side, 915 wide and 412 tall, over a keyboard 200 px tall and then with it down, '
      'then its box and its Send stay whole in sight.',
      (tester) async {
        final box = await openPageNote(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneSideways,
          keyboard: 200,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you turn the phone on its side as you write ten lines in its box, with its keyboard up and as that goes and comes back, '
      'then its box and its Send stay whole in sight.',
      (tester) async {
        final box = await openPageNote(tester);

        final gone = await turnAsYouWrite(tester, box);

        expect(gone, isEmpty);
      },
    );
  });

  group("Given a review's thread open in its sheet on the phone,", () {
    testWidgets(
      'when you write ten lines in its box on a phone 412 wide and 915 tall, over a keyboard 300 px tall and then with it down, '
      'then its box, its Add note and its Resolve stay whole in sight.',
      (tester) async {
        final box = await openReviewThread(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneDrawing,
          keyboard: 300,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box on a phone 360 wide and 640 tall, over a keyboard 260 px tall and then with it down, '
      'then its box, its Add note and its Resolve stay whole in sight.',
      (tester) async {
        final box = await openReviewThread(tester);

        final gone = await writeTen(
          tester,
          box,
          size: smallPhone,
          keyboard: 260,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box on a phone on its side, 915 wide and 412 tall, over a keyboard 200 px tall and then with it down, '
      'then its box, its Add note and its Resolve stay whole in sight.',
      (tester) async {
        final box = await openReviewThread(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneSideways,
          keyboard: 200,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you turn the phone on its side as you write ten lines in its box, with its keyboard up and as that goes and comes back, '
      'then its box, its Add note and its Resolve stay whole in sight.',
      (tester) async {
        final box = await openReviewThread(tester);

        final gone = await turnAsYouWrite(tester, box);

        expect(gone, isEmpty);
      },
    );
  });

  group("Given a thread from GitHub open in a review's sheet on the phone,", () {
    testWidgets(
      'when you write ten lines in its box on a phone 412 wide and 915 tall, over a keyboard 300 px tall and then with it down, '
      'then its box, its Start a review and its Resolve stay whole in sight.',
      (tester) async {
        final box = await openGitHubThread(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneDrawing,
          keyboard: 300,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box on a phone 360 wide and 640 tall, over a keyboard 260 px tall and then with it down, '
      'then its box, its Start a review and its Resolve stay whole in sight.',
      (tester) async {
        final box = await openGitHubThread(tester);

        final gone = await writeTen(
          tester,
          box,
          size: smallPhone,
          keyboard: 260,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box on a phone on its side, 915 wide and 412 tall, over a keyboard 200 px tall and then with it down, '
      'then its box, its Start a review and its Resolve stay whole in sight.',
      (tester) async {
        final box = await openGitHubThread(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneSideways,
          keyboard: 200,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you turn the phone on its side as you write ten lines in its box, with its keyboard up and as that goes and comes back, '
      'then its box, its Start a review and its Resolve stay whole in sight.',
      (tester) async {
        final box = await openGitHubThread(tester);

        final gone = await turnAsYouWrite(tester, box);

        expect(gone, isEmpty);
      },
    );
  });

  group(
    "Given your talk in a thread from GitHub opened by Ask in a review's sheet on the phone,",
    () {
      testWidgets(
        'when you write ten lines in its box on a phone 360 wide and 640 tall, over a keyboard 260 px tall and then with it down, '
        'then its box and its Add note stay whole in sight (thread-apart/p1 A).',
        (tester) async {
          final box = await openTalkOnGitHubThread(tester);

          final gone = await writeTen(
            tester,
            box,
            size: smallPhone,
            keyboard: 260,
          );

          expect(gone, isEmpty);
        },
      );

      testWidgets(
        'when you write ten lines in its box on a phone on its side, 915 wide and 412 tall, over a keyboard 200 px tall and then with it down, '
        'then its box and its Add note stay whole in sight (thread-apart/p1 A).',
        (tester) async {
          final box = await openTalkOnGitHubThread(tester);

          final gone = await writeTen(
            tester,
            box,
            size: phoneSideways,
            keyboard: 200,
          );

          expect(gone, isEmpty);
        },
      );

      testWidgets(
        'when you turn the phone on its side as you write ten lines in its box, with its keyboard up and as that goes and comes back, '
        'then its box and its Add note stay whole in sight (thread-apart/p1 A).',
        (tester) async {
          final box = await openTalkOnGitHubThread(tester);

          final gone = await turnAsYouWrite(tester, box);

          expect(gone, isEmpty);
        },
      );
    },
  );

  group("Given a new note on a review's line open in its sheet on the phone,", () {
    testWidgets(
      'when you write ten lines in its box on a phone 412 wide and 915 tall, over a keyboard 300 px tall and then with it down, '
      'then its box, its Add note and its Cancel stay whole in sight.',
      (tester) async {
        final box = await openReviewNote(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneDrawing,
          keyboard: 300,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box on a phone 360 wide and 640 tall, over a keyboard 260 px tall and then with it down, '
      'then its box, its Add note and its Cancel stay whole in sight.',
      (tester) async {
        final box = await openReviewNote(tester);

        final gone = await writeTen(
          tester,
          box,
          size: smallPhone,
          keyboard: 260,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box on a phone on its side, 915 wide and 412 tall, over a keyboard 200 px tall and then with it down, '
      'then its box, its Add note and its Cancel stay whole in sight.',
      (tester) async {
        final box = await openReviewNote(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneSideways,
          keyboard: 200,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you turn the phone on its side as you write ten lines in its box, with its keyboard up and as that goes and comes back, '
      'then its box, its Add note and its Cancel stay whole in sight.',
      (tester) async {
        final box = await openReviewNote(tester);

        final gone = await turnAsYouWrite(tester, box);

        expect(gone, isEmpty);
      },
    );
  });

  group("Given Post review's sheet open on the phone,", () {
    testWidgets(
      'when you write ten lines in its box on a phone 412 wide and 915 tall, over a keyboard 300 px tall and then with it down, '
      "then its summary's box and its Post review stay whole in sight.",
      (tester) async {
        final box = await openSummary(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneDrawing,
          keyboard: 300,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box on a phone 360 wide and 640 tall, over a keyboard 260 px tall and then with it down, '
      "then its summary's box and its Post review stay whole in sight.",
      (tester) async {
        final box = await openSummary(tester);

        final gone = await writeTen(
          tester,
          box,
          size: smallPhone,
          keyboard: 260,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box on a phone on its side, 915 wide and 412 tall, over a keyboard 200 px tall and then with it down, '
      "then its summary's box and its Post review stay whole in sight.",
      (tester) async {
        final box = await openSummary(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneSideways,
          keyboard: 200,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you turn the phone on its side as you write ten lines in its box, with its keyboard up and as that goes and comes back, '
      "then its summary's box and its Post review stay whole in sight.",
      (tester) async {
        final box = await openSummary(tester);

        final gone = await turnAsYouWrite(tester, box);

        expect(gone, isEmpty);
      },
    );
  });

  group("Given an issue's reply open in its sheet on the phone,", () {
    testWidgets(
      'when you write ten lines in its box on a phone 412 wide and 915 tall, over a keyboard 300 px tall and then with it down, '
      'then its box and its Post reply stay whole in sight.',
      (tester) async {
        final box = await openIssueReply(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneDrawing,
          keyboard: 300,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box on a phone 360 wide and 640 tall, over a keyboard 260 px tall and then with it down, '
      'then its box and its Post reply stay whole in sight.',
      (tester) async {
        final box = await openIssueReply(tester);

        final gone = await writeTen(
          tester,
          box,
          size: smallPhone,
          keyboard: 260,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box on a phone on its side, 915 wide and 412 tall, over a keyboard 200 px tall and then with it down, '
      'then its box and its Post reply stay whole in sight.',
      (tester) async {
        final box = await openIssueReply(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneSideways,
          keyboard: 200,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you turn the phone on its side as you write ten lines in its box, with its keyboard up and as that goes and comes back, '
      'then its box and its Post reply stay whole in sight.',
      (tester) async {
        final box = await openIssueReply(tester);

        final gone = await turnAsYouWrite(tester, box);

        expect(gone, isEmpty);
      },
    );
  });

  group("Given Ask an agent's sheet open on the phone,", () {
    testWidgets(
      'when you write ten lines in its box on a phone 412 wide and 915 tall, over a keyboard 300 px tall and then with it down, '
      'then its box and its New reviewer stay whole in sight.',
      (tester) async {
        final box = await openAsk(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneDrawing,
          keyboard: 300,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box on a phone 360 wide and 640 tall, over a keyboard 260 px tall and then with it down, '
      'then its box and its New reviewer stay whole in sight.',
      (tester) async {
        final box = await openAsk(tester);

        final gone = await writeTen(
          tester,
          box,
          size: smallPhone,
          keyboard: 260,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write ten lines in its box on a phone on its side, 915 wide and 412 tall, over a keyboard 200 px tall and then with it down, '
      'then its box and its New reviewer stay whole in sight.',
      (tester) async {
        final box = await openAsk(tester);

        final gone = await writeTen(
          tester,
          box,
          size: phoneSideways,
          keyboard: 200,
        );

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you turn the phone on its side as you write ten lines in its box, with its keyboard up and as that goes and comes back, '
      'then its box and its New reviewer stay whole in sight.',
      (tester) async {
        final box = await openAsk(tester);

        final gone = await turnAsYouWrite(tester, box);

        expect(gone, isEmpty);
      },
    );

    testWidgets(
      'when you write six lines in its box over a keyboard 300 px tall, '
      'then all six show at once.',
      (tester) async {
        final box = await openAsk(tester);

        await writeOverKeyboard(
          tester,
          box,
          size: phoneDrawing,
          keyboard: 300,
          words: 'One.\nTwo.\nThree.\nFour.\nFive.\nSix.',
        );

        final words = tester.state<ScrollableState>(
          find.descendant(of: box.field, matching: find.byType(Scrollable)),
        );
        expect(words.position.extentTotal, words.position.viewportDimension);
      },
    );
  });
  group(
    "Given Start a thread holding 'Next: the empty state.' in a chat's Threads on a phone on its side, a thread's card open,",
    () {
      testWidgets("when you write in the card's box over the keyboard, "
          'then Start a thread is out of sight.', (tester) async {
        final card = await openCardUnderDraft(tester);

        await writeSideways(tester, card);

        expect(find.byType(NewThreadBox).hitTestable(), findsNothing);
      });

      testWidgets("when you write in the card's box and the keyboard goes, "
          'then Start a thread is back, its words kept.', (tester) async {
        final card = await openCardUnderDraft(tester);

        await writeSideways(tester, card);
        setKeyboard(tester, 0);
        await settle(tester);

        expect(
          find
              .descendant(
                of: find.byType(NewThreadBox),
                matching: find.text('Next: the empty state.'),
              )
              .hitTestable(),
          findsOneWidget,
        );
      });

      testWidgets("when you write in the card's box, the keyboard coming up, "
          'then midway Start a thread is folding away.', (tester) async {
        final card = await openCardUnderDraft(tester);
        double foot() =>
            tester.getRect(find.byType(ChatThreads)).bottom -
            tester.getRect(find.byType(NewThreadBox)).top;
        final before = foot();

        await tester.showKeyboard(card.field);
        setKeyboard(tester, 200);
        await tester.pump();
        await tester.pump(midMotion);

        expect(foot(), inExclusiveRange(0, before));
      });
    },
  );

  group('Given a chat open on the phone, its status bar 24 px tall,', () {
    testWidgets(
      'when you write ten lines in its box with the phone on its side, 915 wide and 412 tall, over a keyboard 200 px tall and then with it down, '
      'then its box, the line you write and its Send stay whole in sight.',
      (tester) async {
        final box = await openChatBox(tester);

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
      'then its box, the line you write and its Send stay whole in sight.',
      (tester) async {
        final box = await openChatBox(tester);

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
      'then its box, the line you write and its Send stay whole in sight.',
      (tester) async {
        final box = await openChatBox(tester);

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
  });

  group('Given a new chat open on the phone, its status bar 24 px tall,', () {
    testWidgets(
      'when you write ten lines in its box with the phone on its side, 915 wide and 412 tall, over a keyboard 200 px tall and then with it down, '
      'then its box, the line you write and its Send stay whole in sight.',
      (tester) async {
        final box = await openNewChatBox(tester);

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
      'then its box, the line you write and its Send stay whole in sight.',
      (tester) async {
        final box = await openNewChatBox(tester);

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
      'then its box, the line you write and its Send stay whole in sight.',
      (tester) async {
        final box = await openNewChatBox(tester);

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
  });

  group(
    'Given a decision open on its own screen on the phone, its status bar 24 px tall,',
    () {
      testWidgets(
        'when you write ten lines in its box with the phone on its side, 915 wide and 412 tall, over a keyboard 200 px tall and then with it down, '
        'then its box, the line you write and its Send stay whole in sight.',
        (tester) async {
          final box = await openDecision(tester);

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
        'then its box, the line you write and its Send stay whole in sight.',
        (tester) async {
          final box = await openDecision(tester);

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
        'then its box, the line you write and its Send stay whole in sight.',
        (tester) async {
          final box = await openDecision(tester);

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

  group(
    'Given a new note on a page open in its sheet on the phone, its status bar 24 px tall,',
    () {
      testWidgets(
        'when you write ten lines in its box with the phone on its side, 915 wide and 412 tall, over a keyboard 200 px tall and then with it down, '
        'then its box, the line you write and its Send stay whole in sight.',
        (tester) async {
          final box = await openPageNote(tester);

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
        'then its box, the line you write and its Send stay whole in sight.',
        (tester) async {
          final box = await openPageNote(tester);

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
        'then its box, the line you write and its Send stay whole in sight.',
        (tester) async {
          final box = await openPageNote(tester);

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

  group(
    "Given a chat's thread open on its own screen on the phone, its status bar 24 px tall,",
    () {
      testWidgets(
        'when you write ten lines in its box with the phone on its side, 915 wide and 412 tall, over a keyboard 200 px tall and then with it down, '
        'then its box, the line you write, its Send and its Resolve stay whole in sight.',
        (tester) async {
          final box = await openThreadScreen(tester);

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
        'then its box, the line you write and its Send stay whole in sight.',
        (tester) async {
          final (:field, :beside) = await openThreadScreen(tester);

          final gone = await writeTen(
            tester,
            (field: field, beside: {'Send': beside['Send']!}),
            size: phoneSideways,
            keyboard: 263,
            statusBar: 24,
          );

          expect(gone, isEmpty);
        },
      );

      testWidgets(
        'when you write ten lines in its box with the phone on its side, 915 wide and 412 tall, over a keyboard 300 px tall and then with it down, '
        'then its box, the line you write and its Send stay whole in sight.',
        (tester) async {
          final (:field, :beside) = await openThreadScreen(tester);

          final gone = await writeTen(
            tester,
            (field: field, beside: {'Send': beside['Send']!}),
            size: phoneSideways,
            keyboard: 300,
            statusBar: 24,
          );

          expect(gone, isEmpty);
        },
      );
    },
  );
}

/// Opens a thread's card on a phone on its side, Start a thread holding
/// 'Next: the empty state.'.
Future<PhoneBox> openCardUnderDraft(WidgetTester tester) async {
  final card = await openThreadCard(tester);
  await tester.enterText(
    find.descendant(
      of: find.descendant(
        of: find.byType(NewThreadBox),
        matching: find.byType(MessageBox),
      ),
      matching: find.byType(EditableText),
    ),
    'Next: the empty state.',
  );
  setWindowSize(tester, phoneSideways);
  await settle(tester);
  return card;
}

/// Writes a line in [box] over a keyboard 200 px tall.
Future<void> writeSideways(WidgetTester tester, PhoneBox box) async {
  await tester.showKeyboard(box.field);
  setKeyboard(tester, 200);
  await settle(tester);
  await tester.enterText(box.field, 'Hold it there.');
  await settle(tester);
}
