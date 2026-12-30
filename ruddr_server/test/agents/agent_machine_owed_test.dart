import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';
import 'support/paused_runs.dart';

/// What Ruddr has for an agent at rest (S782; startup.md, *The agents after a
/// restart*), as its record keeps it: a launch behind, its tab's latest, what
/// its role leaves out, its role's fresh start and a newer version wait for
/// work, and none ends its terminal before it. The first work that comes
/// brings them all in one launch, and goes in once its agent is back.
void main() {
  group('Given a Claude at rest on "t1", its launch behind,', () {
    late AgentRun run;
    late int mark;

    setUp(() {
      run = AgentRun.restingOn('t1');
      mark = run.effects.length;
      run.ask(const Owes(OwedLaunch.behind));
    });

    test(
      'when nothing comes for it, '
      'then it rests on, "t1" running.',
      () {
        expect(
          [run.phase, run.record.stand, run.effects.sublist(mark)],
          [AgentPhase.resting, const Running(), isEmpty],
        );
      },
    );

    test(
      'when your message comes, its new terminal "t2" launched and idle, '
      'then "t1" ends first, and the message goes into "t2" once.',
      () {
        run.ask(const YourMessage());
        final ended = run.effects.sublist(mark);
        run.ask(const ProcessEnded('t1'));
        run.askAll([
          Launched(run.attempt, 't2'),
          const Reported('t2', AgentState.idle),
        ]);

        expect(
          [
            ended.whereType<EndTerminal>().toList(),
            [
              for (final it in run.effects.sublist(mark).whereType<TypeIn>())
                (it.terminal, it.what),
            ],
          ],
          [
            [const EndTerminal('t1')],
            [('t2', Typing.held)],
          ],
        );
      },
    );

    test(
      'when another agent\'s message comes, '
      'then "t1" ends first, the message held.',
      () {
        run.ask(const TheirMessage());

        expect(
          [
            run.effects.sublist(mark).whereType<EndTerminal>().toList(),
            run.record.held,
          ],
          [
            [const EndTerminal('t1')],
            1,
          ],
        );
      },
    );

    test(
      'when a line of a unit\'s, a wake\'s or a routine\'s comes, which waits with whom it\'s of, '
      'then "t1" ends first, for that work.',
      () {
        run.ask(const WorkCame());

        expect(
          [
            run.effects.sublist(mark).whereType<EndTerminal>().toList(),
            run.record.cause.why,
          ],
          [
            [const EndTerminal('t1')],
            'its launch is behind',
          ],
        );
      },
    );

    test(
      'when you send it `/compact`, which begins no work, '
      'then it goes in as it stands, never as one that waited, its launch owed still.',
      () {
        run.ask(const YourMessage(asItStands: true));

        expect(
          [
            run.effects.sublist(mark).whereType<EndTerminal>().length,
            for (final it in run.effects.sublist(mark).whereType<TypeIn>())
              it.what,
            run.record.owesLaunch,
          ],
          [0, Typing.message, true],
        );
      },
    );

    test(
      'when its launch is the latest again before anything comes, and your message comes, '
      'then the message goes in as it runs.',
      () {
        run.askAll([const Owes(null), const YourMessage()]);

        expect(
          [
            run.effects.sublist(mark).whereType<EndTerminal>().length,
            run.effects.sublist(mark).whereType<TypeIn>().length,
          ],
          [0, 1],
        );
      },
    );

    test(
      'when a restart keeps "t1", its tasks read again, and your message comes, '
      'then "t1" ends first, its launch owed through the restart.',
      () {
        run.restart([
          HcTerminal(
            't1',
            attempt: 1,
            createdAt: machineEpoch,
            status: AgentState.idle,
          ),
        ]);
        run.ask(const BackgroundRead('t1', running: {}));
        final started = run.effects.length;
        run.ask(const YourMessage());

        expect(run.effects.sublist(started).whereType<EndTerminal>().toList(), [
          const EndTerminal('t1'),
        ]);
      },
    );

    test(
      'when you pause it, and your message wakes it, '
      'then it resumes once, owed nothing more: that launch is the latest.',
      () {
        run.ask(const Pause());
        run.askAll([
          PauseCompacts(run.attempt, compacts: false),
          const ProcessEnded('t1'),
        ]);
        run.ask(const YourMessage());

        expect(
          [
            run.effects.sublist(mark).whereType<Launch>().length,
            run.record.owesLaunch,
          ],
          [1, false],
        );
      },
    );

    test(
      'when you pick a subscription for it, and "t1" ends, '
      'then it relaunches at once, as you asked, that launch the latest too.',
      () {
        run.askAll([
          const Relaunch(RelaunchCause.subscription),
          const ProcessEnded('t1'),
        ]);

        expect(
          [
            run.effects.sublist(mark).whereType<EndTerminal>().toList(),
            run.record.owesLaunch,
          ],
          [
            [const EndTerminal('t1')],
            false,
          ],
        );
      },
    );
  });

  test(
    'Given a Claude at rest on "t1", its launch behind, its tab\'s latest moved and a newer version found, '
    'when your message comes and "t1" ends, '
    'then one launch takes them all.',
    () {
      final run = AgentRun.restingOn('t1')
        ..askAll([
          const VersionRead('t1', '2.1.300'),
          const Owes(OwedLaunch.behind),
          const Owes(OwedLaunch.latest),
          MoveTo('2.1.330', foundAt: machineEpoch),
        ]);
      final mark = run.effects.length;

      run.askAll([const YourMessage(), const ProcessEnded('t1')]);

      expect(
        [
          run.effects.sublist(mark).whereType<Launch>().length,
          run.record.owesLaunch,
          run.record.openVersionMove?.phase,
        ],
        [1, false, VersionPhase.launched],
      );
    },
  );

  test(
    'Given a Codex at rest on "t1", owed a fresh start by its role, '
    'when your message comes and "t1" ends, '
    'then its new session launches, never the one it had.',
    () {
      final run = AgentRun.restingOn('t1', kind: AgentKind.codex)
        ..ask(const Owes(OwedLaunch.fresh));
      final mark = run.effects.length;

      run.askAll([const YourMessage(), const ProcessEnded('t1')]);

      expect(
        [
          for (final it in run.effects.sublist(mark).whereType<Launch>())
            it.kind,
        ],
        [LaunchKind.fresh],
      );
    },
  );

  group(
    'Given a Codex at rest on "t1", owed a fresh start by its role, your message come for it and "t1" ended,',
    () {
      late AgentRun run;
      late int mark;

      setUp(() {
        run = AgentRun.restingOn('t1', kind: AgentKind.codex)
          ..askAll([
            const Owes(OwedLaunch.fresh),
            const YourMessage(),
            const ProcessEnded('t1'),
          ]);
        mark = run.effects.length;
      });

      test(
        'when "t2" launches and reports idle, '
        'then its fresh start is owed no more.',
        () {
          run.askAll([
            Launched(run.attempt, 't2'),
            const Reported('t2', AgentState.idle),
          ]);

          expect(run.record.owesLaunch, isFalse);
        },
      );

      test(
        'when Ruddr can\'t run that launch, and you resume it, '
        'then it starts fresh still.',
        () {
          run.ask(LaunchNotRun(run.attempt, 'its rules could not be written'));
          run.ask(const Resume());

          expect(
            [
              for (final it in run.effects.sublist(mark).whereType<Launch>())
                it.kind,
            ],
            [LaunchKind.fresh],
          );
        },
      );
    },
  );

  test(
    'Given a Codex at rest on "t1", version 0.178.0, owed a fresh start by its role, 0.179.0 found, your message come for it and "t2" launched on 0.179.0, '
    'when 0.180.0 is found, '
    'then it moves to that next.',
    () {
      final run = AgentRun.restingOn('t1', kind: AgentKind.codex)
        ..askAll([
          const VersionRead('t1', '0.178.0'),
          const Owes(OwedLaunch.fresh),
          MoveTo('0.179.0', foundAt: machineEpoch),
          const YourMessage(),
          const ProcessEnded('t1'),
        ]);
      run.askAll([
        Launched(run.attempt, 't2'),
        const Reported('t2', AgentState.idle),
        const VersionRead('t2', '0.179.0'),
      ]);

      run.ask(MoveTo('0.180.0', foundAt: machineEpoch));

      expect(run.record.movingTo, '0.180.0');
    },
  );

  group(
    'Given a Codex paused at rest on "t1", owed a fresh start by its role,',
    () {
      late AgentRun run;
      late int mark;

      setUp(() {
        run = AgentRun.restingOn('t1', kind: AgentKind.codex)
          ..ask(const Owes(OwedLaunch.fresh))
          ..ask(const Pause());
        run.askAll([
          PauseCompacts(run.attempt, compacts: false),
          const ProcessEnded('t1'),
        ]);
        mark = run.effects.length;
      });

      /// What launched since, each by its kind.
      List<LaunchKind> launched() => [
        for (final it in run.effects.sublist(mark).whereType<Launch>()) it.kind,
      ];

      test(
        'when you resume it, '
        'then it goes on in its session, its fresh start owed still.',
        () {
          run.ask(const Resume());

          expect(
            [launched(), run.record.owesLaunch],
            [
              [LaunchKind.resume],
              true,
            ],
          );
        },
      );

      test(
        'when you resume it, and your message comes once it\'s back, '
        'then its new session launches.',
        () {
          run
            ..ask(const Resume())
            ..askAll([
              Launched(run.attempt, 't2'),
              const Reported('t2', AgentState.idle),
              const BackgroundRead('t2', running: {}),
              const YourMessage(),
              const ProcessEnded('t2'),
            ]);

          expect(launched(), [LaunchKind.resume, LaunchKind.fresh]);
        },
      );

      test(
        'when your message comes, '
        'then its new session launches at once.',
        () {
          run.ask(const YourMessage());

          expect(launched(), [LaunchKind.fresh]);
        },
      );

      test(
        'when you send it `/compact`, and it\'s back, '
        'then it goes on in its session, where the command goes in, its fresh start owed still.',
        () {
          run
            ..ask(const YourMessage(asItStands: true))
            ..askAll([
              Launched(run.attempt, 't2'),
              const Reported('t2', AgentState.idle),
              const BackgroundRead('t2', running: {}),
            ]);

          expect(
            [
              launched(),
              for (final it in run.effects.sublist(mark).whereType<TypeIn>())
                (it.terminal, it.what),
              run.record.owesLaunch,
            ],
            [
              [LaunchKind.resume],
              ('t2', Typing.held),
              true,
            ],
          );
        },
      );

      test(
        'when you send it `/compact`, then a message, '
        'then its new session launches once it\'s back.',
        () {
          run
            ..ask(const YourMessage(asItStands: true))
            ..ask(const YourMessage())
            ..askAll([
              Launched(run.attempt, 't2'),
              const Reported('t2', AgentState.idle),
              const BackgroundRead('t2', running: {}),
              const ProcessEnded('t2'),
            ]);

          expect(launched(), [LaunchKind.resume, LaunchKind.fresh]);
        },
      );
    },
  );

  group(
    'Given a Codex at rest on "t1", owed a fresh start by its role, your `/compact` refused by hc,',
    () {
      late AgentRun run;
      late int mark;

      setUp(() {
        run = AgentRun.restingOn('t1', kind: AgentKind.codex)
          ..askAll([
            const Owes(OwedLaunch.fresh),
            const YourMessage(asItStands: true),
          ]);
        run.ask(NotTyped('t1', ask: run.lastAsk));
        mark = run.effects.length;
      });

      /// What was typed into "t1" since, and null for its end.
      List<Typing?> done() => [
        for (final it in run.effects.sublist(mark))
          if (it is TypeIn) it.what else if (it is EndTerminal) null,
      ];

      test(
        'when it\'s held for it, '
        'then it goes into "t1" again, which nothing ends.',
        () {
          run.ask(const Held(asItStands: true));

          expect(done(), [Typing.held]);
        },
      );

      test(
        'when hc refuses it held too, what\'s held is counted anew, and "t1" is ready again, '
        'then nothing ends "t1".',
        () {
          run.ask(const Held(asItStands: true));
          run.ask(NotTyped('t1', ask: run.lastAsk));
          run.askAll([
            HeldAnew(
              gone: [
                for (final it in run.record.batches)
                  if (it.open) it.id,
              ],
              yours: const [true],
              asItStands: const {0},
            ),
            const Reported('t1', AgentState.idle),
          ]);

          expect(done(), isNot(contains(null)));
        },
      );

      test(
        'when hc refuses it held too, the server starts again, and "t1" is ready, '
        'then it goes into "t1", which nothing ends.',
        () {
          run.ask(const Held(asItStands: true));
          run.ask(NotTyped('t1', ask: run.lastAsk));
          mark = run.effects.length;
          run.restart([
            HcTerminal(
              't1',
              createdAt: machineEpoch,
              status: AgentState.idle,
            ),
          ]);
          run.askAll([
            const BackgroundRead('t1', running: {}),
            const Reported('t1', AgentState.idle),
          ]);

          expect(done(), [Typing.held]);
        },
      );
    },
  );

  test(
    'Given a Codex owed a fresh start by its role, its turn on "t1" cut short by a restart, '
    'when your message comes, '
    'then it goes on in the session it had.',
    () {
      final run = AgentRun.workingOn('t1', kind: AgentKind.codex)
        ..ask(const Owes(OwedLaunch.fresh))
        ..restart([])
        ..ask(const TranscriptsRead(lost: 't1', atRest: false, forLoss: true));
      final mark = run.effects.length;

      run.ask(const YourMessage());

      expect(
        [
          for (final it in run.effects.sublist(mark).whereType<Launch>())
            it.kind,
        ],
        [LaunchKind.resume],
      );
    },
  );

  test(
    'Given a Codex owed a fresh start by its role, its turn on "t1" cut short by your pause, its minute over, '
    'when your message comes, '
    'then it goes on in the session it had.',
    () {
      final run = atWorkOn('t1', kind: AgentKind.codex)
        ..ask(const Owes(OwedLaunch.fresh));
      final by = run.now.add(const Duration(minutes: 1));
      run
        ..ask(Pause(by: by))
        ..ask(PauseDue(by));
      endsInTurn(run, 't1');
      final mark = run.effects.length;

      run.ask(const YourMessage());

      expect(
        [
          for (final it in run.effects.sublist(mark).whereType<Launch>())
            it.kind,
        ],
        [LaunchKind.resume],
      );
    },
  );

  group(
    'Given a Claude at work on "t1" on your message, its launch behind,',
    () {
      late AgentRun run;
      late int mark;

      setUp(() {
        run = AgentRun.workingOn('t1')..ask(const Owes(OwedLaunch.behind));
        mark = run.effects.length;
      });

      test(
        'when another message of yours comes, '
        'then it goes in at once, as it runs.',
        () {
          run.ask(const YourMessage());

          expect(
            [
              run.effects.sublist(mark).whereType<EndTerminal>().length,
              run.effects.sublist(mark).whereType<TypeIn>().length,
            ],
            [0, 1],
          );
        },
      );

      test(
        'when its turn ends, '
        'then nothing ends "t1" and nothing is typed.',
        () {
          run.askAll([
            const TurnEnded('t1'),
            const Reported('t1', AgentState.idle),
          ]);

          expect(
            [
              run.phase,
              run.effects.sublist(mark).whereType<EndTerminal>().length,
              run.effects.sublist(mark).whereType<TypeIn>().length,
            ],
            [AgentPhase.resting, 0, 0],
          );
        },
      );
    },
  );

  group(
    'Given a Claude at rest on "t1" with its command "b1" left running, its launch behind,',
    () {
      late AgentRun run;
      late int mark;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..askAll([
            const BackgroundRead('t1', running: {'b1'}),
            const Owes(OwedLaunch.behind),
          ]);
        mark = run.effects.length;
      });

      test(
        'when your message comes, '
        'then it goes in at once, "b1" running on, its launch owed still.',
        () {
          run.ask(const YourMessage());

          expect(
            [
              run.effects.sublist(mark).whereType<EndTerminal>().length,
              run.effects.sublist(mark).whereType<TypeIn>().length,
              run.record.owesLaunch,
            ],
            [0, 1, true],
          );
        },
      );

      test(
        'when "b1" ends and your message comes, '
        'then "t1" ends first.',
        () {
          run.askAll([
            const BackgroundRead('t1', running: {}),
            const YourMessage(),
          ]);

          expect(run.effects.sublist(mark).whereType<EndTerminal>().toList(), [
            const EndTerminal('t1'),
          ]);
        },
      );
    },
  );

  group(
    'Given a Claude on "t1" stopped on its usage limit, in a turn nobody asked for,',
    () {
      late AgentRun run;
      late int mark;

      setUp(() {
        run = AgentRun.interruptedOn(
          't1',
          interruptionOf(InterruptionCause.usageLimit, machineEpoch),
        );
        mark = run.effects.length;
      });

      test(
        'when that is found, and its next try comes, '
        'then it rests on "t1", and nothing goes in.',
        () {
          run
            ..ask(const NobodyAsked())
            ..ask(const NextTry());

          expect(
            [run.phase, run.record.interruption, run.effects.sublist(mark)],
            [AgentPhase.resting, null, isEmpty],
          );
        },
      );

      test(
        'when its try comes back on a new process, and that is found then, '
        'then that try goes on.',
        () {
          run.ask(const NextTry(restart: true));

          final asked = run.ask(const NobodyAsked());

          expect(asked, isA<Refused>());
          expect(run.record.interruption, isNotNull);
        },
      );
    },
  );

  test(
    'Given a Claude whose turn on "t1", which nobody asked for, a restart cut short, its try to come, '
    'when that is found, and its try comes, '
    'then it stays paused, and nothing launches.',
    () {
      final run = AgentRun.workingOn('t1')
        ..restart([])
        ..ask(const TranscriptsRead(lost: 't1', atRest: false, forLoss: true));
      final mark = run.effects.length;

      run
        ..ask(const NobodyAsked())
        ..ask(const NextTry());

      expect(
        [run.phase, run.record.interruption, run.effects.sublist(mark)],
        [AgentPhase.paused, null, isEmpty],
      );
    },
  );

  test(
    'Given a record a server before S782 stored, its relaunch for its launch behind waiting on its rest, '
    'when it\'s read, '
    'then that launch waits for its next work.',
    () {
      final record = AgentRun.restingOn('t1').record;
      final stored = record.toJson();
      stored['choices'] = {'relaunch': 'behind', 'relaunchWhy': 'behind'};

      final read = AgentRecord.fromJson(stored);

      expect(
        [read.choices.relaunch, read.choices.owes],
        [null, OwedLaunch.behind],
      );
    },
  );
}
