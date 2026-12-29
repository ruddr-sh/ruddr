import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// Pause all pulled again while Resume all brings its agents back (S776;
/// SPEC §21): what brings one back carries the pull it answers, and one a
/// later pull has overtaken brings back nobody, whenever its turn comes.
void main() {
  /// How many launches [run] asked of hc (mechanics only).
  int launchesOf(AgentRun run) => run.effects.whereType<Launch>().length;

  group(
    'Given an agent the first Pause all paused with `sleep 300` left running,',
    () {
      late AgentRun run;
      late int launched;

      setUp(() {
        run = AgentRun.pausedFrom(
          't1',
          why: PauseCause.pauseAll,
          leftRunning: 'sleep 300',
        )..pull = 1;
        launched = launchesOf(run);
      });

      test(
        'when Resume all lets it go, Pause all is pulled again, and that Resume all then brings it back, '
        'then it stays paused by Pause all, nothing launched.',
        () {
          run
            ..ask(const LetGo(pull: 1))
            ..pull = 2
            ..ask(const Pause(why: PauseCause.pauseAll))
            ..ask(const Resume(why: ResumeCause.all, pull: 1));

          expect(
            (
              run.record.stand,
              run.record.heldByAll,
              launchesOf(run) - launched,
            ),
            (const Paused(PauseCause.pauseAll), true, 0),
          );
        },
      );

      test(
        'when Pause all is pulled again before the first\'s Resume all lets it go, '
        'then Pause all holds it still.',
        () {
          run
            ..pull = 2
            ..ask(const LetGo(pull: 1));

          expect(run.record.heldByAll, isTrue);
        },
      );

      test(
        'when Pause all is pulled again, and its own Resume all brings it back, '
        'then it launches.',
        () {
          run
            ..pull = 2
            ..ask(const LetGo(pull: 2))
            ..ask(const Resume(why: ResumeCause.all, pull: 2));

          expect(launchesOf(run) - launched, 1);
        },
      );

      test(
        'when Pause all is pulled again, and you resume its chat alone, '
        'then it launches.',
        () {
          run
            ..pull = 2
            ..ask(const Resume());

          expect(launchesOf(run) - launched, 1);
        },
      );
    },
  );

  group('Given an agent you archived at rest, its terminal ended,', () {
    late AgentRun run;
    late int launched;

    setUp(() {
      run = AgentRun.restingOn('t1')
        ..ask(const Archive())
        ..ask(const ProcessEnded('t1'));
      launched = launchesOf(run);
    });

    test(
      'when you reopen it, and Pause all is pulled before its turn comes, '
      'then it\'s out of the archive, held by Pause all, nothing launched.',
      () {
        run
          ..pull = 1
          ..allPaused = true
          ..ask(const Reopen());

        expect(
          (run.record.archived, run.record.stand, launchesOf(run) - launched),
          (false, const Paused(PauseCause.pauseAll), 0),
        );
      },
    );

    test(
      'when you reopen it, and Pause all is pulled and lifted before its turn comes, '
      'then it launches.',
      () {
        run
          ..pull = 1
          ..ask(const Reopen());

        expect(launchesOf(run) - launched, 1);
      },
    );

    test(
      'when Pause all stands, and you reopen it, '
      'then it launches, as your word on it.',
      () {
        run
          ..pull = 1
          ..allPaused = true
          ..ask(const Reopen(pull: 1));

        expect(launchesOf(run) - launched, 1);
      },
    );
  });

  test(
    'Given an agent you archived at rest, its terminal still ending, '
    'when you reopen it, Pause all is pulled before its turn comes, and its terminal ends, '
    'then it\'s out of the archive, held by Pause all.',
    () {
      final run = AgentRun.restingOn('t1')..ask(const Archive());

      run
        ..pull = 1
        ..allPaused = true
        ..ask(const Reopen())
        ..ask(const ProcessEnded('t1'));

      expect(
        (run.record.archived, run.record.stand),
        (false, const Paused(PauseCause.pauseAll)),
      );
    },
  );

  group('Given an agent you had paused,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.pausedFrom('t1', why: PauseCause.you);
    });

    test(
      'when Pause all is pulled, '
      'then it stays paused as yours.',
      () {
        run
          ..pull = 1
          ..ask(const Pause(why: PauseCause.pauseAll));

        expect(run.record.stand, const Paused(PauseCause.you));
      },
    );

    test(
      'when you resume its chat, and Pause all is pulled in the same moment, '
      'then it is pausing for Pause all.',
      () {
        run
          ..ask(const Resume())
          ..pull = 1
          ..ask(const Pause(why: PauseCause.pauseAll));

        expect(run.record.stand, isA<Pausing>());
        expect(run.record.openPause?.cause, PauseCause.pauseAll);
      },
    );
  });
}
