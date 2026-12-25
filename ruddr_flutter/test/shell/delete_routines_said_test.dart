import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/captures.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart' show ChatState, MadeUp;
import '../support/motion.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import '../support/tide_routines.dart';
import 'delete_routines_test.dart' show whatGoes;

// Delete's question names the routines the server says go with a chat
// (S745; routines.md, *When its chat goes*), an archived one's too, which
// stopped with it and are in no list: at once, and a line of them that comes
// later comes in the room the question keeps, so that nothing under it
// moves.

/// Starts the app in a desktop window on [backend], Ship 2.1 open.
Future<void> openShip(WidgetTester tester, FakeBackend backend) =>
    showAgentsPage(
      tester,
      backend,
      chat: MadeUp.ship.id,
      at: ChatState.drawnAt,
    );

/// Where the question's Delete stands.
Rect deleteStands(WidgetTester tester) =>
    tester.getRect(inDeleteSheet(find.text('Delete')));

/// How tall the words of what goes stand, without the room they keep.
double whatGoesTall(WidgetTester tester) =>
    tester.getSize(inDeleteSheet(find.text(whatGoes(tester)))).height;

void main() {
  readsSemantics();

  testWidgets('Given Ship 2.1 archived, with a routine, Tide report, '
      'when Delete… is chosen in its ⋯, '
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

  testWidgets('Given Ship 2.1 archived, with two routines, '
      'when Delete… is chosen in its ⋯, '
      'then the question says that its 2 routines go with it.', (tester) async {
    await openShip(
      tester,
      FakeBackend(
        chats: [MadeUp.mapTiles, MadeUp.docsPass, TideRoutines.archivedShip],
        routines: [TideRoutines.report, TideRoutines.gaugesOff],
      ),
    );

    await chooseInChatMenu(tester, 'Delete…');

    expect(
      whatGoes(tester),
      'Ruddr forgets the chat: its messages here, its name and its avatar. '
      'Its 2 routines go with it. '
      'Its pages and decisions stay with tide.',
    );
  });

  testWidgets(
    'Given Ship 2.1 archived, with none, and a routine of another of its project, '
    'when Delete… is chosen in its ⋯, '
    'then the question says nothing of routines.',
    (tester) async {
      await openShip(
        tester,
        FakeBackend(
          chats: [
            MadeUp.mapTiles,
            MadeUp.docsPass,
            TideRoutines.archivedShip,
            TideRoutines.lights,
          ],
          routines: [TideRoutines.lamps],
        ),
      );

      await chooseInChatMenu(tester, 'Delete…');

      expect(
        whatGoes(tester),
        'Ruddr forgets the chat: its messages here, its name and its avatar. '
        'Its pages and decisions stay with tide.',
      );
    },
  );

  testWidgets('Given Delete asking of Ship 2.1, which has no routine, '
      'when its agent sets one, Tide report, '
      'then the question says that its routine, Tide report, goes with it.', (
    tester,
  ) async {
    final backend = FakeBackend(chats: MadeUp.chats);
    await openShip(tester, backend);
    await chooseInChatMenu(tester, 'Delete…');

    backend.tellRoutine(TideRoutines.report);
    await settle(tester);

    expect(
      whatGoes(tester),
      'Ruddr forgets the chat: its messages here, its name and its avatar. '
      'Its routine, Tide report, goes with it. '
      'Its pages and decisions stay with tide.',
    );
  });

  testWidgets(
    "Given a server from before it could say what goes with a chat, and Ship 2.1's routine in its project's list, "
    'when Delete… is chosen in its ⋯, '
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
    'Given Ship 2.1 with a routine, Tide report, the server slow to say what goes with it, '
    'when Delete… is chosen in its ⋯, '
    'then the question asks at once, with nothing of routines yet.',
    (tester) async {
      await openShip(
        tester,
        FakeBackend(chats: MadeUp.chats, routines: [TideRoutines.report])
          ..routinesWithWait.add(Completer<void>().future),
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
    'Given Delete asking of Ship 2.1 before the server says that a routine of the longest name goes with it, '
    'when it does, '
    'then the question names the routine, its Delete where it stood.',
    (tester) async {
      final said = Completer<void>();
      await openShip(
        tester,
        FakeBackend(chats: MadeUp.chats, routines: [TideRoutines.longNamed])
          ..routinesWithWait.add(said.future),
      );
      await chooseInChatMenu(tester, 'Delete…');
      final stood = deleteStands(tester);
      final wasTall = whatGoesTall(tester);

      said.complete();
      await settle(tester);

      expect(whatGoes(tester), contains(TideRoutines.longNamed.name));
      // It took more lines, in the room kept for it.
      expect(whatGoesTall(tester), greaterThan(wasTall));
      expect(deleteStands(tester), stood);
    },
  );

  testWidgets(
    'Given Delete asking of Ship 2.1, which has no routine, before the server says so, '
    'when it does, '
    'then the Delete stays where it stood.',
    (tester) async {
      final said = Completer<void>();
      await openShip(
        tester,
        FakeBackend(chats: MadeUp.chats)..routinesWithWait.add(said.future),
      );
      await chooseInChatMenu(tester, 'Delete…');
      final stood = deleteStands(tester);

      said.complete();
      await settle(tester);

      expect(deleteStands(tester), stood);
    },
  );

  testWidgets(
    'Given Delete asking of Ship 2.1 archived, with no routine, before the server says so, '
    'when it does, '
    'then the Delete stays where it stood.',
    (tester) async {
      final said = Completer<void>();
      await openShip(
        tester,
        FakeBackend(
          chats: [MadeUp.mapTiles, MadeUp.docsPass, TideRoutines.archivedShip],
        )..routinesWithWait.add(said.future),
      );
      await chooseInChatMenu(tester, 'Delete…');
      final stood = deleteStands(tester);

      said.complete();
      await settle(tester);

      expect(deleteStands(tester), stood);
    },
  );

  testWidgets(
    'Given Delete asked of Ship 2.1 with no routine and canceled, one of the longest name set since, and Delete asking again before the server says so, '
    'when it does, '
    'then the question names it, its Delete where it stood.',
    (tester) async {
      final said = Completer<void>();
      final backend = FakeBackend(chats: MadeUp.chats);
      await openShip(tester, backend);
      await chooseInChatMenu(tester, 'Delete…');
      await tester.tap(inDeleteSheet(find.text('Cancel')));
      await settle(tester);
      backend.tellRoutine(TideRoutines.longNamed);
      await settle(tester);
      backend.routinesWithWait.add(said.future);
      await chooseInChatMenu(tester, 'Delete…');
      final asked = whatGoes(tester);
      final stood = deleteStands(tester);

      said.complete();
      await settle(tester);

      expect(asked, isNot(contains('routine')));
      expect(whatGoes(tester), contains(TideRoutines.longNamed.name));
      expect(deleteStands(tester), stood);
    },
  );

  // Its captures, for the coordinator: an archived chat's question before
  // the server says and after.

  testWidgets(
    'Given Delete asking of Ship 2.1 archived, before the server says what goes with it, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openShip(
        tester,
        FakeBackend(
          chats: [MadeUp.mapTiles, MadeUp.docsPass, TideRoutines.archivedShip],
          routines: [TideRoutines.longNamed],
        )..routinesWithWait.add(Completer<void>().future),
      );
      await chooseInChatMenu(tester, 'Delete…');

      final size = await captureWindow(tester, 'delete-archived-waits.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Delete asking of Ship 2.1 archived, once the server said what goes with it, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final said = Completer<void>();
      await openShip(
        tester,
        FakeBackend(
          chats: [MadeUp.mapTiles, MadeUp.docsPass, TideRoutines.archivedShip],
          routines: [TideRoutines.longNamed],
        )..routinesWithWait.add(said.future),
      );
      await chooseInChatMenu(tester, 'Delete…');
      said.complete();
      await settle(tester);

      final size = await captureWindow(tester, 'delete-archived-said.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Delete asking of Ship 2.1 archived, once the server said what goes with it, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openShip(
        tester,
        FakeBackend(
          chats: [MadeUp.mapTiles, MadeUp.docsPass, TideRoutines.archivedShip],
          routines: [TideRoutines.longNamed],
        ),
      );
      await chooseInChatMenu(tester, 'Delete…');

      final size = await captureWindow(tester, 'delete-archived-said.dark');

      expect(size, desktopDrawing);
    },
  );
}
