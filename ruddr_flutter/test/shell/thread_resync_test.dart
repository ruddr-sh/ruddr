import 'dart:async';

import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fixtures.dart';

/// A backend whose chat streams the test drives, as the server's are after
/// a dropped connection, while its pages hold what was written.
class RestartingBackend extends FakeBackend {
  RestartingBackend({super.threads, super.pageSize});

  final _streams = <ChatId, StreamController<ThreadChange>>{};

  @override
  Stream<ThreadChange> watchThread(ChatId chat) =>
      (_streams[chat] = StreamController<ThreadChange>()).stream;

  /// Ends [chat]'s stream on [error], as the server ends it for a chat it
  /// doesn't have.
  Future<void> fail(ChatId chat, Object error) async {
    _streams[chat]!.addError(error);
    await pumpEventQueue();
  }

  /// Sends [change] on [chat]'s stream, and lets the thread take it and read
  /// what it asks for.
  Future<void> tell(ChatId chat, ThreadChange change) async {
    _streams[chat]!.add(change);
    await pumpEventQueue();
  }
}

const search = ChatId(2);

/// Your message [n] to Search, sent [n] minutes after 14:00.
YourMessage message(int n) => YourMessage(
  id: 'm$n',
  at: DateTime(2026, 11, 6, 14, n),
  text: 'Message $n',
);

/// Your queued message, which no page holds.
final queued = YourMessage(
  id: 'live:q:1',
  at: DateTime(2026, 11, 6, 14, 30),
  text: 'And the same in dark theme.',
  queued: true,
);

/// Opens [chat] on [backend], and lets its newest page in.
Future<ProviderContainer> openThread(Backend backend, ChatId chat) async {
  final container = ProviderContainer.test(
    overrides: [backendProvider.overrideWithValue(backend)],
  );
  container.listen(threadProvider(chat), (_, _) {});
  await pumpEventQueue();
  return container;
}

/// The ids of the items [chat] holds, in order.
List<String> idsIn(ProviderContainer container, ChatId chat) => [
  for (final item in container.read(threadProvider(chat)).items) item.id,
];

/// A stream that starts over after a drop, with [queued] waiting.
ThreadChange startedOver([List<ThreadItem> queued = const []]) =>
    ThreadChange(items: queued, resync: true, reread: true);

void main() {
  test('Given Search open with your message queued, '
      'when its stream starts over without it, '
      'then the thread holds it no more.', () async {
    final backend = RestartingBackend(
      threads: {
        search: [message(1)],
      },
    );
    final container = await openThread(backend, search);
    await backend.tell(search, ThreadChange(items: [queued]));

    await backend.tell(search, startedOver());

    expect(idsIn(container, search), ['m1']);
  });

  test('Given Search open with your message queued, '
      'when its stream starts over with it still queued, '
      'then the thread holds it once.', () async {
    final backend = RestartingBackend(
      threads: {
        search: [message(1)],
      },
    );
    final container = await openThread(backend, search);
    await backend.tell(search, ThreadChange(items: [queued]));

    await backend.tell(search, startedOver([queued]));

    expect(idsIn(container, search), ['m1', 'live:q:1']);
  });

  group(
    'Given Search open with your message queued, which the agent took,',
    () {
      late RestartingBackend backend;
      late ProviderContainer container;

      setUpAll(() async {
        backend = RestartingBackend(
          threads: {
            search: [message(1)],
          },
        );
        container = await openThread(backend, search);
        await backend.tell(search, ThreadChange(items: [queued]));
        await backend.tell(search, ThreadChange(gone: [queued.id]));
      });

      group(
        'when its stream starts over and a message of the same words comes,',
        () {
          late Thread result;

          setUpAll(() async {
            await backend.tell(search, startedOver());
            await backend.tell(
              search,
              ThreadChange(
                items: [
                  YourMessage(
                    id: 'm2',
                    at: DateTime(2026, 11, 6, 14, 31),
                    text: queued.text,
                  ),
                ],
              ),
            );
            result = container.read(threadProvider(search));
          });

          test('then that message opens in as a new one.', () {
            expect(result.arrived, contains('m2'));
          });

          test('then the former queue supplies no pairing for it.', () {
            expect(result.taken, isEmpty);
            expect(result.fromQueue, isEmpty);
            expect(result.items.map((item) => item.id), ['m1', 'm2']);
          });
        },
      );
    },
  );

  group(
    'Given Search open, as the agent replies while the connection is down,',
    () {
      late RestartingBackend backend;
      late ProviderContainer container;

      setUp(() async {
        backend = RestartingBackend(
          threads: {
            search: [message(1)],
          },
        );
        container = await openThread(backend, search);
        backend.write(search, [message(2)]);
      });

      test('when its stream starts over, '
          'then the reply follows the rest.', () async {
        await backend.tell(search, startedOver());

        expect(idsIn(container, search), ['m1', 'm2']);
      });

      test('when its stream starts over, '
          'then the reply opens in.', () async {
        await backend.tell(search, startedOver());

        expect(container.read(threadProvider(search)).arrived, {'m2'});
      });
    },
  );

  test('Given Search with an older page read, '
      'when its stream starts over and the newest page reaches what it held, '
      'then the older messages stay above it.', () async {
    final backend = RestartingBackend(
      threads: {
        search: [for (var n = 1; n <= 5; n++) message(n)],
      },
      pageSize: 2,
    );
    final container = await openThread(backend, search);
    await container.read(threadProvider(search).notifier).loadOlder();
    backend.write(search, [message(6)]);

    await backend.tell(search, startedOver());

    expect(idsIn(container, search), ['m2', 'm3', 'm4', 'm5', 'm6']);
  });

  group(
    'Given Search with its newest page read, as more than a page comes while the connection is down,',
    () {
      late RestartingBackend backend;
      late ProviderContainer container;

      setUp(() async {
        backend = RestartingBackend(
          threads: {
            search: [for (var n = 1; n <= 5; n++) message(n)],
          },
          pageSize: 2,
        );
        container = await openThread(backend, search);
        backend.write(search, [message(6), message(7), message(8)]);
      });

      test('when its stream starts over, '
          'then the thread starts again from the newest page.', () async {
        await backend.tell(search, startedOver());

        expect(idsIn(container, search), ['m7', 'm8']);
      });

      test('when its stream starts over and you scroll up, '
          'then the messages between come in above it.', () async {
        await backend.tell(search, startedOver());

        await container.read(threadProvider(search).notifier).loadOlder();

        expect(idsIn(container, search), ['m5', 'm6', 'm7', 'm8']);
      });
    },
  );

  test('Given Search open with a live-only line shown, '
      'when its stream starts over, '
      'then the line stays after the page.', () async {
    final backend = RestartingBackend(
      threads: {
        search: [message(1)],
      },
    );
    final container = await openThread(backend, search);
    await backend.tell(
      search,
      ThreadChange(
        items: [
          Notice(
            id: 'live:second:1',
            at: DateTime(2026, 11, 6, 14, 20),
            text: LiveLines.secondStopped,
            live: true,
          ),
        ],
      ),
    );

    await backend.tell(search, startedOver());

    expect(idsIn(container, search), ['m1', 'live:second:1']);
  });

  test('Given Search open, '
      'when the agent\'s transcript switches, '
      'then the thread reads its newest page again.', () async {
    final backend = RestartingBackend(
      threads: {
        search: [message(1)],
      },
    );
    final container = await openThread(backend, search);
    backend.write(search, [message(2)]);

    await backend.tell(search, const ThreadChange(reread: true));

    expect(idsIn(container, search), ['m1', 'm2']);
  });

  test('Given Search open, '
      'when its stream ends on the server\'s error, '
      'then the error is reported.', () async {
    final reported = <Object>[];
    final report = FlutterError.onError;
    FlutterError.onError = (details) => reported.add(details.exception);
    addTearDown(() => FlutterError.onError = report);
    final backend = RestartingBackend(
      threads: {
        search: [message(1)],
      },
    );
    await openThread(backend, search);

    await backend.fail(search, StateError('chat 2 is not on the server'));

    expect(reported, [isA<StateError>()]);
  });
}
