import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/quoted_words.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_state.dart';

import '../support/fake_api.dart';
import '../support/thread_fixtures.dart';
import 'server_backend_test.dart' show backendOver, heard;
import 'team_lines_test.dart' show resultOf, teamItem;

// A chat's threads through the server's threads endpoint (S94): the list
// kept current from its snapshot and each change, the calls that start,
// write in, resolve and read one, a refusal as Refused; and what the
// chat's live tail brings of a thread, which goes to the thread and not
// the chat (AGENTS.md, one core).

/// A context with no window as the server lists it, [replies] in it.
wire.ChatThread contextRow({int replies = 4}) => wire.ChatThread(
  id: 1,
  chatId: 3,
  number: 1,
  topic: 'A context with no window',
  fromItem: 'ask-context',
  fromAt: DateTime.utc(2026, 11, 12, 14, 2),
  byAgent: false,
  openedAt: DateTime.utc(2026, 11, 12, 14, 3),
  replies: replies,
  lastByAgent: true,
  yoursIn: true,
  waitsOnYou: true,
  unread: true,
);

void main() {
  group("Given chat 3's threads' stream from the server,", () {
    late FakeApi api;
    late List<List<ChatThread>> lists;

    setUp(() async {
      api = FakeApi();
      lists = heard(backendOver(api).watchThreads(const ChatId(3)));
      await pumpEventQueue();
    });

    test('when its snapshot comes and a change of A context with no window, '
        'then the list holds the thread as it changed.', () async {
      api.threadStreams[3]!.last
        ..add(
          wire.ThreadEvent(
            kind: wire.ThreadEventKind.snapshot,
            threads: [contextRow()],
          ),
        )
        ..add(
          wire.ThreadEvent(
            kind: wire.ThreadEventKind.changed,
            thread: contextRow(replies: 5),
          ),
        );
      await pumpEventQueue();

      expect(
        [
          for (final threads in lists)
            [for (final thread in threads) (thread.topic, thread.replies)],
        ],
        [
          [('A context with no window', 4)],
          [('A context with no window', 5)],
        ],
      );
    });

    test(
      'when its snapshot comes with a thread on the words "the composer" of your ask, '
      'then the list holds the thread on those words, where they start.',
      () async {
        api.threadStreams[3]!.last.add(
          wire.ThreadEvent(
            kind: wire.ThreadEventKind.snapshot,
            threads: [
              contextRow().copyWith(
                words: wire.QuotedWords(text: 'the composer', start: 14),
              ),
            ],
          ),
        );
        await pumpEventQueue();

        expect(
          lists.last.single.words,
          const QuotedWords(text: 'the composer', start: 14),
        );
      },
    );

    test(
      'when its snapshot comes with a thread you started under the id w1-4 and resolved under w1-9, '
      'then the list holds the thread carrying both ids (S629).',
      () async {
        api.threadStreams[3]!.last.add(
          wire.ThreadEvent(
            kind: wire.ThreadEventKind.snapshot,
            threads: [
              contextRow().copyWith(sendId: 'w1-4', resolveSendId: 'w1-9'),
            ],
          ),
        );
        await pumpEventQueue();

        expect(
          [lists.last.single.sendId, lists.last.single.resolveSendId],
          ['w1-4', 'w1-9'],
        );
      },
    );

    test(
      'when its snapshot comes from a server before S629, its thread carrying no id, '
      'then the list holds the thread with none.',
      () async {
        api.threadStreams[3]!.last.add(
          wire.ThreadEvent(
            kind: wire.ThreadEventKind.snapshot,
            threads: [contextRow()],
          ),
        );
        await pumpEventQueue();

        expect(
          [lists.last.single.sendId, lists.last.single.resolveSendId],
          [null, null],
        );
      },
    );
  });

  group('Given the server,', () {
    late FakeApi api;

    setUp(() {
      api = FakeApi()..thread = contextRow();
    });

    test(
      'when a thread is started from your message with a title, '
      'then the server is asked for it with your words, the title and the message.',
      () async {
        await backendOver(api).startThread(
          const ChatId(3),
          'Start with the levels',
          topic: 'Now the threads page',
          fromItem: 'ask-threads',
        );

        expect(api.calls.last, [
          'startThread',
          3,
          'Start with the levels',
          'Now the threads page',
          'ask-threads',
          0,
        ]);
      },
    );

    test(
      'when a thread is started on the words "the levels" you selected in your message, '
      'then the server is asked for it with your words, the message and the words, where they start.',
      () async {
        await backendOver(api).startThread(
          const ChatId(3),
          'Which first?',
          fromItem: 'ask-threads',
          quoted: const QuotedWords(text: 'the levels', start: 12),
        );

        expect(api.calls.last, [
          'startThread',
          3,
          'Which first?',
          null,
          'ask-threads',
          0,
          ['words', 'the levels', 12],
        ]);
      },
    );

    test('when a thread is started under the id w1-4, '
        'then the server is asked for it under w1-4.', () async {
      await backendOver(
        api,
      ).startThread(const ChatId(3), 'Which first?', sendId: 'w1-4');

      expect([api.calls.last.first, api.sendIds.last], ['startThread', 'w1-4']);
    });

    test('when thread 1 is resolved under the id w1-9, '
        'then the server is asked to resolve it under w1-9.', () async {
      await backendOver(
        api,
      ).resolveThread(const ChatThreadId(1), sendId: 'w1-9');

      expect(
        [api.calls.last, api.sendIds.last],
        [
          ['resolveThread', 1],
          'w1-9',
        ],
      );
    });

    test('when a reply is written in thread 1, '
        'then the server is asked to write it there.', () async {
      await backendOver(
        api,
      ).writeInThread(const ChatThreadId(1), 'And the phone?');

      expect(api.calls.last, ['writeInThread', 1, 'And the phone?', 0]);
    });

    test('when thread 1 is resolved, '
        'then the server is asked to resolve it.', () async {
      await backendOver(api).resolveThread(const ChatThreadId(1));

      expect(api.calls.last, ['resolveThread', 1]);
    });

    test('when thread 1 is read, '
        'then the server is told you read it.', () async {
      await backendOver(api).readThread(const ChatThreadId(1));

      expect(api.calls.last, ['readThread', 1]);
    });
  });

  group('Given a server out of reach of hc,', () {
    late FakeApi api;

    setUp(() {
      api = FakeApi()
        ..threadRefusal = wire.AgentException(
          kind: wire.AgentErrorKind.unavailable,
          message: "hc isn't answering",
        );
    });

    test(
      'when a thread is started under the id w1-4, '
      "then it fails as one that may not have gone, never as refused yet, hc's words its refusal where a send again of w1-4 says nothing went (A445; round 1).",
      () async {
        final started = backendOver(
          api,
        ).startThread(const ChatId(3), 'Which first?', sendId: 'w1-4');

        await expectLater(
          started,
          throwsA(
            isA<Unconfirmed>().having(
              (unconfirmed) => unconfirmed.refused.reason,
              'refused',
              "hc isn't answering.",
            ),
          ),
        );
      },
    );

    test(
      'when thread 1 is resolved under the id w1-9, '
      'then its answer fails as lost, never as refused, so that it can go again under w1-9.',
      () async {
        final resolved = backendOver(
          api,
        ).resolveThread(const ChatThreadId(1), sendId: 'w1-9');

        await expectLater(resolved, throwsA(isA<wire.AgentException>()));
      },
    );

    test('when a thread is started with no id, '
        'then it fails as refused, as it did before ids.', () async {
      final started = backendOver(
        api,
      ).startThread(const ChatId(3), 'Which first?');

      await expectLater(started, throwsA(isA<Refused>()));
    });
  });

  group('Given a server that refuses to write in thread 1,', () {
    test('when a reply is written there, '
        'then the write fails as refused.', () async {
      final api = FakeApi()
        ..threadRefusal = wire.AgentException(
          kind: wire.AgentErrorKind.invalid,
          message: 'resolved long ago',
        );

      final written = backendOver(
        api,
      ).writeInThread(const ChatThreadId(1), 'And the phone?');

      await expectLater(written, throwsA(isA<Refused>()));
    });
  });

  group(
    "Given Design pages' thread and A context with no window's, both read,",
    () {
      late FakeBackend backend;
      late ProviderContainer container;

      setUp(() async {
        backend = Threaded.backend();
        container = ProviderContainer(
          overrides: [backendProvider.overrideWithValue(backend)],
        );
        addTearDown(container.dispose);
        container
          ..listen(threadProvider(Threaded.chat.id), (_, _) {})
          ..listen(
            chatThreadItemsProvider((Threaded.chat.id, Threaded.context.id)),
            (_, _) {},
          );
        await pumpEventQueue();
      });

      group('when the agent replies in the thread,', () {
        final reply = AgentMessage(
          id: 'thread:1:m3',
          at: Threaded.at(15, 50),
          text: 'On the phone, its sheet says it too.',
        );

        setUp(() async {
          backend.writeToThread(Threaded.context.id, [reply]);
          await pumpEventQueue();
        });

        test('then the thread holds the reply.', () {
          expect(
            container
                .read(
                  chatThreadItemsProvider((
                    Threaded.chat.id,
                    Threaded.context.id,
                  )),
                )
                .items
                .map((item) => item.id),
            contains(reply.id),
          );
        });

        test("then the chat's own thread doesn't.", () {
          expect(
            container
                .read(threadProvider(Threaded.chat.id))
                .items
                .map((item) => item.id),
            isNot(contains(reply.id)),
          );
        });
      });
    },
  );

  group(
    "Given chat 3's stream, its snapshot bringing a reply you queued in thread 1 while only the chat listened,",
    () {
      late ProviderContainer container;

      setUp(() async {
        final api = FakeApi();
        container = ProviderContainer(
          overrides: [backendProvider.overrideWithValue(backendOver(api))],
        );
        addTearDown(container.dispose);
        container.listen(threadProvider(const ChatId(3)), (_, _) {});
        await pumpEventQueue();
        await api.tell(
          3,
          wire.ChatEvent(
            kind: wire.ChatEventKind.resync,
            items: [queuedInThread],
          ),
        );
        await pumpEventQueue();
      });

      test('when thread 1 opens, '
          'then it holds the reply you queued.', () async {
        container.listen(chatThreadItemsProvider(thread1), (_, _) {});
        await pumpEventQueue();

        expect(
          container
              .read(chatThreadItemsProvider(thread1))
              .items
              .map((item) => item.id),
          contains(queuedInThread.id),
        );
      });
    },
  );

  group('Given thread 1 of chat 3 holding a call to start a member,', () {
    late FakeApi api;
    late ProviderContainer container;

    setUp(() async {
      api = FakeApi();
      container = ProviderContainer(
        overrides: [backendProvider.overrideWithValue(backendOver(api))],
      );
      addTearDown(container.dispose);
      container.listen(chatThreadItemsProvider(thread1), (_, _) {});
      await pumpEventQueue();
      await api.tell(
        3,
        wire.ChatEvent(
          kind: wire.ChatEventKind.items,
          items: [
            teamItem(
              wire.ChatItemKind.startedAgent,
              id: 'start-reviewer',
              callId: 'call-start',
              text: 'Check the screen',
              toName: 'reviewer',
            ).copyWith(threadId: 1),
          ],
        ),
      );
      await pumpEventQueue();
    });

    test('when its own result refuses the call, '
        'then its line in the thread carries the refusal.', () async {
      await api.tell(
        3,
        wire.ChatEvent(
          kind: wire.ChatEventKind.items,
          items: [
            resultOf(
              'call-start',
              id: 'start-result',
              text: 'refused: no role reviewer',
            ).copyWith(threadId: 1),
          ],
        ),
      );
      await pumpEventQueue();

      expect(
        container
            .read(chatThreadItemsProvider(thread1))
            .items
            .whereType<TeamCall>()
            .single
            .refusal,
        'refused: no role reviewer',
      );
    });
  });
}

/// Thread 1 of chat 3, as the window holds its messages.
const thread1 = (ChatId(3), ChatThreadId(1));

/// A reply you queued in thread 1, which only the chat's live tail brings.
final queuedInThread = wire.ChatItem(
  id: 'live:q:phone',
  kind: wire.ChatItemKind.userText,
  text: 'Please check the phone',
  truncated: false,
  queued: true,
  running: false,
  threadId: 1,
  at: DateTime.utc(2026, 11, 14, 12),
);
