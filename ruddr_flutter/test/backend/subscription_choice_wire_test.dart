import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart' show UsageWindowKind;
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/wire_fixtures.dart';

// A chat's subscription on the wire (S221; A166; subscriptions.md, *Pin a
// subscription*): where its agent runs, the one picked for it and its pin,
// for its card; each subscription by its id, which a pick names; and the
// lines of a pin, an unpin, a pick and a limit's wait.

/// A line of Design pages' subscription of [kind], saying [line].
wire.ChatItem subscriptionItem(
  wire.ChatItemKind kind,
  wire.SubscriptionLine line,
) => itemOfKind(kind).copyWith(subscriptionLine: line);

void main() {
  test(
    'Given a row on Second, Main picked for it to move to, pinned at 11:12, '
    'when the app maps it, '
    'then its chat runs on Second, moves to Main, and was pinned at 11:12.',
    () {
      final chat = chatOf(
        retryFixRow(status: statusOf(wire.AgentState.idle)).copyWith(
          subscription: 'Second',
          subscriptionPick: 'Main',
          pinnedAt: DateTime(2026, 11, 27, 11, 12),
        ),
      );

      expect(
        (chat.subscription, chat.subscriptionPick, chat.pinnedAt),
        ('Second', 'Main', DateTime(2026, 11, 27, 11, 12)),
      );
    },
  );

  test(
    "Given Claude's reading with Main, the stored login, and Second, 2 in the store, "
    'when the app maps the machine, '
    "then Main has no id and Second's is 2.",
    () {
      final machine = machineOf(
        wire.Machine(
          providers: [
            wire.ProviderReading(
              vendor: wire.AgentKind.claude,
              subscriptions: [
                wire.ProviderSubscription(name: 'Main'),
                wire.ProviderSubscription(id: 2, name: 'Second'),
              ],
            ),
          ],
        ),
      );

      expect(
        [
          for (final subscription in machine.subscriptions)
            (subscription.name, subscription.id),
        ],
        [('Main', null), ('Second', 2)],
      );
    },
  );

  test(
    "Given a line of the chat's subscription that pins it to Second, by you, "
    'when the app maps it, '
    'then it is a pin to Second, by you.',
    () {
      final item = itemOf(
        subscriptionItem(
          wire.ChatItemKind.subscriptionChoice,
          wire.SubscriptionLine(subscription: 'Second', pinned: true),
        ),
      );

      expect(
        switch (item) {
          SubscriptionChange(:final subscription, :final pinned, :final by) => (
            subscription,
            pinned,
            by,
          ),
          _ => null,
        },
        ('Second', true, null),
      );
    },
  );

  test(
    "Given a line of the chat's subscription that unpins it from Second, by you, "
    'when the app maps it, '
    'then it is an unpin from Second.',
    () {
      final item = itemOf(
        subscriptionItem(
          wire.ChatItemKind.subscriptionChoice,
          wire.SubscriptionLine(subscription: 'Second', pinned: false),
        ),
      );

      expect(
        switch (item) {
          SubscriptionChange(:final subscription, :final pinned) => (
            subscription,
            pinned,
          ),
          _ => null,
        },
        ('Second', false),
      );
    },
  );

  test(
    "Given a line of the chat's subscription that says Second was removed, its pin with it, and the chat runs on Main next, "
    'when the app maps it, '
    'then it is Second removed, Main next, and no unpin.',
    () {
      final item = itemOf(
        subscriptionItem(
          wire.ChatItemKind.subscriptionChoice,
          wire.SubscriptionLine(
            subscription: 'Second',
            pinned: false,
            removed: true,
            goesOnWith: 'Main',
          ),
        ),
      );

      expect(
        switch (item) {
          SubscriptionChange(
            :final subscription,
            :final went,
            :final runsNextOn,
            :final pinned,
          ) =>
            (subscription, went, runsNextOn, pinned),
          _ => null,
        },
        ('Second', SubscriptionWent.removed, 'Main', null),
      );
    },
  );

  test(
    "Given a line of the chat's subscription that says Claude refused Second's token, a usage limit holding the chat, "
    'when the app maps it, '
    'then it is Second refused, with nowhere it runs next.',
    () {
      final item = itemOf(
        subscriptionItem(
          wire.ChatItemKind.subscriptionChoice,
          wire.SubscriptionLine(
            subscription: 'Second',
            removed: true,
            refused: true,
          ),
        ),
      );

      expect(
        switch (item) {
          SubscriptionChange(
            :final subscription,
            :final went,
            :final runsNextOn,
          ) =>
            (subscription, went, runsNextOn),
          _ => null,
        },
        ('Second', SubscriptionWent.refused, null),
      );
    },
  );

  test(
    "Given a line of the chat's subscription that picks Main for it, by its coordinator, "
    'when the app maps it, '
    'then it is a pick of Main, by the coordinator.',
    () {
      final item = itemOf(
        subscriptionItem(
          wire.ChatItemKind.subscriptionChoice,
          wire.SubscriptionLine(
            subscription: 'Main',
            picked: true,
            by: 'coordinator',
          ),
        ),
      );

      expect(
        switch (item) {
          SubscriptionChange(:final subscription, :final picked, :final by) => (
            subscription,
            picked,
            by,
          ),
          _ => null,
        },
        ('Main', true, 'coordinator'),
      );
    },
  );

  test("Given a line of the chat's subscription that neither pins nor picks, "
      'when the app maps it, '
      'then it is none.', () {
    final item = itemOf(
      subscriptionItem(
        wire.ChatItemKind.subscriptionChoice,
        wire.SubscriptionLine(subscription: 'Second'),
      ),
    );

    expect(item, isNull);
  });

  test(
    "Given a wait's line, for Second's 5 hours to move there, which go on at 11:00, "
    'when the app maps it, '
    "then it waits to move to Second as its 5 hours reset at 11:00.",
    () {
      final item = itemOf(
        subscriptionItem(
          wire.ChatItemKind.limitWait,
          wire.SubscriptionLine(
            subscription: 'Second',
            window: wire.UsageWindowKind.fiveHours,
            waitsFor: wire.LimitWait.moveAt,
            goesOnAt: DateTime(2026, 11, 27, 11),
          ),
        ),
      );

      expect(
        switch (item) {
          SubscriptionChange(
            :final subscription,
            :final window,
            :final waitsFor,
            :final goesOnAt,
          ) =>
            (subscription, window, waitsFor, goesOnAt),
          _ => null,
        },
        (
          'Second',
          UsageWindowKind.fiveHours,
          LimitWait.moveAt,
          DateTime(2026, 11, 27, 11),
        ),
      );
    },
  );

  test("Given a wait's line for a wait the app doesn't know, "
      'when the app maps it, '
      'then it is none.', () {
    final item = itemOf(
      subscriptionItem(
        wire.ChatItemKind.limitWait,
        wire.SubscriptionLine(
          subscription: 'Second',
          waitsFor: wire.LimitWait.unknown,
        ),
      ),
    );

    expect(item, isNull);
  });
}
