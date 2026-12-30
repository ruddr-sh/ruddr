import 'dart:async';

import 'package:flutter/widgets.dart' show Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/routine.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';

import '../support/app.dart' show inChatArea;
import '../support/fixtures.dart';
import '../support/keys.dart' show findTip;
import '../support/motion.dart';
import '../support/routines.dart';
import '../support/routines_fixtures.dart';
import '../support/system.dart' show setReducedMotion;
import '../support/wait_faces.dart' show faceRead;

// A project's routines in its Overview on the desktop (A478; routines.md,
// *In its project*; design page 117 v2, `#project-part`): a group of their
// own over its chats, the next to run on top, up to four of them whole, and
// from five on the next three over how many more. The rows' moment is 14:31
// on Friday 6 November 2026.

void main() {
  testWidgets('Given Larch, whose chats have no routine, '
      'when its Overview shows, '
      'then its chats stand first, with no line over them.', (tester) async {
    final backend = FakeBackend(chats: ChatState.chats);

    await startOnOverview(tester, backend, project: Projects.larch.id);

    expect(overviewRoutineNames(tester), isEmpty);
    expect(moreRoutines, findsNothing);
    expect(linesOver(tester, find.byType(TreeRow).first), 0);
  });

  testWidgets(
    "Given Larch with one routine, Search's The slow tests, "
    'when its Overview shows, '
    "then it stands over the chats, a line under it, with when it runs, its next run and Search's name (schedules/p3 A).",
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.chats,
        routines: [ProjectRoutinesPage.slowTests],
      );

      await startOnOverview(tester, backend, project: Projects.larch.id);

      expect(textsIn(tester, overviewRoutine('The slow tests')), [
        'The slow tests',
        'Every day at 02:00, next tomorrow',
        'Search',
      ]);
      expect(linesOver(tester, find.byType(TreeRow).first), 1);
    },
  );

  testWidgets(
    "Given Larch with one routine, Search's The slow tests, "
    'when its Overview shows, '
    "then when it runs starts where each chat's model does, their names in one column.",
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.chats,
        routines: [ProjectRoutinesPage.slowTests],
      );

      await startOnOverview(tester, backend, project: Projects.larch.id);

      double afterName(Finder row) => tester
          .getRect(find.descendant(of: row, matching: find.byType(Text)).at(1))
          .left;
      expect(
        afterName(overviewRoutine('The slow tests')),
        afterName(find.byType(TreeRow).first),
      );
    },
  );

  group(
    "Given Larch with one routine, Search's The slow tests, which the server holds,",
    () {
      late FakeBackend backend;
      late Completer<void> held;

      setUp(() {
        backend = FakeBackend(
          chats: ChatState.chats,
          routines: [ProjectRoutinesPage.slowTests],
        );
      });

      /// Holds the routines on their way, made in the test's own zone, where
      /// its frames run, and shows the Overview.
      Future<void> showHeld(WidgetTester tester) async {
        held = Completer<void>();
        addTearDown(() => held.isCompleted ? null : held.complete());
        backend.routinesHeld = held.future;
        await startOnOverview(tester, backend, project: Projects.larch.id);
      }

      /// Has the read fail, and waits out what says so.
      Future<void> failRead(WidgetTester tester) async {
        held.completeError(StateError('gone'));
        await letRoutines(tester);
      }

      testWidgets(
        'when its Overview shows and 600 ms pass, '
        "then Ruddr's face says it's reading them, over the chats and a line.",
        (tester) async {
          await showHeld(tester);

          await tester.pump(const Duration(milliseconds: 600));
          await letRoutines(tester);

          expect(faceRead(tester, find.byType(ProjectOverview)), [
            'Reading the routines…',
          ]);
          expect(linesOver(tester, find.byType(TreeRow).first), 1);
        },
      );

      testWidgets(
        'when its Overview shows and their read fails, '
        "then Ruddr's face says it couldn't read them, with Try again, over the chats.",
        (tester) async {
          await showHeld(tester);

          await failRead(tester);

          expect(faceRead(tester, find.byType(ProjectOverview)), [
            "Couldn't read the routines",
          ]);
          expect(
            tester.getBottomLeft(findTip('Try again')).dy,
            lessThan(tester.getTopLeft(find.byType(TreeRow).first).dy),
          );
        },
      );

      testWidgets(
        'when their read fails and Try again is clicked, the server answering, '
        'then the routine stands there, with no face.',
        (tester) async {
          await showHeld(tester);
          await failRead(tester);
          backend.routinesHeld = null;

          await tester.tap(findTip('Try again'));
          await letRoutines(tester);

          expect(overviewRoutineNames(tester), ['The slow tests']);
          expect(faceRead(tester, find.byType(ProjectOverview)), isEmpty);
        },
      );
    },
  );

  group(
    'Given Larch with four routines, set in another order than they run in, Stars and visits off,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: ChatState.chats,
          routines: [
            ProjectRoutinesPage.visits,
            ProjectRoutinesPage.posts,
            ProjectRoutinesPage.slowTests,
            ProjectRoutinesPage.relays,
          ],
        );
      });

      testWidgets(
        'when its Overview shows, '
        'then all four show, the next to run on top and the one off last (schedules/p3 A).',
        (tester) async {
          await startOnOverview(tester, backend, project: Projects.larch.id);

          expect(overviewRoutineNames(tester), [
            'The slow tests',
            "The relays' night",
            "The week's posts",
            'Stars and visits',
          ]);
          expect(moreRoutines, findsNothing);
        },
      );

      testWidgets('when its Overview shows, '
          'then the one off says so (schedules/p3 A).', (tester) async {
        await startOnOverview(tester, backend, project: Projects.larch.id);

        expect(
          textsIn(tester, overviewRoutine('Stars and visits'))[1],
          'Fridays at 18:00, off',
        );
      });

      testWidgets(
        'when The slow tests runs, and is next due after The relays\' night, '
        'then it goes under it (schedules/p3 A).',
        (tester) async {
          await startOnOverview(tester, backend, project: Projects.larch.id);

          backend.tellRoutine(
            Routine(
              id: ProjectRoutinesPage.slowTests.id,
              chat: ProjectRoutinesPage.slowTests.chat,
              name: ProjectRoutinesPage.slowTests.name,
              instructions: ProjectRoutinesPage.slowTests.instructions,
              runs: 'Every day at 02:00',
              nextAt: DateTime(2026, 11, 8, 2),
            ),
          );
          await letRoutines(tester);

          expect(overviewRoutineNames(tester), [
            "The relays' night",
            'The slow tests',
            "The week's posts",
            'Stars and visits',
          ]);
        },
      );

      testWidgets('when The slow tests is turned off, '
          'then it goes among the last (schedules/p3 A).', (tester) async {
        await startOnOverview(tester, backend, project: Projects.larch.id);

        await backend.setRoutineActive(
          ProjectRoutinesPage.slowTests.id,
          active: false,
        );
        await letRoutines(tester);

        expect(overviewRoutineNames(tester).sublist(0, 2), [
          "The relays' night",
          "The week's posts",
        ]);
        expect(
          textsIn(tester, overviewRoutine('The slow tests'))[1],
          'Every day at 02:00, off',
        );
      });

      testWidgets(
        "when you click The relays' night, "
        'then its chat, Home, opens on it in the side panel (schedules/p3 A).',
        (tester) async {
          await startOnOverview(tester, backend, project: Projects.larch.id);

          await clickRoutines(tester, overviewRoutine("The relays' night"));

          expect(inChatArea('Home'), findsOneWidget);
          expect(headNamed("The relays' night"), findsOneWidget);
          expect(routineOpened, findsOneWidget);
        },
      );
    },
  );

  group('Given Larch with five routines, Stars and visits off,', () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(
        chats: ChatState.chats,
        routines: [
          ProjectRoutinesPage.slowTests,
          ProjectRoutinesPage.relays,
          ProjectRoutinesPage.posts,
          ProjectRoutinesPage.stores,
          ProjectRoutinesPage.visits,
        ],
      );
    });

    testWidgets('when its Overview shows, '
        'then the next three show, over 2 more (schedules/p3 A).', (
      tester,
    ) async {
      await startOnOverview(tester, backend, project: Projects.larch.id);

      expect(overviewRoutineNames(tester), [
        'The slow tests',
        "The relays' night",
        "The week's posts",
      ]);
      expect(textsIn(tester, moreRoutines), ['2 more']);
    });

    testWidgets('when you click 2 more, '
        'then the rest open under it, the one off last (schedules/p3 A).', (
      tester,
    ) async {
      await startOnOverview(tester, backend, project: Projects.larch.id);

      await clickRoutines(tester, moreRoutines);

      expect(overviewRoutineNames(tester), [
        'The slow tests',
        "The relays' night",
        "The week's posts",
        'What the stores say',
        'Stars and visits',
      ]);
      expect(
        tester.getRect(overviewRoutine('What the stores say')).top,
        greaterThanOrEqualTo(tester.getRect(moreRoutines).bottom),
      );
    });

    testWidgets('when you click 2 more twice, '
        'then the rest fold away again (schedules/p3 A).', (tester) async {
      await startOnOverview(tester, backend, project: Projects.larch.id);
      await clickRoutines(tester, moreRoutines);

      await clickRoutines(tester, moreRoutines);

      expect(overviewRoutineNames(tester), [
        'The slow tests',
        "The relays' night",
        "The week's posts",
      ]);
    });

    testWidgets(
      'when you click 2 more and the opening is half over, '
      'then the rest show in part, and the chats are on their way down (motion.md).',
      (tester) async {
        await startOnOverview(tester, backend, project: Projects.larch.id);
        final chats = tester.getRect(find.byType(TreeRow).first).top;

        await tester.tap(moreRoutines);
        await tester.pump();
        await tester.pump(midMotion);
        final mid = tester.getRect(find.byType(TreeRow).first).top;
        await settle(tester);

        final end = tester.getRect(find.byType(TreeRow).first).top;
        expect(mid, inExclusiveRange(chats, end));
      },
    );

    testWidgets('when you click 2 more with reduced motion, '
        'then the rest stand open in the next frame (motion.md).', (
      tester,
    ) async {
      setReducedMotion(tester);
      await startOnOverview(tester, backend, project: Projects.larch.id);

      await tester.tap(moreRoutines);
      await tester.pump();

      expect(overviewRoutineNames(tester), hasLength(5));
      expect(tester.hasRunningAnimations, isFalse);
    });
  });
}
