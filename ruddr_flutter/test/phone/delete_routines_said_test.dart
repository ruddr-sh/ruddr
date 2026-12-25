import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/ask_once.dart';
import '../support/captures.dart' show captureWindow;
import '../support/chat_menu.dart';
import '../support/fixtures.dart' show ChatState, MadeUp;
import '../support/motion.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/semantics.dart';
import '../support/system.dart';
import '../support/tide_routines.dart';

// Delete's question on the phone names the routines the server says go with
// a chat (S745), as the desktop's sheet does: an archived one's too, and a
// line of them that comes later comes in the room the question keeps.

/// Starts the app on the phone on [backend], Ship 2.1 open.
Future<void> openShip(WidgetTester tester, FakeBackend backend) =>
    showAgentsPageOnPhone(
      tester,
      backend,
      chat: MadeUp.ship.id,
      at: ChatState.drawnAt,
    );

/// What the question says goes, the first of its paragraphs.
String whatGoes(WidgetTester tester) => questionWords(tester)[1];

/// How tall the words of what goes stand, without the room they keep.
double whatGoesTall(WidgetTester tester) =>
    tester.getSize(inQuestion(find.text(whatGoes(tester)))).height;

/// Where the question and its Delete stand.
({Rect question, Rect delete}) stands(WidgetTester tester) => (
  question: tester.getRect(questionBox),
  delete: tester.getRect(inQuestion(find.text('Delete'))),
);

void main() {
  readsSemantics();

  testWidgets('Given Ship 2.1 archived, with a routine, Tide report, '
      'when Delete… is chosen in its ⋮, '
      'then the question says that its routine, Tide report, goes with it.', (
    tester,
  ) async {
    await openShip(
      tester,
      FakeBackend(
        chats: [MadeUp.mapTiles, MadeUp.docsPass, TideRoutines.archivedShip],
        routines: [TideRoutines.report],
      ),
    );

    await chooseInChatMenu(tester, 'Delete…');

    expect(
      whatGoes(tester),
      'Ruddr forgets the chat: its messages here, its name and its avatar. '
      'Its routine, Tide report, goes with it. '
      'Its pages and decisions stay with tide.',
    );
  });

  testWidgets(
    'Given Delete asking of Ship 2.1, which has one routine, Tide report, '
    'when its agent sets another, '
    'then the question says that its 2 routines go with it.',
    (tester) async {
      final backend = FakeBackend(
        chats: MadeUp.chats,
        routines: [TideRoutines.report],
      );
      await openShip(tester, backend);
      await chooseInChatMenu(tester, 'Delete…');

      backend.tellRoutine(TideRoutines.gaugesOff);
      await settle(tester);

      expect(
        whatGoes(tester),
        'Ruddr forgets the chat: its messages here, its name and its avatar. '
        'Its 2 routines go with it. '
        'Its pages and decisions stay with tide.',
      );
    },
  );

  testWidgets(
    "Given a server from before it could say what goes with a chat, and Ship 2.1's routine in its project's list, "
    'when Delete… is chosen in its ⋮, '
    'then the question says nothing of routines.',
    (tester) async {
      await openShip(
        tester,
        FakeBackend(chats: MadeUp.chats, routines: [TideRoutines.report])
          ..tellsRoutinesWith = false,
      );

      await chooseInChatMenu(tester, 'Delete…');

      expect(
        whatGoes(tester),
        'Ruddr forgets the chat: its messages here, its name and its avatar. '
        'Its pages and decisions stay with tide.',
      );
    },
  );

  testWidgets(
    'Given Delete asking of Ship 2.1 before the server says that a routine, Tide report, goes with it, '
    'when it does, '
    'then the question names it, and stands where it stood, its Delete too.',
    (tester) async {
      final said = Completer<void>();
      await openShip(
        tester,
        FakeBackend(chats: MadeUp.chats, routines: [TideRoutines.report])
          ..routinesWithWait.add(said.future),
      );
      await chooseInChatMenu(tester, 'Delete…');
      final asked = whatGoes(tester);
      final stood = stands(tester);
      final wasTall = whatGoesTall(tester);

      said.complete();
      await settle(tester);

      expect(asked, isNot(contains('routine')));
      expect(whatGoes(tester), contains('Tide report'));
      // It took more lines, in the room kept for it.
      expect(whatGoesTall(tester), greaterThan(wasTall));
      expect(stands(tester), stood);
    },
  );

  testWidgets(
    'Given Delete asking of Ship 2.1 before the server says that a routine of the longest name goes with it, '
    'when it does, '
    'then the question names it, and stands where it stood, its Delete too.',
    (tester) async {
      final said = Completer<void>();
      await openShip(
        tester,
        FakeBackend(chats: MadeUp.chats, routines: [TideRoutines.longNamed])
          ..routinesWithWait.add(said.future),
      );
      await chooseInChatMenu(tester, 'Delete…');
      final stood = stands(tester);

      said.complete();
      await settle(tester);

      expect(whatGoes(tester), contains(TideRoutines.longNamed.name));
      expect(stands(tester), stood);
    },
  );

  // Its captures, for the coordinator: the question before the server says
  // what goes with the chat, and once it said.

  testWidgets(
    'Given Delete asking of Ship 2.1 archived, before the server says what goes with it, in the light theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openShip(
        tester,
        FakeBackend(
          chats: [MadeUp.mapTiles, MadeUp.docsPass, TideRoutines.archivedShip],
          routines: [TideRoutines.report],
        )..routinesWithWait.add(Completer<void>().future),
      );
      await chooseInChatMenu(tester, 'Delete…');

      final size = await captureWindow(
        tester,
        'delete-archived-waits-phone.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Delete asking of Ship 2.1 archived, once the server said what goes with it, in the light theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final said = Completer<void>();
      await openShip(
        tester,
        FakeBackend(
          chats: [MadeUp.mapTiles, MadeUp.docsPass, TideRoutines.archivedShip],
          routines: [TideRoutines.report],
        )..routinesWithWait.add(said.future),
      );
      await chooseInChatMenu(tester, 'Delete…');
      said.complete();
      await settle(tester);

      final size = await captureWindow(
        tester,
        'delete-archived-said-phone.light',
      );

      expect(size, phoneDrawing);
    },
  );
}
