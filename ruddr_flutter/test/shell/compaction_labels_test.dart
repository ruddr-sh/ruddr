import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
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
      'then it says Compacted to pause.', () {
    expect(compactionLabel(CompactionCause.pause), 'Compacted to pause');
  });

  test('Given a compaction you asked for, '
      'when its line says why, '
      'then it says Compacted by you.', () {
    expect(compactionLabel(CompactionCause.you), 'Compacted by you');
  });

  test('Given a compaction its coordinator asked for, '
      'when its line says why, '
      'then it says Compacted by the coordinator.', () {
    expect(
      compactionLabel(CompactionCause.agent),
      'Compacted by the coordinator',
    );
  });

  test('Given a compaction for unit S163, before it was handed, '
      'when its line says why, '
      'then it says Compacted for S163.', () {
    expect(
      compactionLabel(CompactionCause.unit, unit: 'S163'),
      'Compacted for S163',
    );
  });

  test('Given a compaction for a pick, before its commands, '
      'when its line says why, '
      'then it says Compacted for a pick.', () {
    expect(compactionLabel(CompactionCause.pick), 'Compacted for a pick');
  });

  test("Given a compaction for a Codex chat's role, "
      'when its line says why, '
      'then it says Compacted for its role.', () {
    expect(compactionLabel(CompactionCause.role), 'Compacted for its role');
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

  test(
    'Given a compaction its coordinator asked for at 15:20 with the focus "keep the plan", from 212,000 tokens to 31,200, and the clock at 16:00 that day, '
    'when its marker says it, '
    'then it reads 15:20 · Compacted by the coordinator · “keep the plan” · 212k → 31k.',
    () {
      final asked = Compaction(
        id: 'compaction-1',
        at: DateTime(2026, 11, 6, 15, 20),
        cause: CompactionCause.agent,
        focus: 'keep the plan',
        before: 212000,
        after: 31200,
      );

      final words = compactionWords(asked, DateTime(2026, 11, 6, 16));

      expect(
        words,
        '15:20 · Compacted by the coordinator · “keep the plan” · 212k → 31k',
      );
    },
  );

  test(
    'Given a compaction its coordinator asked for at 15:20 with a focus of two lines, 74 characters in all, and the clock at 16:00 that day, '
    'when its marker says it, '
    'then the focus reads on one line, cut with … at 60 characters.',
    () {
      final asked = Compaction(
        id: 'compaction-1',
        at: DateTime(2026, 11, 6, 15, 20),
        cause: CompactionCause.agent,
        focus:
            'Carry on from S190 phase five, the tests.\n'
            'Then the app half and its words.',
      );

      final words = compactionWords(asked, DateTime(2026, 11, 6, 16));

      expect(
        words,
        '15:20 · Compacted by the coordinator · '
        '“Carry on from S190 phase five, the tests. Then the app half…”',
      );
    },
  );

  test(
    'Given a compaction its coordinator asked for at 15:20 with no focus, and the clock at 16:00 that day, '
    'when its marker says it, '
    'then it reads 15:20 · Compacted by the coordinator, with no quotes.',
    () {
      final asked = Compaction(
        id: 'compaction-1',
        at: DateTime(2026, 11, 6, 15, 20),
        cause: CompactionCause.agent,
      );

      final words = compactionWords(asked, DateTime(2026, 11, 6, 16));

      expect(words, '15:20 · Compacted by the coordinator');
    },
  );

  test(
    'Given a compaction for a pick not seen within its limit, at 16:20, and the clock at 16:30 that day, '
    'when its marker says it, '
    'then it reads 16:20 · Compaction for a pick not seen.',
    () {
      final notSeen = Compaction(
        id: 'compaction-1',
        at: DateTime(2026, 11, 6, 16, 20),
        cause: CompactionCause.pick,
        seen: false,
      );

      final words = compactionWords(notSeen, DateTime(2026, 11, 6, 16, 30));

      expect(words, '16:20 · Compaction for a pick not seen');
    },
  );

  test(
    'Given a compaction its coordinator asked for with the focus "keep the plan", not seen within its limit, at 16:20, and the clock at 16:30 that day, '
    'when its marker says it, '
    'then it reads 16:20 · Compaction by the coordinator not seen, with no focus and no figures.',
    () {
      final notSeen = Compaction(
        id: 'compaction-1',
        at: DateTime(2026, 11, 6, 16, 20),
        cause: CompactionCause.agent,
        focus: 'keep the plan',
        seen: false,
        before: 212000,
      );

      final words = compactionWords(notSeen, DateTime(2026, 11, 6, 16, 30));

      expect(words, '16:20 · Compaction by the coordinator not seen');
    },
  );

  test(
    'Given a row with its idle rule on, which the server timed to compact at 16:19, and the clock at 15:30, '
    "when the idle rule's tip says it, "
    'then it compacts in 49 min.',
    () {
      final row = retryFixRow().copyWith(
        autoCompact: true,
        compactsAt: DateTime.utc(2026, 11, 6, 16, 19),
      );

      final tip = ruleTip(chatOf(row), DateTime.utc(2026, 11, 6, 15, 30));

      expect(tip, 'Idle rule: over 150k and idle 50 min. Compacts in 49 min.');
    },
  );

  test(
    'Given a row with its idle rule on, which the server timed to compact at 16:19, and the clock at 16:18:30, '
    "when the idle rule's tip says it, "
    'then it compacts in 1 min, rounded up.',
    () {
      final row = retryFixRow().copyWith(
        autoCompact: true,
        compactsAt: DateTime.utc(2026, 11, 6, 16, 19),
      );

      final tip = ruleTip(chatOf(row), DateTime.utc(2026, 11, 6, 16, 18, 30));

      expect(tip, 'Idle rule: over 150k and idle 50 min. Compacts in 1 min.');
    },
  );

  test(
    'Given a row with its idle rule on, which the server timed to compact at 15:29, and the clock at 15:30, '
    "when the idle rule's tip says it, "
    'then it is not due, as the rule dropped it.',
    () {
      final row = retryFixRow().copyWith(
        autoCompact: true,
        compactsAt: DateTime.utc(2026, 11, 6, 15, 29),
      );

      final tip = ruleTip(chatOf(row), DateTime.utc(2026, 11, 6, 15, 30));

      expect(tip, 'Idle rule: over 150k and idle 50 min. Not due.');
    },
  );

  test(
    'Given a row with its idle rule on, which the server timed no compaction for, and the clock at 15:30, '
    "when the idle rule's tip says it, "
    'then it is not due.',
    () {
      final row = retryFixRow().copyWith(autoCompact: true);

      final tip = ruleTip(chatOf(row), DateTime.utc(2026, 11, 6, 15, 30));

      expect(tip, 'Idle rule: over 150k and idle 50 min. Not due.');
    },
  );

  test(
    'Given a row with its idle rule off, which the server still timed to compact at 16:19, and the clock at 15:30, '
    "when the idle rule's tip says it, "
    'then it says the rule alone.',
    () {
      final row = retryFixRow().copyWith(
        autoCompact: false,
        compactsAt: DateTime.utc(2026, 11, 6, 16, 19),
      );

      final tip = ruleTip(chatOf(row), DateTime.utc(2026, 11, 6, 15, 30));

      expect(tip, 'Idle rule: over 150k and idle 50 min.');
    },
  );

  test("Given Claude's row warm until 14:43, and the clock at 14:31, "
      "when the Overview's row says its cache, "
      'then it reads warm 12 min, with no compaction.', () {
    final row = retryFixRow().copyWith(
      cacheWarmUntil: DateTime.utc(2026, 11, 6, 14, 43),
    );

    final cache = overviewCacheLabel(
      chatOf(row),
      FakeAgents.claude,
      DateTime.utc(2026, 11, 6, 14, 31),
    );

    expect(cache, (cache: 'warm 12 min', compacts: null));
  });

  test(
    "Given Claude's row warm until 14:43, which the server timed to compact at 14:33, and the clock at 14:31, "
    "when the Overview's row says its cache, "
    'then it reads warm 12 min, compacts in 2.',
    () {
      final row = retryFixRow().copyWith(
        cacheWarmUntil: DateTime.utc(2026, 11, 6, 14, 43),
        autoCompact: true,
        compactsAt: DateTime.utc(2026, 11, 6, 14, 33),
      );

      final cache = overviewCacheLabel(
        chatOf(row),
        FakeAgents.claude,
        DateTime.utc(2026, 11, 6, 14, 31),
      );

      expect(cache, (cache: 'warm 12 min', compacts: 'compacts in 2'));
    },
  );

  test("Given Claude's row warm until 13:10, and the clock at 14:31 that day, "
      "when the Overview's row says its cache, "
      'then it reads cold since 13:10.', () {
    final row = retryFixRow().copyWith(
      cacheWarmUntil: DateTime(2026, 11, 6, 13, 10),
    );

    final cache = overviewCacheLabel(
      chatOf(row),
      FakeAgents.claude,
      DateTime(2026, 11, 6, 14, 31),
    );

    expect(cache, (cache: 'cold since 13:10', compacts: null));
  });

  test("Given Claude's row before its first turn ended, with no cache yet, "
      "when the Overview's row says its cache, "
      'then it reads cold.', () {
    final cache = overviewCacheLabel(
      chatOf(retryFixRow()),
      FakeAgents.claude,
      DateTime.utc(2026, 11, 6, 14, 31),
    );

    expect(cache, (cache: 'cold', compacts: null));
  });

  test("Given Codex's row, whose cache Codex doesn't tell, "
      "when the Overview's row says its cache, "
      'then it reads unknown.', () {
    final row = retryFixRow(kind: wire.AgentKind.codex);

    final cache = overviewCacheLabel(
      chatOf(row),
      FakeAgents.codex,
      DateTime.utc(2026, 11, 6, 14, 31),
    );

    expect(cache, (cache: 'unknown', compacts: null));
  });
}
