import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show backendProvider;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart' show asRefused;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/chat_links.dart' show chatLinksProvider;
import 'package:ruddr_flutter/src/shell/sent_once.dart' show sendsAgainProvider;

import '../support/app.dart' show deliver;
import '../support/fake_api.dart';
import '../support/motion.dart' show settle;
import '../support/retry_fix.dart';
import '../support/templates.dart' show reportedBy;
import 'composer_test.dart' show field, notSentUnderBox, written;
import 'staged_test.dart' show pressCtrlS;

// What goes again until the server answers ends as it refuses, saying why
// where it's yours (A684), and still goes again where its answer was lost on
// its way (A509), on the server's own backend.

/// A server that fails the first messages you stage as [fails] says, in order,
/// by its refusal or by its answer lost on its way, and takes those after.
class _Stages extends FakeApi {
  _Stages(this.fails);

  final List<Exception> fails;

  /// Each message staged, as it got it, by its send's id.
  final got = <(String text, String? sendId)>[];

  @override
  Future<wire.ChatDraft> stage(
    int chatId,
    String text, {
    List<wire.DraftImage>? images,
    List<wire.MessageChip>? chips,
    String? extra,
    String? sendId,
  }) async {
    got.add((text, sendId));
    if (fails.isNotEmpty) throw asRefused(fails.removeAt(0));
    return super.stage(
      chatId,
      text,
      images: images,
      chips: chips,
      extra: extra,
      sendId: sendId,
    );
  }
}

/// Stages Both widths, please. in Retry fix, open on [api], and lets the
/// server's first answer come; what the log gets of it stays out of the test.
Future<void> _stagesThere(WidgetTester tester, FakeApi api) async {
  await openRetryFix(
    tester,
    api,
    overrides: [sendsAgainProvider.overrideWithValue(true)],
  );
  await tester.enterText(field, 'Both widths, please.');
  await tester.pump();
  await reportedBy(() async {
    await pressCtrlS(tester);
    await deliver(tester);
  });
  await settle(tester);
}

void main() {
  group(
    "Given Retry fix open, whose chat the server has no more, as deleted from another device,",
    () {
      late _Stages api;

      setUp(() {
        api = _Stages([
          wire.AgentException(
            kind: wire.AgentErrorKind.notFound,
            message: 'no chat 1',
            says: 'This chat is no longer there.',
          ),
        ]);
      });

      testWidgets('when you stage a message there, '
          "then it's back in the box, Not sent, with the server's reason.", (
        tester,
      ) async {
        await _stagesThere(tester, api);

        expect(
          (
            box: written(tester),
            why: notSentUnderBox(
              'This chat is no longer there.',
            ).evaluate().length,
          ),
          (box: 'Both widths, please.', why: 1),
        );
      });

      testWidgets('when you stage a message there, and two minutes pass, '
          "then the server got it once: it doesn't go again.", (tester) async {
        await _stagesThere(tester, api);

        await tester.pump(const Duration(minutes: 2));
        await deliver(tester);

        expect(
          [for (final (text, _) in api.got) text],
          ['Both widths, please.'],
        );
      });
    },
  );

  testWidgets(
    'Given Retry fix open, and a server whose answers to what you stage are lost on their way twice, '
    'when you stage a message there, and ten seconds pass, '
    'then it went again under the same id until the server answered, and the box is empty.',
    (tester) async {
      const lost = wire.ServerpodClientNetworkException('Connection closed');
      final api = _Stages([lost, lost]);
      await _stagesThere(tester, api);

      await tester.pump(const Duration(seconds: 10));
      await deliver(tester);
      await settle(tester);

      expect([
        for (final (text, _) in api.got) text,
      ], List.filled(3, 'Both widths, please.'));
      expect({for (final (_, sendId) in api.got) sendId}, hasLength(1));
      expect(written(tester), isEmpty);
    },
  );

  test('Given a chat the server has no more, '
      'when its Pages asks for its links, '
      "then they're read, with none there: it doesn't ask again.", () async {
    final api = FakeApi()
      ..chatLinksRefusal = wire.AgentException(
        kind: wire.AgentErrorKind.notFound,
        message: 'no chat 2',
        says: 'This chat is no longer there.',
      );
    final window = ProviderContainer(
      overrides: [backendProvider.overrideWithValue(ServerBackend(api))],
    );
    addTearDown(window.dispose);
    final links = window.listen(chatLinksProvider(const ChatId(2)), (_, _) {});

    await pumpEventQueue();

    final told = links.read();
    expect((read: told.read, links: told.links.length), (read: true, links: 0));
  });
}
