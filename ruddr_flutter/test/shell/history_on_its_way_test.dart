import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/fake_api.dart';
import '../support/motion.dart';
import '../support/wire_fixtures.dart';

// A chat's history on its first open (L100; the owner, 2026-11-13, chat 5
// on the phone just updated: "Same problem of the chat not loading on
// mobile before my first message"): a chat opened in a long turn of calls
// shows where the turn began, with no message sent, and while its history
// is on its way, a line where it will stand says why.

/// How long a cause of the history's wait holds before its line says it.
const halfASecond = Duration(milliseconds: 500);

/// Retry fix's chat, the one the server lists.
const retryFix = ChatId(1);

/// Your message that began the long turn, at 14:00.
const longCheck = 'Run the long check.';

/// The agent's call [n] in the long turn, done, [n] seconds after 14:00.
wire.ChatItem call(int n) => wire.ChatItem(
  id: 'c$n',
  kind: wire.ChatItemKind.toolCall,
  toolName: 'Bash',
  toolSummary: 'dart test part $n',
  toolCallId: 'k$n',
  truncated: false,
  running: false,
  queued: false,
  at: DateTime.utc(2026, 11, 6, 14).add(Duration(seconds: n + 1)),
);

/// Where the turns stand as a page of the long turn begins: in a turn of
/// yours, not ended.
final inYourTurn = wire.ChatPageLead(
  yours: true,
  turnEnded: false,
  yourCalls: [],
);

/// Where the turns stand as a page of the long turn begins when the agent
/// wrote words between its calls: in a turn of yours, its words last.
final afterItsWords = wire.ChatPageLead(
  yours: true,
  turnEnded: true,
  yourCalls: [],
);

/// Retry fix's history ending in a turn of yours, [longCheck], then 10
/// calls on each of [pages] pages before, each page's cursor `p<n>`, the
/// newest first, each beginning where [lead] says, or saying nothing of it
/// with none; the page from the chat's start holds your message.
FakeApi longTurn({required int pages, required wire.ChatPageLead? lead}) {
  final api = FakeApi();
  for (var page = 0; page < pages; page++) {
    final newest = (pages - page) * 10 - 1;
    api.pages[(1, page == 0 ? null : 'p$page')] = wire.ChatPage(
      items: [for (var n = newest - 9; n <= newest; n++) call(n)],
      before: 'p${page + 1}',
      lead: lead,
    );
  }
  api.pages[(1, 'p$pages')] = wire.ChatPage(
    items: [
      wire.ChatItem(
        id: 'ask',
        kind: wire.ChatItemKind.userText,
        text: longCheck,
        truncated: false,
        running: false,
        queued: false,
        at: DateTime.utc(2026, 11, 6, 14),
      ),
    ],
  );
  return api;
}

/// Starts the app over [api], which lists Retry fix, and opens it.
Future<void> openRetryFix(WidgetTester tester, FakeApi api) async {
  await pumpApp(tester, backend: ServerBackend(api));
  api.lists.last.add(
    wire.ChatListEvent(
      kind: wire.ChatListEventKind.snapshot,
      rows: [retryFixRow()],
    ),
  );
  await deliver(tester);
  openChat(tester, retryFix);
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Lets the thread read as far as it reads, a frame at a time.
Future<void> readOn(WidgetTester tester) async {
  for (var frame = 0; frame < 200; frame++) {
    await tester.pump(midMotion);
  }
}

/// Sends [event] on Retry fix's stream opened last, as the server does.
void tell(FakeApi api, wire.ChatEvent event) => api.chats[1]!.last.add(event);

/// Drops Retry fix's stream opened last, as a closed WebSocket does.
void drop(FakeApi api) {
  final stream = api.chats[1]!.last;
  stream.addError(const wire.WebSocketClosedException());
  unawaited(stream.close());
}

/// What the thread draws of [text].
Finder inThread(String text) => find.descendant(
  of: find.byType(ThreadView),
  matching: find.textContaining(text, findRichText: true),
);

/// How many pages before the newest [api] was asked for.
int olderAsked(FakeApi api) =>
    api.calls.where((call) => call.first == 'page' && call.last != null).length;

/// A server whose newest pages fail the first [fails] times they are asked
/// for, as one that doesn't answer yet.
class FailsFirst extends FakeApi {
  FailsFirst({required this.fails});

  final int fails;
  var _asked = 0;

  @override
  Future<wire.ChatPage> page(int chatId, {String? before}) async {
    if (before == null && _asked++ < fails) {
      throw TimeoutException('chat.page');
    }
    return super.page(chatId, before: before);
  }
}

void main() {
  testWidgets(
    'Given Retry fix in a turn of yours whose calls fill four pages before '
    'your message that began it, '
    'when the chat opens, '
    'then your message is drawn, with none sent.',
    (tester) async {
      final api = longTurn(pages: 4, lead: inYourTurn);

      await openRetryFix(tester, api);
      await readOn(tester);

      expect(inThread(longCheck), findsOneWidget);
    },
  );

  testWidgets(
    'Given Retry fix in a turn of yours whose calls fill 25 pages before '
    'your message that began it, '
    'when the chat opens, '
    'then the thread reads 20 pages of calls before the newest, and no '
    'more.',
    (tester) async {
      final api = longTurn(pages: 25, lead: inYourTurn);

      await openRetryFix(tester, api);
      await readOn(tester);

      expect(olderAsked(api), 20);
    },
  );

  testWidgets('Given Retry fix, its newest page coming at once, '
      'when the chat opens, '
      'then no line opens in where its history will stand.', (tester) async {
    final api = longTurn(pages: 1, lead: inYourTurn);

    await openRetryFix(tester, api);

    expect(inThread('Reading the history'), findsNothing);
  });

  group('Given Retry fix, its newest page on its way,', () {
    late FakeApi api;

    setUp(() {
      api = longTurn(pages: 1, lead: inYourTurn)..heldPages.add((1, null));
    });

    testWidgets('when the chat opens and half a second passes, '
        'then where its history will stand says it is reading it.', (
      tester,
    ) async {
      await openRetryFix(tester, api);

      await tester.pump(halfASecond);
      await tester.pump(motionLimit);

      expect(inThread('Reading the history'), findsOneWidget);
    });

    testWidgets('when the chat opens and its newest page comes, '
        'then the line saying it reads the history folds away.', (
      tester,
    ) async {
      await openRetryFix(tester, api);
      await tester.pump(halfASecond);
      await tester.pump(motionLimit);

      api.letPageCome(1);
      await readOn(tester);

      expect(inThread('Reading the history'), findsNothing);
    });

    testWidgets('when the chat opens and its newest page comes, '
        'then the line folds away in place within the motion limit, partway '
        'halfway.', (tester) async {
      await openRetryFix(tester, api);
      await tester.pump(halfASecond);
      await tester.pump(motionLimit);
      final line = find
          .ancestor(
            of: inThread('Reading the history'),
            matching: find.bySubtype<SizeTransition>(),
          )
          .first;
      final full = tester.getSize(line).height;

      api.letPageCome(1);
      await deliver(tester);
      await tester.pump(midMotion);
      final folding = tester.getSize(line).height;
      await tester.pump(motionLimit - midMotion);

      expect(folding, inExclusiveRange(0, full));
      expect(inThread('Reading the history'), findsNothing);
    });
  });

  group("Given Retry fix, a server that doesn't answer its newest page the "
      'first two times, a second apart,', () {
    late FakeApi api;

    setUp(() {
      api = FailsFirst(fails: 2)
        ..pages.addAll(longTurn(pages: 1, lead: inYourTurn).pages);
    });

    testWidgets('when the chat opens and asks twice, '
        'then where its history will stand says it waits for the server, '
        'trying again in 2 s.', (tester) async {
      await openRetryFix(tester, api);
      await tester.pump();
      tester.takeException();

      await tester.pump(halfASecond);
      await tester.pump(motionLimit);
      tester.takeException();

      expect(inThread('Waiting for the server'), findsOneWidget);
      expect(inThread('trying again in 2 s'), findsOneWidget);
    });

    testWidgets('when the chat opens, and three seconds later its newest '
        'page comes, '
        'then the line saying it waits for the server folds away.', (
      tester,
    ) async {
      await openRetryFix(tester, api);
      await tester.pump();
      tester.takeException();
      await tester.pump(halfASecond);
      await tester.pump(motionLimit);
      tester.takeException();

      await tester.pump(const Duration(seconds: 2));
      await readOn(tester);

      expect(inThread('Waiting for the server'), findsNothing);
    });
  });

  group("Given Retry fix open on its history, its stream's start in,", () {
    late FakeApi api;

    setUp(() {
      api = longTurn(pages: 1, lead: inYourTurn);
    });

    Future<void> openAndStart(WidgetTester tester) async {
      await openRetryFix(tester, api);
      tell(api, wire.ChatEvent(kind: wire.ChatEventKind.resync));
      await readOn(tester);
    }

    testWidgets('when its stream drops and half a second passes, '
        'then where its history stands says it reconnects.', (tester) async {
      await openAndStart(tester);

      drop(api);
      await deliver(tester);
      await tester.pump(halfASecond);
      await tester.pump(motionLimit);

      expect(inThread('Reconnecting'), findsOneWidget);
    });

    testWidgets('when its stream drops and comes back with its resync, '
        'then the line saying it reconnects folds away.', (tester) async {
      await openAndStart(tester);
      drop(api);
      await tester.pump(const Duration(seconds: 1));

      tell(api, wire.ChatEvent(kind: wire.ChatEventKind.resync));
      await readOn(tester);

      expect(inThread('Reconnecting'), findsNothing);
    });
  });

  group('Given Retry fix in a turn of yours whose calls fill four pages '
      'before your message, the third page before the newest on its way,', () {
    late FakeApi api;

    setUp(() {
      api = longTurn(pages: 4, lead: inYourTurn)..heldPages.add((1, 'p3'));
    });

    testWidgets('when the chat opens, '
        "then where its history will stand says it reads back to the turn's "
        'start.', (tester) async {
      await openRetryFix(tester, api);
      await readOn(tester);

      expect(inThread("Reading back to this turn's start"), findsOneWidget);
    });

    testWidgets('when the chat opens and that page comes, '
        'then the line saying it reads back folds away, your message drawn.', (
      tester,
    ) async {
      await openRetryFix(tester, api);
      await readOn(tester);

      api.letPageCome(1, before: 'p3');
      await readOn(tester);

      expect(inThread("Reading back to this turn's start"), findsNothing);
      expect(inThread(longCheck), findsOneWidget);
    });
  });

  testWidgets(
    'Given Retry fix in a turn of yours whose calls fill four pages before '
    'your message, the page before the newest on its way, '
    'when the chat opens, '
    "then where its history will stand says it reads back to the turn's "
    'start.',
    (tester) async {
      final api = longTurn(pages: 4, lead: inYourTurn)
        ..heldPages.add((1, 'p1'));

      await openRetryFix(tester, api);
      await readOn(tester);

      expect(inThread("Reading back to this turn's start"), findsOneWidget);
    },
  );

  testWidgets(
    'Given Retry fix in a turn of yours whose calls, with the agent\'s words '
    'between them, fill four pages before your message, the page before the '
    'newest on its way, '
    'when the chat opens, '
    "then where its history will stand says it reads back to the turn's "
    'start.',
    (tester) async {
      final api = longTurn(pages: 4, lead: afterItsWords)
        ..heldPages.add((1, 'p1'));

      await openRetryFix(tester, api);
      await readOn(tester);

      expect(inThread("Reading back to this turn's start"), findsOneWidget);
    },
  );

  testWidgets(
    'Given Retry fix in a turn of yours longer than the server reads back to '
    'say where its pages begin, the page before the newest on its way, '
    'when the chat opens, '
    "then where its history will stand says it reads back to the turn's "
    'start.',
    (tester) async {
      final api = longTurn(pages: 4, lead: null)..heldPages.add((1, 'p1'));

      await openRetryFix(tester, api);
      await readOn(tester);

      expect(inThread("Reading back to this turn's start"), findsOneWidget);
    },
  );
}
