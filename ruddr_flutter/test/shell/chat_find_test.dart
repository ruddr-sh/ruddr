import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_find.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_find_view.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart';
import 'package:ruddr_flutter/src/shell/composer.dart' show Composer;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/files_view.dart' show filesFindPause;
import 'package:ruddr_flutter/src/shell/side_panel.dart' show SidePanelView;
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/chat_find.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/chat_menu.dart'
    show chatMenu, headerMenu, menuItem, menuOf, railRowOf, rightClick;
import '../support/fixtures.dart';
import '../support/kept_chats.dart' show quietCoordinator;
import '../support/keys.dart';
import '../support/list_find.dart' show findHasKeys, findIn;
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart' show startThreaded;
import '../support/way_back.dart' show desktopShows;
import 'chat_fill_test.dart' show tenCallsThread;
import 'opens_from_memory_test.dart' show openFromRow, startOnSearch;
import 'reopen_view_test.dart' show clickReopen;
import 'runs_rest_folded_test.dart' show coordinatorWithThreadLine;
import 'scrollbar_test.dart' show daysOfMessages, mapOf, openSearch;
import 'thread_view_test.dart' show inThread;
import 'to_the_latest_test.dart' show scrollUp, scrolledUp;

// Find in a chat on the desktop (A550; design page 129, `#find-chat`; asked
// in small-r7/p2): Ctrl+F opens it in the panel, over what that held; it
// lists what was said that holds your words, the newest first, by day, as it
// reads the chat back; ↑, ↓ or a click takes the chat to one, your word lit
// there; Enter leaves you there, and Escape goes back to where you were
// reading.

/// Search's message [n] of [back] days ago, once it says [text]: of its
/// thirty a day, half an hour apart from 9:00.
YourMessage said(String text, {required int back, required int n}) =>
    YourMessage(
      id: 'd$back-$n',
      at: DateTime(2026, 11, 6 - back, 9).add(Duration(minutes: 30 * n)),
      text: text,
    );

/// Search, twenty days of thirty messages, six hundred, those that say
/// [words] in place of its own, and its map. It opens at its newest fifty.
FakeBackend searchSaying(List<YourMessage> words) {
  final items = [
    for (final item in daysOfMessages(20, perDay: 30))
      words.where((each) => each.id == item.id).firstOrNull ?? item,
  ];
  return FakeBackend(
    chats: ChatState.atRest,
    threads: {ChatState.search.id: items},
    clock: drawingClock(),
  )..chatMaps[ChatState.search.id] = mapOf(items);
}

/// [message] as a Find in its chat finds it.
FoundItem foundIn(YourMessage message) => FoundItem(
  itemId: message.id,
  kind: FoundKind.yours,
  at: message.at,
  text: message.text,
);

/// Your message, seven lines its agent went by, the fourth of them auditor's
/// mail, and its words: a run that rests folded in its last line.
final foldedMail = <ThreadItem>[
  YourMessage(
    id: 'ask',
    at: DateTime(2026, 11, 6, 9),
    text: 'Read the parser.',
  ),
  for (var n = 1; n <= 3; n++)
    ToolCall(
      id: 'call-$n',
      at: DateTime(2026, 11, 6, 9, n),
      name: 'Bash',
      summary: 'Reads the parser $n',
    ),
  FromAgent(
    id: 'mail',
    at: DateTime(2026, 11, 6, 9, 4),
    text: 'done: the parser reads\n\n$mailLine',
    terminal: 't7',
    name: 'auditor',
  ),
  for (var n = 5; n <= 7; n++)
    ToolCall(
      id: 'call-$n',
      at: DateTime(2026, 11, 6, 9, n),
      name: 'Bash',
      summary: 'Reads the parser $n',
    ),
  AgentMessage(
    id: 'answer',
    at: DateTime(2026, 11, 6, 9, 8),
    text: 'The parser reads.',
  ),
];

/// The line of auditor's mail that holds context, and it as Find finds it.
const mailLine = 'Its context stays as it was.';
final foundMail = FoundItem(
  itemId: 'mail',
  kind: FoundKind.mailIn,
  at: DateTime(2026, 11, 6, 9, 4),
  name: 'auditor',
  text: mailLine,
);

/// Whether the stronger word stands in the words the open thread draws of
/// [text], in sight.
bool wordIn(WidgetTester tester, String text) {
  final word = strongWord(tester);
  return word != null &&
      tester.getRect(inThread(text)).inflate(2).contains(word.center) &&
      tester.getRect(find.byType(ThreadView)).contains(word.center);
}

/// Whether the open chat's box has the keys.
bool boxHasKeys(WidgetTester tester) => tester
    .widget<EditableText>(
      find.descendant(
        of: find.byType(Composer),
        matching: find.byType(EditableText),
      ),
    )
    .focusNode
    .hasFocus;

/// ✕ in the panel's head.
Finder get closePanel => find.descendant(
  of: find.byType(SidePanelView),
  matching: find.bySemanticsLabel('Close the panel'),
);

/// How far down its view the open thread draws the message that says [text].
double standsAt(WidgetTester tester, String text) =>
    tester.getRect(inThread(text)).top -
    tester.getRect(find.byType(ThreadView)).top;

void main() {
  readsSemantics();

  group('Given Design pages with its Threads open in the panel,', () {
    late FakeBackend backend;

    setUp(() {
      backend = Threaded.backend();
    });

    testWidgets("when Ctrl+F is pressed with the keys in the chat's box, "
        "then the panel shows the chat's Find, the cursor in it.", (
      tester,
    ) async {
      await startThreaded(tester, backend);
      await goThrough(tester, PanelKind.threads);
      await tester.tap(find.byType(Composer));
      await tester.pump();

      await openChatFind(tester);

      expect(
        (
          finds: find.byType(ChatFindView).evaluate().length,
          keys: chatFindCursor(tester).keys,
        ),
        (finds: 1, keys: true),
      );
    });

    testWidgets("when a word is typed in the chat's box and Ctrl+F pressed, "
        "then the panel shows the chat's Find, the cursor in it.", (
      tester,
    ) async {
      await startThreaded(tester, backend);
      await tester.tap(find.byType(Composer));
      await tester.pump();
      await pressKey(tester, LogicalKeyboardKey.digit3, ctrl: true);
      await settle(tester);
      await pressKey(tester, LogicalKeyboardKey.keyA);
      await tester.pump();

      await openChatFind(tester);

      expect(
        (
          finds: find.byType(ChatFindView).evaluate().length,
          keys: chatFindCursor(tester).keys,
        ),
        (finds: 1, keys: true),
      );
    });

    testWidgets(
      "when Ctrl+3 opens the Threads with the keys in the chat's box and Ctrl+F is pressed, "
      "then the Threads' own Find takes the keys (doors/p1 A).",
      (tester) async {
        await startThreaded(tester, backend);
        await tester.tap(find.byType(Composer));
        await tester.pump();
        await pressKey(tester, LogicalKeyboardKey.digit3, ctrl: true);
        await settle(tester);

        await openChatFind(tester);

        expect(findHasKeys(tester, find.byType(ChatThreads)), isTrue);
      },
    );

    testWidgets("when Ctrl+F is pressed with the keys in the Threads' Find, "
        'then the keys stay in it, and the chat has no Find open.', (
      tester,
    ) async {
      await startThreaded(tester, backend);
      await goThrough(tester, PanelKind.threads);
      await tester.tap(findIn(find.byType(ChatThreads)));
      await tester.pump();

      await openChatFind(tester);

      expect(
        (
          keys: findHasKeys(tester, find.byType(ChatThreads)),
          finds: find.byType(ChatFindView).evaluate().length,
        ),
        (keys: true, finds: 0),
      );
    });

    testWidgets(
      "when the chat's Find over them closes by Escape and Ctrl+F is pressed, "
      "then the chat's Find opens again.",
      (tester) async {
        await startThreaded(tester, backend);
        await goThrough(tester, PanelKind.threads);
        await tester.tap(find.byType(Composer));
        await tester.pump();
        await openChatFind(tester);
        await pressKey(tester, LogicalKeyboardKey.escape);
        await settle(tester);

        await openChatFind(tester);

        expect(chatFindCursor(tester).keys, isTrue);
      },
    );

    testWidgets("when the chat's Find opens over them and Escape is pressed, "
        'then the panel shows the Threads again.', (tester) async {
      await startThreaded(tester, backend);
      await goThrough(tester, PanelKind.threads);
      await tester.tap(find.byType(Composer));
      await tester.pump();
      await openChatFind(tester);

      await pressKey(tester, LogicalKeyboardKey.escape);
      await settle(tester);

      expect(
        (
          threads: find.byType(ChatThreads).hitTestable().evaluate().length,
          finds: find.byType(ChatFindView).evaluate().length,
        ),
        (threads: 1, finds: 0),
      );
    });

    testWidgets("when its ⋯ opens, "
        'then Find in this chat stands after Rename.', (tester) async {
      await startThreaded(tester, backend);

      await tester.tap(headerMenu);
      await settle(tester);

      expect(menuOf(tester), contains('Rename, Find in this chat, '));
    });

    testWidgets("when its ⋯ opens, "
        'then Find in this chat names Ctrl+F beside it.', (tester) async {
      await startThreaded(tester, backend);

      await tester.tap(headerMenu);
      await settle(tester);

      expect(
        find.descendant(of: chatMenu, matching: find.textContaining('Ctrl+F')),
        findsOneWidget,
      );
    });

    testWidgets('when Find in this chat is chosen in its ⋯, '
        "then the panel shows the chat's Find, the cursor in it.", (
      tester,
    ) async {
      await startThreaded(tester, backend);

      await chooseChatFind(tester);

      expect(chatFindCursor(tester).keys, isTrue);
    });

    testWidgets(
      "when Find in this chat is chosen in the menu of Sync v2's row, "
      "then Sync v2 shows, its Find in the panel.",
      (tester) async {
        await startThreaded(tester, backend);

        await rightClick(tester, railRowOf('Sync v2'));
        await settle(tester);
        await tester.tap(menuItem('Find in this chat'));
        await settle(tester);

        expect(desktopShows(tester), "Sync v2's Find beside Sync v2");
      },
    );

    testWidgets(
      'when its Find closes with context typed in it, and Ctrl+F opens it again, '
      'then it holds context, all of it selected.',
      (tester) async {
        await startThreaded(tester, backend);
        await openChatFind(tester);
        await lookInChat(tester, 'context');
        await pressKey(tester, LogicalKeyboardKey.escape);
        await settle(tester);

        await openChatFind(tester);

        expect(chatFindCursor(tester).selected, 'context');
      },
    );

    testWidgets(
      'when its Find closes with context typed in it, and Ctrl+F opens it again, '
      'then it looks for context again.',
      (tester) async {
        await startThreaded(tester, backend);
        await openChatFind(tester);
        await lookInChat(tester, 'context');
        await pressKey(tester, LogicalKeyboardKey.escape);
        await settle(tester);

        await openChatFind(tester);

        expect([for (final find in backend.chatFinds) find.words], ['context']);
      },
    );
  });

  testWidgets(
    "Given Design pages' Find open over its Threads, with another build installed, "
    'when Reopen is clicked and the app it starts comes up, '
    'then the panel holds its Threads, with no Find.',
    (tester) async {
      final backend = Threaded.backend();
      final install = FakeInstall(build: 'b2');
      await startWithPage(
        tester,
        backend,
        FakePageWeb(),
        frame: FakeFrame(),
        overrides: runningBuild('b1', install: install),
      );
      await goThrough(tester, PanelKind.threads);
      await tester.tap(find.byType(Composer));
      await tester.pump();
      await openChatFind(tester);

      final args = await clickReopen(tester, install);
      await startReopened(
        tester,
        args,
        backend: backend,
        frame: FakeFrame(),
        web: FakePageWeb(),
      );

      expect(desktopShows(tester), 'threads beside Design pages');
    },
  );

  group('Given Design pages with its Find open on context,', () {
    late FakeBackend backend;

    setUp(() {
      backend = Threaded.backend();
    });

    /// Opens its Find on context.
    Future<void> openOnContext(WidgetTester tester) async {
      await startThreaded(tester, backend);
      await openChatFind(tester);
      await lookInChat(tester, 'context');
    }

    testWidgets(
      'when it found six as it reads back to 28 October, '
      'then it lists them newest first, by day, each with who and when over its words, and how far back it is under them.',
      (tester) async {
        await openOnContext(tester);

        await tellFound(tester, backend, ContextFound.soFar);

        expect(foundList(tester), [
          'TODAY', '2', //
          '14:02', ContextFound.question.text,
          'Design pages · 11:48', ContextFound.ring.text,
          'YESTERDAY', '3', //
          'Design pages · 17:21', ContextFound.exact.text,
          '17:20', ContextFound.ours.text,
          'Decision P4 · 16:02', ContextFound.decision.text,
          '2 NOVEMBER', '1', //
          'Thread · 10:31', ContextFound.subscription.text,
          'Looking further back · 28 October…',
        ]);
      },
    );

    testWidgets(
      'when it found your message and its agent\'s, '
      'then yours has no face, its words nearer the row\'s edge, and a screen reader hears that it\'s yours (L742).',
      (tester) async {
        await openOnContext(tester);
        await tellFound(tester, backend, ContextFound.soFar);

        final yours = foundRowIn(
          tester,
          ContextFound.question.text,
          when: '14:02',
        );
        final agents = foundRowIn(
          tester,
          ContextFound.ring.text,
          when: '11:48',
        );
        expect(
          (
            faces: (yours.faces, agents.faces),
            nearer: yours.inset < agents.inset,
            heard: yours.heard,
          ),
          (faces: (0, 1), nearer: true, heard: 'You · 14:02'),
        );
      },
    );

    testWidgets('when it found six as it reads back, '
        'then its field says 6 so far.', (tester) async {
      await openOnContext(tester);

      await tellFound(tester, backend, ContextFound.soFar);

      expect(foundSaid(tester), '6 so far');
    });

    testWidgets('when it found six as it reads back, '
        'then context is lit in each row.', (tester) async {
      await openOnContext(tester);

      await tellFound(tester, backend, ContextFound.soFar);

      expect(
        litIn(tester, find.byType(ChatFoundList)),
        List.filled(6, 'context'),
      );
    });

    testWidgets('when it found six and then the last three of the chat, '
        'then its field says 9 found.', (tester) async {
      await openOnContext(tester);
      await tellFound(tester, backend, ContextFound.soFar);

      await tellFound(tester, backend, ContextFound.rest);

      expect(foundSaid(tester), '9 found');
    });

    testWidgets(
      'when it found six and then the last three of the chat, '
      'then the list ends with the oldest of them, and looks no further back.',
      (tester) async {
        await openOnContext(tester);
        await tellFound(tester, backend, ContextFound.soFar);

        await tellFound(tester, backend, ContextFound.rest);

        expect(foundList(tester).last, ContextFound.rest.items.last.text);
      },
    );

    testWidgets('when it read the whole chat and none holds it, '
        'then it says no message holds it.', (tester) async {
      await openOnContext(tester);

      await tellFound(tester, backend, const ChatFound(done: true));

      expect(foundList(tester), ['No results for “context”']);
    });

    testWidgets('when it stops at as many as it lists with more to find, '
        'then the list ends saying only the newest 500 results are shown.', (
      tester,
    ) async {
      await openOnContext(tester);

      await tellFound(
        tester,
        backend,
        ChatFound(items: [ContextFound.question], done: true, more: true),
      );

      expect(foundList(tester).last, 'Only the newest 500 results are shown');
    });

    testWidgets(
      "when it found six and then can't read further back, "
      "then the list keeps the six, and says it couldn't search further back.",
      (tester) async {
        await openOnContext(tester);
        await tellFound(tester, backend, ContextFound.soFar);

        final before = foundList(tester);

        backend.chatFinds.single.fails(TimeoutException('chat.find'));
        await settle(tester);

        expect(foundList(tester), [
          ...before.take(before.length - 1),
          startsWith("Couldn't search further back"),
        ]);
      },
    );

    testWidgets(
      "when it couldn't search further back and Try again is pressed, "
      'then it looks for context again.',
      (tester) async {
        await openOnContext(tester);
        backend.chatFinds.single.fails(TimeoutException('chat.find'));
        await settle(tester);

        await tester.tap(findTip('Try again'));
        await tester.pump();

        expect(backend.chatFindsAsked, [
          (Threaded.chat.id, 'context'),
          (Threaded.chat.id, 'context'),
        ]);
      },
    );

    testWidgets(
      "when it couldn't search further back with you on the newest of six, and Try again finds them again, "
      "then you're still on the newest.",
      (tester) async {
        await openOnContext(tester);
        await tellFound(tester, backend, ContextFound.soFar);
        await pressKey(tester, LogicalKeyboardKey.arrowDown);
        await settle(tester);
        backend.chatFinds.single.fails(TimeoutException('chat.find'));
        await settle(tester);

        await tester.tap(findTip('Try again'));
        await tester.pump();
        await tellFound(tester, backend, ContextFound.soFar);

        expect(foundOn(tester), ContextFound.question.text);
      },
    );

    testWidgets(
      "when it couldn't search further back with you on the newest of six, and Try again first says only how far back it has read, "
      "then the six stand, you're still on the newest, its word the stronger.",
      (tester) async {
        await openOnContext(tester);
        await tellFound(tester, backend, ContextFound.soFar);
        await pressKey(tester, LogicalKeyboardKey.arrowDown);
        await settle(tester);
        backend.chatFinds.single.fails(TimeoutException('chat.find'));
        await settle(tester);

        await tester.tap(findTip('Try again'));
        await tester.pump();
        await tellFound(
          tester,
          backend,
          ChatFound(readBackTo: Threaded.at(13, 30)),
        );

        expect(
          (
            on: foundOn(tester),
            said: foundSaid(tester),
            strong: strongWord(tester) != null,
          ),
          (on: ContextFound.question.text, said: '6 so far', strong: true),
        );
      },
    );

    testWidgets(
      "when it couldn't search further back with you on the third of six, and Try again finds the newest two alone so far, "
      "then the six stand, and you're still on the third.",
      (tester) async {
        await openOnContext(tester);
        await tellFound(tester, backend, ContextFound.soFar);
        await tester.tap(foundRow(ContextFound.exact.text));
        await settle(tester);
        backend.chatFinds.single.fails(TimeoutException('chat.find'));
        await settle(tester);

        await tester.tap(findTip('Try again'));
        await tester.pump();
        await tellFound(
          tester,
          backend,
          ChatFound(
            items: [ContextFound.question, ContextFound.ring],
            readBackTo: ContextFound.ring.at,
          ),
        );

        expect(
          (on: foundOn(tester), said: foundSaid(tester)),
          (on: ContextFound.exact.text, said: '6 so far'),
        );
      },
    );

    testWidgets(
      "when it couldn't search further back past six, and Try again reads the whole chat and finds the newest two alone, "
      'then it lists those two.',
      (tester) async {
        await openOnContext(tester);
        await tellFound(tester, backend, ContextFound.soFar);
        backend.chatFinds.single.fails(TimeoutException('chat.find'));
        await settle(tester);

        await tester.tap(findTip('Try again'));
        await tester.pump();
        await tellFound(
          tester,
          backend,
          ChatFound(
            items: [ContextFound.question, ContextFound.ring],
            done: true,
          ),
        );

        expect(foundSaid(tester), '2 found');
      },
    );

    testWidgets(
      "when it found six and window, typed in its place, can't be looked for, "
      "then it lists none of the six, and says it couldn't search further back.",
      (tester) async {
        await openOnContext(tester);
        await tellFound(tester, backend, ContextFound.soFar);
        await lookInChat(tester, 'window');

        backend.chatFinds.single.fails(TimeoutException('chat.find'));
        await settle(tester);

        expect(
          (said: foundSaid(tester), list: foundList(tester).join('\n')),
          (said: null, list: "Couldn't search further back"),
        );
      },
    );

    testWidgets(
      "when Sync v2's Find takes its place as it reads back, and Design pages is opened again, "
      'then it looks for context again.',
      (tester) async {
        await openOnContext(tester);
        final first = backend.chatFinds.single;
        await showChat(tester, Threaded.syncV2Id);
        await openChatFind(tester);
        await lookInChat(tester, 'rules');
        first.ends();
        await tester.pump();

        await showChat(tester, Threaded.chat.id);
        await settle(tester);

        expect(backend.chatFindsAsked.last, (Threaded.chat.id, 'context'));
      },
    );

    testWidgets(
      "when it found six as it reads back, Sync v2's Find takes its place, and Design pages is opened again, "
      'then it says that it looks further back from the first frame on, never that it could not.',
      (tester) async {
        await openOnContext(tester);
        await tellFound(tester, backend, ContextFound.soFar);
        final first = backend.chatFinds.single;
        await showChat(tester, Threaded.syncV2Id);
        await openChatFind(tester);
        await lookInChat(tester, 'rules');
        first.ends();
        await tester.pump();

        openChat(tester, Threaded.chat.id);
        final frames = await eachFrame(
          tester,
          const Duration(milliseconds: 500),
          () => [
            for (final said in foundList(tester))
              if (said.contains('further back')) said,
          ].join('\n'),
        );

        expect(frames, everyElement(startsWith('Looking further back')));
      },
    );

    testWidgets('when it found six and window is typed in its place, '
        'then the six stay while window finds none yet.', (tester) async {
      await openOnContext(tester);
      await tellFound(tester, backend, ContextFound.soFar);

      await lookInChat(tester, 'window');

      expect(foundList(tester), contains(ContextFound.subscription.text));
    });

    testWidgets('when it found six and window, typed in its place, finds one, '
        'then it lists that one alone.', (tester) async {
      await openOnContext(tester);
      await tellFound(tester, backend, ContextFound.soFar);

      await lookInChat(tester, 'window');
      await tellFound(
        tester,
        backend,
        ChatFound(items: [ContextFound.question], done: true),
      );

      expect(foundList(tester), [
        'TODAY', '1', '14:02', ContextFound.question.text, //
      ]);
    });

    testWidgets('when window is typed in its place while it reads back, '
        'then it reads back for window alone.', (tester) async {
      await openOnContext(tester);

      await lookInChat(tester, 'window');

      expect([for (final find in backend.chatFinds) find.words], ['window']);
    });

    testWidgets(
      "when it's open on no result yet, "
      'then context is lit in your question and in the name of the thread it started.',
      (tester) async {
        await openOnContext(tester);
        await settle(tester);

        expect(litIn(tester, find.byType(ThreadView)), ['context', 'context']);
      },
    );
  });

  group(
    'Given Search, six hundred messages, with context in one of this morning and in one of 22 October, 460 up, its Find open on it,',
    () {
      final near = said('Where does the context stand?', back: 0, n: 4);
      final far = said('The context ring goes gold.', back: 15, n: 10);
      late FakeBackend backend;

      setUp(() {
        backend = searchSaying([near, far]);
      });

      /// Opens Search scrolled up [by] from its foot, its Find open on
      /// context, which found both.
      Future<void> openFound(WidgetTester tester, {double by = 0}) async {
        await openSearch(tester, backend);
        if (by > 0) await scrollUp(tester, by);
        await openChatFind(tester);
        await lookInChat(tester, 'context');
        await tellFound(
          tester,
          backend,
          ChatFound(items: [foundIn(near), foundIn(far)], done: true),
        );
      }

      testWidgets('when it found both, '
          "then the chat stands where it was, and you're on none of them.", (
        tester,
      ) async {
        await openSearch(tester, backend);
        final before = standsAt(tester, 'Nov 6, message 30');

        await openChatFind(tester);
        await lookInChat(tester, 'context');
        await tellFound(
          tester,
          backend,
          ChatFound(items: [foundIn(near), foundIn(far)], done: true),
        );

        expect(
          (standsAt(tester, 'Nov 6, message 30'), foundOn(tester)),
          (before, null),
        );
      });

      testWidgets(
        "when ↓ is pressed, "
        "then you're on the newest of them, its word the stronger in the chat, in sight.",
        (tester) async {
          await openFound(tester);

          await pressKey(tester, LogicalKeyboardKey.arrowDown);
          await settle(tester);

          expect(
            (on: foundOn(tester), lit: wordIn(tester, near.text)),
            (on: near.text, lit: true),
          );
        },
      );

      testWidgets(
        'when ↓ is pressed twice, '
        "then you're on the one 460 up, its word the stronger in the chat, in sight.",
        (tester) async {
          await openFound(tester);

          await pressKey(tester, LogicalKeyboardKey.arrowDown);
          await settle(tester);
          await pressKey(tester, LogicalKeyboardKey.arrowDown);
          await settle(tester);

          expect(
            (on: foundOn(tester), lit: wordIn(tester, far.text)),
            (on: far.text, lit: true),
          );
        },
      );

      testWidgets('when ↓ is pressed twice and ↑ once, '
          "then you're back on the newest, its word in sight.", (tester) async {
        await openFound(tester);
        await pressKey(tester, LogicalKeyboardKey.arrowDown);
        await settle(tester);
        await pressKey(tester, LogicalKeyboardKey.arrowDown);
        await settle(tester);

        await pressKey(tester, LogicalKeyboardKey.arrowUp);
        await settle(tester);

        expect(
          (on: foundOn(tester), lit: wordIn(tester, near.text)),
          (on: near.text, lit: true),
        );
      });

      testWidgets('when the row of the one 460 up is clicked, '
          'then the chat shows it, its word the stronger, in sight.', (
        tester,
      ) async {
        await openFound(tester);

        await tester.tap(foundRow(far.text));
        await settle(tester);

        expect(wordIn(tester, far.text), isTrue);
      });

      testWidgets(
        'when ↓ is pressed twice and then Enter, '
        "then the keys are in the chat's box, Find open and the chat still at the one 460 up.",
        (tester) async {
          await openFound(tester);
          await pressKey(tester, LogicalKeyboardKey.arrowDown);
          await settle(tester);
          await pressKey(tester, LogicalKeyboardKey.arrowDown);
          await settle(tester);

          await pressKey(tester, LogicalKeyboardKey.enter);
          await settle(tester);

          expect(
            (
              box: boxHasKeys(tester),
              on: foundOn(tester),
              lit: wordIn(tester, far.text),
            ),
            (box: true, on: far.text, lit: true),
          );
        },
      );

      testWidgets('when Enter is pressed with none of them chosen, '
          'then the chat goes to the newest, its word in sight.', (
        tester,
      ) async {
        await openFound(tester);

        await pressKey(tester, LogicalKeyboardKey.enter);
        await settle(tester);

        expect(
          (box: boxHasKeys(tester), lit: wordIn(tester, near.text)),
          (box: true, lit: true),
        );
      });

      testWidgets('when ↓ is pressed twice, then Enter, and Find closes, '
          'then the chat stays at the one 460 up.', (tester) async {
        await openFound(tester);
        await pressKey(tester, LogicalKeyboardKey.arrowDown);
        await settle(tester);
        await pressKey(tester, LogicalKeyboardKey.arrowDown);
        await settle(tester);
        await pressKey(tester, LogicalKeyboardKey.enter);
        await settle(tester);
        final before = standsAt(tester, far.text);

        await tester.tap(closePanel);
        await settle(tester);

        expect(
          (
            finds: find.byType(ChatFindView).evaluate().length,
            stands: standsAt(tester, far.text),
          ),
          (finds: 0, stands: before),
        );
      });

      testWidgets('when ↓ is pressed twice and then Escape, from the foot, '
          'then the chat is at its foot again, and Find is closed.', (
        tester,
      ) async {
        await openFound(tester);
        await pressKey(tester, LogicalKeyboardKey.arrowDown);
        await settle(tester);
        await pressKey(tester, LogicalKeyboardKey.arrowDown);
        await settle(tester);

        await pressKey(tester, LogicalKeyboardKey.escape);
        await settle(tester);

        expect(
          (
            finds: find.byType(ChatFindView).evaluate().length,
            up: scrolledUp(tester),
          ),
          (finds: 0, up: 0),
        );
      });

      testWidgets(
        'when ↓ is pressed twice and then Escape, from message 20 of today, '
        'then message 20 stands where it stood as Find opened.',
        (tester) async {
          await openFound(tester, by: 500);
          final before = standsAt(tester, 'Nov 6, message 20');
          await pressKey(tester, LogicalKeyboardKey.arrowDown);
          await settle(tester);
          await pressKey(tester, LogicalKeyboardKey.arrowDown);
          await settle(tester);

          await pressKey(tester, LogicalKeyboardKey.escape);
          await settle(tester);

          expect(standsAt(tester, 'Nov 6, message 20'), closeTo(before, 1));
        },
      );

      testWidgets(
        "when a message of Search's agent comes in with the chat at the newest found, "
        'then the chat stands where it was.',
        (tester) async {
          await openFound(tester);
          await pressKey(tester, LogicalKeyboardKey.arrowDown);
          await settle(tester);
          final before = standsAt(tester, near.text);

          backend.write(ChatState.search.id, [
            AgentMessage(
              id: 'new',
              at: DateTime(2026, 11, 6, 23, 45),
              text: 'One more, just in.',
            ),
          ]);
          await settle(tester);

          expect(standsAt(tester, near.text), before);
        },
      );

      testWidgets(
        "when a message of Search's agent comes in as Find reads, the chat at the newest found, "
        'then Find lists what it did.',
        (tester) async {
          await openFound(tester);
          await pressKey(tester, LogicalKeyboardKey.arrowDown);
          await settle(tester);
          final before = foundList(tester);

          backend.write(ChatState.search.id, [
            AgentMessage(
              id: 'new',
              at: DateTime(2026, 11, 6, 23, 45),
              text: 'The context, once more.',
            ),
          ]);
          await settle(tester);

          expect(foundList(tester), before);
        },
      );
    },
  );

  group(
    'Given Search with cont in three messages, context in the second and the third of them, and its Find open on cont, which found the three,',
    () {
      final container = said('The container stands.', back: 0, n: 20);
      final near = said('Where does the context stand?', back: 0, n: 4);
      final far = said('The context ring goes gold.', back: 15, n: 10);
      late FakeBackend backend;

      setUp(() {
        backend = searchSaying([container, near, far]);
      });

      /// Opens Search's Find on cont, which found the three.
      Future<void> openOnCont(WidgetTester tester) async {
        await openSearch(tester, backend);
        await openChatFind(tester);
        await lookInChat(tester, 'cont');
        await tellFound(
          tester,
          backend,
          ChatFound(
            items: [foundIn(container), foundIn(near), foundIn(far)],
            done: true,
          ),
        );
      }

      /// Its Find on context finds the two that hold it.
      Future<void> tellContext(WidgetTester tester) => tellFound(
        tester,
        backend,
        ChatFound(items: [foundIn(near), foundIn(far)], done: true),
      );

      testWidgets(
        'when context is typed, ↓ pressed before it looks for it, and it then finds the two, '
        "then you're on the newest that holds context, its word in sight.",
        (tester) async {
          await openOnCont(tester);
          await tester.enterText(chatFindWords, 'context');
          await tester.pump();

          await pressKey(tester, LogicalKeyboardKey.arrowDown);
          await tester.pump(filesFindPause);
          await tester.pump();
          await tellContext(tester);

          expect(
            (on: foundOn(tester), lit: wordIn(tester, near.text)),
            (on: near.text, lit: true),
          );
        },
      );

      testWidgets(
        'when context is typed, ↓ pressed as it looks for it, and it then finds the two, '
        "then you're on the newest that holds context, its word in sight.",
        (tester) async {
          await openOnCont(tester);
          await lookInChat(tester, 'context');

          await pressKey(tester, LogicalKeyboardKey.arrowDown);
          await settle(tester);
          await tellContext(tester);

          expect(
            (on: foundOn(tester), lit: wordIn(tester, near.text)),
            (on: near.text, lit: true),
          );
        },
      );

      testWidgets(
        'when context is typed and the row of the one that only holds cont is clicked as it looks for it, '
        'then the chat stands where it was.',
        (tester) async {
          await openOnCont(tester);
          final before = standsAt(tester, 'Nov 6, message 30');
          await lookInChat(tester, 'context');

          await tester.tap(foundRow(container.text));
          await settle(tester);

          expect(standsAt(tester, 'Nov 6, message 30'), before);
        },
      );
    },
  );

  group(
    'Given Search with context in one message of this morning and in one 460 up, its Find looking for it on a slow server,',
    () {
      final near = said('Where does the context stand?', back: 0, n: 4);
      final far = said('The context ring goes gold.', back: 15, n: 10);
      late FakeBackend backend;

      setUp(() {
        backend = searchSaying([near, far]);
      });

      /// Opens Search's Find on context, which found nothing yet.
      Future<void> openLooking(WidgetTester tester) async {
        await openSearch(tester, backend);
        await openChatFind(tester);
        await lookInChat(tester, 'context');
      }

      /// It finds both.
      Future<void> tellBoth(WidgetTester tester) => tellFound(
        tester,
        backend,
        ChatFound(items: [foundIn(near), foundIn(far)], done: true),
      );

      testWidgets('when Enter is pressed, and it then finds both, '
          "then the chat goes to the newest, the keys in the chat's box.", (
        tester,
      ) async {
        await openLooking(tester);

        await pressKey(tester, LogicalKeyboardKey.enter);
        await settle(tester);
        await tellBoth(tester);

        expect(
          (box: boxHasKeys(tester), lit: wordIn(tester, near.text)),
          (box: true, lit: true),
        );
      });

      testWidgets('when Enter is pressed, and it then finds nothing, '
          'then the keys stay in Find.', (tester) async {
        await openLooking(tester);

        await pressKey(tester, LogicalKeyboardKey.enter);
        await settle(tester);
        await tellFound(tester, backend, const ChatFound(done: true));

        expect(chatFindCursor(tester).keys, isTrue);
      });

      testWidgets('when ↓ is pressed twice, and it then finds both, '
          "then you're on the newest.", (tester) async {
        await openLooking(tester);

        await pressKey(tester, LogicalKeyboardKey.arrowDown);
        await pressKey(tester, LogicalKeyboardKey.arrowDown);
        await settle(tester);
        await tellBoth(tester);

        expect(foundOn(tester), near.text);
      });

      testWidgets('when Enter is pressed and then ↓, and it then finds both, '
          "then you're on the newest, the keys in Find.", (tester) async {
        await openLooking(tester);

        await pressKey(tester, LogicalKeyboardKey.enter);
        await pressKey(tester, LogicalKeyboardKey.arrowDown);
        await settle(tester);
        await tellBoth(tester);

        expect(
          (on: foundOn(tester), keys: chatFindCursor(tester).keys),
          (on: near.text, keys: true),
        );
      });

      testWidgets(
        'when Enter is pressed, ring typed in its place, and ring then finds one, '
        "then you're on none, the keys in Find.",
        (tester) async {
          await openLooking(tester);

          await pressKey(tester, LogicalKeyboardKey.enter);
          await lookInChat(tester, 'ring');
          await tellFound(
            tester,
            backend,
            ChatFound(items: [foundIn(far)], done: true),
          );

          expect(
            (on: foundOn(tester), keys: chatFindCursor(tester).keys),
            (on: null, keys: true),
          );
        },
      );

      testWidgets(
        'when Enter is pressed, Find closed by Escape and opened again, and it then finds both, '
        "then you're on none, the keys in Find.",
        (tester) async {
          await openLooking(tester);

          await pressKey(tester, LogicalKeyboardKey.enter);
          await pressKey(tester, LogicalKeyboardKey.escape);
          await settle(tester);
          await openChatFind(tester);
          await tellBoth(tester);

          expect(
            (on: foundOn(tester), keys: chatFindCursor(tester).keys),
            (on: null, keys: true),
          );
        },
      );
    },
  );

  group(
    "Given a run folded in Search, the fourth of its lines auditor's mail, which holds context,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: foldedMail},
          clock: drawingClock(),
        );
      });

      testWidgets(
        'when its row in Find is clicked, '
        "then the run stands open, auditor's mail whole, its word the stronger, in sight.",
        (tester) async {
          await openSearch(tester, backend);
          await openChatFind(tester);
          await lookInChat(tester, 'context');
          await tellFound(
            tester,
            backend,
            ChatFound(items: [foundMail], done: true),
          );

          await tester.tap(foundRow(foundMail.text));
          await settle(tester);

          expect(
            (
              lines: find.text('Reads the parser 1').evaluate().length,
              lit: wordIn(tester, mailLine),
            ),
            (lines: 1, lit: true),
          );
        },
      );
    },
  );

  group(
    "Given a coordinator's run of ten lines, the first six not read yet, the third of them auditor's mail, which holds context,",
    () {
      late FakeBackend backend;

      setUp(() {
        final thread = tenCallsThread();
        backend = coordinatorWithThreadLine([
          ...thread.take(3),
          FromAgent(
            id: 'mail',
            at: thread[3].at,
            runId: 'call-1',
            runAt: 2,
            text: 'done: the parser reads\n\n$mailLine',
            terminal: 't7',
            name: 'auditor',
          ),
          ...thread.skip(4),
        ]);
      });

      testWidgets(
        'when its row in Find is clicked, '
        "then the run is read back and stands open, auditor's mail whole, its word the stronger, in sight.",
        (tester) async {
          setDesktopDrawingSize(tester);
          await startOnSearch(tester, backend);
          await openFromRow(tester, quietCoordinator.id);
          await openChatFind(tester);
          await lookInChat(tester, 'context');
          await tellFound(
            tester,
            backend,
            ChatFound(
              items: [
                FoundItem(
                  itemId: 'mail',
                  kind: FoundKind.mailIn,
                  at: tenCallsThread()[3].at,
                  name: 'auditor',
                  text: mailLine,
                ),
              ],
              done: true,
            ),
          );

          await tester.tap(foundRow(mailLine));
          await settle(tester);

          expect(wordIn(tester, mailLine), isTrue);
        },
      );
    },
  );

  group(
    'Given a window too narrow for the panel beside Design pages, its Find open on context,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = Threaded.backend();
      });

      testWidgets('when a row is clicked, '
          'then Find closes, and the chat shows its message.', (tester) async {
        await startThreaded(tester, backend, size: halfScreenWindow);
        await openChatFind(tester);
        await lookInChat(tester, 'context');
        await tellFound(tester, backend, ContextFound.soFar);

        await tester.tap(foundRow(ContextFound.question.text));
        await settle(tester);

        expect(
          (
            finds: find.byType(ChatFindView).evaluate().length,
            shows: inThread(
              ContextFound.question.text,
            ).hitTestable().evaluate().length,
          ),
          (finds: 0, shows: 1),
        );
      });

      testWidgets('when Enter is pressed, and it then finds nothing, '
          'then Find stays open, the keys in it.', (tester) async {
        await startThreaded(tester, backend, size: halfScreenWindow);
        await openChatFind(tester);
        await lookInChat(tester, 'context');

        await pressKey(tester, LogicalKeyboardKey.enter);
        await settle(tester);
        await tellFound(tester, backend, const ChatFound(done: true));

        expect(chatFindCursor(tester).keys, isTrue);
      });
    },
  );
}
