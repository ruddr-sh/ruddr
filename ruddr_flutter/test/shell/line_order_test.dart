import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show backendProvider;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/routine.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_models.dart';
import 'package:ruddr_flutter/src/shell/thread_state.dart';

import '../support/fixtures.dart';
import 'thread_resync_test.dart' show idsIn, message, queued, search;

// Ruddr's own lines in a chat, as a decision's card, a page's, or a
// routine's, come from the server's records at once, and the transcript's a
// moment later, as its file is read. Each stands where the chat's transcript
// has it, whichever comes first (threads.md; A544): the call that opened a
// decision over its card, with the chat open or closed.

/// The [minute]th minute after 14:00.
DateTime at(int minute) => DateTime(2026, 11, 6, 14, minute);

/// Your message at 14:01, which Search holds alone.
FakeBackend searchAsked() => FakeBackend(
  chats: ChatState.atRest,
  threads: {
    search: [message(1)],
  },
);

/// The agent's call at 14:04.
final call = ToolCall(id: 'call', at: at(4), name: 'Bash', summary: 'Open it');

/// A window on [backend], every chat closed.
Future<ProviderContainer> openWindow(FakeBackend backend) async {
  final container = ProviderContainer.test(
    overrides: [backendProvider.overrideWithValue(backend)],
  );
  container.listen(chatModelsProvider, (_, _) {});
  await pumpEventQueue();
  return container;
}

/// Opens Search in [container], and lets it come.
Future<void> openIn(ProviderContainer container) async {
  container.listen(threadProvider(search), (_, _) {});
  await pumpEventQueue();
}

/// Brings Search's window [came], one after the other, on [backend].
Future<void> bring(FakeBackend backend, List<ThreadItem> came) async {
  for (final item in came) {
    backend.write(search, [item]);
    await pumpEventQueue();
  }
}

void main() {
  group('Given Search open, your message of 14:01 alone in it,', () {
    late FakeBackend backend;
    late ProviderContainer container;

    setUp(() async {
      backend = searchAsked();
      container = await openWindow(backend);
      await openIn(container);
    });

    test(
      "when a decision's card of 14:05 comes, then the agent's call of 14:04 that opened it, "
      'then the call stands over the card.',
      () async {
        await bring(backend, [
          DecisionCard(id: 'card', at: at(5), decision: const DecisionId(1)),
          call,
        ]);

        expect(idsIn(container, search), ['m1', 'call', 'card']);
      },
    );

    test(
      "when a page's card of 14:05 comes, then the agent's call of 14:04 that published it, "
      'then the call stands over the card.',
      () async {
        await bring(backend, [
          PageCard(id: 'card', at: at(5), page: const PageId(1)),
          call,
        ]);

        expect(idsIn(container, search), ['m1', 'call', 'card']);
      },
    );

    test(
      "when a routine's line of 14:05 comes, then the agent's call of 14:04 that set it, "
      'then the call stands over the line.',
      () async {
        await bring(backend, [
          RoutineLine(
            id: 'line',
            at: at(5),
            step: RoutineStep.set,
            name: 'Tidy up',
            runs: 'Sundays at 10:00',
            yours: false,
          ),
          call,
        ]);

        expect(idsIn(container, search), ['m1', 'call', 'line']);
      },
    );

    test(
      "when a message you queued waits, a decision's card of 14:05 comes, then the agent's call of 14:04 that opened it, "
      'then your message stands under both.',
      () async {
        await bring(backend, [
          queued,
          DecisionCard(id: 'card', at: at(5), decision: const DecisionId(1)),
          call,
        ]);

        expect(idsIn(container, search), ['m1', 'call', 'card', queued.id]);
      },
    );
  });

  test(
    'Given Search closed, your message of 14:01 alone in it, '
    "when a message you queued waits, a decision's card of 14:05 comes, then the agent's call of 14:04 that opened it, and Search opens, "
    'then the call stands over the card, and your message under both.',
    () async {
      final backend = searchAsked();
      final container = await openWindow(backend);

      await bring(backend, [
        queued,
        DecisionCard(id: 'card', at: at(5), decision: const DecisionId(1)),
        call,
      ]);
      await openIn(container);

      expect(idsIn(container, search), ['m1', 'call', 'card', queued.id]);
    },
  );
}
