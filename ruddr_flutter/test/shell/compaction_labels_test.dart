import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/context_donut.dart';

import '../support/wire_fixtures.dart';

/// A compaction from [before] tokens to [after], each null when unknown.
Compaction compaction({CompactionCause? cause, int? before, int? after}) =>
    Compaction(
      id: 'compaction-1',
      at: DateTime(2026, 11, 6, 15, 20),
      cause: cause,
      before: before,
      after: after,
    );

void main() {
  test('Given a context of 149,999 tokens, '
      'when the donut says it, '
      'then it reads 149k, rounded down until the tick.', () {
    expect(tokensLabel(149999), '149k');
  });

  test('Given a context of 800 tokens, '
      'when the donut says it, '
      'then it reads 800, under a thousand.', () {
    expect(tokensLabel(800), '800');
  });

  test('Given a compaction the idle rule ran, '
      'when its line says why, '
      'then it says Compacted after 50 min idle.', () {
    expect(
      compactionLabel(CompactionCause.idle),
      'Compacted after 50 min idle',
    );
  });

  test('Given a compaction Pause all ran, '
      'when its line says why, '
      'then it says Compacted as it paused.', () {
    expect(compactionLabel(CompactionCause.pause), 'Compacted as it paused');
  });

  test('Given a compaction you asked for, '
      'when its line says why, '
      'then it says Compacted by you.', () {
    expect(compactionLabel(CompactionCause.you), 'Compacted by you');
  });

  test("Given a compaction of the agent's own, at its full window, "
      'when its line says why, '
      'then it says Compacted as the window filled.', () {
    expect(
      compactionLabel(CompactionCause.fullWindow),
      'Compacted as the window filled',
    );
  });

  test('Given a compaction whose cause is unknown, '
      'when its line says why, '
      'then it says Compacted alone.', () {
    expect(compactionLabel(null), 'Compacted');
  });

  test('Given a compaction from 212,000 tokens to 31,200, '
      'when its line gives the context it freed, '
      'then it reads 212k → 31k.', () {
    expect(
      compactionFigures(compaction(before: 212000, after: 31200)),
      '212k → 31k',
    );
  });

  test("Given Codex's compaction from 212,000 tokens, with none known after, "
      'when its line gives the context it freed, '
      'then it reads from 212k.', () {
    expect(compactionFigures(compaction(before: 212000)), 'from 212k');
  });

  test('Given a compaction with no context known before or after, '
      'when its line gives the context it freed, '
      'then it gives none.', () {
    expect(compactionFigures(compaction()), isNull);
  });

  test(
    'Given a compaction the idle rule ran at 15:20 from 212,000 tokens to 31,200, and the clock at 16:00 that day, '
    'when its marker says it, '
    'then it reads 15:20 · Compacted after 50 min idle · 212k → 31k.',
    () {
      final idle = Compaction(
        id: 'compaction-1',
        at: DateTime(2026, 11, 6, 15, 20),
        cause: CompactionCause.idle,
        before: 212000,
        after: 31200,
      );

      final words = compactionWords(idle, DateTime(2026, 11, 6, 16));

      expect(words, '15:20 · Compacted after 50 min idle · 212k → 31k');
    },
  );

  test(
    'Given a compaction of unknown cause the day before the clock, from 212,000 tokens to 31,200, '
    'when its marker says it, '
    'then it reads Yesterday · Compacted · 212k → 31k.',
    () {
      final unknown = Compaction(
        id: 'compaction-1',
        at: DateTime(2026, 11, 5, 15, 20),
        before: 212000,
        after: 31200,
      );

      final words = compactionWords(unknown, DateTime(2026, 11, 6, 16));

      expect(words, 'Yesterday · Compacted · 212k → 31k');
    },
  );

  test(
    'Given a compaction you asked for at 15:20, with no context known before or after, and the clock at 16:00 that day, '
    'when its marker says it, '
    'then it reads 15:20 · Compacted by you, with nothing after.',
    () {
      final yours = Compaction(
        id: 'compaction-1',
        at: DateTime(2026, 11, 6, 15, 20),
        cause: CompactionCause.you,
      );

      final words = compactionWords(yours, DateTime(2026, 11, 6, 16));

      expect(words, '15:20 · Compacted by you');
    },
  );

  group(
    'Given a row at 212k of a 600k window, its idle rule on, its last turn ended at 15:29, and the clock at 15:30,',
    () {
      final ended = DateTime.utc(2026, 11, 6, 15, 29);
      final now = DateTime.utc(2026, 11, 6, 15, 30);

      test("with its live Claude agent at rest, as hc's word idle says, "
          "when the idle rule's tip says it, "
          'then it compacts in 49 min.', () {
        final row = retryFixRow(status: statusOf(wire.AgentState.idle))
            .copyWith(
              contextTokens: 212000,
              contextWindow: 600000,
              lastTurnEndedAt: ended,
              autoCompact: true,
            );

        final tip = ruleTip(chatOf(row), now, waiting: false);

        expect(
          tip,
          'Idle rule: over 150k and idle 50 min. Compacts in 49 min.',
        );
      });

      test(
        "with its live Claude agent at rest, as hc's word idle says, and your message waiting in its queue, "
        "when the idle rule's tip says it, "
        'then it is not due.',
        () {
          final row = retryFixRow(status: statusOf(wire.AgentState.idle))
              .copyWith(
                contextTokens: 212000,
                contextWindow: 600000,
                lastTurnEndedAt: ended,
                autoCompact: true,
              );

          final tip = ruleTip(chatOf(row), now, waiting: true);

          expect(tip, 'Idle rule: over 150k and idle 50 min. Not due.');
        },
      );

      test("with its live Codex agent done, as hc's word done says, "
          "when the idle rule's tip says it, "
          'then it compacts in 49 min.', () {
        final row =
            retryFixRow(
              kind: wire.AgentKind.codex,
              status: statusOf(wire.AgentState.done),
            ).copyWith(
              contextTokens: 212000,
              contextWindow: 600000,
              lastTurnEndedAt: ended,
              autoCompact: true,
            );

        final tip = ruleTip(chatOf(row), now, waiting: false);

        expect(
          tip,
          'Idle rule: over 150k and idle 50 min. Compacts in 49 min.',
        );
      });

      test('with its Claude agent blocked on its Allow?, '
          "when the idle rule's tip says it, "
          'then it is not due.', () {
        final row =
            retryFixRow(
              status: statusOf(
                wire.AgentState.blocked,
                blockKind: 'permission',
              ),
              approvals: [pushRequest()],
            ).copyWith(
              contextTokens: 212000,
              contextWindow: 600000,
              lastTurnEndedAt: ended,
              autoCompact: true,
            );

        final tip = ruleTip(chatOf(row), now, waiting: false);

        expect(tip, 'Idle rule: over 150k and idle 50 min. Not due.');
      });

      test(
        "with its Claude agent at rest by hc's word, an Allow? waiting on you, "
        "when the idle rule's tip says it, "
        'then it is not due.',
        () {
          final row =
              retryFixRow(
                status: statusOf(wire.AgentState.idle),
                approvals: [pushRequest()],
              ).copyWith(
                contextTokens: 212000,
                contextWindow: 600000,
                lastTurnEndedAt: ended,
                autoCompact: true,
              );

          final tip = ruleTip(chatOf(row), now, waiting: false);

          expect(tip, 'Idle rule: over 150k and idle 50 min. Not due.');
        },
      );

      test('with its agent gone from its terminal, '
          "when the idle rule's tip says it, "
          'then it is not due.', () {
        final row = retryFixRow().copyWith(
          agentId: null,
          status: null,
          contextTokens: 212000,
          contextWindow: 600000,
          lastTurnEndedAt: ended,
          autoCompact: true,
        );

        final tip = ruleTip(chatOf(row), now, waiting: false);

        expect(tip, 'Idle rule: over 150k and idle 50 min. Not due.');
      });

      test('with its Claude agent exited, its last word idle, '
          "when the idle rule's tip says it, "
          'then it is not due.', () {
        final row =
            retryFixRow(
              status: statusOf(wire.AgentState.idle),
              stopped: wire.AgentStop.exited,
            ).copyWith(
              contextTokens: 212000,
              contextWindow: 600000,
              lastTurnEndedAt: ended,
              autoCompact: true,
            );

        final tip = ruleTip(chatOf(row), now, waiting: false);

        expect(tip, 'Idle rule: over 150k and idle 50 min. Not due.');
      });
    },
  );
}
