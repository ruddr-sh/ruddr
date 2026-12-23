import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show backendProvider;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart' show DecisionId;
import 'package:ruddr_flutter/src/shell/chat_models.dart';
import 'package:ruddr_flutter/src/shell/decision_card.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart' show DecisionHeader;

import '../support/app.dart';
import '../support/fake_api.dart';
import '../support/motion.dart';
import '../support/retry_fix.dart';
import 'card_comes_wire_test.dart' show cardOf, p9;
import 'page_lead_test.dart' show mailTurnNewest, mailTurnStart, yourAsk;
import 'queue_test.dart' show inThread;
import 'thread_leave_test.dart' show threadScroll;

// A chat's history asks the server for pieces (A433; S598's `pieces`):
// the scroll up and a landing ask for the page above by the pieces its
// thread draws, and a run's rest for the transcripts' items, as it reads
// its lines. A server before S598 doesn't know the argument, and its pages
// of items show as they always did.

/// Each page of Retry fix's history the app asked [api] for, in order:
/// where it ends, and whether by pieces.
List<(String, bool)> historyAsked(FakeApi api) => [
  for (final call in api.calls)
    if (call case ['history', 1, final String before, final bool pieces])
      (before, pieces),
];

/// Your messages to Retry fix after P9's card, `Message 1` to `Message 60`,
/// more than a screen holds, a minute apart from 14:40.
final sixtyAfter = [
  for (var n = 1; n <= 60; n++)
    wire.ChatItem(
      id: 'm$n',
      kind: wire.ChatItemKind.userText,
      text: 'Message $n',
      truncated: false,
      running: false,
      queued: false,
      at: DateTime.utc(2026, 11, 6, 14, 40).add(Duration(minutes: n)),
    ),
];

/// The page of Retry fix's history that ends at `older`, as a server
/// before S598 sends it whatever it's asked: P9's card, its record with it.
final p9Page = wire.ChatHistory(items: [cardOf(9)], decisions: [p9], pages: []);

/// The server lists P9 among the decisions, and P9 opens in the side panel
/// beside Retry fix, its latest version as the server tells it.
Future<void> openP9Beside(WidgetTester tester, FakeApi api) async {
  api.decisionLists.last.add(
    wire.DecisionEvent(
      kind: wire.DecisionEventKind.snapshot,
      decisions: [p9.decision],
    ),
  );
  await deliver(tester);
  openDecision(tester, const DecisionId(9));
  await settle(tester);
  api.decisionViews[9]!.last.add(
    wire.DecisionViewEvent(
      kind: wire.DecisionViewEventKind.snapshot,
      version: p9.version,
      thread: [],
    ),
  );
  await settle(tester);
}

/// P9's code in its head in the side panel.
final p9Code = find.descendant(
  of: find.byType(DecisionHeader),
  matching: find.text('P9'),
);

/// Clicks P9's code in its head, and lets the thread read back to its card
/// and land.
Future<void> followP9Code(WidgetTester tester) async {
  await tester.tap(p9Code);
  for (var page = 0; page < 3; page++) {
    await deliver(tester);
  }
  await settle(tester);
}

void main() {
  group(
    "Given Retry fix from the server, its newest page, and the page above it, from your message, which a server before S598 sends as its items, whatever it's asked,",
    () {
      late FakeApi api;

      setUp(() {
        api = FakeApi()
          ..pages[(1, null)] = mailTurnNewest(
            lead: wire.ChatPageLead(
              yours: false,
              turnEnded: false,
              yourCalls: [],
            ),
          )
          ..pages[(1, 'older')] = mailTurnStart;
      });

      Future<void> scrollToTheTop(WidgetTester tester) async {
        final position = threadScroll(tester);
        position.jumpTo(position.maxScrollExtent);
        await deliver(tester);
        await settle(tester);
      }

      testWidgets('when you scroll up to its top, '
          'then the app asks the server for the page above by pieces (S598).', (
        tester,
      ) async {
        await openRetryFix(tester, api);

        await scrollToTheTop(tester);

        expect(historyAsked(api), [('older', true)]);
      });

      testWidgets('when you scroll up to its top, '
          'then your message on the page above shows, as the server sent it.', (
        tester,
      ) async {
        await openRetryFix(tester, api);

        await scrollToTheTop(tester);

        expect(inThread(yourAsk.text!), findsOneWidget);
      });
    },
  );

  group(
    "Given Retry fix from the server, P9's card on the page above its newest, sixty messages of yours after it, which a server before S598 sends as its items, whatever it's asked, P9 open beside the chat,",
    () {
      late FakeApi api;

      setUp(() {
        api = FakeApi()
          ..pages[(1, null)] = wire.ChatPage(
            items: sixtyAfter,
            before: 'older',
            lead: wire.ChatPageLead(
              yours: true,
              turnEnded: true,
              yourCalls: [],
            ),
          )
          ..histories[(1, 'older')] = p9Page;
      });

      testWidgets("when you click P9's code in its head, "
          'then the app asks the server for the page above by pieces (S598).', (
        tester,
      ) async {
        await openRetryFix(tester, api);
        await openP9Beside(tester, api);

        await followP9Code(tester);

        expect(historyAsked(api), [('older', true)]);
      });

      testWidgets(
        "when you click P9's code in its head, "
        "then P9's card is in view in the thread, from the page the server sent.",
        (tester) async {
          await openRetryFix(tester, api);
          await openP9Beside(tester, api);

          await followP9Code(tester);

          expect(find.byType(DecisionCardView).hitTestable(), findsOneWidget);
        },
      );
    },
  );

  group(
    "Given Retry fix from the server, a rest of its run's first six places from cursor 7, the page that ends there holding the run's first six calls, as a server before S598 sends it,",
    () {
      late FakeApi api;

      setUpAll(() {
        api = FakeApi()
          ..pages[(1, '7')] = wire.ChatPage(
            items: [
              for (var at = 0; at < 6; at++)
                wire.ChatItem(
                  id: 'call-${at + 1}',
                  kind: wire.ChatItemKind.toolCall,
                  toolName: 'Bash',
                  toolSummary: 'dart test test/retry_${at + 1}_test.dart',
                  truncated: false,
                  running: false,
                  queued: false,
                  runId: 'call-1',
                  runAt: at,
                  at: DateTime.utc(2026, 11, 6, 14, 10 + at),
                ),
            ],
          );
      });

      group('when the rest is opened,', () {
        late RestLines read;

        setUpAll(() async {
          final container = ProviderContainer.test(
            overrides: [backendProvider.overrideWithValue(ServerBackend(api))],
          );
          addTearDown(container.dispose);
          const RestRead rest = (
            chat: ChatId(1),
            run: 'call-1',
            from: 0,
            count: 6,
            firstId: 'call-1',
            cursor: '7',
            end: null,
          );
          container.listen(runRestProvider(rest), (_, _) {});
          container.read(runRestProvider(rest).notifier).readOn();
          await pumpEventQueue();
          read = container.read(runRestProvider(rest));
        });

        test(
          "then the app asks the server for the page above its cursor with no pieces, as a run's rest reads its lines (S598).",
          () {
            expect(historyAsked(api), [('7', false)]);
          },
        );

        test("then it holds the run's six calls, all of it read.", () {
          expect(
            (
              lines: [for (final line in read.lines) line.id].join(', '),
              whole: read.whole,
            ),
            (
              lines: 'call-1, call-2, call-3, call-4, call-5, call-6',
              whole: true,
            ),
          );
        });
      });
    },
  );
}
