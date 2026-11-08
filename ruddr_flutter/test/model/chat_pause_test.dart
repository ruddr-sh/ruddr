import 'package:flutter_test/flutter_test.dart';

import '../support/fixtures.dart';

void main() {
  test(
    "Given Search's coordinator at its terminal, t8, "
    'when it is copied as its agent pauses, with no terminal and paused at 15:10, '
    'then the copy has neither terminal nor agent, and is paused since 15:10.',
    () {
      final paused = TeamState.search.copyWith(
        agentId: null,
        pausedAt: DateTime(2026, 11, 6, 15, 10),
      );

      expect(
        (paused.agentId, paused.paused, paused.pausedAt),
        (null, true, DateTime(2026, 11, 6, 15, 10)),
      );
    },
  );

  test('Given Search paused since 15:10, '
      'when it is copied as its agent resumes, at t8 again and no longer paused, '
      'then the copy is at t8 and not paused.', () {
    final paused = TeamState.search.copyWith(
      agentId: null,
      pausedAt: DateTime(2026, 11, 6, 15, 10),
    );

    final resumed = paused.copyWith(agentId: 't8', pausedAt: null);

    expect((resumed.agentId, resumed.paused), ('t8', false));
  });

  test('Given Search paused since 15:10, '
      'when it is copied with only its name changed, '
      'then the copy keeps its pause and its lack of a terminal.', () {
    final paused = TeamState.search.copyWith(
      agentId: null,
      pausedAt: DateTime(2026, 11, 6, 15, 10),
    );

    final renamed = paused.copyWith(name: 'Search: empty state');

    expect(
      (renamed.agentId, renamed.pausedAt),
      (null, DateTime(2026, 11, 6, 15, 10)),
    );
  });

  test('Given Search at its terminal, t8, '
      'when it is copied with only its name changed, '
      'then the copy keeps its terminal.', () {
    final renamed = TeamState.search.copyWith(name: 'Search: empty state');

    expect(renamed.agentId, 't8');
  });

  test('Given Search at its terminal, t8, '
      'when it is copied as its agent starts pausing, '
      'then the copy is pausing, and not yet paused.', () {
    final pausing = TeamState.search.copyWith(pausing: true);

    expect((pausing.pausing, pausing.paused), (true, false));
  });

  test('Given Search paused since 15:10, '
      'when it is copied as its agent starts resuming, '
      'then the copy is resuming, and still paused.', () {
    final paused = TeamState.search.copyWith(
      agentId: null,
      pausedAt: DateTime(2026, 11, 6, 15, 10),
    );

    final resuming = paused.copyWith(resuming: true);

    expect((resuming.resuming, resuming.paused), (true, true));
  });

  test('Given Search paused since 15:10 and resuming, '
      'when it is copied with only its name changed, '
      'then the copy is still resuming.', () {
    final resuming = TeamState.search.copyWith(
      agentId: null,
      pausedAt: DateTime(2026, 11, 6, 15, 10),
      resuming: true,
    );

    final renamed = resuming.copyWith(name: 'Search: empty state');

    expect(renamed.resuming, isTrue);
  });
}
