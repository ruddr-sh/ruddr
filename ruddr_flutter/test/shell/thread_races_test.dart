import 'dart:async';

import 'package:command_client/command_client.dart' as wire;
import 'package:command_flutter/src/backend/backend.dart';
import 'package:command_flutter/src/backend/server_backend.dart';
import 'package:command_flutter/src/model/chat.dart';
import 'package:command_flutter/src/model/thread.dart';
import 'package:command_flutter/src/shell/thread_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fake_api.dart';
import '../support/motion.dart';
import '../support/wire_fixtures.dart';

/// A server whose pages, once [hold] is set, wait for the test to answer
/// them, in any order.
class HeldPages extends FakeApi {
  var hold = false;

  /// Each page asked for while held, in order.
  final waiting = <Completer<wire.ChatPage>>[];

  @override
  Future<wire.ChatPage> page(int chatId, {String? before}) {
    if (!hold) return super.page(chatId, before: before);
    final page = Completer<wire.ChatPage>();
    waiting.add(page);
    return page.future;
  }

  /// Answers the [nth] page asked for while held with [page], and lets the
  /// thread take it.
  Future<void> letIn(int nth, wire.ChatPage page) async {
    waiting[nth].complete(page);
    await pumpEventQueue();
  }
}

/// Search's chat.
const search = ChatId(2);

/// The agent's reply [minute] minutes after 14:00 on 6 November.
wire.ChatItem reply(int minute, {String? text}) => wire.ChatItem(
  id: 'm$minute',
  kind: wire.ChatItemKind.assistantText,
  text: text ?? 'Reply $minute',
  at: DateTime.utc(2026, 11, 6, 14, minute),
  truncated: false,
  running: false,
  queued: false,
);

/// A line of the agent's program [minute] minutes after 14:00, with [id]:
/// the server names the line of a key you pressed `key:…`.
wire.ChatItem notice(String id, int minute, String text) => wire.ChatItem(
  id: id,
  kind: wire.ChatItemKind.notice,
  text: text,
  at: DateTime.utc(2026, 11, 6, 14, minute),
  truncated: false,
  running: false,
  queued: false,
);

/// Opens Search's thread over [api], with its stream's first resync in.
Future<ProviderContainer> openSearch(FakeApi api) async {
  final backend = ServerBackend(api, wait: (_) => Duration.zero);
  final container = ProviderContainer.test(
    overrides: [backendProvider.overrideWithValue(backend)],
  );
  container.listen(threadProvider(search), (_, _) {});
  await pumpEventQueue();
  await api.tell(2, wire.ChatEvent(kind: wire.ChatEventKind.resync));
  return container;
}

/// Drops the connection, and lets Search's stream start over with its
/// resync, after which the thread reads its newest page again.
Future<void> startOver(FakeApi api) async {
  await api.drop();
  await api.tell(2, wire.ChatEvent(kind: wire.ChatEventKind.resync));
}

/// Brings [items] on Search's stream.
Future<void> bring(FakeApi api, List<wire.ChatItem> items) =>
    api.tell(2, wire.ChatEvent(kind: wire.ChatEventKind.items, items: items));

List<String> idsIn(ProviderContainer container) => [
  for (final item in container.read(threadProvider(search)).items) item.id,
];

ThreadNotifier threadOf(ProviderContainer container) =>
    container.read(threadProvider(search).notifier);

void main() {
  test('Given a newest page on its way after the stream started over, '
      'when the stream says a call the page holds ended, '
      'then the call stays out of the thread.', () async {
    final call = wire.ChatItem(
      id: 'call',
      kind: wire.ChatItemKind.toolCall,
      toolName: 'shell',
      toolSummary: 'cargo test',
      at: DateTime.utc(2026, 11, 6, 14, 2),
      truncated: false,
      running: true,
      queued: false,
    );
    final api = HeldPages()
      ..pages[(2, null)] = wire.ChatPage(items: [reply(1), call]);
    final container = await openSearch(api);
    api.hold = true;
    await startOver(api);

    await api.tell(
      2,
      wire.ChatEvent(kind: wire.ChatEventKind.items, removedIds: ['call']),
    );
    await api.letIn(0, wire.ChatPage(items: [reply(1), call]));

    expect(idsIn(container), ['m1']);
  });

  test('Given two newest pages on their way, '
      'when the one asked for last comes first, '
      'then the other one\'s older take is dropped.', () async {
    final api = HeldPages()
      ..pages[(2, null)] = wire.ChatPage(items: [reply(1, text: 'Starting.')]);
    final container = await openSearch(api);
    api.hold = true;
    await startOver(api);
    await startOver(api);

    await api.letIn(1, wire.ChatPage(items: [reply(1, text: 'Finished.')]));
    await api.letIn(0, wire.ChatPage(items: [reply(1, text: 'Starting.')]));

    final thread = container.read(threadProvider(search));
    expect((thread.items.single as AgentMessage).text, 'Finished.');
  });

  test('Given more than a page written while the connection was down, '
      'when the stream brings the newest reply before the newest page, '
      'then the thread starts again from that page.', () async {
    final api = HeldPages()
      ..pages[(2, null)] = wire.ChatPage(items: [reply(1)], before: 'older');
    final container = await openSearch(api);
    api.hold = true;
    await startOver(api);

    await bring(api, [reply(12)]);
    await api.letIn(
      0,
      wire.ChatPage(items: [reply(11), reply(12)], before: 'gap'),
    );

    expect(idsIn(container), ['m11', 'm12']);
  });

  test('Given an older page asked for before the stream started over, '
      'when it comes before the newest page, '
      'then the thread doesn\'t take it in.', () async {
    final api = HeldPages()
      ..pages[(2, null)] = wire.ChatPage(
        items: [reply(4), reply(5)],
        before: 'before-4',
      );
    final container = await openSearch(api);
    api.hold = true;
    final older = threadOf(container).loadOlder();
    await startOver(api);

    await api.letIn(
      0,
      wire.ChatPage(items: [reply(2), reply(3)], before: 'before-2'),
    );
    await older;

    expect(idsIn(container), ['m4', 'm5']);
  });

  group('Given an older page asked for while the newest page was on its way, '
      'which came after the newest page started the thread again,', () {
    late HeldPages api;
    late ProviderContainer container;

    setUp(() async {
      api = HeldPages()
        ..pages[(2, null)] = wire.ChatPage(
          items: [reply(4), reply(5)],
          before: 'before-4',
        );
      container = await openSearch(api);
      api.hold = true;
      await startOver(api);
      final older = threadOf(container).loadOlder();
      await api.letIn(
        0,
        wire.ChatPage(items: [reply(10), reply(11)], before: 'before-10'),
      );
      await api.letIn(
        1,
        wire.ChatPage(items: [reply(2), reply(3)], before: 'before-2'),
      );
      await older;
    });

    test('when you scroll up, '
        'then the replies between come in.', () async {
      api.hold = false;
      api.pages[(2, 'before-10')] = wire.ChatPage(
        items: [reply(8), reply(9)],
        before: 'before-8',
      );

      await threadOf(container).loadOlder();

      expect(idsIn(container), ['m8', 'm9', 'm10', 'm11']);
    });
  });

  test('Given an older page dropped as the stream started over, '
      'when it fails while the next older page is on its way, '
      'then the next one still comes in.', () async {
    final api = HeldPages()
      ..pages[(2, null)] = wire.ChatPage(
        items: [reply(4), reply(5)],
        before: 'before-4',
      );
    final container = await openSearch(api);
    api.hold = true;
    final dropped = threadOf(container).loadOlder();
    await startOver(api);
    await api.letIn(
      1,
      wire.ChatPage(items: [reply(10), reply(11)], before: 'before-10'),
    );
    final next = threadOf(container).loadOlder();

    api.waiting[0].completeError(StateError('connection reset'));
    await expectLater(dropped, throwsStateError);
    await api.letIn(
      2,
      wire.ChatPage(items: [reply(8), reply(9)], before: 'before-8'),
    );
    await next;

    expect(idsIn(container), ['m8', 'm9', 'm10', 'm11']);
  });

  group('Given a key line kept above a newest page that didn\'t reach it,', () {
    late FakeApi api;
    late ProviderContainer container;

    setUp(() async {
      api = FakeApi()
        ..pages[(2, null)] = wire.ChatPage(items: [reply(1)], before: 'older');
      container = await openSearch(api);
      await bring(api, [notice('key:5', 5, 'You pressed Esc')]);
      api.pages[(2, null)] = wire.ChatPage(
        items: [reply(10), reply(11)],
        before: 'gap',
      );
      await startOver(api);
    });

    test('when you scroll up to the page before, '
        'then the line takes its time among that page\'s replies.', () async {
      api.pages[(2, 'gap')] = wire.ChatPage(
        items: [reply(3), reply(7)],
        before: 'start',
      );

      await threadOf(container).loadOlder();

      expect(idsIn(container), ['m3', 'key:5', 'm7', 'm10', 'm11']);
    });
  });

  test('Given your message queued as more than a page comes while the '
      'connection is down, '
      'when the stream starts over with it still queued, '
      'then the thread keeps it.', () async {
    final queued = wire.ChatItem(
      id: 'q:1',
      kind: wire.ChatItemKind.userText,
      text: 'And the same in dark theme.',
      at: DateTime.utc(2026, 11, 6, 14, 30),
      truncated: false,
      running: false,
      queued: true,
    );
    final api = FakeApi()
      ..pages[(2, null)] = wire.ChatPage(items: [reply(1)], before: 'older');
    final container = await openSearch(api);
    await bring(api, [queued]);
    api.pages[(2, null)] = wire.ChatPage(
      items: [reply(10), reply(11)],
      before: 'gap',
    );

    await api.drop();
    await api.tell(
      2,
      wire.ChatEvent(kind: wire.ChatEventKind.resync, items: [queued]),
    );

    expect(idsIn(container), ['m10', 'm11', 'q:1']);
  });

  test('Given Search read back to its start, '
      'when the stream starts over, '
      'then scrolling up asks for no page.', () async {
    final api = FakeApi()
      ..pages[(2, null)] = wire.ChatPage(
        items: [reply(4), reply(5)],
        before: 'before-4',
      )
      ..pages[(2, 'before-4')] = wire.ChatPage(items: [reply(2), reply(3)]);
    final container = await openSearch(api);
    await threadOf(container).loadOlder();
    api.pages[(2, null)] = wire.ChatPage(
      items: [reply(4), reply(5), reply(6)],
      before: 'before-4',
    );
    await startOver(api);
    final asked = api.calls.length;

    await threadOf(container).loadOlder();

    expect(api.calls.skip(asked), isEmpty);
  });

  testWidgets('Given Search open on two replies that leave the window '
      'unfilled, '
      'when the stream starts over onto two newer replies that don\'t reach '
      'them, '
      'then the window reads the page before those.', (tester) async {
    final api = FakeApi()
      ..pages[(2, null)] = wire.ChatPage(items: [reply(1), reply(2)]);
    await pumpApp(
      tester,
      backend: ServerBackend(api, wait: (_) => Duration.zero),
    );
    api.lists.last.add(
      wire.ChatListEvent(
        kind: wire.ChatListEventKind.snapshot,
        rows: [retryFixRow(name: 'Search').copyWith(chatId: 2, agentId: 't8')],
      ),
    );
    await deliver(tester);
    openChat(tester, search);
    await settle(tester);
    api.chats[2]!.last.add(wire.ChatEvent(kind: wire.ChatEventKind.resync));
    await deliver(tester);
    api.pages[(2, null)] = wire.ChatPage(
      items: [reply(10), reply(11)],
      before: 'gap',
    );

    final dropped = api.chats[2]!.last;
    dropped.addError(const wire.WebSocketClosedException());
    unawaited(dropped.close());
    // The stream hears the drop, and opens again after its wait.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    api.chats[2]!.last.add(wire.ChatEvent(kind: wire.ChatEventKind.resync));
    await deliver(tester);
    await settle(tester);

    expect(api.calls, contains(equals(['page', 2, 'gap'])));
  });

  test('Given a notice of the agent\'s program before more than a page of '
      'offline replies, '
      'when the stream starts over onto a newest page that doesn\'t reach it, '
      'then the notice goes with the older replies.', () async {
    final api = FakeApi()
      ..pages[(2, null)] = wire.ChatPage(
        items: [reply(1), notice('n2', 2, 'Request interrupted by user')],
        before: 'older',
      );
    final container = await openSearch(api);
    api.pages[(2, null)] = wire.ChatPage(
      items: [reply(10), reply(11)],
      before: 'gap',
    );

    await startOver(api);

    expect(idsIn(container), ['m10', 'm11']);
  });

  test('Given a resumed session, '
      'whose page before holds the session that ran in between, '
      'when the stream starts over, '
      'then that session stays above the newest page.', () async {
    final api = FakeApi()
      ..pages[(2, null)] = wire.ChatPage(
        items: [reply(10), reply(30)],
        before: 'other-session',
      )
      ..pages[(2, 'other-session')] = wire.ChatPage(
        items: [reply(20), reply(21)],
      );
    final container = await openSearch(api);
    await threadOf(container).loadOlder();
    api.pages[(2, null)] = wire.ChatPage(
      items: [reply(10), reply(30), reply(40)],
      before: 'other-session',
    );

    await startOver(api);

    expect(idsIn(container), ['m20', 'm21', 'm10', 'm30', 'm40']);
  });

  test('Given an opening chat, '
      'when its newest page can\'t be read, '
      'then the error is reported.', () async {
    final reported = <Object>[];
    final report = FlutterError.onError;
    FlutterError.onError = (details) => reported.add(details.exception);
    addTearDown(() => FlutterError.onError = report);
    final api = HeldPages()..hold = true;
    await openSearch(api);

    api.waiting.single.completeError(StateError('connection reset'));
    await pumpEventQueue();

    expect(reported, [isA<StateError>()]);
  });
}
