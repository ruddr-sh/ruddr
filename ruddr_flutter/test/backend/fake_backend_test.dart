import 'package:clock/clock.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';

void main() {
  testWidgets('Given a fake backend set from a list of chats, '
      'when an agent in that same list stops and the list is set again, '
      'then the rail shows Needs you.', (tester) async {
    final chats = [ChatState.search];
    final backend = FakeBackend(chats: chats);
    await pumpApp(tester, backend: backend);

    chats[0] = const Chat(
      id: ChatId(2),
      name: 'Search',
      project: 'Larch',
      state: AgentState.stopped,
    );
    backend.chats = chats;
    await deliver(tester);

    expect(find.text('NEEDS YOU'), findsOneWidget);
  });

  test('Given Retry fix\'s Allow?, '
      'when it is answered, '
      'then it leaves Retry fix.', () async {
    final backend = FakeBackend(chats: [ChatState.retryFix]);

    await backend.answer(
      ChatState.retryFix.id,
      ChatState.retryFix.approvals.single,
      allow: true,
    );

    final chats = await backend.watchChats().first;
    expect(chats.single.approvals, isEmpty);
  });

  test('Given Retry fix stopped at Claude\'s own dialog, '
      'when its dialog\'s Allow? is answered, '
      'then its agent works again.', () async {
    final backend = FakeBackend(chats: [FailedState.blocked]);

    await backend.answer(
      ChatState.retryFix.id,
      FailedState.blocked.approvals.single,
      allow: true,
    );

    final chats = await backend.watchChats().first;
    expect(chats.single.state, AgentState.working);
    expect(chats.single.stop, isNull);
  });

  test('Given Retry fix\'s agent\'s screen, '
      'when it is read, '
      'then it has the screen\'s text, read now.', () async {
    final backend = FakeBackend(
      chats: [FailedState.blocked],
      clock: Clock.fixed(FailedState.drawnAt),
    )..screens[ChatState.retryFix.id] = FailedState.screen;

    final screen = await backend.screen(ChatState.retryFix.id);

    expect(screen.text, FailedState.screen);
    expect(screen.readAt, FailedState.drawnAt);
  });

  test('Given Retry fix\'s agent, '
      'when Esc is pressed in it, '
      'then its thread says You pressed Esc.', () async {
    final backend = FakeBackend(chats: [FailedState.blocked]);
    final changes = <ThreadChange>[];
    final watching = backend
        .watchThread(ChatState.retryFix.id)
        .listen(changes.add);
    addTearDown(watching.cancel);

    await backend.keys(ChatState.retryFix.id, 'esc');
    await Future<void>.delayed(Duration.zero);

    expect(
      changes.single.items.whereType<Notice>().map((notice) => notice.text),
      ['You pressed Esc'],
    );
  });

  test('Given Retry fix\'s agent, '
      'when a is pressed in it, '
      'then its thread says You pressed "a".', () async {
    final backend = FakeBackend(chats: [FailedState.blocked]);
    final changes = <ThreadChange>[];
    final watching = backend
        .watchThread(ChatState.retryFix.id)
        .listen(changes.add);
    addTearDown(watching.cancel);

    await backend.keys(ChatState.retryFix.id, 'a');
    await Future<void>.delayed(Duration.zero);

    expect(
      changes.single.items.whereType<Notice>().map((notice) => notice.text),
      ['You pressed "a"'],
    );
  });

  test('Given Retry fix\'s agent, '
      'when ! is pressed in it, '
      'then the press fails and nothing is pressed.', () async {
    final backend = FakeBackend(chats: [FailedState.blocked]);

    final press = backend.keys(ChatState.retryFix.id, '!');

    await expectLater(press, throwsArgumentError);
    expect(backend.pressed, isEmpty);
  });

  test('Given a key already pressed in Retry fix, '
      'when its transcript page is read, '
      'then the live key notice is absent from the page.', () async {
    final backend = FakeBackend(chats: [FailedState.blocked]);
    await backend.keys(ChatState.retryFix.id, 'esc');

    final page = await backend.page(ChatState.retryFix.id);

    expect(page.items, isEmpty);
  });

  test('Given Search, whose history Claude deletes from Nov 18, '
      'when its thread is watched, '
      'then its stream starts with that day.', () async {
    final backend = FakeBackend(
      chats: [ChatState.search],
      expiries: {ChatState.search.id: DateTime(2026, 11, 18, 9, 40)},
    );

    final first = await backend.watchThread(ChatState.search.id).first;

    expect(first.expiry?.at, DateTime(2026, 11, 18, 9, 40));
  });

  test('Given Search\'s thread watched, '
      'when the day Claude deletes its history moves, '
      'then its stream says the new day.', () async {
    final backend = FakeBackend(chats: [ChatState.search]);
    final changes = <ThreadChange>[];
    final watching = backend
        .watchThread(ChatState.search.id)
        .listen(changes.add);
    addTearDown(watching.cancel);

    backend.expire(ChatState.search.id, DateTime(2026, 12, 18, 9, 40));
    await Future<void>.delayed(Duration.zero);

    expect(changes.single.expiry?.at, DateTime(2026, 12, 18, 9, 40));
  });

  test('Given Search compacted, its idle rule on, '
      'when its idle rule is turned off, '
      'then its row says so, as the server lists it again.', () async {
    final backend = FakeBackend(chats: CompactionState.chats);

    await backend.setAutoCompact(CompactionState.search.id, on: false);
    final listed = await backend.watchChats().first;

    expect(
      listed.singleWhere((chat) => chat.id == CompactionState.search.id),
      isA<Chat>().having((chat) => chat.autoCompact, 'its idle rule', isFalse),
    );
  });

  test("Given Search's draft, numbered 4, "
      'when you write it, '
      'then the answer is what you wrote, numbered 5.', () async {
    final backend = FakeBackend(
      chats: [ChatState.search],
      drafts: {ChatState.search.id: const ChatDraft(text: 'Both', version: 4)},
    );

    final stored = await backend.setDraft(ChatState.search.id, 'Both widths');

    expect((stored.text, stored.version), ('Both widths', 5));
  });

  test("Given Search's draft, written on another device, "
      'when its thread is watched, '
      'then its stream starts with that draft.', () async {
    final backend = FakeBackend(
      chats: [ChatState.search],
      drafts: {
        ChatState.search.id: const ChatDraft(
          text: 'From the phone.',
          version: 4,
        ),
      },
    );

    final first = await backend.watchThread(ChatState.search.id).first;

    expect((first.draft?.text, first.draft?.version), ('From the phone.', 4));
  });

  test("Given Search's thread watched, "
      'when you write its draft, '
      'then its stream brings the draft stored.', () async {
    final backend = FakeBackend(chats: [ChatState.search]);
    final brought = backend
        .watchThread(ChatState.search.id)
        .firstWhere((change) => change.draft != null);

    await backend.setDraft(ChatState.search.id, 'Both widths');
    final change = await brought;

    expect((change.draft?.text, change.draft?.version), ('Both widths', 1));
  });

  test("Given Search's draft, numbered 4, "
      'when you send to Search, '
      'then its draft is empty, numbered 5.', () async {
    final backend = FakeBackend(
      chats: [ChatState.search],
      drafts: {
        ChatState.search.id: const ChatDraft(
          text: 'Both widths, please.',
          version: 4,
        ),
      },
    );

    await backend.send(ChatState.search.id, 'Both widths, please.');

    expect(
      (
        backend.draftOf(ChatState.search.id)?.text,
        backend.draftOf(ChatState.search.id)?.version,
      ),
      ('', 5),
    );
  });
}
