import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart' show UsageWindowKind;
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/interrupted.dart' show limitWaitWords;

import '../support/wire_fixtures.dart';

// A usage limit's wait on the wire (S219; A165; subscriptions.md, *The
// switch, at the limit*): what a chat a limit holds waits for and when it
// goes on, which the team, the list and Interrupted read alike; its
// limit's question, which is never a dialog of the agent's; and Ruddr's
// resume, known by its label.

void main() {
  test(
    "Given a row whose usage limit holds it for Second's 5 hours, which reset at 11:00, "
    'when the app maps it, '
    'then its chat waits for its own reset on Second, its 5 hours, until 11:00.',
    () {
      final chat = chatOf(
        retryFixRow(status: statusOf(wire.AgentState.idle)).copyWith(
          interruption: wire.Interruption(
            cause: wire.InterruptionCause.usageLimit,
            since: DateTime(2026, 11, 27, 6, 22),
            window: wire.UsageWindowKind.fiveHours,
            waitsFor: wire.LimitWait.itsReset,
            waitsOn: 'Second',
            goesOnAt: DateTime(2026, 11, 27, 11),
          ),
        ),
      );

      expect(
        (
          chat.interruption?.window,
          chat.interruption?.waitsFor,
          chat.interruption?.waitsOn,
          chat.interruption?.resumesAt,
        ),
        (
          UsageWindowKind.fiveHours,
          LimitWait.itsReset,
          'Second',
          DateTime(2026, 11, 27, 11),
        ),
      );
    },
  );

  test(
    "Given a row whose usage limit holds it on Second for its week, which ran out with its 5 hours, its 5 hours the limit's window, "
    'when the app maps it, '
    "then its chat waits for Second's week.",
    () {
      final chat = chatOf(
        retryFixRow(status: statusOf(wire.AgentState.idle)).copyWith(
          interruption: wire.Interruption(
            cause: wire.InterruptionCause.usageLimit,
            since: DateTime(2026, 11, 27, 6, 22),
            window: wire.UsageWindowKind.fiveHours,
            waitsFor: wire.LimitWait.itsReset,
            waitsOn: 'Second',
            waitsWindow: wire.UsageWindowKind.week,
            goesOnAt: DateTime(2026, 11, 30, 11),
          ),
        ),
      );

      expect(limitWaitWords(chat.limitWait!), "Waits for `Second`'s week");
    },
  );

  test(
    "Given a row whose usage limit holds it until 11:00, which its server says resumes at 11:00, its limit's question answered, Ruddr's try at 11:05, "
    'when the app maps it, '
    'then its chat resumes at 11:00, as the server says.',
    () {
      final chat = chatOf(
        retryFixRow(status: statusOf(wire.AgentState.idle)).copyWith(
          interruption: wire.Interruption(
            cause: wire.InterruptionCause.usageLimit,
            since: DateTime(2026, 11, 27, 6, 22),
            nextTryAt: DateTime(2026, 11, 27, 11, 5),
            waitsFor: wire.LimitWait.itsReset,
            resumesAt: DateTime(2026, 11, 27, 11),
          ),
        ),
      );

      expect(chat.interruption?.resumesAt, DateTime(2026, 11, 27, 11));
    },
  );

  test(
    "Given a row of a server from before S855, whose usage limit holds it until 11:00, its limit's question answered at 06:23, Ruddr's try at 11:05, "
    'when the app maps it, '
    'then its chat resumes at 11:00, by itself.',
    () {
      final chat = chatOf(
        retryFixRow(status: statusOf(wire.AgentState.idle)).copyWith(
          interruption: wire.Interruption(
            cause: wire.InterruptionCause.usageLimit,
            since: DateTime(2026, 11, 27, 6, 22),
            nextTryAt: DateTime(2026, 11, 27, 11, 5),
            answeredAt: DateTime(2026, 11, 27, 6, 23),
            waitsFor: wire.LimitWait.itsReset,
            goesOnAt: DateTime(2026, 11, 27, 11),
          ),
        ),
      );

      expect(chat.interruption?.resumesAt, DateTime(2026, 11, 27, 11));
    },
  );

  test(
    "Given a row whose usage limit holds it for a wait the app doesn't know, "
    'when the app maps it, '
    'then its chat waits for nothing it knows.',
    () {
      final chat = chatOf(
        retryFixRow(status: statusOf(wire.AgentState.idle)).copyWith(
          interruption: wire.Interruption(
            cause: wire.InterruptionCause.usageLimit,
            since: DateTime(2026, 11, 27, 6, 22),
            waitsFor: wire.LimitWait.unknown,
          ),
        ),
      );

      expect(chat.interruption?.waitsFor, isNull);
    },
  );

  test(
    "Given a Claude row blocked on its usage limit's question, the limit holding it for Second's 5 hours, with its screen, "
    'when the app maps it, '
    'then its agent rests, never stopped at its own dialog.',
    () {
      final chat = chatOf(
        retryFixRow(
          status: statusOf(wire.AgentState.blocked, blockKind: 'question'),
        ).copyWith(
          interruption: wire.Interruption(
            cause: wire.InterruptionCause.usageLimit,
            since: DateTime(2026, 11, 27, 6, 22),
            window: wire.UsageWindowKind.fiveHours,
            waitsFor: wire.LimitWait.itsReset,
            waitsOn: 'Second',
            goesOnAt: DateTime(2026, 11, 27, 11),
          ),
        ),
        screen: 'What do you want to do?',
      );

      expect(
        (chat.state, chat.stop, chat.attention),
        (AgentState.idle, null, null),
      );
    },
  );

  test(
    "Given a Claude row blocked on a question, its turn ended short at Claude's capacity, with its screen, "
    'when the app maps it, '
    'then its agent stopped at its own dialog, which its screen shows.',
    () {
      final chat = chatOf(
        retryFixRow(
          status: statusOf(wire.AgentState.blocked, blockKind: 'question'),
        ).copyWith(
          interruption: wire.Interruption(
            cause: wire.InterruptionCause.capacity,
            since: DateTime(2026, 11, 27, 6, 22),
            nextTryAt: DateTime(2026, 11, 27, 6, 23),
          ),
        ),
        screen: 'Which branch?',
      );

      expect(
        (chat.state, chat.stop, chat.attention),
        (AgentState.stopped, AgentStop.ownDialog, 'Which branch?'),
      );
    },
  );

  test("Given a chat's notice that the server labels as Ruddr's resume, "
      'when the app maps it, '
      "then it is Ruddr's resume.", () {
    final item = itemOf(
      itemOfKind(
        wire.ChatItemKind.notice,
        text: 'Continue where you stopped.',
      ).copyWith(ruddrResume: true),
    );

    expect((item as Notice).resume, isTrue);
  });

  test(
    "Given a chat's notice with the resume's words, which the server doesn't label as Ruddr's resume, "
    'when the app maps it, '
    "then it isn't Ruddr's resume.",
    () {
      final item = itemOf(
        itemOfKind(
          wire.ChatItemKind.notice,
          text: 'Continue where you stopped.',
        ),
      );

      expect((item as Notice).resume, isFalse);
    },
  );

  test(
    "Given a row whose usage limit holds it on Second for Fable's own week, its limit's window, which resets Sunday at 12:00, "
    'when the app maps it, '
    "then its chat waits for Second's Fable week (S502).",
    () {
      final chat = chatOf(
        retryFixRow(status: statusOf(wire.AgentState.idle)).copyWith(
          interruption: wire.Interruption(
            cause: wire.InterruptionCause.usageLimit,
            since: DateTime(2026, 11, 27, 6, 22),
            window: wire.UsageWindowKind.model,
            waitsFor: wire.LimitWait.itsReset,
            waitsOn: 'Second',
            waitsWindow: wire.UsageWindowKind.model,
            model: 'Fable',
            goesOnAt: DateTime(2026, 11, 29, 12),
          ),
        ),
      );

      expect(
        limitWaitWords(chat.limitWait!),
        "Waits for `Second`'s Fable week",
      );
    },
  );

  test(
    "Given a row from a server before S502, whose usage limit holds it on Second for a model's own week it doesn't name, "
    'when the app maps it, '
    "then its chat waits for Second's reset, as it did before.",
    () {
      final chat = chatOf(
        retryFixRow(status: statusOf(wire.AgentState.idle)).copyWith(
          interruption: wire.Interruption(
            cause: wire.InterruptionCause.usageLimit,
            since: DateTime(2026, 11, 27, 6, 22),
            window: wire.UsageWindowKind.model,
            waitsFor: wire.LimitWait.itsReset,
            waitsOn: 'Second',
            waitsWindow: wire.UsageWindowKind.model,
            goesOnAt: DateTime(2026, 11, 29, 12),
          ),
        ),
      );

      expect(limitWaitWords(chat.limitWait!), "Waits for `Second`'s reset");
    },
  );

  test(
    "Given a row from a server before S502, whose usage limit ran out on Second's 5 hours, and holds it there for a model's own week it doesn't name, which resets later, "
    'when the app maps it, '
    "then its chat waits for Second's 5 hours, as it did before.",
    () {
      final chat = chatOf(
        retryFixRow(status: statusOf(wire.AgentState.idle)).copyWith(
          interruption: wire.Interruption(
            cause: wire.InterruptionCause.usageLimit,
            since: DateTime(2026, 11, 27, 7),
            window: wire.UsageWindowKind.fiveHours,
            waitsFor: wire.LimitWait.itsReset,
            waitsOn: 'Second',
            waitsWindow: wire.UsageWindowKind.model,
            goesOnAt: DateTime(2026, 11, 29, 12),
          ),
        ),
      );

      expect(limitWaitWords(chat.limitWait!), "Waits for `Second`'s 5 hours");
    },
  );

  test("Given Ruddr's line where Claude's Fable week ran out on Second, "
      'when the app maps it, '
      "then its line names Fable's own week (S502).", () {
    final item = itemOf(
      itemOfKind(wire.ChatItemKind.limitReached).copyWith(
        subscriptionLine: wire.SubscriptionLine(
          subscription: 'Second',
          window: wire.UsageWindowKind.model,
          model: 'Fable',
          resetsAt: DateTime(2026, 11, 29, 12),
        ),
      ),
    );

    expect(
      switch (item) {
        SubscriptionChange(:final window, :final model) => (window, model),
        _ => null,
      },
      (UsageWindowKind.model, 'Fable'),
    );
  });
}
