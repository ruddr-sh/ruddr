import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/fake_api.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/retry_fix.dart';
import '../support/wire_fixtures.dart';

// The chat you're in stays as it is as the phone goes on to a nearer way to
// its PC, as once it's back on your Wi-Fi (A435): every stream opens again
// there, and none of it shows.

/// The agent's reply [number] in Retry fix, a minute after the one before.
wire.ChatItem reply(int number) => wire.ChatItem(
  id: 'reply-$number',
  kind: wire.ChatItemKind.assistantText,
  text: 'Reply $number.',
  at: DateTime.utc(2026, 11, 6, 14, number),
  truncated: false,
  running: false,
  queued: false,
);

void main() {
  group(
    'Given Retry fix open on the phone, forty replies in it, scrolled up to reply 20, and "Keep the old name" in its box,',
    () {
      late FakeApi api;

      setUp(() {
        api = FakeApi()
          ..pages[(1, null)] = wire.ChatPage(
            items: [for (var number = 1; number <= 40; number++) reply(number)],
          );
      });

      Future<void> given(WidgetTester tester) async {
        setPhoneDrawingSize(tester);
        await openRetryFix(tester, api);
        await tester.enterText(composerField, 'Keep the old name');
        await tester.dragUntilVisible(
          find.text('Reply 20.', findRichText: true),
          find.byType(ThreadView),
          const Offset(0, 80),
        );
        await settle(tester);
      }

      testWidgets("when the phone's streams go on to a nearer way, "
          'then reply 20 and your words stay where they are, in every frame.', (
        tester,
      ) async {
        await given(tester);
        final before = (
          reply: tester.getTopLeft(find.text('Reply 20.', findRichText: true)),
          words: tester.widget<EditableText>(composerField).controller.text,
        );
        final openings = api.modelStreams.length;

        api.move();
        await tester.pump();
        api.lists.last.add(
          wire.ChatListEvent(
            kind: wire.ChatListEventKind.snapshot,
            rows: [retryFixRow()],
          ),
        );
        final after = <Object>{};
        for (var frame = 0; frame < 60; frame++) {
          await tester.pump(const Duration(milliseconds: 16));
          after.add((
            reply: tester.getTopLeft(
              find.text('Reply 20.', findRichText: true),
            ),
            words: tester.widget<EditableText>(composerField).controller.text,
          ));
        }

        expect(api.modelStreams.length, openings + 1);
        expect(after, {before});
      });
    },
  );
}
