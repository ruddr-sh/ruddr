import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_map.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_map_state.dart';
import 'package:ruddr_flutter/src/shell/chat_models.dart';
import 'package:ruddr_flutter/src/shell/thread_state.dart';

import '../support/fixtures.dart';
import 'thread_resync_test.dart'
    show RestartingBackend, message, openThread, search;

// A part of a chat its thread opened at, away from its foot (A106), takes
// what the pages after it, read as you scroll down to them, say of it:
// a call there that a newer page answers is answered.

/// When the [n]th of Search's eight pages was written, an hour apart.
DateTime hour(int n) => DateTime(2026, 11, 1, n);

/// Your message on the [n]th page.
ThreadItem yours(int n) => YourMessage(id: 'm$n', at: hour(n), text: 'M $n');

/// Search on eight pages of one message each, the [n]th read by the
/// cursor `'n'`, the newest by none, each saying your turn stands open, and
/// its map with a stretch for each.
class EightPages extends RestartingBackend {
  EightPages() : super(threads: const {search: []}) {
    for (var n = 0; n < 8; n++) {
      pages[n == 7 ? null : '$n'] = ThreadPage(
        items: [yours(n)],
        before: n == 0 ? null : '${n - 1}',
        lead: const PageLead(yours: true, turnEnded: false),
      );
    }
    chatMaps[search] = ChatMap(
      stretches: [
        for (var n = 0; n < 8; n++)
          MapStretch(
            cursor: n == 7 ? null : '$n',
            from: hour(n),
            to: hour(n),
            messages: 1,
          ),
      ],
    );
  }

  final pages = <String?, ThreadPage>{};

  @override
  Future<ThreadPage> page(ChatId chat, {String? before}) async =>
      pages[before]!;

  /// Its turn, as its model holds it: the newest page.
  @override
  ThreadPage turnOf(ChatId chat) => pages[null]!;
}

/// Search open on [backend], its map read.
Future<ProviderContainer> openSearch(EightPages backend) async {
  final container = await openThread(backend, search);
  container.listen(chatMapProvider(search), (_, _) {});
  await pumpEventQueue();
  return container;
}

/// Search's history in two stretches of its map: messages 1 to 3, read by
/// the cursor `'1-3'`, and the newest, messages 4 and 5, its turn.
class TwoStretches extends FakeBackend {
  TwoStretches() : super(chats: [ChatState.search]) {
    chatMaps[search] = ChatMap(
      stretches: [
        MapStretch(
          cursor: '1-3',
          from: message(1).at,
          to: message(3).at,
          messages: 3,
        ),
        MapStretch(from: message(4).at, to: message(5).at, messages: 2),
      ],
    );
  }

  @override
  ThreadPage turnOf(ChatId chat) =>
      ThreadPage(items: [message(4), message(5)], before: '1-3');

  @override
  Future<ThreadPage> page(ChatId chat, {String? before}) async =>
      before == '1-3'
      ? ThreadPage(items: [message(1), message(2), message(3)])
      : turnOf(chat);
}

void main() {
  test(
    'Given Search opened at its third page, the fourth ending with a call that runs, '
    'when you read down to the fifth, which holds its result, '
    'then the call has ended.',
    () async {
      final backend = EightPages()
        ..pages['3'] = ThreadPage(
          items: [
            ToolCall(
              id: 'call',
              at: hour(3),
              name: 'Bash',
              callId: 'c',
              running: true,
            ),
          ],
          before: '2',
          lead: const PageLead(yours: true, turnEnded: false),
        )
        ..pages['4'] = ThreadPage(
          items: [yours(4)],
          before: '3',
          answers: {'c': (refusal: null, path: null, ran: null)},
        );
      final container = await openSearch(backend);
      final thread = container.read(threadProvider(search).notifier);
      await thread.openAt(hour(2));

      await thread.loadNewer();

      expect(
        container
            .read(threadProvider(search))
            .items
            .whereType<ToolCall>()
            .single
            .running,
        isFalse,
      );
    },
  );

  test(
    'Given Search opened at its third page, the fourth ending with a call to a member, '
    'when you read down to the fifth, which holds its refusal, '
    'then the call says it was refused.',
    () async {
      final backend = EightPages()
        ..pages['3'] = ThreadPage(
          items: [
            TeamCall(
              id: 'call',
              at: hour(3),
              kind: TeamCallKind.started,
              text: 'Review',
              callId: 'c',
              toName: 'reviewer',
            ),
          ],
          before: '2',
          lead: const PageLead(yours: true, turnEnded: false),
        )
        ..pages['4'] = ThreadPage(
          items: [yours(4)],
          before: '3',
          answers: {
            'c': (refusal: 'refused: no role reviewer', path: null, ran: null),
          },
        );
      final container = await openSearch(backend);
      final thread = container.read(threadProvider(search).notifier);
      await thread.openAt(hour(2));

      await thread.loadNewer();

      expect(
        container
            .read(threadProvider(search))
            .items
            .whereType<TeamCall>()
            .single
            .refusal,
        'refused: no role reviewer',
      );
    },
  );

  test(
    'Given Search left scrolled up at message 1, the page it kept holding messages 1 and 2 of the stretch of 1 to 3 and its turn 4 and 5 alone, '
    'and Search opened again where you left it, '
    'when you read down from there, '
    'then message 3 shows.',
    () async {
      final container = ProviderContainer.test(
        overrides: [backendProvider.overrideWithValue(TwoStretches())],
      );
      container
        ..listen(chatModelsProvider, (_, _) {})
        ..listen(chatMapProvider(search), (_, _) {});
      await pumpEventQueue();
      container
          .read(chatModelsProvider.notifier)
          .leave(
            search,
            ChatLeft(
              ThreadPage(items: [message(1), message(2)]),
              const ThreadPlace(top: 'm1', at: 'm1'),
            ),
          );
      container.listen(threadProvider(search), (_, _) {});
      await pumpEventQueue();

      await container.read(threadProvider(search).notifier).loadNewer();

      final thread = container.read(threadProvider(search));
      expect(
        thread.items.take(thread.drawnEnd).map((item) => item.id),
        contains('m3'),
      );
    },
  );
}
