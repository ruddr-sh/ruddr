import 'dart:convert';

import 'package:ruddr_server/src/grok/grok_mirror.dart';
import 'package:test/test.dart';

/// Grok's goal paused, resumed or met (S531; S530's probe): Grok writes no
/// line of any in its turns, so its mirror writes the step as the reader
/// gives its store's goal again with another status, the same goal: a
/// pause by Grok itself once three goal turns in a row called nothing,
/// else by you; a resume by you; met by its agent, with its time active
/// and its tokens. Each a line of its own, at the time it's written. The
/// goals are made up.
void main() {
  const mirror = GrokMirror();
  final at = DateTime.utc(2026, 12, 19, 15, 30);

  /// The reader's `goal` line of goal [goalId], "Make the importer's tests
  /// pass", holding [status] after [idleRounds] rounds with no call, its
  /// time active [activeMs] and [tokens] (mechanics only).
  Map<String, Object?> goal(
    String status, {
    String goalId = 'g-1',
    int idleRounds = 0,
    int activeMs = 40000,
    int tokens = 900,
  }) => {
    'type': 'goal',
    'id': 'goal',
    'goalId': goalId,
    'objective': 'Make the importer\'s tests pass',
    'status': status,
    'idleRounds': idleRounds,
    'activeMs': activeMs,
    'continuations': 2,
    'tokens': tokens,
  };

  test(
    'Given Grok\'s goal g-1 written active, '
    'when it\'s given again paused after one round with no call, at 15:30, '
    'then its mirror writes its pause, by you, at 15:30.',
    () {
      final steps = mirror.stepsOver(
        jsonEncode(goal('active')),
        goal('paused', idleRounds: 1),
        at,
      );

      expect(steps, [
        {
          'type': 'goalStep',
          'id': 'goal:g-1:${at.millisecondsSinceEpoch}',
          'at': '2026-12-19T15:30:00.000Z',
          'step': 'paused',
          'by': 'you',
        },
      ]);
    },
  );

  test(
    'Given Grok\'s goal g-1 written active, '
    'when it\'s given again paused after three rounds with no call, '
    'then its mirror writes its pause by Grok itself.',
    () {
      final steps = mirror.stepsOver(
        jsonEncode(goal('active')),
        goal('paused', idleRounds: 3),
        at,
      );

      expect([for (final step in steps) step['by']], ['program']);
    },
  );

  test(
    'Given Grok\'s goal g-1 written paused, '
    'when it\'s given again active, '
    'then its mirror writes its resume, by you.',
    () {
      final steps = mirror.stepsOver(
        jsonEncode(goal('paused', idleRounds: 1)),
        goal('active'),
        at,
      );

      expect(
        [
          for (final step in steps) (step['step'], step['by']),
        ],
        [('resumed', 'you')],
      );
    },
  );

  test(
    'Given Grok\'s goal g-1 written active, '
    'when it\'s given again complete, 65,000 ms active and 1,800 tokens, at 15:30, '
    'then its mirror writes it met, by its agent, at 15:30, with that time and those tokens.',
    () {
      final steps = mirror.stepsOver(
        jsonEncode(goal('active')),
        goal('complete', activeMs: 65000, tokens: 1800),
        at,
      );

      expect(steps, [
        {
          'type': 'goalStep',
          'id': 'goal:g-1:${at.millisecondsSinceEpoch}',
          'at': '2026-12-19T15:30:00.000Z',
          'step': 'met',
          'by': 'agent',
          'activeMs': 65000,
          'tokens': 1800,
        },
      ]);
    },
  );

  test(
    'Given Grok\'s goal g-1 written active, '
    'when it\'s given again active with more tokens, '
    'then its mirror writes no step.',
    () {
      final steps = mirror.stepsOver(
        jsonEncode(goal('active')),
        goal('active', tokens: 1800),
        at,
      );

      expect(steps, isEmpty);
    },
  );

  test(
    'Given Grok\'s goal g-1 written active, '
    'when another goal, g-2, is given paused in its place, '
    'then its mirror writes no step: g-2 was never active here.',
    () {
      final steps = mirror.stepsOver(
        jsonEncode(goal('active')),
        goal('paused', goalId: 'g-2'),
        at,
      );

      expect(steps, isEmpty);
    },
  );
}
