import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/routine.dart';

import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/chat_menu.dart';
import '../support/fixtures.dart' show MadeUp;
import '../support/motion.dart';
import '../support/semantics.dart';
import '../support/tide_routines.dart';

// Delete's question names the routines that go with a chat (L620;
// routines.md, *When its chat goes*: "Deleting it deletes them"): one by
// its name, more by their count, a coordinator's with its members', and
// nothing more for a chat with none.

/// Starts the app in a desktop window on [chats] and their [routines],
/// Docs pass open, and opens Ship 2.1's row's menu.
Future<void> openShipsMenu(
  WidgetTester tester, {
  required List<Chat> chats,
  required List<Routine> routines,
}) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: FakeBackend(chats: chats, routines: routines),
    frame: FakeFrame(),
  );
  await deliver(tester);
  await showChat(tester, MadeUp.docsPass.id);
  await rightClick(tester, railRowOf('Ship 2.1'));
  await settle(tester);
}

/// Chooses Delete… in the menu that shows, and lets its sheet come.
Future<void> askDelete(WidgetTester tester) async {
  await tester.tap(menuItem('Delete…'));
  await settle(tester);
}

/// The first of the question's paragraphs: what goes, then what stays.
String whatGoes(WidgetTester tester) => tester
    .widgetList<Text>(inDeleteSheet(find.textContaining('Ruddr forgets')))
    .single
    .data!;

void main() {
  readsSemantics();

  testWidgets('Given Ship 2.1 with a routine, Tide report, '
      'when Delete… is chosen in its menu, '
      'then the question says that its routine, Tide report, goes with it.', (
    tester,
  ) async {
    await openShipsMenu(
      tester,
      chats: MadeUp.chats,
      routines: [TideRoutines.report],
    );

    await askDelete(tester);

    expect(
      whatGoes(tester),
      'Ruddr forgets the chat: its messages here, its name and its avatar. '
      'Its routine, Tide report, goes with it. '
      'Its pages and decisions stay with tide.',
    );
  });

  testWidgets('Given Ship 2.1 with a routine, Tide report, '
      'when Delete… is chosen in its menu, '
      'then the question names it from its first frame.', (tester) async {
    await openShipsMenu(
      tester,
      chats: MadeUp.chats,
      routines: [TideRoutines.report],
    );

    await tester.tap(menuItem('Delete…'));
    await framesUntilFound(tester, deleteSheet);

    expect(whatGoes(tester), contains('Tide report'));
  });

  testWidgets('Given Ship 2.1 with two routines, one of them off, '
      'when Delete… is chosen in its menu, '
      'then the question says that its 2 routines go with it.', (tester) async {
    await openShipsMenu(
      tester,
      chats: MadeUp.chats,
      routines: [TideRoutines.report, TideRoutines.gaugesOff],
    );

    await askDelete(tester);

    expect(
      whatGoes(tester),
      'Ruddr forgets the chat: its messages here, its name and its avatar. '
      'Its 2 routines go with it. '
      'Its pages and decisions stay with tide.',
    );
  });

  testWidgets(
    "Given Ship 2.1 with none, and a routine of another of tide's chats, "
    'when Delete… is chosen in its menu, '
    'then the question says nothing of routines.',
    (tester) async {
      await openShipsMenu(
        tester,
        chats: [...MadeUp.chats, TideRoutines.lights],
        routines: [TideRoutines.lamps],
      );

      await askDelete(tester);

      expect(
        whatGoes(tester),
        'Ruddr forgets the chat: its messages here, its name and its avatar. '
        'Its pages and decisions stay with tide.',
      );
    },
  );

  testWidgets(
    "Given Ship 2.1 a coordinator with no routine, its member's one Buoy count, "
    'when Delete… is chosen in its menu, '
    'then the question says that their routine, Buoy count, goes with them.',
    (tester) async {
      await openShipsMenu(
        tester,
        chats: [
          MadeUp.mapTiles,
          MadeUp.docsPass,
          TideRoutines.coordinating,
          TideRoutines.tester,
        ],
        routines: [TideRoutines.buoys],
      );

      await askDelete(tester);

      expect(
        whatGoes(tester),
        'Ruddr forgets the chat and its member: their messages here, their '
        'names and their avatars. '
        'Their routine, Buoy count, goes with them. '
        'Their pages and decisions stay with tide.',
      );
    },
  );

  testWidgets(
    'Given Ship 2.1 a coordinator with a routine, and its member with another, '
    'when Delete… is chosen in its menu, '
    'then the question says that their 2 routines go with them.',
    (tester) async {
      await openShipsMenu(
        tester,
        chats: [
          MadeUp.mapTiles,
          MadeUp.docsPass,
          TideRoutines.coordinating,
          TideRoutines.tester,
        ],
        routines: [TideRoutines.report, TideRoutines.buoys],
      );

      await askDelete(tester);

      expect(
        whatGoes(tester),
        'Ruddr forgets the chat and its member: their messages here, their '
        'names and their avatars. '
        'Their 2 routines go with them. '
        'Their pages and decisions stay with tide.',
      );
    },
  );
}
