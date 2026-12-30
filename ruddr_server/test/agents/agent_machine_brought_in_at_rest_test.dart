import 'dart:convert';

import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart' show ComingIn;
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// A session that ran nowhere comes in at rest (S944; agents.md, *Bring in*):
/// no agent is started for it, and what starts it is what starts any agent at
/// rest (S783). The chats' own cases are bring_in_at_rest_test's.
void main() {
  /// Every launch [run] asked of hc, in order (mechanics only).
  List<LaunchKind> launchesOf(AgentRun run) => [
    for (final effect in run.effects)
      if (effect is Launch) effect.kind,
  ];

  group('Given a session that ran nowhere, brought in,', () {
    late AgentRun run;

    setUp(() => run = AgentRun.cameAtRest());

    test('when nothing comes for it, '
        'then it\'s at rest with a session to go on, nothing launched.', () {
      expect(
        (run.record.asleep, run.record.hasSession, launchesOf(run).length),
        (true, true, 0),
      );
    });

    test('when its record is stored and read again, '
        'then it\'s at rest with a session to go on.', () {
      final read = AgentRecord.fromJson(
        (jsonDecode(jsonEncode(run.record.toJson())) as Map).cast(),
      );

      expect((read.asleep, read.hasSession), (true, true));
    });

    test('when your message comes, '
        'then its session is resumed for it.', () {
      run.ask(const YourMessage());

      expect(
        (launchesOf(run).single, run.record.launches.last.session),
        (LaunchKind.resume, true),
      );
    });

    test('when another agent\'s message comes, '
        'then its session is resumed for it.', () {
      run.ask(const TheirMessage());

      expect(
        (launchesOf(run).single, run.record.launches.last.session),
        (LaunchKind.resume, true),
      );
    });

    test('when you pause it and resume it, '
        'then its session is resumed.', () {
      run
        ..ask(const Pause())
        ..ask(const Resume());

      expect(
        (launchesOf(run).single, run.record.launches.last.session),
        (LaunchKind.resume, true),
      );
    });

    test('when your message comes and its terminal is up, no word of it yet, '
        'then it still loads its session (S693).', () {
      run.ask(const YourMessage());
      run.ask(Launched(run.attempt, 't1'));

      expect(run.record.liveTerminal?.loading, isTrue);
    });

    test('when your message comes and its agent ends as it loads the session, '
        'then it couldn\'t come back, its session kept.', () {
      run.ask(const YourMessage());
      run
        ..ask(Launched(run.attempt, 't1'))
        ..ask(const ProcessEnded('t1', exitCode: 1));

      expect(
        (run.record.endedComingBack, run.record.hasSession),
        (true, true),
      );
    });
  });

  group(
    'Given a session brought in from where it runs, held back by nothing more than its turn to load,',
    () {
      late AgentRun run;

      setUp(
        () =>
            run = AgentRun.broughtIn(ComingIn.stopping)
              ..ask(const ComingInStep(1, ComingIn.loading, inLine: true)),
      );

      test('when you pull Pause all, '
          'then it\'s paused there, nothing of it to stop.', () {
        run.ask(const Pause(why: PauseCause.pauseAll));

        expect(
          (run.record.heldByAll, run.record.openPause, run.record.comingPaused),
          (true, null, true),
        );
      });

      test('when its turn comes and you pull Pause all, '
          'then it\'s stopped once it\'s up.', () {
        run
          ..ask(const ComingInStep(1, ComingIn.loading))
          ..ask(const Pause(why: PauseCause.pauseAll));

        expect(
          (run.record.heldByAll, run.record.openPause?.onItsWay),
          (false, true),
        );
      });
    },
  );
}
