import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fake_api.dart';
import '../support/motion.dart';
import '../support/system.dart';
import '../support/wire_fixtures.dart';

/// Retry fix's chat, whose stream the server ends.
const retryFix = ChatId(1);

/// Search's chat, the other one the server lists.
const search = ChatId(2);

/// What the thread's last line says once the server ended its stream for a
/// chat it doesn't have.
const noSuchChat = 'The server has no such chat';

/// [count] of your messages to Retry fix, `Message 1` the oldest, a minute
/// apart from noon.
wire.ChatPage messages(int count) => wire.ChatPage(
  items: [
    for (var n = 1; n <= count; n++)
      wire.ChatItem(
        id: 'm$n',
        kind: wire.ChatItemKind.userText,
        text: 'Message $n',
        at: DateTime.utc(2026, 11, 6, 12, n),
        truncated: false,
        running: false,
        queued: false,
      ),
  ],
);

/// Starts the app over [api], which lists Retry fix and Search, and opens
/// Retry fix.
Future<void> openRetryFix(WidgetTester tester, FakeApi api) async {
  await pumpApp(tester, backend: ServerBackend(api));
  api.lists.last.add(
    wire.ChatListEvent(
      kind: wire.ChatListEventKind.snapshot,
      rows: [
        retryFixRow(),
        retryFixRow(name: 'Search').copyWith(chatId: 2, agentId: 't8'),
      ],
    ),
  );
  await deliver(tester);
  openChat(tester, retryFix);
  await settle(tester);
}

/// Ends Retry fix's stream as the server does for a chat it doesn't have,
/// and lets the window take it. The window reports the error as well, which
/// these tests take.
Future<void> endStream(WidgetTester tester, FakeApi api) async {
  api.chats[1]!.last.addError(
    wire.AgentException(
      kind: wire.AgentErrorKind.notFound,
      message: 'no chat 1',
    ),
  );
  await deliver(tester);
  final error = tester.takeException();
  if (error is! wire.AgentException) {
    throw StateError('Expected the stream refusal, received $error');
  }
}

/// Finds [text] in the open chat's thread.
Finder inThread(String text) =>
    find.descendant(of: find.byType(ThreadView), matching: find.text(text));

/// How tall the line or bubble that holds [text] shows as it opens.
double shownOf(WidgetTester tester, String text) => tester
    .getSize(
      find
          .ancestor(
            of: inThread(text),
            matching: find.bySubtype<SizeTransition>(),
          )
          .first,
    )
    .height;

/// Takes the thread straight back to its end, as a scrollbar's drag does.
void jumpToEnd(WidgetTester tester) {
  final position = tester
      .state<ScrollableState>(
        find.descendant(
          of: find.byType(ThreadView),
          matching: find.byType(Scrollable),
        ),
      )
      .position;
  position.jumpTo(position.minScrollExtent);
}

void main() {
  group('Given Retry fix open,', () {
    testWidgets('when the server ends its stream as having no such chat, '
        'then the thread ends with a line that says so.', (tester) async {
      final api = FakeApi()..pages[(1, null)] = messages(3);
      await openRetryFix(tester, api);

      await endStream(tester, api);
      await settle(tester);

      expect(
        tester.getRect(inThread(noSuchChat)).top,
        greaterThan(tester.getRect(inThread('Message 3')).bottom),
      );
    });

    testWidgets('when the server ends its stream as having no such chat, '
        'then the line opens in.', (tester) async {
      final api = FakeApi()..pages[(1, null)] = messages(3);
      await openRetryFix(tester, api);

      await endStream(tester, api);
      await tester.pump(midMotion);
      final shown = shownOf(tester, noSuchChat);
      await settle(tester);

      expect(shown, inExclusiveRange(0, shownOf(tester, noSuchChat)));
    });

    testWidgets('when the server ends its stream as having no such chat, '
        'then the stream stays closed.', (tester) async {
      final api = FakeApi();
      await openRetryFix(tester, api);

      await endStream(tester, api);
      await tester.pump(const Duration(minutes: 1));

      expect(api.chats[1], hasLength(1));
    });
  });

  testWidgets('Given Retry fix ending with the day Claude deletes its history, '
      'when the server ends its stream as having no such chat, '
      'then the server\'s line ends the thread, under the day.', (
    tester,
  ) async {
    final api = FakeApi()..pages[(1, null)] = messages(3);
    await openRetryFix(tester, api);
    api.chats[1]!.last.add(
      wire.ChatEvent(
        kind: wire.ChatEventKind.resync,
        historyExpiresAt: DateTime(2026, 11, 18, 9, 40),
      ),
    );
    await deliver(tester);
    await settle(tester);

    await endStream(tester, api);
    await settle(tester);

    expect(
      tester.getRect(inThread(noSuchChat)).top,
      greaterThan(
        tester
            .getRect(
              inThread(
                "Claude deletes this chat's history from Nov 18, in 12 days",
              ),
            )
            .bottom,
      ),
    );
  });

  group('Given Retry fix open after the server ended its stream,', () {
    testWidgets('when you open it again from Search, '
        'then its thread follows a new stream.', (tester) async {
      final api = FakeApi();
      await openRetryFix(tester, api);
      await endStream(tester, api);
      await settle(tester);

      openChat(tester, search);
      await settle(tester);
      openChat(tester, retryFix);
      await settle(tester);

      expect(api.chats[1], hasLength(2));
    });

    testWidgets('when you open it again from Search, '
        'then the line is gone.', (tester) async {
      final api = FakeApi();
      await openRetryFix(tester, api);
      await endStream(tester, api);
      await settle(tester);

      openChat(tester, search);
      await settle(tester);
      openChat(tester, retryFix);
      await settle(tester);

      expect(inThread(noSuchChat), findsNothing);
    });
  });

  testWidgets('Given Retry fix scrolled up from its end, '
      'when the server ends its stream, '
      'then what\'s in view stays where it is.', (tester) async {
    final api = FakeApi()..pages[(1, null)] = messages(40);
    await openRetryFix(tester, api);
    await tester.drag(find.byType(ThreadView), const Offset(0, 1300));
    await settle(tester);
    final before = tester.getRect(inThread('Message 20'));

    await endStream(tester, api);
    await settle(tester);

    expect(tester.getRect(inThread('Message 20')), before);
  });

  testWidgets(
    'Given Retry fix scrolled up from its end as the server ended its stream, '
    'when you scroll back to the end, '
    'then within the limit its line ends the thread.',
    (tester) async {
      final api = FakeApi()..pages[(1, null)] = messages(40);
      await openRetryFix(tester, api);
      await tester.drag(find.byType(ThreadView), const Offset(0, 900));
      await settle(tester);
      await endStream(tester, api);
      await settle(tester);

      jumpToEnd(tester);
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(
        tester.getRect(inThread(noSuchChat)).top,
        greaterThan(tester.getRect(inThread('Message 40')).bottom),
      );
    },
  );

  testWidgets('Given Retry fix open after the server ended its stream, '
      'when Search opens and Retry fix reopens before the fade finishes, '
      'then Retry fix follows a new stream.', (tester) async {
    final api = FakeApi();
    await openRetryFix(tester, api);
    await endStream(tester, api);
    await settle(tester);

    openChat(tester, search);
    await tester.pump();
    await tester.pump(midMotion);
    openChat(tester, retryFix);
    await settle(tester);

    expect(api.chats[1], hasLength(2));
  });

  testWidgets('Given reduced motion and Retry fix open, '
      'when the server ends its stream, '
      'then the ended line appears immediately without an animation.', (
    tester,
  ) async {
    setReducedMotion(tester);
    final api = FakeApi();
    await openRetryFix(tester, api);

    await endStream(tester, api);

    expect(inThread(noSuchChat), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
