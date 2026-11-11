import 'dart:async';

import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/thread_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fixtures.dart';
import '../support/thread_pages.dart';

/// Your messages `m1` to `m<count>`, the oldest first.
List<ThreadItem> messages(int count, DateTime at) => [
  for (var n = 1; n <= count; n++)
    YourMessage(id: 'm$n', at: at, text: 'Message $n'),
];

/// Opens [chat]'s thread on [backend], as the window does when the chat
/// opens, until the test ends.
ProviderContainer openThread(Backend backend, ChatId chat) {
  final container = ProviderContainer.test(
    overrides: [backendProvider.overrideWithValue(backend)],
  );
  container.listen(threadProvider(chat), (_, _) {});
  return container;
}

Thread threadIn(ProviderContainer container, ChatId chat) =>
    container.read(threadProvider(chat));

List<String> idsIn(ProviderContainer container, ChatId chat) => [
  for (final item in threadIn(container, chat).items) item.id,
];

/// A backend whose pages wait for the test to let them through, as a slow
/// server's do. Each page holds the thread as it was when it was asked for.
class SlowPages extends FakeBackend {
  SlowPages({super.threads, super.pageSize});

  final _waiting = <Completer<void>>[];

  /// How many pages were asked for.
  var asked = 0;

  @override
  Future<ThreadPage> page(ChatId chat, {String? before}) async {
    asked++;
    final gate = Completer<void>();
    _waiting.add(gate);
    final page = await super.page(chat, before: before);
    await gate.future;
    return page;
  }

  /// Lets every page asked for so far through.
  Future<void> letThrough() async {
    for (final gate in _waiting) {
      gate.complete();
    }
    _waiting.clear();
    await pumpEventQueue();
  }
}

void main() {
  test('Given an older-page request that failed once, '
      'when it is retried, '
      'then earlier history can load.', () async {
    const chat = ChatId(2);
    final latest = YourMessage(
      id: 'latest',
      at: DateTime(2026, 11, 6),
      text: 'Latest',
    );
    final earlier = YourMessage(
      id: 'earlier',
      at: DateTime(2026, 11, 5),
      text: 'Earlier',
    );
    final backend = RetryPages(
      newest: ThreadPage(items: [latest], before: 'older'),
      older: ThreadPage(items: [earlier]),
    );
    final container = ProviderContainer.test(
      overrides: [backendProvider.overrideWithValue(backend)],
    );
    container.listen(threadProvider(chat), (_, _) {});
    await pumpEventQueue();
    final notifier = container.read(threadProvider(chat).notifier);
    try {
      await notifier.loadOlder();
    } on StateError {
      // The failed attempt establishes the retry scenario.
    }

    await notifier.loadOlder();

    expect(container.read(threadProvider(chat)).items.map((item) => item.id), [
      'earlier',
      'latest',
    ]);
    expect(container.read(threadProvider(chat)).loadingOlder, isFalse);
  });

  test('Given a newest page that repeats a message id, '
      'when the thread loads, '
      'then each item occurs once.', () async {
    const chat = ChatId(2);
    final item = YourMessage(id: 'one', at: DateTime(2026, 11, 6), text: 'One');
    final backend = FakeBackend(
      threads: {
        chat: [item, item],
      },
    );
    final container = ProviderContainer.test(
      overrides: [backendProvider.overrideWithValue(backend)],
    );

    container.listen(threadProvider(chat), (_, _) {});
    await pumpEventQueue();

    expect(container.read(threadProvider(chat)).items.map((item) => item.id), [
      'one',
    ]);
  });

  test(
    'Given an older page that repeats an id within itself and from the newest page, '
    'when that page loads, '
    'then each item occurs once.',
    () async {
      const chat = ChatId(2);
      final at = DateTime(2026, 11, 6);
      final first = YourMessage(id: 'one', at: at, text: 'One');
      final last = YourMessage(id: 'two', at: at, text: 'Two');
      final backend = HeldThreadPages(
        newest: ThreadPage(items: [last], before: 'older'),
        older: ThreadPage(items: [first, first, last]),
      );
      final container = ProviderContainer.test(
        overrides: [backendProvider.overrideWithValue(backend)],
      );
      container.listen(threadProvider(chat), (_, _) {});
      await pumpEventQueue();

      backend.releaseOlder.complete();
      await container.read(threadProvider(chat).notifier).loadOlder();

      expect(
        container.read(threadProvider(chat)).items.map((item) => item.id),
        ['one', 'two'],
      );
    },
  );

  group('Given a thread of five messages read two a page,', () {
    const chat = ChatId(2);
    final at = DateTime(2026, 11, 6, 14);

    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(threads: {chat: messages(5, at)}, pageSize: 2);
    });

    group('when the chat opens,', () {
      late ProviderContainer container;

      setUp(() async {
        container = openThread(backend, chat);
        await pumpEventQueue();
      });

      test('then its thread holds the newest page.', () {
        expect(idsIn(container, chat), ['m4', 'm5']);
      });

      test('then its thread doesn\'t reach the start.', () {
        expect(threadIn(container, chat).atStart, isFalse);
      });
    });
  });

  group(
    'Given an open chat whose thread of five messages is read two a page,',
    () {
      const chat = ChatId(2);
      final at = DateTime(2026, 11, 6, 14);

      late ProviderContainer container;

      setUp(() async {
        container = openThread(
          FakeBackend(threads: {chat: messages(5, at)}, pageSize: 2),
          chat,
        );
        await pumpEventQueue();
      });

      test('when the page before is read, '
          'then its messages come first.', () async {
        await container.read(threadProvider(chat).notifier).loadOlder();

        expect(idsIn(container, chat), ['m2', 'm3', 'm4', 'm5']);
      });

      group('when every page before is read,', () {
        setUp(() async {
          final thread = container.read(threadProvider(chat).notifier);
          await thread.loadOlder();
          await thread.loadOlder();
        });

        test('then the thread holds all five messages.', () {
          expect(idsIn(container, chat), ['m1', 'm2', 'm3', 'm4', 'm5']);
        });

        test('then the thread reaches the start.', () {
          expect(threadIn(container, chat).atStart, isTrue);
        });
      });
    },
  );

  test('Given a thread that fits in a page, '
      'when the chat opens, '
      'then its thread reaches the start.', () async {
    const chat = ChatId(2);
    final at = DateTime(2026, 11, 6, 14);

    final container = openThread(
      FakeBackend(threads: {chat: messages(2, at)}, pageSize: 2),
      chat,
    );
    await pumpEventQueue();

    expect(threadIn(container, chat).atStart, isTrue);
  });

  test('Given an open chat whose thread is read to its start, '
      'when the page before is asked for, '
      'then nothing more is read.', () async {
    const chat = ChatId(2);
    final at = DateTime(2026, 11, 6, 14);

    final backend = SlowPages(threads: {chat: messages(2, at)}, pageSize: 2);
    final container = openThread(backend, chat);
    await backend.letThrough();

    unawaited(container.read(threadProvider(chat).notifier).loadOlder());
    await pumpEventQueue();

    expect(backend.asked, 1);
  });

  group('Given an open chat with the page before on its way,', () {
    const chat = ChatId(2);
    final at = DateTime(2026, 11, 6, 14);

    late SlowPages backend;
    late ProviderContainer container;

    setUp(() async {
      backend = SlowPages(threads: {chat: messages(5, at)}, pageSize: 2);
      container = openThread(backend, chat);
      await backend.letThrough();
      unawaited(container.read(threadProvider(chat).notifier).loadOlder());
      await pumpEventQueue();
    });

    group('when it is asked for again,', () {
      setUp(() async {
        unawaited(container.read(threadProvider(chat).notifier).loadOlder());
        await backend.letThrough();
      });

      test('then it is read once.', () {
        expect(backend.asked, 2);
      });

      test('then its messages come in once.', () {
        expect(idsIn(container, chat), ['m2', 'm3', 'm4', 'm5']);
      });
    });
  });

  group('Given an open chat,', () {
    const chat = ChatId(2);
    final at = DateTime(2026, 11, 6, 14);

    late FakeBackend backend;
    late ProviderContainer container;

    setUp(() async {
      backend = FakeBackend(threads: {chat: messages(2, at)});
      container = openThread(backend, chat);
      await pumpEventQueue();
    });

    group('when a new item arrives,', () {
      setUp(() async {
        backend.write(chat, [
          ToolCall(id: 'ls', at: at, name: 'Bash', summary: 'cmdr agent ls'),
        ]);
        await pumpEventQueue();
      });

      test('then it follows the rest.', () {
        expect(idsIn(container, chat), ['m1', 'm2', 'ls']);
      });

      test('then it opens in.', () {
        expect(threadIn(container, chat).arrived, {'ls'});
      });
    });

    group('when an item it holds changes,', () {
      setUp(() async {
        backend.write(chat, [YourMessage(id: 'm1', at: at, text: 'Edited')]);
        await pumpEventQueue();
      });

      test('then the new take stands in its place.', () {
        final first = threadIn(container, chat).items.first as YourMessage;
        expect(idsIn(container, chat), ['m1', 'm2']);
        expect(first.text, 'Edited');
      });

      test('then nothing opens in.', () {
        expect(threadIn(container, chat).arrived, isEmpty);
      });
    });

    group('with a live-only line, which no page holds,', () {
      setUp(() async {
        container.read(openChatIdProvider.notifier).open(chat);
        backend.write(chat, [
          Notice(
            id: 'live:second:1',
            at: at,
            text: LiveLines.secondStopped,
            live: true,
          ),
        ]);
        await pumpEventQueue();
      });

      test('when another chat opens and this chat reopens, '
          'then the line is still in its thread.', () async {
        container.read(openChatIdProvider.notifier)
          ..open(const ChatId(1))
          ..open(chat);
        await pumpEventQueue();

        expect(
          [
            for (final item in threadIn(container, chat).items)
              if (item is Notice) item.text,
          ],
          [LiveLines.secondStopped],
        );
      });
    });
  });

  group('Given an opening chat whose newest page is on its way,', () {
    const chat = ChatId(2);
    final at = DateTime(2026, 11, 6, 14);

    late SlowPages backend;
    late ProviderContainer container;

    setUp(() async {
      backend = SlowPages(threads: {chat: messages(2, at)});
      container = openThread(backend, chat);
      await pumpEventQueue();
    });

    group('when an item arrives before the page,', () {
      setUp(() async {
        backend.write(chat, [
          ToolCall(id: 'ls', at: at, name: 'Bash', summary: 'cmdr agent ls'),
        ]);
        await pumpEventQueue();
        await backend.letThrough();
      });

      test('then the thread holds the page, then the item, each once.', () {
        expect(idsIn(container, chat), ['m1', 'm2', 'ls']);
      });

      test('then the item comes with the thread instead of opening in.', () {
        expect(threadIn(container, chat).arrived, isEmpty);
      });
    });
  });

  test('Given an opening chat whose newest page, on its way, holds a call '
      'without what it ran, '
      'when the call\'s fuller take arrives before the page, '
      'then the thread holds the fuller take.', () async {
    const chat = ChatId(2);
    final at = DateTime(2026, 11, 6, 14);

    final backend = SlowPages(
      threads: {
        chat: [ToolCall(id: 'ls', at: at, name: 'Bash')],
      },
    );
    final container = openThread(backend, chat);
    await pumpEventQueue();

    backend.write(chat, [
      ToolCall(id: 'ls', at: at, name: 'Bash', summary: 'cmdr agent ls'),
    ]);
    await pumpEventQueue();
    await backend.letThrough();

    final call = threadIn(container, chat).items.single as ToolCall;
    expect(call.summary, 'cmdr agent ls');
  });
}
