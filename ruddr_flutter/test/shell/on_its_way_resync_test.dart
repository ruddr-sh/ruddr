import 'dart:async';

import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'thread_resync_test.dart'
    show RestartingBackend, openThread, search, startedOver;

/// A backend whose chat streams the test drives, and whose newest page, read
/// as the thread opens, holds the thread as it was when the page was asked
/// for, but comes only once [answerPage] lets it.
class SlowFirstPage extends RestartingBackend {
  SlowFirstPage({super.threads});

  final _answer = Completer<void>();

  @override
  Future<ThreadPage> page(ChatId chat, {String? before}) async {
    final page = super.page(chat, before: before);
    await _answer.future;
    return page;
  }

  /// Lets the page come, and the thread take it.
  Future<void> answerPage() async {
    _answer.complete();
    await pumpEventQueue();
  }
}

/// Whether each message of yours in [chat]'s thread that says [text] is
/// still on its way from this window, in the thread's order.
List<bool> onItsWay(ProviderContainer container, ChatId chat, String text) => [
  for (final item in container.read(threadProvider(chat)).items)
    if (item case YourMessage(
      text: final said,
      :final sending,
    ) when said == text)
      sending != null,
];

/// Your message [text] to Search, as its transcript records it.
YourMessage yours(String id, String text, {bool queued = false}) => YourMessage(
  id: id,
  at: DateTime(2026, 11, 6, 14, 31),
  text: text,
  queued: queued,
);

void main() {
  test(
    'Given Search opening with your message "Yes." of earlier on its newest page, which hasn\'t come, '
    'when you send "Yes." again and the page comes, '
    'then yours stays on its way under the earlier one.',
    () async {
      const words = 'Yes.';
      final backend = SlowFirstPage(
        threads: {
          search: [yours('m0', words)],
        },
      );
      final container = await openThread(backend, search);

      await container.read(threadProvider(search).notifier).send(words);
      await backend.answerPage();

      expect(onItsWay(container, search, words), [false, true]);
    },
  );

  test('Given your message on its way to Search, '
      'when its stream starts over and the newest page holds it, '
      'then the page\'s takes its place.', () async {
    const words = 'B it is.';
    final backend = RestartingBackend(threads: {search: []});
    final container = await openThread(backend, search);
    // The server takes it, and the transcript records it, while the
    // window can't hear: only the newest page holds it.
    await container.read(threadProvider(search).notifier).send(words);

    await backend.tell(search, startedOver());

    expect(onItsWay(container, search, words), [false]);
  });

  test('Given your message on its way to Search, '
      'when its stream starts over with its queued one, '
      'then the queued one takes its place.', () async {
    const words = 'And the same in dark theme.';
    final backend = RestartingBackend(threads: {search: []});
    final container = await openThread(backend, search);
    await container.read(threadProvider(search).notifier).send(words);

    await backend.tell(
      search,
      ThreadChange(
        items: [yours('live:q:1', words, queued: true)],
        resync: true,
      ),
    );

    expect(onItsWay(container, search, words), [false]);
  });

  test(
    'Given your message on its way to Search, written with Windows\' line breaks, '
    'when its stream brings it with plain line breaks, '
    'then the stream\'s takes its place.',
    () async {
      final backend = RestartingBackend(threads: {search: []});
      final container = await openThread(backend, search);
      await container
          .read(threadProvider(search).notifier)
          .send('Both widths,\r\nplease.');

      await backend.tell(
        search,
        ThreadChange(items: [yours('m1', 'Both widths,\nplease.')]),
      );

      expect(
        [
          for (final item in container.read(threadProvider(search)).items)
            if (item case YourMessage(:final sending)) sending != null,
        ],
        [false],
      );
    },
  );
}
