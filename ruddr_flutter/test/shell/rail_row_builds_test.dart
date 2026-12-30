import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/key_stops.dart' show KeyList;

import '../support/app.dart';
import '../support/builds.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/focus.dart';
import '../support/motion.dart';

// A323: the rail builds a row only once what it draws changes. A chat whose
// seen time alone moves builds none; opening a chat with nothing new on it
// builds its row and the one it leaves, and nothing that holds the rows
// that stay (one with news builds its row again as its dot clears, once its
// thread shows: L158); a check that changes no row's place in Focus builds
// no list; and a row's dot, its counts and its line still change as what
// waits on its chat does.

/// [chat], its agent asking you only to allow [summary], under [id], since
/// [since].
Chat asking(
  Chat chat, {
  required String id,
  required String summary,
  required DateTime since,
}) => chat.copyWith(
  approvals: [
    Approval(id: id, summary: summary, requestedAt: since, tool: 'Bash'),
  ],
);

/// Opens the chat of the row named [name] with a click on its row, and
/// lets its chat come in.
Future<void> clickRow(WidgetTester tester, String name) async {
  await tester.tap(chatRowOf(name));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// The names of the rows the list shows selected, in its order.
String selectedRows(WidgetTester tester) => [
  for (final row in tester.widgetList<ChatRow>(
    find.descendant(of: find.byType(ChatList), matching: find.byType(ChatRow)),
  ))
    if (row.selected) row.chat.name,
].join(', ');

/// A check on Map tiles that its agent goes on without, asked at 14:30.
final tilesCheck = Decision(
  id: const DecisionId(61),
  project: MadeUp.atlas.id,
  topic: 'tiles',
  code: 'c1',
  chat: MadeUp.mapTiles.id,
  state: DecisionState.notBlocking,
  kind: DecisionKind.check,
  latestVersion: 1,
  openedAt: DateTime(2026, 11, 6, 14, 30),
);

/// [tilesCheck]'s question.
final tilesCheckView = DecisionView(
  version: 1,
  blocks: const [DecisionBlock(id: 'q', text: 'The tiles in the live app')],
);

void main() {
  testWidgets(
    'Given Map tiles, Docs pass and Ship 2.1 at rest in a desktop window, Map tiles open, waiting on its Allow?, '
    'when the server tells you saw Map tiles at 14:32, its seen time alone moving, '
    'then no row builds.',
    (tester) async {
      setDesktopDrawingSize(tester);
      final backend = FakeBackend(chats: MadeUp.chats);
      await pumpApp(tester, backend: backend);
      await showChat(tester, MadeUp.mapTiles.id);

      final rows = await builtOf<ChatRow>(
        () => changeChat(
          tester,
          backend,
          MadeUp.mapTiles.id,
          (chat) => chat.withSeen(DateTime(2026, 11, 6, 14, 32)),
        ),
      );

      expect([for (final row in rows) row.chat.name], isEmpty);
    },
  );

  group(
    'Given Map tiles, Docs pass and Ship 2.1 at rest in a desktop window, seen through Focus, Map tiles under Needs you for its Allow?, '
    'when a check opens on Map tiles that its agent goes on without,',
    () {
      testWidgets('then the list of chats builds nothing.', (tester) async {
        setDesktopDrawingSize(tester);
        final backend = FakeBackend(
          chats: MadeUp.chats,
          decisionViews: {tilesCheck.id: tilesCheckView},
        );
        await pumpApp(tester, backend: backend);
        await lookThrough(tester, 'Focus');

        final lists = await builtOf<ChatList>(() async {
          backend.decisions = [tilesCheck];
          await readDecisions(tester);
        });

        expect(lists, isEmpty);
      });

      testWidgets("then Map tiles' row counts it in its ring.", (tester) async {
        setDesktopDrawingSize(tester);
        final backend = FakeBackend(
          chats: MadeUp.chats,
          decisionViews: {tilesCheck.id: tilesCheckView},
        );
        await pumpApp(tester, backend: backend);
        await lookThrough(tester, 'Focus');

        backend.decisions = [tilesCheck];
        await readDecisions(tester);

        expect(countsOn(tester, 'Map tiles'), 'gold 1, ring 1');
      });
    },
  );

  group(
    'Given Map tiles, Docs pass and Ship 2.1 at rest in a desktop window, Ship 2.1 open,',
    () {
      testWidgets(
        "when you click Docs pass' row, with nothing new on it, "
        "then Docs pass' row and Ship 2.1's build, once each, and no other.",
        (tester) async {
          setDesktopDrawingSize(tester);
          await pumpApp(tester, backend: FakeBackend(chats: MadeUp.chats));
          await showChat(tester, MadeUp.ship.id);

          final rows = await builtOf<ChatRow>(
            () => clickRow(tester, 'Docs pass'),
          );

          expect([for (final row in rows) row.chat.name]..sort(), [
            'Docs pass',
            'Ship 2.1',
          ]);
        },
      );

      testWidgets(
        "when you click Docs pass' row, with nothing new on it, "
        "then nothing that holds Map tiles' row in the list builds as Docs pass' row takes the selection.",
        (tester) async {
          setDesktopDrawingSize(tester);
          await pumpApp(tester, backend: FakeBackend(chats: MadeUp.chats));
          await showChat(tester, MadeUp.ship.id);

          // The list itself takes the selection, and says its rows to the
          // keyboard: no row of it does.
          final builds = await buildsHolding<KeyList>(
            chatRowOf('Map tiles'),
            () => clickRow(tester, 'Docs pass'),
          );

          expect(
            (stays: builds, selected: selectedRows(tester)),
            (stays: 0, selected: 'Docs pass'),
          );
        },
      );

      testWidgets(
        "when Map tiles' agent asks again under its Allow?'s id, to run git push origin tiles-2, "
        'then its row reads the new command.',
        (tester) async {
          setDesktopDrawingSize(tester);
          final backend = FakeBackend(chats: MadeUp.chats);
          await pumpApp(tester, backend: backend);
          await showChat(tester, MadeUp.ship.id);

          await changeChat(
            tester,
            backend,
            MadeUp.mapTiles.id,
            (chat) => asking(
              chat,
              id: 'push',
              summary: 'git push origin tiles-2',
              since: DateTime(2026, 11, 6, 14, 25),
            ),
          );

          expect(
            rowReads(tester, 'Map tiles').line,
            'Allow? · git push origin tiles-2',
          );
        },
      );

      testWidgets("when Docs pass' agent asks to run flutter test, "
          'then its row counts it in gold.', (tester) async {
        setDesktopDrawingSize(tester);
        final backend = FakeBackend(chats: MadeUp.chats);
        await pumpApp(tester, backend: backend);
        await showChat(tester, MadeUp.ship.id);

        await changeChat(
          tester,
          backend,
          MadeUp.docsPass.id,
          (chat) => asking(
            chat,
            id: 'tests',
            summary: 'flutter test',
            since: DateTime(2026, 11, 6, 14, 30),
          ),
        );

        expect(countsOn(tester, 'Docs pass'), 'gold 1');
      });

      testWidgets("when Docs pass' agent asks to run flutter test, "
          'then its avatar carries the dot of what needs you.', (tester) async {
        setDesktopDrawingSize(tester);
        final backend = FakeBackend(chats: MadeUp.chats);
        await pumpApp(tester, backend: backend);
        await showChat(tester, MadeUp.ship.id);

        await changeChat(
          tester,
          backend,
          MadeUp.docsPass.id,
          (chat) => asking(
            chat,
            id: 'tests',
            summary: 'flutter test',
            since: DateTime(2026, 11, 6, 14, 30),
          ),
        );

        expect(dotOn(tester, 'Docs pass'), AvatarMark.need);
      });
    },
  );
}
