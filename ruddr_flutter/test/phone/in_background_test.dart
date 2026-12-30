import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart' show RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/background_run.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import '../support/held_fixtures.dart';
import '../support/in_background.dart';
import '../support/motion.dart' show untilGoingDown;
import '../support/phone.dart'
    show largestText, narrowPhone, setTextScale, setWindowSize;
import '../support/phone_issues.dart' show goBack;
import '../support/routines.dart' show textsIn;

// What runs under an agent, on the phone (A765; design page 150, `#phone`): the
// same lines at its thread's foot, and the list as a sheet from the foot.

void main() {
  group(
    'Given Release desk open on the phone, its agent at rest with eight commands left running,',
    () {
      late FakeBackend backend;
      late Chat desk;

      setUp(() {
        desk = HeldPage.desk(HeldPage.eight);
        backend = HeldPage.backend(desk);
      });

      testWidgets(
        'when its thread shows, '
        'then its foot says 8 commands running, with no face, as on the desktop (held/p1 A).',
        (tester) async {
          await startPhoneOnHeld(tester, backend, chat: desk.id);

          expect(footReads(tester), ['8 commands running']);
          expect(footFace, findsNothing);
        },
      );

      testWidgets(
        'when you tap its line, '
        'then In the background rises from the foot, the commands in it, the newest first, under no other name.',
        (tester) async {
          await startPhoneOnHeld(tester, backend, chat: desk.id);

          await clickLine(tester, '8 commands running');

          expect(textsIn(tester, heldSheet).take(5), [
            'In the background',
            'Tell me if drive C: falls under 30 GB',
            'Since 12:26',
            'Tell me if the PC runs short of memory',
            'Since 11:57',
          ]);
        },
      );

      testWidgets('when you tap its line and go Back, '
          'then the sheet goes down, and the chat stays.', (tester) async {
        await startPhoneOnHeld(tester, backend, chat: desk.id);
        await clickLine(tester, '8 commands running');
        final risen = heldSheet.evaluate().length;

        await goBack(tester);
        await letHeld(tester);

        expect([risen, heldSheet.evaluate().length], [1, 0]);
        expect(lineOf('8 commands running'), findsOneWidget);
      });

      testWidgets('when its sheet stands and all of them report back, '
          'then the sheet goes down, saying what it said.', (tester) async {
        await startPhoneOnHeld(tester, backend, chat: desk.id);
        await clickLine(tester, '8 commands running');

        backend.chats = [
          for (final chat in backend.chats)
            if (chat.id == desk.id)
              chat.copyWith(background: BackgroundRuns.none)
            else
              chat,
        ];
        await untilGoingDown(tester, heldSheet);
        final going = textsIn(tester, heldSheet).skip(1).first;
        await letHeld(tester);

        expect(going, 'Tell me if drive C: falls under 30 GB');
        expect(heldSheet, findsNothing);
      });
    },
  );

  group(
    'Given Review drawings open on the phone, its agent at work with two subagents of its own and three commands left running,',
    () {
      late FakeBackend backend;
      late Chat drawings;

      setUp(() {
        drawings = HeldPage.drawings(
          BackgroundRuns([HeldPage.map, HeldPage.styles, ...HeldPage.three]),
        );
        backend = HeldPage.backend(drawings, subagentsAt: HeldPage.twoAt);
      });

      testWidgets(
        'when its thread shows, '
        'then the same lines as on the desktop stand under its step (held/p2 A).',
        (tester) async {
          await startPhoneOnHeld(tester, backend, chat: drawings.id);

          expect(linesRead(tester), [
            'Explore',
            'Map the review pane as built',
            '36.6k · 15 s',
            'Explore',
            "Extract the viewer's styles",
            '33.5k · 14 s',
            '3 commands running',
          ]);
        },
      );

      testWidgets("when you tap a subagent's line, "
          'then the sheet holds both kinds, each under its name.', (
        tester,
      ) async {
        await startPhoneOnHeld(tester, backend, chat: drawings.id);

        await clickLine(tester, 'Map the review pane as built');

        final reads = textsIn(tester, heldSheet);
        expect(
          reads.where(
            (words) => const {
              'In the background',
              'Subagents',
              'Commands',
            }.contains(words),
          ),
          ['In the background', 'Subagents', 'Commands'],
        );
        expect(reads, contains('Explore Map the review pane as built'));
        expect(reads.last, 'Since 14:57');
      });

      testWidgets(
        'when the phone is 360 wide and its text at 200 %, '
        "then each subagent's task is cut short inside the window, its tokens and its time whole.",
        (tester) async {
          setTextScale(tester, largestText);
          await startPhoneOnHeld(tester, backend, chat: drawings.id);
          setWindowSize(tester, narrowPhone);
          await letHeld(tester);

          final task = lineOf('Map the review pane as built');
          final time = lineOf('36.6k · 15 s');
          expect(
            (
              whole: !tester
                  .renderObject<RenderParagraph>(
                    find.descendant(
                      of: time,
                      matching: find.byWidgetPredicate(
                        (widget) => widget is RichText,
                      ),
                      matchRoot: true,
                    ),
                  )
                  .didExceedMaxLines,
              apart: tester.getRect(task).right <= tester.getRect(time).left,
              inside: tester.getRect(time).right <= narrowPhone.width,
            ),
            (whole: true, apart: true, inside: true),
          );
        },
      );
    },
  );
}
