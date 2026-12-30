import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// An agent's turn ends where its transcript ends it (S896), as the chats' list
/// tells, however far before or behind it hc's words come: hc's rest may be the
/// word of the turn before. hc's rest alone ends one where no transcript tells
/// its turns, or where it leaves a turn with no end (S732). hc and the transcript
/// are told as the service tells them.
void main() {
  /// Asks [run] each of [moves], a second apart, and returns the names of those
  /// that ended a turn (mechanics only).
  List<String> endedAt(
    AgentRun run,
    List<(String, AgentMove Function())> moves,
  ) {
    final ended = <String>[];
    for (final (name, move) in moves) {
      final before = run.record;
      run
        ..pass(const Duration(seconds: 1))
        ..ask(move());
      if (run.record.endedTurnSince(before)) ended.add(name);
    }
    return ended;
  }

  // hc's words of "t1".
  AgentMove works() => const Reported('t1', AgentState.working);
  AgentMove rests() => const Reported('t1', AgentState.idle);

  group('Given a Claude at rest after a turn its transcript told whole,', () {
    late AgentRun run;

    /// Its transcript's lines that begin and end a turn, as [run]'s clock has
    /// them.
    AgentMove begins() => TurnBegan('t1', at: run.now);
    AgentMove ends() => TurnEnded('t1', at: run.now);

    setUp(() {
      run = AgentRun.restingOn('t1');
      endedAt(run, [
        ('hc works', works),
        ('begins', begins),
        ('ends', ends),
        ('hc rests', rests),
      ]);
    });

    test(
      'when its next turn begins and ends in its transcript, and hc then says it rests, '
      'then it ended at its transcript\'s end alone.',
      () {
        final ended = endedAt(run, [
          ('hc works', works),
          ('begins', begins),
          ('ends', ends),
          ('hc rests', rests),
        ]);

        expect(ended, ['ends']);
      },
    );

    test(
      'when hc says it works and rests again before its transcript tells that turn\'s start and end, '
      'then it ended at its transcript\'s end alone.',
      () {
        final ended = endedAt(run, [
          ('hc works', works),
          ('hc rests', rests),
          ('begins', begins),
          ('ends', ends),
        ]);

        expect(ended, ['ends']);
      },
    );

    test(
      'when turn A ends in its transcript and B, queued, begins there before hc says it rests from A, and B ends there before hc says it works on it, '
      'then a turn ended at A\'s end and at B\'s end.',
      () {
        final ended = endedAt(run, [
          ('hc works on A', works),
          ('A begins', begins),
          ('A ends', ends),
          ('B begins', begins),
          ('hc rests from A', rests),
          ('B ends', ends),
          ('hc works on B', works),
          ('hc rests from B', rests),
        ]);

        expect(ended, ['A ends', 'B ends']);
      },
    );

    test(
      'when its transcript tells turn A whole before hc says it works on A, and B begins there before hc rests from A, '
      'then a turn ended at A\'s end and at B\'s end.',
      () {
        final ended = endedAt(run, [
          ('A begins', begins),
          ('A ends', ends),
          ('hc works on A', works),
          ('B begins', begins),
          ('hc rests from A', rests),
          ('B ends', ends),
        ]);

        expect(ended, ['A ends', 'B ends']);
      },
    );

    test(
      'when a turn ends with a shell left running, hc saying "1 shell still running", and the shell then ends, hc saying it rests, '
      'then it ended at its transcript\'s end alone.',
      () {
        final ended = endedAt(run, [
          ('hc works', works),
          ('begins', begins),
          ('ends', ends),
          (
            'hc tells the shell',
            () => const Reported('t1', AgentState.working, shells: true),
          ),
          ('hc rests', rests),
        ]);

        expect(ended, ['ends']);
      },
    );

    test(
      'when it asks for your Allow? in its turn, '
      'then no turn ended.',
      () {
        final ended = endedAt(run, [
          ('hc works', works),
          ('begins', begins),
          (
            'hc tells the Allow?',
            () => const Reported('t1', AgentState.blocked, asks: true),
          ),
        ]);

        expect(ended, isEmpty);
      },
    );
  });

  test(
    'Given a Claude at rest whose transcript told no turn yet, '
    'when hc says it works, rests, and is done as you look, '
    'then a turn ended as hc said it rests.',
    () {
      final run = AgentRun.restingOn('t1');

      final ended = endedAt(run, [
        ('hc works', works),
        ('hc rests', rests),
        ('hc is done', () => const Reported('t1', AgentState.done)),
      ]);

      expect(ended, ['hc rests']);
    },
  );

  test(
    'Given a Codex whose `npm run dev` goes on, hc calling it at work all along, '
    'when two turns of its begin and end in its transcript, '
    'then a turn ended at each one\'s end.',
    () {
      final run = AgentRun.restingOn('t1', kind: AgentKind.codex)
        ..askAll([
          const Reported('t1', AgentState.working),
          AgentRun.leaves('t1', 'npm run dev'),
        ]);

      final ended = endedAt(run, [
        ('A begins', () => TurnBegan('t1', at: run.now)),
        ('A ends', () => TurnEnded('t1', at: run.now)),
        ('B begins', () => TurnBegan('t1', at: run.now)),
        ('B ends', () => TurnEnded('t1', at: run.now)),
      ]);

      expect(ended, ['A ends', 'B ends']);
    },
  );

  test(
    'Given an Antigravity in a turn you stopped, which its transcript leaves with no end, '
    'when hc says it rests, '
    'then that turn ended there.',
    () {
      final run = AgentRun.restingOn('t1', kind: AgentKind.antigravity);
      run.askAll([
        const Reported('t1', AgentState.working),
        TurnBegan('t1', at: run.now),
      ]);

      final ended = endedAt(run, [('hc rests', rests)]);

      expect(ended, ['hc rests']);
    },
  );
}
