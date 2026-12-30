import 'dart:async';

import 'package:flutter/painting.dart' show Rect;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/project_screen.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';

import '../support/fixtures.dart';
import '../support/keys.dart' show findTip;
import '../support/list_find.dart';
import '../support/phone.dart' show phoneStack, setTextScale;
import '../support/routines.dart';
import '../support/routines_fixtures.dart';
import '../support/wait_faces.dart' show faceRead;

// A project's routines in its Overview on the phone (A478; routines.md, *In
// its project*; design page 117 v2, `#phone-project`): the desktop's group,
// each with its next run alone. The rows' moment is 14:31 on Friday 6
// November 2026.

void main() {
  testWidgets(
    "Given Larch on the phone with one routine, What the stores say, a longer name than any of its agents', "
    'when its Overview shows, '
    'then its name stands whole, its next run after it.',
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.chats,
        routines: [ProjectRoutinesPage.stores],
      );

      await startPhoneOnOverview(tester, backend, project: Projects.larch.id);

      final row = overviewRoutine('What the stores say');
      final name = find.descendant(
        of: row,
        matching: find.text('What the stores say'),
      );
      final runs = find.descendant(
        of: row,
        matching: find.text('1 December, 09:00'),
      );
      expect(
        {
          'cut': tester.renderObject<RenderParagraph>(name).didExceedMaxLines,
          'after it': tester.getRect(runs).left >= tester.getRect(name).right,
        },
        {'cut': false, 'after it': true},
      );
    },
  );

  testWidgets(
    'Given Larch on the phone with one routine, which the server holds, '
    'when its Overview shows and their read fails, '
    "then Ruddr's face says it couldn't read them, with Try again.",
    (tester) async {
      final held = Completer<void>();
      final backend = FakeBackend(
        chats: ChatState.chats,
        routines: [ProjectRoutinesPage.stores],
      )..routinesHeld = held.future;
      await startPhoneOnOverview(tester, backend, project: Projects.larch.id);

      held.completeError(StateError('gone'));
      await letRoutines(tester);

      expect(faceRead(tester, find.byType(ProjectOverview)), [
        "Couldn't read the routines",
      ]);
      expect(findTip('Try again'), findsOneWidget);
    },
  );

  testWidgets(
    'Given Larch on the phone with one routine, What the stores say, the text at 130 %, '
    'when its Overview shows, '
    'then its next run stands under its name, both inside its row.',
    (tester) async {
      setTextScale(tester, 1.3);
      final backend = FakeBackend(
        chats: ChatState.chats,
        routines: [ProjectRoutinesPage.stores],
      );

      await startPhoneOnOverview(tester, backend, project: Projects.larch.id);

      final routine = overviewRoutine('What the stores say');
      Rect wordsOf(String text) => tester.getRect(
        find.descendant(of: routine, matching: find.text(text)),
      );
      final row = tester.getRect(routine);
      final name = wordsOf('What the stores say');
      final runs = wordsOf('1 December, 09:00');
      expect(
        {
          'name inside': name.top >= row.top,
          'under it': runs.top >= name.bottom,
          'next run inside': runs.bottom <= row.bottom,
        },
        {'name inside': true, 'under it': true, 'next run inside': true},
      );
    },
  );

  group('Given Larch with five routines on the phone, one off,', () {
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

    testWidgets(
      'when its Overview shows, '
      'then the next three stand with their next runs alone, over 2 more (schedules/p3 A).',
      (tester) async {
        await startPhoneOnOverview(tester, backend, project: Projects.larch.id);

        expect(textsIn(tester, overviewRoutine('The slow tests')), [
          'The slow tests',
          'Sat, 02:00',
        ]);
        expect(textsIn(tester, overviewRoutine("The relays' night")), [
          "The relays' night",
          'Sat, 08:00',
        ]);
        expect(textsIn(tester, overviewRoutine("The week's posts")), [
          "The week's posts",
          'Sun, 10:00',
        ]);
        expect(textsIn(tester, moreRoutines), ['2 more']);
      },
    );

    testWidgets(
      'when you tap 2 more, '
      'then the rest open under it, one a date away and the one off (schedules/p3 A).',
      (tester) async {
        await startPhoneOnOverview(tester, backend, project: Projects.larch.id);

        await clickRoutines(tester, moreRoutines);

        expect(textsIn(tester, overviewRoutine('What the stores say')), [
          'What the stores say',
          '1 December, 09:00',
        ]);
        expect(textsIn(tester, overviewRoutine('Stars and visits')), [
          'Stars and visits',
          'off',
        ]);
      },
    );

    testWidgets("when you tap The relays' night, "
        'then its chat opens with its sheet risen on it (schedules/p3 A).', (
      tester,
    ) async {
      await startPhoneOnOverview(tester, backend, project: Projects.larch.id);

      await clickRoutines(tester, overviewRoutine("The relays' night"));

      expect(phoneStack(tester).last, 'ChatScreen');
      expect(textsIn(tester, routinesSheet).first, "The relays' night");
      expect(routineOpened, findsOneWidget);
    });

    testWidgets(
      "when you type 'stores' in the Overview's Find, "
      'then What the stores say shows alone, out of its fold, and Find says it found one (schedules/p3 A).',
      (tester) async {
        await startPhoneOnOverview(tester, backend, project: Projects.larch.id);

        await typeInFind(tester, find.byType(ProjectScreen), 'stores');

        expect(overviewRoutineNames(tester), ['What the stores say']);
        expect(moreRoutines, findsNothing);
        expect(find.byType(TreeRow), findsNothing);
        expect(foundSaid(tester, find.byType(ProjectScreen)), '1 found');
      },
    );
  });
}
