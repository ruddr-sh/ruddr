import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

import '../chats/support/resume_world.dart' show claudeApiError, codexFailedEnd;
import 'support/fixtures.dart';

/// Why a turn ended short, as each agent's transcript tells it (S146;
/// agents.md, Auto resume): the probe's records of a lost connection and a
/// refused login, and the lines Claude and Codex write for capacity and a
/// usage limit, which a probe can't cause, built on the probe's line with
/// the fields each agent's own error strings name.
void main() {
  const claude = ClaudeAdapter();
  const codex = CodexAdapter();

  /// The failures [entries] tell, each as its cause and its reset.
  /// The turn failures [entries] tell, in order.
  List<TurnFailure> failuresOf(Iterable<TranscriptEntry> entries) => [
    for (final entry in entries)
      ?switch (entry) {
        ItemEntry(:final failure) => failure,
        TurnFinished(:final failure) => failure,
        _ => null,
      },
  ];

  List<(InterruptionCause?, DateTime?)> failuresIn(
    Iterable<TranscriptEntry> entries,
  ) => [
    for (final entry in entries)
      if (switch (entry) {
            ItemEntry(:final failure) => failure,
            TurnFinished(:final failure) => failure,
            _ => null,
          }
          case final failure?)
        (failure.cause, failure.resetsAt),
  ];

  test(
    'Given Claude\'s record of a lost connection (claude/connection_lost.jsonl), '
    'when its lines are read, '
    'then one ends its turn short, on a lost connection.',
    () {
      expect(failuresIn(entriesOf(claude, 'claude/connection_lost.jsonl')), [
        (InterruptionCause.connection, null),
      ]);
    },
  );

  test(
    'Given Claude\'s record of a lost connection, '
    'when its API error line is read, '
    'then its words still draw as the agent\'s.',
    () {
      final error = fixtureLines('claude/connection_lost.jsonl')[65];

      expect(
        [
          for (final item in itemsOf([claude.parse(error)]))
            (item.kind, item.text),
        ],
        [
          (
            ChatItemKind.assistantText,
            'API Error: Connection refused — a firewall or proxy may be '
                'blocking it (ECONNREFUSED)',
          ),
        ],
      );
    },
  );

  test(
    'Given Claude\'s record of a refused login (claude/login_refused.jsonl), '
    'when its lines are read, '
    'then one ends its turn short, on the login.',
    () {
      expect(failuresIn(entriesOf(claude, 'claude/login_refused.jsonl')), [
        (InterruptionCause.login, null),
      ]);
    },
  );

  test(
    'Given Codex\'s record of a refused login (codex/login_refused.jsonl), '
    'when its lines are read, '
    'then its turn\'s end tells it failed on the login.',
    () {
      expect(failuresIn(entriesOf(codex, 'codex/login_refused.jsonl')), [
        (InterruptionCause.login, null),
      ]);
    },
  );

  test(
    'Given Codex\'s record of a lost connection (codex/connection_wait.jsonl), which it waited out mid-turn, '
    'when its lines are read, '
    'then none of its turns failed.',
    () {
      expect(
        failuresIn(entriesOf(codex, 'codex/connection_wait.jsonl')),
        isEmpty,
      );
    },
  );

  test(
    'Given Claude\'s API error line for its usage limit, resetting at 19:30, '
    'when it is read, '
    'then it ends its turn short on a usage limit, resetting at 19:30.',
    () {
      final line = claudeApiError(
        'e1',
        'You\'ve hit your limit · resets 7:30pm',
        DateTime.utc(2026, 11, 20, 17),
        error: 'rate_limit',
        apiError: 'usage_limit_reached',
        resetsAt: DateTime.utc(2026, 11, 20, 19, 30),
      );

      expect(failuresIn([claude.parse(line)]), [
        (InterruptionCause.usageLimit, DateTime.utc(2026, 11, 20, 19, 30)),
      ]);
    },
  );

  test(
    'Given Claude\'s API error line for its usage limit, labelling its five hours in its `quotaLimits` and its `rate_limit_info`, resetting at 14:00, '
    'when it is read, '
    'then it ends its turn short on a usage limit of its five hours, resetting at 14:00 (S219).',
    () {
      final line = claudeApiError(
        'e1',
        'You\'ve hit your session limit · resets 2pm',
        DateTime.utc(2026, 11, 27, 9),
        error: 'rate_limit',
        apiError: 'usage_limit_reached',
        resetsAt: DateTime.utc(2026, 11, 27, 14),
        rateLimitType: 'five_hour',
      );

      expect(
        [
          for (final failure in failuresOf([claude.parse(line)]))
            (failure.cause, failure.window, failure.resetsAt),
        ],
        [
          (
            InterruptionCause.usageLimit,
            UsageWindowKind.fiveHours,
            DateTime.utc(2026, 11, 27, 14),
          ),
        ],
      );
    },
  );

  test(
    'Given Claude\'s API error line for its usage limit, labelling its week, '
    'when it is read, '
    'then it ends its turn short on a usage limit of its week (S219).',
    () {
      final line = claudeApiError(
        'e1',
        'You\'ve hit your weekly limit · resets Nov 30, 11am',
        DateTime.utc(2026, 11, 27, 9),
        error: 'rate_limit',
        apiError: 'usage_limit_reached',
        resetsAt: DateTime.utc(2026, 11, 30, 14),
        rateLimitType: 'seven_day',
      );

      expect(
        [
          for (final failure in failuresOf([claude.parse(line)]))
            failure.window,
        ],
        [UsageWindowKind.week],
      );
    },
  );

  test(
    'Given Claude\'s API error line for a server error with no typed cause, as at capacity, '
    'when it is read, '
    'then it ends its turn short on capacity.',
    () {
      final line = claudeApiError(
        'e1',
        'API Error: 529 Overloaded. The API is at capacity',
        DateTime.utc(2026, 11, 20, 17),
        error: 'server_error',
      );

      expect(failuresIn([claude.parse(line)]), [
        (InterruptionCause.capacity, null),
      ]);
    },
  );

  test(
    'Given Claude\'s API error line for a rate limit that names no limit of yours, '
    'when it is read, '
    'then it ends its turn short on capacity.',
    () {
      final line = claudeApiError(
        'e1',
        'API Error: Request rejected (429) · this may be a temporary capacity issue.',
        DateTime.utc(2026, 11, 20, 17),
        error: 'rate_limit',
      );

      expect(failuresIn([claude.parse(line)]), [
        (InterruptionCause.capacity, null),
      ]);
    },
  );

  test(
    'Given Claude\'s API error line for a request too large, '
    'when it is read, '
    'then it ends its turn short on no cause Ruddr resumes.',
    () {
      final line = claudeApiError(
        'e1',
        'Prompt is too long',
        DateTime.utc(2026, 11, 20, 17),
        error: 'invalid_request',
      );

      expect(failuresIn([claude.parse(line)]), [(null, null)]);
    },
  );

  test(
    'Given Codex\'s turn ending on its usage limit, '
    'when it is read, '
    'then it failed on a usage limit, its reset unnamed.',
    () {
      final line = codexFailedEnd(
        DateTime.utc(2026, 11, 20, 17),
        'usage_limit_exceeded',
      );

      expect(failuresIn([codex.parse(line)]), [
        (InterruptionCause.usageLimit, null),
      ]);
    },
  );

  test(
    'Given Codex\'s turn ending on its server overloaded, '
    'when it is read, '
    'then it failed on capacity.',
    () {
      final line = codexFailedEnd(
        DateTime.utc(2026, 11, 20, 17),
        'server_overloaded',
      );

      expect(failuresIn([codex.parse(line)]), [
        (InterruptionCause.capacity, null),
      ]);
    },
  );

  test(
    'Given Codex\'s turn ending on a connection that failed with no HTTP status, '
    'when it is read, '
    'then it failed on a lost connection.',
    () {
      final line = codexFailedEnd(DateTime.utc(2026, 11, 20, 17), {
        'http_connection_failed': {'http_status_code': null},
      });

      expect(failuresIn([codex.parse(line)]), [
        (InterruptionCause.connection, null),
      ]);
    },
  );

  test(
    'Given Codex\'s turn ending on its context window exceeded, '
    'when it is read, '
    'then it failed on no cause Ruddr resumes.',
    () {
      final line = codexFailedEnd(
        DateTime.utc(2026, 11, 20, 17),
        'context_window_exceeded',
      );

      expect(failuresIn([codex.parse(line)]), [(null, null)]);
    },
  );

  test(
    'Given Claude\'s record of a lost connection, the server\'s resume in it, '
    'when the resume\'s line is read, '
    'then it draws as Ruddr\'s information line, "Continue where you stopped.".',
    () {
      final resume = fixtureLines('claude/connection_lost.jsonl')[67];

      expect(
        [
          for (final item in itemsOf([claude.parse(resume)]))
            (item.kind, item.text),
        ],
        [(ChatItemKind.notice, 'Continue where you stopped.')],
      );
    },
  );

  test(
    'Given Codex\'s record of a lost connection, the server\'s resume in it, '
    'when the resume\'s line is read, '
    'then it draws as Ruddr\'s information line, "Continue where you stopped.".',
    () {
      final resume = fixtureLines('codex/connection_wait.jsonl')[24];

      expect(
        [
          for (final item in itemsOf([codex.parse(resume)]))
            (item.kind, item.text),
        ],
        [(ChatItemKind.notice, 'Continue where you stopped.')],
      );
    },
  );
}
