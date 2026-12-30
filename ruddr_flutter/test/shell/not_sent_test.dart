import 'dart:async';

import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:serverpod_client/serverpod_client.dart'
    show ServerpodClientNetworkException;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/wire.dart' show asRefused;

import '../support/app.dart' show deliver;
import '../support/fake_api.dart';
import '../support/motion.dart' show motionLimit;
import 'composer_test.dart' as composer;
import 'on_its_way_test.dart' show yoursIn;
import 'page_lead_test.dart' show bring;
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
    String? sendId,
    bool stopsLoop = false,
  }) async {
    await super.sendToChat(
      chatId,
      text,
      images: images,
      keepsDraft: keepsDraft,
      chips: chips,
      sendId: sendId,
      stopsLoop: stopsLoop,
    );
    throw asRefused(
      wire.AgentException(
        kind: wire.AgentErrorKind.failed,
        message: 'still starting… nothing was typed',
      ),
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
    String? sendId,
    bool stopsLoop = false,
  }) async {
    await super.sendToChat(
      chatId,
      text,
      images: images,
      keepsDraft: keepsDraft,
      chips: chips,
      sendId: sendId,
      stopsLoop: stopsLoop,
    );
    if (sends++ == 0) await first.future;
    return false;
  }
}

/// A server that takes each send, but whose answer is lost on the way, as
/// to a restart: the window can't tell whether it went.
class LosesSendAnswer extends FakeApi {
  @override
  Future<bool> sendToChat(
    int chatId,
    String text, {
    List<wire.ChatImage> images = const [],
    bool keepsDraft = false,
    List<wire.MessageChip>? chips,
    String? sendId,
    bool stopsLoop = false,
  }) async {
    await super.sendToChat(
      chatId,
      text,
      images: images,
      keepsDraft: keepsDraft,
      chips: chips,
      sendId: sendId,
      stopsLoop: stopsLoop,
    );
    throw const ServerpodClientNetworkException('Connection closed');
  }
}

/// Sends [text] from the open chat's composer, and lets it open in.
Future<void> sendAndOpenIn(WidgetTester tester, String text) async {
  await queue.sendFromComposer(tester, text);
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Lets 10 s pass with no copy of a send of yours, its chat caught up, for
/// the window to ask the server what became of it, and lets its answer
/// draw.
Future<void> passWithNoCopy(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 10));
  await deliver(tester);
  await tester.pump(motionLimit);
}

void main() {
  testWidgets('Given Retry fix open while hc types nothing into its agent yet, '
      'when you send a message the server reports as not sent, '
      'then the message comes back to the composer, with why under the box.', (
    tester,
  ) async {
    final api = StillStarting();
    await ended.openRetryFix(tester, api);

    await queue.sendFromComposer(tester, 'Both widths, please.');
    await tester.pump();
    await tester.pump(motionLimit);

    expect(
      (
        written: composer.written(tester),
        why: composer
            .notSentUnderBox('Still starting… nothing was typed.')
            .evaluate()
            .length,
      ),
      (written: 'Both widths, please.', why: 1),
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

  // What became of a send whose answer was lost is the server's to say
  // (S307; startup.md, *A message is on its way until a caught-up server
  // confirms or refuses it*): the app asks it by the send's id once its
  // chat is caught up and its copy hasn't come.
  group(
    "Given Retry fix open on its server, caught up, and your message 'Both widths, please.' sent, its answer lost to a restart,",
    () {
      late LosesSendAnswer api;

      setUp(() => api = LosesSendAnswer());

      testWidgets(
        'when 10 s pass with no copy of it, the server saying it saved the send, '
        'then the message stays on its way.',
        (tester) async {
          await ended.openRetryFix(tester, api);
          await sendAndOpenIn(tester, 'Both widths, please.');
          api.sendFates[api.sendIds.single!] = wire.SendFate(
            kind: wire.SendFateKind.saved,
          );

          await passWithNoCopy(tester);

          expect(yoursIn(tester, ended.retryFix), [
            ('Both widths, please.', false),
          ]);
        },
      );

      testWidgets(
        "when 10 s pass with no copy of it, the server saying it refused the send as 'Retry fix's agent stopped', "
        'then the message comes back to the composer, with why under the box.',
        (tester) async {
          await ended.openRetryFix(tester, api);
          await sendAndOpenIn(tester, 'Both widths, please.');
          api.sendFates[api.sendIds.single!] = wire.SendFate(
            kind: wire.SendFateKind.refused,
            reason: "Retry fix's agent stopped",
          );

          await passWithNoCopy(tester);

          expect(
            (
              inThread: yoursIn(tester, ended.retryFix).length,
              written: composer.written(tester),
              why: composer
                  .notSentUnderBox("Retry fix's agent stopped")
                  .evaluate()
                  .length,
            ),
            (inThread: 0, written: 'Both widths, please.', why: 1),
          );
        },
      );

      testWidgets(
        'when 10 s pass with no copy of it, the server holding no record of the send, '
        "then the message says it wasn't sent.",
        (tester) async {
          await ended.openRetryFix(tester, api);
          await sendAndOpenIn(tester, 'Both widths, please.');

          await passWithNoCopy(tester);

          expect(yoursIn(tester, ended.retryFix), [
            ('Both widths, please.', true),
          ]);
        },
      );
    },
  );

  testWidgets(
    "Given Retry fix open on its server, and your message 'Yes, go ahead.' on its way, "
    "when another window's 'Yes, go ahead.' comes first, its line typed with that window's send id, "
    'then both show, yours still on its way.',
    (tester) async {
      final api = FakeApi();
      await ended.openRetryFix(tester, api);
      await queue.sendFromComposer(tester, 'Yes, go ahead.');
      await tester.pump();

      await bring(
        tester,
        api,
        wire.ChatItem(
          id: 'm7',
          kind: wire.ChatItemKind.userText,
          at: DateTime.utc(2026, 11, 6, 14, 31),
          text: 'Yes, go ahead.',
          sendId: 'another-window',
          held: false,
          queued: false,
          running: false,
          truncated: false,
        ),
      );

      expect(
        yoursIn(tester, ended.retryFix),
        unorderedEquals([('Yes, go ahead.', null), ('Yes, go ahead.', false)]),
      );
    },
  );
}
