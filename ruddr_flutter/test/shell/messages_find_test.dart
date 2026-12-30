import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart' show chatOf;
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/model/chat_find.dart';
import 'package:ruddr_flutter/src/model/thread.dart'
    show AgentMessage, YourMessage;
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;
import 'package:ruddr_flutter/src/shell/rail.dart' show Rail;

import '../phone/home_find_test.dart' show wordsIn;
import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/chat_find.dart';
import '../support/fixtures.dart';
import '../support/list_find.dart' show findHasKeys;
import '../support/messages_find.dart';
import '../support/motion.dart';
import '../support/rail_find.dart';
import '../support/thread_fixtures.dart' show Threaded;
import '../support/wire_fixtures.dart' show retryFixRow;
import 'chat_find_test.dart' show foundIn, said, searchSaying, wordIn;
import 'opens_from_memory_test.dart' show openFromRow;

// The rail's Find looks in what was said too (A630; design page 133's
// `#find-a` and `#find-open`; small-r10/p1 A; shell.md, *One Find*): from
// three letters, the chats whose messages say your words come under those
// found by their rows, and a row opens its chat at that message, with the
// chat's own Find on it.

/// Triage's message about the lanterns, of two days before the drawing.
final triageSays = saysIn(
  ChatState.triage,
  'You asked which of the piers still has lanterns after dark.',
  at: DateTime(2026, 11, 4, 9),
  count: 12,
);

/// Yours to Cadernos about them, of the day before.
final cadernosSays = saysIn(
  ChatState.cadernos,
  'Do the lanterns need oil?',
  by: FoundKind.yours,
  at: DateTime(2026, 11, 5, 18),
);

/// What the rail's Find says at its end, as `2 so far`; null while it says
/// nothing.
String? findSays(WidgetTester tester) {
  final says = find.descendant(
    of: railFind,
    matching: find.textContaining(RegExp(r'^\d+ (so far|found)$')),
  );
  return says.evaluate().isEmpty ? null : tester.widget<Text>(says).data;
}

/// Types [words] in the rail's Find, and draws one frame.
Future<void> typesOneFrame(WidgetTester tester, String words) async {
  await tester.enterText(
    find.descendant(of: railFind, matching: find.byType(EditableText)),
    words,
  );
  await tester.pump();
}

void main() {
  group(
    'Given Cadernos and Triage, whose messages alone say lanterns, twelve of them in Triage, and Find open in the rail,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(chats: ChatState.atRest, clock: drawingClock())
          ..messagesSaying = (_) => [cadernosSays, triageSays];
      });

      Future<void> openFind(WidgetTester tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await clickRailGlass(tester);
      }

      testWidgets(
        "when 'lantern' is typed, "
        'then Messages lists each once, in the order they were found, with its newest message, its day and how many when more than one.',
        (tester) async {
          await openFind(tester);

          await typeInRailFind(tester, 'lantern');

          expect(messagesHeading(tester), ('Messages', 2));
          expect(messageRows(tester), [
            (
              chat: 'Cadernos',
              line: 'You: Do the lanterns need oil?',
              day: 'Yesterday',
              count: null,
            ),
            (
              chat: 'Triage',
              line: '…still has lanterns after dark.',
              day: 'Nov 4',
              count: 12,
            ),
          ]);
        },
      );

      testWidgets("when 'lantern' is typed, "
          'then the words are lit in each message, and Find says 2 found.', (
        tester,
      ) async {
        await openFind(tester);

        await typeInRailFind(tester, 'lantern');

        expect(litIn(tester, messageRowOf('Cadernos')), ['lantern']);
        expect(litIn(tester, messageRowOf('Triage')), ['lantern']);
        expect(findSays(tester), '2 found');
      });

      testWidgets("when 'la' is typed, "
          'then no message is looked for.', (tester) async {
        await openFind(tester);

        await typeInRailFind(tester, 'la');

        expect(backend.messagesFindsAsked, isEmpty);
        expect(messagesHeading(tester), isNull);
      });

      testWidgets("when 'lantern' is typed and × clicked, "
          'then Messages is gone with Find.', (tester) async {
        await openFind(tester);
        await typeInRailFind(tester, 'lantern');

        await tester.tap(closeRailFind);
        await settle(tester);

        expect(railFind, findsNothing);
        expect(messagesHeading(tester), isNull);
      });
    },
  );

  group(
    'Given Triage, whose name and an older message of it say triage, and Search, whose last line says the layouts are ready, as its newest message does,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: [
            for (final chat in ChatState.atRest)
              chat.id == ChatState.search.id
                  ? chat.copyWith(
                      line: AgentMessage(
                        id: 'a9',
                        at: chat.latestAt!,
                        text: chat.latest!,
                      ),
                    )
                  : chat,
          ],
          clock: drawingClock(),
        );
      });

      testWidgets(
        "when 'triage' is typed in the rail's Find, "
        'then Triage stands by its name, and under Messages with that message.',
        (tester) async {
          backend.messagesSaying = (_) => [
            saysIn(
              ChatState.triage,
              'The triage of batch 1 is done.',
              at: DateTime(2026, 11, 3, 9),
            ),
          ];
          setDesktopDrawingSize(tester);
          await pumpApp(tester, backend: backend);
          await clickRailGlass(tester);

          await typeInRailFind(tester, 'triage');

          expect(railFound(tester), ['Triage', 'Triage']);
          expect(
            messageRows(tester).single.line,
            'The triage of batch 1 is done.',
          );
        },
      );

      testWidgets(
        "when 'tide' is typed in the rail's Find, which you said in one of Triage's threads the day before, "
        'then Triage stands under Messages with your words there and their day.',
        (tester) async {
          backend.messagesSaying = (_) => [
            saysIn(
              ChatState.triage,
              'Which tide is it?',
              by: FoundKind.yours,
              at: DateTime(2026, 11, 5, 18),
              inThread: FoundItem(
                itemId: 'thread:7',
                kind: FoundKind.thread,
                at: DateTime(2026, 11, 3, 9),
                name: 'T3',
                text: 'Which tide is it?',
              ),
            ),
          ];
          setDesktopDrawingSize(tester);
          await pumpApp(tester, backend: backend);
          await clickRailGlass(tester);

          await typeInRailFind(tester, 'tide');

          expect(messageRows(tester), [
            (
              chat: 'Triage',
              line: 'You: Which tide is it?',
              day: 'Yesterday',
              count: null,
            ),
          ]);
        },
      );

      testWidgets("when 'layouts' is typed in the rail's Find, "
          'then Search stands once, its row saying that message already.', (
        tester,
      ) async {
        backend.messagesSaying = (_) => [
          saysIn(
            ChatState.search,
            ChatState.search.latest!,
            at: ChatState.search.latestAt!,
            count: 3,
            itemId: 'a9',
          ),
        ];
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await clickRailGlass(tester);

        await typeInRailFind(tester, 'layouts');

        expect(railFound(tester), ['Search']);
        expect(messagesHeading(tester), isNull);
        expect(findSays(tester), '1 found');
      });
    },
  );

  testWidgets(
    'Given Lantern work, whose last message says lantern, and whose row says that a thread of it has a newer reply, '
    "when 'lantern' is typed in the rail's Find, which that reply says too, "
    'then the reply stands under Messages.',
    (tester) async {
      const reply = 'Bring another lantern to the quay.';
      final chat = Threaded.chat.copyWith(
        name: 'Lantern work',
        latest: 'The lantern stays lit.',
        latestWrittenAt: Threaded.at(14, 0),
        newsThread: Threaded.context,
      );
      final backend = FakeBackend(chats: [chat], clock: drawingClock())
        ..messagesSaying = (_) => [
          saysIn(
            chat,
            reply,
            at: Threaded.at(15, 45),
            inThread: FoundItem(
              itemId: 'thread:${Threaded.context.id.value}',
              kind: FoundKind.thread,
              at: Threaded.context.openedAt,
              name: Threaded.context.topic,
              text: reply,
            ),
          ),
        ];
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await clickRailGlass(tester);

      await typeInRailFind(tester, 'lantern');

      expect(
        find.descendant(
          of: foundRowOf('Lantern work'),
          matching: find.textContaining('Thread ·', findRichText: true),
        ),
        findsOneWidget,
      );
      expect(messageRows(tester).map((row) => row.line).toList(), [reply]);
    },
  );

  testWidgets(
    "Given Lantern work, whose row says its state's headline, Checking lantern placements, newer than its last message, "
    "when 'lantern' is typed in the rail's Find, which that message says too, "
    'then the message stands under Messages.',
    (tester) async {
      const placed = 'I placed the lantern at the gate.';
      const headline = 'Checking lantern placements';
      final said = Threaded.at(14, 0);
      final checking = Threaded.at(14, 1);
      final chat = chatOf(
        retryFixRow(name: 'Lantern work', latestMessageAt: said).copyWith(
          latestMessage: placed,
          headline: headline,
          headlineAt: checking,
          line: wire.ChatItem(
            id: 'now:v1',
            kind: wire.ChatItemKind.stateUpdated,
            queued: false,
            running: false,
            truncated: false,
            stateBlock: 'now',
            text: headline,
            at: checking,
          ),
        ),
      );
      final backend = FakeBackend(chats: [chat], clock: drawingClock())
        ..messagesSaying = (_) => [saysIn(chat, placed, at: said)];
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await clickRailGlass(tester);

      await typeInRailFind(tester, 'lantern');

      expect(
        find.descendant(
          of: foundRowOf('Lantern work'),
          matching: find.text(headline, findRichText: true),
        ),
        findsOneWidget,
      );
      expect(messageRows(tester).map((row) => row.line).toList(), [placed]);
    },
  );

  testWidgets(
    'Given Lantern work, whose row says Picture, for the picture you sent with no words after a message of its agent about a picture, '
    "when 'picture' is typed in the rail's Find, "
    "then its agent's message stands under Messages.",
    (tester) async {
      const about = 'The picture of the gate is ready.';
      final chat = chatOf(
        retryFixRow(
          name: 'Lantern work',
          latestMessageAt: Threaded.at(14, 1),
        ).copyWith(
          latestMessage: 'Picture',
          line: wire.ChatItem(
            id: 'u2',
            kind: wire.ChatItemKind.userText,
            queued: false,
            running: false,
            truncated: false,
            text: '',
            images: ['p1'],
            at: Threaded.at(14, 1),
          ),
        ),
      );
      final backend = FakeBackend(chats: [chat], clock: drawingClock())
        ..messagesSaying = (_) => [
          saysIn(chat, about, at: Threaded.at(14, 0), itemId: 'a1'),
        ];
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await clickRailGlass(tester);

      await typeInRailFind(tester, 'picture');

      expect(
        find.descendant(
          of: foundRowOf('Lantern work'),
          matching: find.text('Picture', findRichText: true),
        ),
        findsOneWidget,
      );
      expect(messageRows(tester).map((row) => row.line).toList(), [about]);
    },
  );

  testWidgets(
    'Given Harbor, whose row says Picture, for the picture harbor.png you sent with no words, '
    "when 'harbor' is typed in the rail's Find, which finds that picture by its name, "
    'then the picture stands under Messages by its name.',
    (tester) async {
      final chat = chatOf(
        retryFixRow(
          name: 'Harbor',
          latestMessageAt: Threaded.at(14, 1),
        ).copyWith(
          latestMessage: 'Picture',
          line: wire.ChatItem(
            id: 'u2',
            kind: wire.ChatItemKind.userText,
            queued: false,
            running: false,
            truncated: false,
            text: '',
            images: ['p1'],
            at: Threaded.at(14, 1),
          ),
        ),
      );
      final backend = FakeBackend(chats: [chat], clock: drawingClock())
        ..messagesSaying = (_) => [
          saysIn(
            chat,
            'harbor.png',
            by: FoundKind.attached,
            at: Threaded.at(14, 1),
            itemId: 'u2',
          ),
        ];
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await clickRailGlass(tester);

      await typeInRailFind(tester, 'harbor');

      expect(railFound(tester), ['Harbor', 'Harbor']);
      expect(messageRows(tester).single.line, contains('harbor.png'));
    },
  );

  testWidgets(
    'Given Lantern work, whose row says its last message, Is the lantern lit?, which you had sent in the same words an hour before, '
    "when 'lantern' is typed in the rail's Find, which has found the earlier one alone so far, "
    'then the earlier one stands under Messages.',
    (tester) async {
      const asked = 'Is the lantern lit?';
      final chat = chatOf(
        retryFixRow(
          name: 'Lantern work',
          latestMessageAt: Threaded.at(15, 0),
        ).copyWith(
          latestMessage: asked,
          line: wire.ChatItem(
            id: 'u2',
            kind: wire.ChatItemKind.userText,
            queued: false,
            running: false,
            truncated: false,
            text: asked,
            at: Threaded.at(15, 0),
          ),
        ),
      );
      final backend = FakeBackend(chats: [chat], clock: drawingClock())
        ..messagesSaying = (_) => [
          saysIn(
            chat,
            asked,
            by: FoundKind.yours,
            at: Threaded.at(14, 0),
            itemId: 'u1',
          ),
        ];
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await clickRailGlass(tester);

      await typeInRailFind(tester, 'lantern');

      expect(messageRows(tester).map((row) => row.line).toList(), [
        'You: $asked',
      ]);
    },
  );

  testWidgets(
    "Given Lantern work, whose row says its last message, the lantern stays lit, its PC not having read which of its chat's that is, "
    "when 'lantern' is typed in the rail's Find, which finds that message, "
    'then Lantern work stands once, its row saying it already.',
    (tester) async {
      const lit = 'The lantern stays lit.';
      final chat = chatOf(
        retryFixRow(
          name: 'Lantern work',
          latestMessageAt: Threaded.at(14, 0),
        ).copyWith(latestMessage: lit),
      );
      final backend = FakeBackend(chats: [chat], clock: drawingClock())
        ..messagesSaying = (_) => [saysIn(chat, lit, at: Threaded.at(14, 0))];
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await clickRailGlass(tester);

      await typeInRailFind(tester, 'lantern');

      expect(railFound(tester), ['Lantern work']);
      expect(messagesHeading(tester), isNull);
    },
  );

  testWidgets(
    'Given Lantern work, whose row says its last message, the lantern stays lit, a thread of it having a newer message of yours, '
    "when 'lantern' is typed in the rail's Find, which yours says too, "
    'then yours stands under Messages.',
    (tester) async {
      const yours = 'Which lantern?';
      final chat = Threaded.chat.copyWith(
        name: 'Lantern work',
        latest: 'The lantern stays lit.',
        latestWrittenAt: Threaded.at(14, 0),
      );
      final backend = FakeBackend(chats: [chat], clock: drawingClock())
        ..messagesSaying = (_) => [
          saysIn(
            chat,
            yours,
            by: FoundKind.yours,
            at: Threaded.at(15, 45),
            inThread: FoundItem(
              itemId: 'thread:${Threaded.context.id.value}',
              kind: FoundKind.thread,
              at: Threaded.context.openedAt,
              name: Threaded.context.topic,
              text: yours,
            ),
          ),
        ];
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await clickRailGlass(tester);

      await typeInRailFind(tester, 'lantern');

      expect(messageRows(tester).map((row) => row.line).toList(), [
        'You: $yours',
      ]);
    },
  );

  group(
    "Given the rail's Find open, and a server that takes its time over the messages,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(chats: ChatState.atRest, clock: drawingClock())
          ..holdsMessages = true;
      });

      Future<void> openFind(WidgetTester tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await clickRailGlass(tester);
      }

      testWidgets(
        "when 'tri' is typed, "
        'then in the next frame the field holds it, and Triage stands found by its name.',
        (tester) async {
          await openFind(tester);

          await typesOneFrame(tester, 'tri');

          expect(wordsIn(tester, Rail), 'tri');
          expect(railFound(tester), ['Triage']);
          expect(findSays(tester), '1 so far');
        },
      );

      testWidgets(
        "when 'tri', 'tria' and 'triag' are typed, one key after another, "
        'then each asks once, and only the last is still looked for.',
        (tester) async {
          await openFind(tester);

          await typesOneFrame(tester, 'tri');
          await typesOneFrame(tester, 'tria');
          await typesOneFrame(tester, 'triag');

          expect(backend.messagesFindsAsked, ['tri', 'tria', 'triag']);
          expect(
            [for (final find in backend.messagesFinds) find.words],
            ['triag'],
          );
        },
      );

      testWidgets("when 'tri' is typed and a space after it, "
          'then the same words are asked for once.', (tester) async {
        await openFind(tester);

        await typesOneFrame(tester, 'tri');
        await typesOneFrame(tester, 'tri ');

        expect(backend.messagesFindsAsked, ['tri']);
      });

      testWidgets(
        "when 'tri' is typed, and Cadernos then says it in a message, "
        "then Triage's row stands where it stood.",
        (tester) async {
          await openFind(tester);
          await typeInRailFind(tester, 'tri');
          final before = tester.getRect(foundRowOf('Triage'));

          backend.messagesFinds.single.finds([
            saysIn(
              ChatState.cadernos,
              'The trip takes two hours.',
              at: DateTime(2026, 11, 5),
            ),
          ]);
          await settle(tester);

          expect(messageChats(tester), ['Cadernos']);
          expect(tester.getRect(foundRowOf('Triage')), before);
        },
      );

      testWidgets(
        "when 'lantern' is typed, Triage told first and Cadernos later, though its message is newer, "
        'then Triage stands where it stood, and Cadernos under it.',
        (tester) async {
          await openFind(tester);
          await typeInRailFind(tester, 'lantern');
          backend.messagesFinds.single.finds([triageSays]);
          await settle(tester);
          final before = tester.getRect(messageRowOf('Triage'));

          backend.messagesFinds.single.finds([cadernosSays], done: true);
          await settle(tester);

          expect(messageChats(tester), ['Triage', 'Cadernos']);
          expect(tester.getRect(messageRowOf('Triage')), before);
        },
      );

      testWidgets(
        "when 'lantern' is typed and Triage told, then 'lanterns', whose search tells nothing yet, "
        'then Triage still stands under Messages.',
        (tester) async {
          await openFind(tester);
          await typeInRailFind(tester, 'lantern');
          backend.messagesFinds.single.finds([triageSays], done: true);
          await settle(tester);

          await typeInRailFind(tester, 'lanterns');

          expect(messageChats(tester), ['Triage']);
        },
      );

      testWidgets(
        "when 'lantern' is typed, which no row says, and the search goes on, "
        'then the list says that it searches your messages, and not that nothing was found.',
        (tester) async {
          await openFind(tester);

          await typeInRailFind(tester, 'lantern');
          await tester.pump(onItsWayAfter);
          await settle(tester);

          expect(
            find.textContaining('Searching your messages'),
            findsOneWidget,
          );
          expect(find.text('No results'), findsNothing);
        },
      );

      testWidgets("when 'lantern' is typed, and the search ends with none, "
          'then the list says No results.', (tester) async {
        await openFind(tester);
        await typeInRailFind(tester, 'lantern');

        backend.messagesFinds.single.finds(const [], done: true);
        await settle(tester);

        expect(find.text('No results').hitTestable(), findsOneWidget);
      });

      testWidgets(
        "when 'tri' is typed, and the search fails, "
        "then Triage still stands, over that your messages couldn't be searched, and why.",
        (tester) async {
          await openFind(tester);
          await typeInRailFind(tester, 'tri');

          backend.messagesFinds.single.fails(
            const Refused('Its disk is full', passes: true),
          );
          await settle(tester);

          expect(railFound(tester), ['Triage']);
          expect(
            find.textContaining("Couldn't search your messages"),
            findsOneWidget,
          );
          expect(find.textContaining('Its disk is full'), findsOneWidget);
        },
      );

      testWidgets("when the search for 'tri' fails and its words are clicked, "
          'then it is asked for again.', (tester) async {
        await openFind(tester);
        await typeInRailFind(tester, 'tri');
        backend.messagesFinds.single.fails(
          const Refused('Its disk is full', passes: true),
        );
        await settle(tester);

        await tester.tap(find.textContaining("Couldn't search your messages"));
        await settle(tester);

        expect(backend.messagesFindsAsked, ['tri', 'tri']);
      });
    },
  );

  group(
    'Given Search, whose message of twelve days ago alone says lantern, and Cadernos open on the desktop,',
    () {
      late YourMessage lantern;
      late FakeBackend backend;

      setUp(() {
        lantern = said('Is the lantern lit?', back: 12, n: 3);
        backend = searchSaying([lantern])
          ..messagesSaying = (_) => [
            MessagesIn(
              chat: ChatState.search.id,
              newest: foundIn(lantern),
              at: lantern.at,
              by: FoundKind.yours,
              count: 1,
            ),
          ];
      });

      Future<void> openFound(WidgetTester tester, {ChatId? from}) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await openFromRow(tester, from ?? ChatState.cadernos.id);
        await clickRailGlass(tester);
        await typeInRailFind(tester, 'lantern');
      }

      testWidgets('when its row under Messages is clicked, '
          'then Search stands at that message, its word lit, in sight.', (
        tester,
      ) async {
        await openFound(tester);

        await tester.tap(messageRowOf('Search'));
        await settle(tester);

        expect(wordIn(tester, 'Is the lantern lit?'), isTrue);
      });

      testWidgets(
        'when its row under Messages is clicked, '
        "then Search's own Find is open beside it on lantern, on that message, with the keys, and the rail's is closed.",
        (tester) async {
          await openFound(tester);

          await tester.tap(messageRowOf('Search'));
          await settle(tester);

          expect(
            (
              words: tester.widget<EditableText>(chatFindWords).controller.text,
              keys: chatFindCursor(tester).keys,
              on: foundOn(tester),
              rail: railFind.evaluate().length,
            ),
            (words: 'lantern', keys: true, on: 'Is the lantern lit?', rail: 0),
          );
        },
      );

      testWidgets(
        'when Search is opened, and its row under Messages is then clicked, '
        "then Search stands at that message, and the rail's Find is closed.",
        (tester) async {
          await openFound(tester, from: ChatState.search.id);

          await tester.tap(messageRowOf('Search'));
          await settle(tester);

          expect(
            (
              at: wordIn(tester, 'Is the lantern lit?'),
              rail: railFind.evaluate().length,
            ),
            (at: true, rail: 0),
          );
        },
      );

      testWidgets(
        'when ↓ and Enter are pressed in Find, no chat found by its row, '
        'then Search stands at that message.',
        (tester) async {
          await openFound(tester);

          await pressAndSettle(tester, LogicalKeyboardKey.arrowDown);
          await pressAndSettle(tester, LogicalKeyboardKey.enter);

          expect(wordIn(tester, 'Is the lantern lit?'), isTrue);
        },
      );

      testWidgets(
        'when its row under Messages is clicked, and its Find then reads the whole chat, finding that message alone, '
        'then Find still stands on it, 1 found.',
        (tester) async {
          await openFound(tester);
          await tester.tap(messageRowOf('Search'));
          await settle(tester);

          await tellFound(
            tester,
            backend,
            ChatFound(items: [foundIn(lantern)], done: true),
          );

          expect(
            (foundOn(tester), foundSaid(tester)),
            ('Is the lantern lit?', '1 found'),
          );
        },
      );
    },
  );

  testWidgets(
    'Given Triage found by its name and Cadernos under Messages, Find open with the keys, '
    'when ↓ is pressed twice, then ↑, '
    'then it goes from Triage to Cadernos, stays on the last, and comes back to Triage.',
    (tester) async {
      final backend =
          FakeBackend(chats: ChatState.atRest, clock: drawingClock())
            ..messagesSaying = (_) => [
              saysIn(
                ChatState.cadernos,
                'The trip takes two hours.',
                at: DateTime(2026, 11, 5),
              ),
            ];
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await clickRailGlass(tester);
      await typeInRailFind(tester, 'tri');

      final ready = [railReady(tester)];
      for (final key in [
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.arrowUp,
      ]) {
        await pressAndSettle(tester, key);
        ready.add(railReady(tester));
      }

      expect(ready, ['Triage', 'Cadernos', 'Cadernos', 'Triage']);
      expect(findHasKeys(tester, find.byType(Rail)), isTrue);
    },
  );
}
