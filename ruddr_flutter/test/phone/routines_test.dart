import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/routine.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_doors.dart' show DoorsRow;

import '../support/app.dart';
import '../support/chat_menu.dart' show inMenuToast;
import '../support/fixtures.dart';
import '../support/motion.dart' show untilGoingDown;
import '../support/phone.dart'
    show largestText, narrowPhone, setTextScale, setWindowSize;
import '../support/routines.dart';

// A chat's routines on the phone (A477; routines.md, *In its chat*; design
// page 117 v2, `#phone`): the clock in the doors row raises them as a sheet
// from the foot, one opening in the same sheet. The rows' day is Friday 6
// November 2026.

/// The routine that writes the week's posts, on Sundays at 10:00.
final _posts = Routine(
  id: const RoutineId(1),
  chat: ChatState.search.id,
  name: "The week's posts",
  instructions: "Write the week's posts, Monday to Friday.",
  runs: 'Sundays at 10:00',
  nextAt: DateTime(2026, 11, 8, 10),
);

/// The routine that counts the week's visits, on Fridays at 18:00, off.
final _visits = Routine(
  id: const RoutineId(2),
  chat: ChatState.search.id,
  name: 'Stars and visits',
  instructions: 'Count the stars and the visits since last Friday.',
  runs: 'Fridays at 18:00',
  active: false,
);

void main() {
  group('Given Search with no other door on the phone,', () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(chats: ChatState.chats);
    });

    testWidgets('when its agent sets its first routine, '
        'then its doors row stands with the clock in it (schedules/p2 A).', (
      tester,
    ) async {
      await startPhoneOnRoutines(tester, backend, chat: ChatState.search.id);

      backend.tellRoutine(_posts);
      await letRoutines(tester);

      expect(
        find.descendant(of: find.byType(DoorsRow), matching: routinesDoor),
        findsOneWidget,
      );
    });
  });

  testWidgets(
    'Given Search on a phone 360 wide, with one routine that starts fresh, four times a day on six days of the week, '
    'when you tap its clock, '
    'then its Runs line says it whole, beside its label and over its next run (schedules/p2 A).',
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.chats,
        routines: [
          Routine(
            id: const RoutineId(3),
            chat: ChatState.search.id,
            name: 'The relays',
            instructions: 'Read what failed on the relays.',
            runs:
                'Mondays, Tuesdays, Wednesdays, Thursdays, Fridays and '
                'Saturdays at 08:00, 11:00, 14:00 and 17:00',
            nextAt: DateTime(2026, 11, 7, 8),
            startsFresh: true,
          ),
        ],
      );
      await startPhoneOnRoutines(tester, backend, chat: ChatState.search.id);
      setWindowSize(tester, narrowPhone);
      await letRoutines(tester);

      await openRoutines(tester);

      Finder says(String words) =>
          find.descendant(of: routineOpened, matching: find.text(words));
      final runs = says(
        'Mondays, Tuesdays, Wednesdays, Thursdays, Fridays and Saturdays at '
        '08:00, 11:00, 14:00 and 17:00, starts fresh',
      );
      final said = tester.getRect(runs);
      expect(
        (
          cut: tester.renderObject<RenderParagraph>(runs).didExceedMaxLines,
          beside: said.left >= tester.getRect(says('Runs')).right,
          inside: said.right <= tester.getRect(routineOpened).right,
          over: said.bottom <= tester.getRect(says('Next run')).top,
        ),
        (cut: false, beside: true, inside: true, over: true),
      );
    },
  );

  testWidgets(
    'Given Search on a phone 360 points wide, its text at 200 %, with one routine, on the 1st of each month, '
    'when you tap its clock, '
    'then when it runs and its next run stand each under its label, starting where the labels do.',
    (tester) async {
      setTextScale(tester, largestText);
      final backend = FakeBackend(
        chats: ChatState.chats,
        routines: [
          Routine(
            id: const RoutineId(4),
            chat: ChatState.search.id,
            name: 'The stores',
            instructions: 'Sum up the reviews in the stores.',
            runs: 'The 1st of each month at 09:00',
            nextAt: DateTime(2026, 12, 1, 9),
          ),
        ],
      );
      await startPhoneOnRoutines(tester, backend, chat: ChatState.search.id);
      setWindowSize(tester, narrowPhone);
      await letRoutines(tester);

      await openRoutines(tester);

      Rect at(String words) => tester.getRect(
        find.descendant(of: routineOpened, matching: find.text(words)),
      );
      final rows = [
        at('Runs'),
        at('The 1st of each month at 09:00'),
        at('Next run'),
        at('1 December, 09:00'),
      ];
      expect([
        for (final row in rows) row.left,
      ], everyElement(moreOrLessEquals(at('Active').left)));
      expect([
        for (var row = 1; row < rows.length; row++)
          rows[row].top - rows[row - 1].bottom,
      ], everyElement(greaterThanOrEqualTo(0)));
    },
  );

  group("Given Search with one routine, The week's posts, on the phone,", () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(chats: ChatState.chats, routines: [_posts]);
    });

    testWidgets(
      'when you tap its clock, '
      'then a sheet rises on the routine itself, with no ‹ (schedules/p2 A).',
      (tester) async {
        await startPhoneOnRoutines(tester, backend, chat: ChatState.search.id);

        await openRoutines(tester);

        expect(textsIn(tester, routinesSheet), [
          "The week's posts",
          'Active',
          'Runs',
          'Sundays at 10:00',
          'Next run',
          '8 November, 10:00',
          'Instructions',
          "Write the week's posts, Monday to Friday.",
          'Delete',
          'Edit',
        ]);
        expect(backToRoutines, findsNothing);
      },
    );

    testWidgets(
      'when its agent has it start fresh while the sheet shows it, '
      'then its Runs line says so after its time, as on the desktop (schedules/p2 A).',
      (tester) async {
        await startPhoneOnRoutines(tester, backend, chat: ChatState.search.id);
        await openRoutines(tester);

        backend.tellRoutine(
          Routine(
            id: _posts.id,
            chat: _posts.chat,
            name: _posts.name,
            instructions: _posts.instructions,
            runs: _posts.runs,
            nextAt: _posts.nextAt,
            startsFresh: true,
          ),
        );
        await letRoutines(tester);

        expect(textsIn(tester, routineOpened).sublist(1, 3), [
          'Runs',
          'Sundays at 10:00, starts fresh',
        ]);
      },
    );

    testWidgets(
      'when its agent sets another while the sheet shows it, '
      'then it goes on showing, as on the desktop, and ‹ stands before its name.',
      (tester) async {
        await startPhoneOnRoutines(tester, backend, chat: ChatState.search.id);
        await openRoutines(tester);

        backend.tellRoutine(_visits);
        await letRoutines(tester);

        expect(
          (
            title: textsIn(tester, routinesSheet).first,
            opened: routineOpened.evaluate().length,
            back: backToRoutines.evaluate().length,
          ),
          (title: "The week's posts", opened: 1, back: 1),
        );
      },
    );

    testWidgets('when its agent drops it while the sheet shows it, '
        'then the sheet goes down, and the clock goes.', (tester) async {
      await startPhoneOnRoutines(tester, backend, chat: ChatState.search.id);
      await openRoutines(tester);

      backend.dropRoutine(_posts.id);
      await letRoutines(tester);

      expect(routinesSheet, findsNothing);
      expect(routinesDoor, findsNothing);
    });

    testWidgets(
      'when you tap Edit over words you had written in the box, '
      'then the sheet goes down, and your message starts under them (schedules/p2 A).',
      (tester) async {
        await startPhoneOnRoutines(tester, backend, chat: ChatState.search.id);
        await writeInComposer(tester, 'Look at the narrow layout too');
        await letRoutines(tester);
        await openRoutines(tester);

        await clickRoutines(tester, routineButton('Edit'));

        const text =
            'Look at the narrow layout too\n\n'
            "Change your routine “The week's posts”: ";
        expect(routinesSheet, findsNothing);
        expect(
          boxValue(tester),
          const TextEditingValue(
            text: text,
            selection: TextSelection.collapsed(offset: text.length),
          ),
        );
      },
    );

    testWidgets(
      'when you tap Delete, '
      'then the sheet goes down, and the toast names it with Undo (schedules/p2 A).',
      (tester) async {
        await startPhoneOnRoutines(tester, backend, chat: ChatState.search.id);
        await openRoutines(tester);

        await clickRoutines(tester, routineButton('Delete'));

        expect(routinesSheet, findsNothing);
        expect(inMenuToast(find.text("The week's posts")), findsOneWidget);
        expect(inMenuToast(find.text('Undo')), findsOneWidget);
      },
    );

    testWidgets('when you tap Delete, '
        'then the sheet still reads the routine as it goes down.', (
      tester,
    ) async {
      await startPhoneOnRoutines(tester, backend, chat: ChatState.search.id);
      await openRoutines(tester);
      final stood = textsIn(tester, routinesSheet);

      await tester.tap(routineButton('Delete'));
      await untilGoingDown(tester, routinesSheet);

      expect(stood.first, "The week's posts");
      expect(textsIn(tester, routinesSheet), stood);
    });

    testWidgets('when you delete it, then tap Undo, '
        'then its clock is back.', (tester) async {
      await startPhoneOnRoutines(tester, backend, chat: ChatState.search.id);
      await openRoutines(tester);
      await clickRoutines(tester, routineButton('Delete'));

      await clickRoutines(tester, inMenuToast(find.text('Undo')));

      expect(routinesDoor, findsOneWidget);
    });
  });

  group(
    "Given Search with The week's posts, and Stars and visits off, on the phone,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: ChatState.chats,
          routines: [_posts, _visits],
        );
      });

      testWidgets(
        'when you tap its clock, '
        'then a sheet rises with each, when it runs and its next run (schedules/p2 A).',
        (tester) async {
          await startPhoneOnRoutines(
            tester,
            backend,
            chat: ChatState.search.id,
          );

          await openRoutines(tester);

          expect(textsIn(tester, routinesSheet), [
            'Routines',
            "The week's posts",
            'Sundays at 10:00, next on 8 November',
            'Stars and visits',
            'Fridays at 18:00, off',
          ]);
        },
      );

      testWidgets(
        'when you tap one, '
        'then it opens in the same sheet, ‹ before its name (schedules/p2 A).',
        (tester) async {
          await startPhoneOnRoutines(
            tester,
            backend,
            chat: ChatState.search.id,
          );
          await openRoutines(tester);

          await clickRoutines(tester, routineNamed('Stars and visits'));

          expect(routinesSheet, findsOneWidget);
          expect(textsIn(tester, routinesSheet).first, 'Stars and visits');
          expect(backToRoutines, findsOneWidget);
          expect(routineOpened, findsOneWidget);
        },
      );

      testWidgets('when you tap one, then ‹, '
          'then the list shows again in the sheet.', (tester) async {
        await startPhoneOnRoutines(tester, backend, chat: ChatState.search.id);
        await openRoutines(tester);
        await clickRoutines(tester, routineNamed('Stars and visits'));

        await clickRoutines(tester, backToRoutines);

        expect(textsIn(tester, routinesSheet).first, 'Routines');
        expect(routineOpened, findsNothing);
      });

      testWidgets('when you tap one, then outside the sheet, '
          'then the sheet still reads that one alone as it goes down.', (
        tester,
      ) async {
        await startPhoneOnRoutines(tester, backend, chat: ChatState.search.id);
        await openRoutines(tester);
        await clickRoutines(tester, routineNamed('Stars and visits'));
        final stood = textsIn(tester, routinesSheet);

        await tester.tapAt(const Offset(200, 20));
        await untilGoingDown(tester, routinesSheet);

        expect(stood.first, 'Stars and visits');
        expect(textsIn(tester, routinesSheet), stood);
      });

      testWidgets('when you tap one, then swipe the sheet down by its name, '
          'then the sheet still reads that one alone as it goes down.', (
        tester,
      ) async {
        await startPhoneOnRoutines(tester, backend, chat: ChatState.search.id);
        await openRoutines(tester);
        await clickRoutines(tester, routineNamed('Stars and visits'));
        final stood = textsIn(tester, routinesSheet);

        await tester.fling(
          find.descendant(
            of: routinesSheet,
            matching: find.text('Stars and visits'),
          ),
          const Offset(0, 60),
          1000,
        );
        await untilGoingDown(tester, routinesSheet);

        expect(stood.first, 'Stars and visits');
        expect(textsIn(tester, routinesSheet), stood);
      });

      testWidgets("when you turn The week's posts off, "
          'then its row says off, in its place (schedules/p2 A).', (
        tester,
      ) async {
        await startPhoneOnRoutines(tester, backend, chat: ChatState.search.id);
        await openRoutines(tester);

        await clickRoutines(tester, switchOf("The week's posts"));

        expect(textsIn(tester, routinesSheet).sublist(1, 3), [
          "The week's posts",
          'Sundays at 10:00, off',
        ]);
        expect(isOn(tester, "The week's posts"), isFalse);
      });

      testWidgets("when The week's posts moves to 11:00 while the sheet shows, "
          'then its row reads the new time.', (tester) async {
        await startPhoneOnRoutines(tester, backend, chat: ChatState.search.id);
        await openRoutines(tester);

        backend.tellRoutine(
          Routine(
            id: _posts.id,
            chat: _posts.chat,
            name: _posts.name,
            instructions: _posts.instructions,
            runs: 'Sundays at 11:00',
            nextAt: DateTime(2026, 11, 8, 11),
          ),
        );
        await letRoutines(tester);

        expect(
          textsIn(tester, routinesSheet)[2],
          'Sundays at 11:00, next on 8 November',
        );
      });

      testWidgets('when you tap its clock, then outside the sheet, '
          'then it goes down, and the clock raises it again.', (tester) async {
        await startPhoneOnRoutines(tester, backend, chat: ChatState.search.id);
        await openRoutines(tester);
        await tester.tapAt(const Offset(200, 200));
        await letRoutines(tester);
        final down = routinesSheet.evaluate().isEmpty;

        await openRoutines(tester);

        expect(down, isTrue);
        expect(routinesSheet, findsOneWidget);
      });
    },
  );

  testWidgets(
    "Given Search's thread on the phone, where The week's posts ran on Sunday at 10:00, "
    'when you tap its line, '
    'then its sheet rises on the routine (schedules/p2 A).',
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.chats,
        routines: [_posts, _visits],
        threads: {
          ChatState.search.id: [
            RoutineRun(
              id: 'r1',
              at: DateTime(2026, 11, 1, 10),
              name: "The week's posts",
            ),
          ],
        },
      );
      await startPhoneOnRoutines(tester, backend, chat: ChatState.search.id);

      await clickRoutines(tester, routineLines);

      expect(textsIn(tester, routinesSheet).first, "The week's posts");
      expect(routineOpened, findsOneWidget);
    },
  );
}
