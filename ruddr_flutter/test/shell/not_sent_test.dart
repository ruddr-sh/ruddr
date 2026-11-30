import 'dart:async';

import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';
import 'composer_test.dart' as composer;
import 'queue_test.dart' as queue;
import '../support/retry_fix.dart' as ended;

/// A server whose hc types nothing into the agent yet, as while its launch
/// settles (SPEC §9.6): it reports each send as not sent.
class StillStarting extends FakeApi {
  @override
  Future<bool> sendToChat(
    int chatId,
    String text, {
    List<wire.ChatImage> images = const [],
    bool keepsDraft = false,
    List<wire.MessageChip>? chips,
  }) async {
    await super.sendToChat(
      chatId,
      text,
      images: images,
      keepsDraft: keepsDraft,
      chips: chips,
    );
    throw wire.AgentException(
      kind: wire.AgentErrorKind.failed,
      message: 'still starting… nothing was typed',
    );
  }
}

/// A server still acknowledging the first send, without a queue event.
class PendingSend extends FakeApi {
  final first = Completer<void>();
  var sends = 0;

  @override
  Future<bool> sendToChat(
    int chatId,
    String text, {
    List<wire.ChatImage> images = const [],
    bool keepsDraft = false,
    List<wire.MessageChip>? chips,
  }) async {
    await super.sendToChat(
      chatId,
      text,
      images: images,
      keepsDraft: keepsDraft,
      chips: chips,
    );
    if (sends++ == 0) await first.future;
    return false;
  }
}

void main() {
  testWidgets('Given Retry fix open while hc types nothing into its agent yet, '
      'when you send a message the server reports as not sent, '
      'then the message comes back to the composer.', (tester) async {
    final api = StillStarting();
    await ended.openRetryFix(tester, api);

    await queue.sendFromComposer(tester, 'Both widths, please.');
    await tester.pump();
    final error = tester.takeException();

    expect(composer.written(tester), 'Both widths, please.');
    expect(
      error,
      isA<wire.AgentException>()
          .having((error) => error.kind, 'kind', wire.AgentErrorKind.failed)
          .having(
            (error) => error.message,
            'reason',
            'still starting… nothing was typed',
          ),
    );
  });

  testWidgets(
    'Given a first send still pending and no queue event from the server, '
    'when you send a second message before the first is acknowledged, '
    'then both go straight to the server in order without an inferred queue.',
    (tester) async {
      final api = PendingSend();
      await ended.openRetryFix(tester, api);
      await queue.sendFromComposer(tester, 'Both widths, please.');
      await tester.pump();

      await queue.sendFromComposer(tester, 'And dark theme.');
      await tester.pump();
      final sent = api.calls
          .where((call) => call.first == 'sendToChat')
          .toList();
      final queueLabels = find.textContaining('Queued').evaluate().length;
      api.first.complete();
      await tester.pump();

      expect(sent, [
        ['sendToChat', 1, 'Both widths, please.'],
        ['sendToChat', 1, 'And dark theme.'],
      ]);
      expect(queueLabels, 0);
    },
  );
}
