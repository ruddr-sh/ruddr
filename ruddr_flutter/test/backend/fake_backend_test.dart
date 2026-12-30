import 'dart:async';
import 'dart:convert';

import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_model.dart';
import 'package:ruddr_flutter/src/model/live_terminal.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/focus.dart';
import '../support/app.dart';
import '../support/fixtures.dart';

/// Search's model as [backend] first tells it.
Future<ChatModel> searchModelOf(FakeBackend backend) async {
  final changes = <ChatModelChange>[];
  final watching = backend.watchModels().listen(changes.add);
  addTearDown(watching.cancel);
  await pumpEventQueue();
  return changes.whereType<ChatModelWhole>().single.model;
}

void main() {
  testWidgets('Given a fake backend set from a list of chats, '
      'when an agent in that same list stops and the list is set again, '
      "then the agent's row counts its stop.", (tester) async {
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

    expect(countsOn(tester, 'Search'), 'gold 1');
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

  test(
    "Given Retry fix's agent's screen, "
    'when its terminal is watched from a view 100 by 30, '
    'then its size comes first and the screen painted after it, each line from the start of the next.',
    () async {
      final backend = FakeBackend(chats: [FailedState.blocked])
        ..screens[ChatState.retryFix.id] = FailedState.screen;

      final first = await backend
          .terminal(
            ChatState.retryFix.id,
            Stream.value(const TerminalViewSized(cols: 100, rows: 30)),
          )
          .take(2)
          .toList();

      expect(first, [
        const TerminalSized(cols: 100, rows: 30),
        TerminalOutput(
          utf8.encode(FailedState.screen.replaceAll('\n', '\r\n')),
        ),
      ]);
    },
  );

  test("Given Retry fix's agent's terminal watched, "
      'when its program ends, '
      'then the watch hears its end, last.', () async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    final heard = <TerminalEvent>[];
    final done = Completer<void>();
    backend
        .terminal(
          ChatState.retryFix.id,
          Stream.value(const TerminalViewSized(cols: 100, rows: 30)),
        )
        .listen(heard.add, onDone: done.complete);
    await pumpEventQueue();

    backend.endTerminal(ChatState.retryFix.id);
    await done.future;

    expect(heard.last, const TerminalEnded());
  });

  test(
    "Given Retry fix's agent's terminal watched from a view 100 by 30, "
    'when its watch drops, '
    "then the watch hears the drop and its size and screen anew after it, as the server's backend watches it again.",
    () async {
      final backend = FakeBackend(chats: [FailedState.blocked])
        ..screens[ChatState.retryFix.id] = 'ready';
      final heard = <TerminalEvent>[];
      final watch = backend
          .terminal(
            ChatState.retryFix.id,
            Stream.value(const TerminalViewSized(cols: 100, rows: 30)),
          )
          .listen(heard.add);
      addTearDown(watch.cancel);
      await pumpEventQueue();

      backend.dropTerminal(ChatState.retryFix.id);
      await pumpEventQueue();

      expect(heard.skip(2), [
        const TerminalDropped(),
        const TerminalSized(cols: 100, rows: 30),
        TerminalOutput(utf8.encode('ready')),
      ]);
    },
  );

  group(
    "Given Retry fix's agent's terminal watched from a desktop's view 131 by 60,",
    () {
      late FakeBackend backend;
      late List<TerminalEvent> desktop;

      setUp(() async {
        backend = FakeBackend(chats: [FailedState.blocked]);
        desktop = [];
        final watch = backend
            .terminal(
              ChatState.retryFix.id,
              Stream.value(const TerminalViewSized(cols: 131, rows: 60)),
            )
            .listen(desktop.add);
        addTearDown(watch.cancel);
        await pumpEventQueue();
      });

      test(
        "when a phone's view 56 by 40 watches it too, "
        'then the desktop hears it take the narrower size, narrow.',
        () async {
          final phone = backend
              .terminal(
                ChatState.retryFix.id,
                Stream.value(const TerminalViewSized(cols: 56, rows: 40)),
              )
              .listen((_) {});
          addTearDown(phone.cancel);
          await pumpEventQueue();

          expect(desktop, [
            const TerminalSized(cols: 131, rows: 60),
            const TerminalSized(cols: 56, rows: 40, narrow: true),
          ]);
        },
      );

      test("when a second desktop's view 131 by 40 watches it too, "
          'then the first hears it take the shorter size.', () async {
        final second = backend
            .terminal(
              ChatState.retryFix.id,
              Stream.value(const TerminalViewSized(cols: 131, rows: 40)),
            )
            .listen((_) {});
        addTearDown(second.cancel);
        await pumpEventQueue();

        expect(desktop, [
          const TerminalSized(cols: 131, rows: 60),
          const TerminalSized(cols: 131, rows: 40),
        ]);
      });

      test(
        "when a phone's view 56 by 40 watches it too and lets go, "
        "then the desktop hears it narrowed, then back at the desktop's size.",
        () async {
          final phone = backend
              .terminal(
                ChatState.retryFix.id,
                Stream.value(const TerminalViewSized(cols: 56, rows: 40)),
              )
              .listen((_) {});
          await pumpEventQueue();
          await phone.cancel();
          await pumpEventQueue();

          expect(desktop, [
            const TerminalSized(cols: 131, rows: 60),
            const TerminalSized(cols: 56, rows: 40, narrow: true),
            const TerminalSized(cols: 131, rows: 60),
          ]);
        },
      );
    },
  );

  test(
    'Given the server\'s line that a second agent was stopped, told to Retry fix, '
    'when its transcript page is read, '
    'then the line is absent from the page.',
    () async {
      final backend = FakeBackend(chats: [FailedState.blocked])
        ..write(ChatState.retryFix.id, [
          Notice(
            id: 'live:second:1',
            at: FailedState.drawnAt,
            text: LiveLines.secondStopped,
            live: true,
          ),
        ]);

      final page = await backend.page(ChatState.retryFix.id);

      expect(page.items, isEmpty);
    },
  );

  test('Given Search, whose history Claude deletes from Nov 18, '
      'when its model is followed, '
      'then it comes with that day.', () async {
    final backend = FakeBackend(
      chats: [ChatState.search],
      expiries: {ChatState.search.id: DateTime(2026, 11, 18, 9, 40)},
    );

    final model = await searchModelOf(backend);

    expect(model.expiry?.at, DateTime(2026, 11, 18, 9, 40));
  });

  test("Given Search's model followed, "
      'when the day Claude deletes its history moves, '
      'then its thread hears the new day.', () async {
    final backend = FakeBackend(chats: [ChatState.search]);
    final changes = <ChatModelChange>[];
    final watching = backend.watchModels().listen(changes.add);
    addTearDown(watching.cancel);
    await pumpEventQueue();

    backend.expire(ChatState.search.id, DateTime(2026, 12, 18, 9, 40));
    await pumpEventQueue();

    expect(
      [
        for (final change in changes)
          if (change case ChatThreadChanged(
            change: ThreadChange(:final expiry?),
          ))
            expiry.at,
      ],
      [DateTime(2026, 12, 18, 9, 40)],
    );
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

  group("Given Search's draft, a goal beside its words,", () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(
        chats: [ChatState.search],
        drafts: {
          ChatState.search.id: const ChatDraft(
            text: 'Both',
            version: 4,
            extra: '{"aim":"goal"}',
          ),
        },
      );
    });

    test('when an app that knows of nothing beside a draft writes it, '
        'then the goal stays.', () async {
      final stored = await backend.setDraft(ChatState.search.id, 'Both widths');

      expect(stored.extra, '{"aim":"goal"}');
    });

    test('when you write it with nothing beside it, '
        'then the goal is gone.', () async {
      final stored = await backend.setDraft(
        ChatState.search.id,
        'Both widths',
        extra: '',
      );

      expect(stored.extra, isNull);
    });
  });

  test("Given Search's draft, written on another device, "
      'when its model is followed, '
      'then it comes with that draft.', () async {
    final backend = FakeBackend(
      chats: [ChatState.search],
      drafts: {
        ChatState.search.id: const ChatDraft(
          text: 'From the phone.',
          version: 4,
        ),
      },
    );

    final model = await searchModelOf(backend);

    expect((model.draft?.text, model.draft?.version), ('From the phone.', 4));
  });

  test("Given Search's model followed, "
      'when you write its draft, '
      'then its thread hears the draft stored.', () async {
    final backend = FakeBackend(chats: [ChatState.search]);
    final changes = <ChatModelChange>[];
    final watching = backend.watchModels().listen(changes.add);
    addTearDown(watching.cancel);
    await pumpEventQueue();

    await backend.setDraft(ChatState.search.id, 'Both widths');
    await pumpEventQueue();

    expect(
      [
        for (final change in changes)
          if (change case ChatThreadChanged(
            change: ThreadChange(:final draft?),
          ))
            (draft.text, draft.version),
      ],
      [('Both widths', 1)],
    );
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
