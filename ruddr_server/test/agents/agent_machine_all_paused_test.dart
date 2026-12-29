import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// Pause all as a state of the machine (S696; SPEC §21): from its pull until
/// the last agent it holds is let go, nothing runs but what you let go or
/// started yourself. Each way an agent gets to run reads it: a start, a
/// session coming in, a resume, a restart's try, a move to another login, to
/// another version, to a fresh session or to another agent, a routine, a
/// unit, another agent's message, its coordinator's fresh start and a
/// rename. hc and the transcript are
/// told as the service tells them.
void main() {
  /// Every launch [run] asked of hc, in order (mechanics only).
  List<Launch> launchesOf(AgentRun run) => [
    for (final effect in run.effects)
      if (effect is Launch) effect,
  ];

  /// What [run] typed into [terminal], in order (mechanics only).
  List<Typing> typingsOf(AgentRun run, String terminal) => [
    for (final effect in run.effects)
      if (effect case TypeIn(
        :final what,
        terminal: final into,
      ) when into == terminal)
        what,
  ];

  /// How [run] stands: paused by Pause all, still pausing for it, or its own
  /// phase (mechanics only).
  String standsAs(AgentRun run) => switch (run.record.stand) {
    Paused(cause: PauseCause.pauseAll) => 'paused by Pause all',
    Pausing(cause: PauseCause.pauseAll) => 'pausing for Pause all',
    _ => run.phase.name,
  };

  /// hc's answer to [run]'s launch under way, [terminal], then its agent's
  /// first rest there, on its session (mechanics only).
  void comesUp(AgentRun run, String terminal) => run.askAll([
    Launched(run.attempt, terminal),
    SessionKnown(terminal),
    Reported(terminal, AgentState.idle),
  ]);

  /// An agent whose turn on "t1" a PC's restart cut short, paused, its try
  /// to come (mechanics only).
  AgentRun cutByRestart() => AgentRun.workingOn('t1')
    ..restart([])
    ..ask(
      const TranscriptsRead(lost: 't1', atRest: false, forLoss: true),
    );

  group('Given Pause all standing,', () {
    test(
      'when an agent starts a member, '
      'then it\'s paused by Pause all, nothing launched.',
      () {
        final run = AgentRun.launched(by: Asker.agent, allPaused: true);

        expect(
          [standsAs(run), launchesOf(run)],
          [
            'paused by Pause all',
            <Launch>[],
          ],
        );
      },
    );

    test(
      'when you start a chat, '
      'then it launches.',
      () {
        final run = AgentRun.launched(by: Asker.you, allPaused: true);

        expect(
          [run.phase, launchesOf(run).map((it) => it.kind)],
          [
            AgentPhase.starting,
            [LaunchKind.first],
          ],
        );
      },
    );

    test(
      'when an agent brings in a session that is closed elsewhere first, '
      'then it\'s paused by Pause all, its session coming in no more.',
      () {
        final run = AgentRun.broughtIn(
          ComingIn.onceClosed,
          by: Asker.agent,
          allPaused: true,
        );

        expect(
          [standsAs(run), AgentMachine.rowOf(run.record).comingIn],
          ['paused by Pause all', null],
        );
      },
    );

    test(
      'when you bring a session in, '
      'then it comes in.',
      () {
        final run = AgentRun.broughtIn(
          ComingIn.onceClosed,
          by: Asker.you,
          allPaused: true,
        );

        expect(
          run.record.stand,
          const Starting(comingIn: ComingIn.onceClosed),
        );
      },
    );
  });

  group(
    'Given a member an agent started under Pause all, its task waiting for it,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.launched(by: Asker.agent, allPaused: true)
          ..ask(const Held());
      });

      test(
        'when Resume all starts it and its agent rests, '
        'then its task goes in.',
        () {
          run
            ..allPaused = false
            ..ask(const Resume(why: ResumeCause.all));
          comesUp(run, 't1');

          expect(typingsOf(run, 't1'), [Typing.held]);
        },
      );

      test(
        'when Resume all starts it, and hc refuses it, '
        'then it\'s paused, its task waiting still.',
        () {
          run
            ..allPaused = false
            ..ask(const Resume(why: ResumeCause.all))
            ..ask(LaunchRefused(run.attempt, 'no room'));

          expect([run.phase, run.record.held], [AgentPhase.paused, 1]);
        },
      );

      test(
        'when the server restarts, '
        'then it stays paused by Pause all, nothing launched.',
        () {
          run.restart([]);

          expect(
            [standsAs(run), launchesOf(run)],
            [
              'paused by Pause all',
              <Launch>[],
            ],
          );
        },
      );

      test(
        'when its task is found waiting as the server restarts, '
        'then nothing launches for it.',
        () {
          run
            ..restart([])
            ..ask(const Resume(why: ResumeCause.restart));

          expect(
            [standsAs(run), launchesOf(run)],
            [
              'paused by Pause all',
              <Launch>[],
            ],
          );
        },
      );

      test(
        'when you resume it alone, '
        'then it starts.',
        () {
          run.ask(const Resume());

          expect(launchesOf(run), hasLength(1));
        },
      );
    },
  );

  group(
    'Given a session an agent brought in under Pause all, to be closed elsewhere first,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.broughtIn(
          ComingIn.onceClosed,
          by: Asker.agent,
          allPaused: true,
        );
      });

      test(
        'when Resume all lets it go, '
        'then it comes in, waiting there again.',
        () {
          run.ask(const Resume(why: ResumeCause.all));

          expect(
            [run.record.stand, launchesOf(run)],
            [
              const Starting(comingIn: ComingIn.onceClosed),
              [Launch(run.attempt, LaunchKind.first)],
            ],
          );
        },
      );
    },
  );

  group(
    'Given a session you bring in, hc not having answered its launch, and Pause all pulled,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.broughtIn(ComingIn.loading)
          ..ask(const Pause(why: PauseCause.pauseAll));
      });

      test(
        'when hc refuses it, '
        'then it\'s paused by Pause all.',
        () {
          run.ask(LaunchRefused(run.attempt, 'no room'));

          expect(standsAs(run), 'paused by Pause all');
        },
      );
    },
  );

  group('Given a session you bring in, its own turn elsewhere going on,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.broughtIn(ComingIn.afterTurn);
    });

    test(
      'when you pull Pause all, '
      'then it\'s paused at once.',
      () {
        run.ask(const Pause(why: PauseCause.pauseAll));

        expect(standsAs(run), 'paused by Pause all');
      },
    );

    test(
      'when you pull Pause all, archive it, its session can\'t come in, and you reopen it, '
      'then it comes in, waiting there again.',
      () {
        run
          ..ask(const Pause(why: PauseCause.pauseAll))
          ..ask(const Archive())
          ..ask(DidNotComeIn(run.attempt, 'its turn never ended'))
          ..ask(const Reopen());

        expect(run.record.stand, const Starting(comingIn: ComingIn.afterTurn));
      },
    );

    test(
      'when you pull Pause all, archive it and delete it, '
      'then it\'s ended, its session waited for no more.',
      () {
        run
          ..ask(const Pause(why: PauseCause.pauseAll))
          ..ask(const Archive())
          ..ask(const Delete());

        expect(run.phase, AgentPhase.ended);
      },
    );

    test(
      'when you pull Pause all, and its session can\'t come in, '
      'then it stays paused by Pause all.',
      () {
        run
          ..ask(const Pause(why: PauseCause.pauseAll))
          ..ask(DidNotComeIn(run.attempt, 'its turn never ended'));

        expect(standsAs(run), 'paused by Pause all');
      },
    );

    test(
      'when you pull Pause all, then Resume all, and its session can\'t come in, '
      'then it ends.',
      () {
        run
          ..ask(const Pause(why: PauseCause.pauseAll))
          ..ask(const Resume(why: ResumeCause.all))
          ..ask(DidNotComeIn(run.attempt, 'its turn never ended'));

        expect(run.phase, AgentPhase.ended);
      },
    );
  });

  group(
    'Given a chat you started, its first message waiting, hc not having answered its launch, and Pause all pulled,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.launched()
          ..ask(const YourMessage())
          ..ask(const Pause(why: PauseCause.pauseAll));
      });

      test(
        'when nothing more comes, '
        'then it counts among those pausing.',
        () {
          expect(
            [standsAs(run), AgentMachine.rowOf(run.record).inPauseAll],
            ['pausing for Pause all', true],
          );
        },
      );

      test(
        'when hc answers with "t1", '
        'then "t1" is ended with nothing typed into it.',
        () {
          run.ask(Launched(run.attempt, 't1'));

          expect(
            [
              run.effects.contains(const EndTerminal('t1')),
              typingsOf(run, 't1'),
            ],
            [true, <Typing>[]],
          );
        },
      );

      test(
        'when it\'s stopped on "t1", and Resume all starts it on "t2", at rest, '
        'then its first message goes in there.',
        () {
          run
            ..ask(Launched(run.attempt, 't1'))
            ..ask(const ProcessEnded('t1', killed: true))
            ..ask(const Resume(why: ResumeCause.all));
          comesUp(run, 't2');

          expect(typingsOf(run, 't2'), [Typing.held]);
        },
      );

      test(
        'when the PC restarts as it stops on "t1", '
        'then it stays paused by Pause all.',
        () {
          run
            ..ask(Launched(run.attempt, 't1'))
            ..restart([]);

          expect(standsAs(run), 'paused by Pause all');
        },
      );

      test(
        'when the server restarts, hc having run nothing of it, '
        'then it\'s paused by Pause all.',
        () {
          run.restart([]);

          expect(standsAs(run), 'paused by Pause all');
        },
      );

      test(
        'when the server restarts, hc showing it on "t1", '
        'then "t1" is ended.',
        () {
          run.restart([
            HcTerminal(
              't1',
              createdAt: run.now,
              attempt: run.attempt,
              status: AgentState.idle,
            ),
          ]);

          expect(run.effects.last, const EndTerminal('t1'));
        },
      );

      test(
        'when you delete it before hc answers, '
        'then it\'s refused, its terminal still to come.',
        () {
          final asked = run.ask(const Delete());

          expect(
            asked,
            isA<Refused>().having(
              (it) => it.reason,
              'reason',
              'on its way: delete it once it stands',
            ),
          );
        },
      );

      test(
        'when Resume all comes before hc answers, '
        'then it starts as it was, launched once.',
        () {
          run.ask(const Resume(why: ResumeCause.all));

          expect(
            [run.phase, launchesOf(run).length],
            [AgentPhase.starting, 1],
          );
        },
      );

      test(
        'when you write to it before hc answers, and it comes up on "t1", at rest, '
        'then what you wrote goes in there.',
        () {
          run.ask(const YourMessage());
          comesUp(run, 't1');

          expect(typingsOf(run, 't1'), [Typing.held]);
        },
      );

      test(
        'when hc\'s answer is lost and none comes in time, and "t1" comes late, '
        'then "t1" is ended, the chat paused by Pause all all along.',
        () {
          run
            ..ask(LaunchLost(run.attempt))
            ..ask(NoTerminal(run.attempt));
          final before = standsAs(run);
          run.ask(Launched(run.attempt, 't1'));

          expect(
            [before, standsAs(run), run.effects.last],
            [
              'paused by Pause all',
              'paused by Pause all',
              const EndTerminal('t1'),
            ],
          );
        },
      );
    },
  );

  group(
    'Given a paused agent you resumed, hc not having answered, and Pause all pulled,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.pausedFrom('t1')
          ..ask(const Resume())
          ..ask(const Pause(why: PauseCause.pauseAll));
      });

      test(
        'when hc answers with "t2", which ends, '
        'then it\'s paused by Pause all, nothing typed.',
        () {
          run
            ..ask(Launched(run.attempt, 't2'))
            ..ask(const ProcessEnded('t2', killed: true));

          expect(
            [standsAs(run), typingsOf(run, 't2')],
            ['paused by Pause all', <Typing>[]],
          );
        },
      );

      test(
        'when hc refuses it, '
        'then it\'s paused by Pause all.',
        () {
          run.ask(LaunchRefused(run.attempt, 'no room'));

          expect(standsAs(run), 'paused by Pause all');
        },
      );

      test(
        'when the server restarts, hc having run nothing of it, '
        'then it\'s paused by Pause all, not launched again.',
        () {
          final launched = launchesOf(run).length;
          run.restart([]);

          expect(
            [standsAs(run), launchesOf(run).length],
            ['paused by Pause all', launched],
          );
        },
      );
    },
  );

  group(
    'Given a paused agent you picked opus for, on its way back with it, hc not having answered, and Pause all pulled,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.pausedFrom('t1')
          ..ask(Pick(RunsOn(model: 'opus', effort: 'high')))
          ..ask(const Resume())
          ..ask(const Pause(why: PauseCause.pauseAll));
      });

      test(
        'when the server restarts, hc having run nothing of it, and Resume all comes, '
        'then it launches on opus.',
        () {
          run
            ..restart([])
            ..ask(const Resume(why: ResumeCause.all));

          final pick = launchesOf(run).last.pick;

          expect((pick?.model, pick?.effort), ('opus', 'high'));
        },
      );
    },
  );

  group(
    'Given a paused agent you resumed, hc not having answered, Pause all pulled, and you archived it then reopened it,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.pausedFrom('t1')
          ..ask(const Resume())
          ..ask(const Pause(why: PauseCause.pauseAll))
          ..ask(const Archive())
          ..ask(const Reopen());
      });

      test(
        'when you pull Pause all again, and hc answers with "t2", which ends, '
        'then it\'s paused by Pause all, no other launched.',
        () {
          final launched = launchesOf(run).length;
          run
            ..ask(const Pause(why: PauseCause.pauseAll))
            ..ask(Launched(run.attempt, 't2'))
            ..ask(const ProcessEnded('t2', killed: true));

          expect(
            [standsAs(run), launchesOf(run).length],
            ['paused by Pause all', launched],
          );
        },
      );
    },
  );

  group(
    'Given an agent on its way onto a new version, its old terminal "t1" ending, and Pause all pulled,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..ask(const BackgroundRead('t1', running: {}))
          ..ask(const Relaunch(RelaunchCause.newCli, detail: '2.1.330'))
          ..ask(const Pause(why: PauseCause.pauseAll));
      });

      test(
        'when "t1" has ended, '
        'then it\'s paused by Pause all, no new one launched.',
        () {
          run.ask(const ProcessEnded('t1', killed: true));

          expect(
            [standsAs(run), launchesOf(run).length],
            [
              'paused by Pause all',
              1,
            ],
          );
        },
      );
    },
  );

  group(
    'Given an agent on its way onto a new version, "t1" ended and hc not having answered its launch,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..ask(const BackgroundRead('t1', running: {}))
          ..ask(const Relaunch(RelaunchCause.newCli, detail: '2.1.330'))
          ..ask(const ProcessEnded('t1', killed: true));
      });

      test(
        'when you pull Pause all, and it comes up on "t2", which ends, '
        'then it\'s paused by Pause all.',
        () {
          run
            ..ask(const Pause(why: PauseCause.pauseAll))
            ..ask(Launched(run.attempt, 't2'))
            ..ask(const ProcessEnded('t2', killed: true));

          expect(standsAs(run), 'paused by Pause all');
        },
      );

      test(
        'when hc refuses it, waiting for hc\'s return, and you pull Pause all, '
        'then it\'s paused by Pause all.',
        () {
          run
            ..ask(LaunchRefused(run.attempt, 'no room'))
            ..ask(const Pause(why: PauseCause.pauseAll));

          expect(standsAs(run), 'paused by Pause all');
        },
      );
    },
  );

  group(
    'Given an agent you start fresh, its old terminal "t1" ending, and Pause all pulled,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..ask(const BackgroundRead('t1', running: {}))
          ..ask(const StartFresh())
          ..ask(const Pause(why: PauseCause.pauseAll));
      });

      test(
        'when "t1" has ended and Resume all comes, '
        'then it starts fresh.',
        () {
          run
            ..ask(const ProcessEnded('t1', killed: true))
            ..ask(const Resume(why: ResumeCause.all));

          expect(launchesOf(run).last.kind, LaunchKind.fresh);
        },
      );
    },
  );

  group(
    'Given an agent its routine starts fresh for a run, its old terminal "t1" ending, and Pause all pulled,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..ask(const BackgroundRead('t1', running: {}))
          ..ask(const StartFresh.forRoutine())
          ..ask(const Pause(why: PauseCause.pauseAll))
          ..ask(const ProcessEnded('t1', killed: true));
      });

      test(
        'when a run comes for it again, '
        'then nothing starts it.',
        () {
          run.ask(const StartFresh.forRoutine());

          expect(
            [standsAs(run), launchesOf(run).length],
            ['paused by Pause all', 1],
          );
        },
      );

      test(
        'when Resume all comes, '
        'then it starts fresh.',
        () {
          run.ask(const Resume(why: ResumeCause.all));

          expect(launchesOf(run).last.kind, LaunchKind.fresh);
        },
      );
    },
  );

  group(
    'Given a chat your message moves to Codex, its Claude\'s terminal "t1" ending,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..ask(const BackgroundRead('t1', running: {}))
          ..ask(const PickAgent(NextChoice(AgentKind.codex)))
          ..ask(const YourMessage(handsOver: true));
      });

      test(
        'when you pull Pause all, "t1" ends, and Resume all comes, '
        'then Codex launches.',
        () {
          run
            ..ask(const Pause(why: PauseCause.pauseAll))
            ..ask(const ProcessEnded('t1', killed: true));
          final held = standsAs(run);
          run.ask(const Resume(why: ResumeCause.all));

          expect(
            [held, launchesOf(run).last.next?.kind],
            ['paused by Pause all', AgentKind.codex],
          );
        },
      );

      test(
        'when "t1" ends, you pull Pause all, and hc refuses Codex, '
        'then it\'s paused by Pause all on Claude, waking nobody.',
        () {
          run
            ..ask(const ProcessEnded('t1', killed: true))
            ..ask(const Pause(why: PauseCause.pauseAll))
            ..ask(LaunchRefused(run.attempt, 'no room'));

          expect(
            [
              standsAs(run),
              run.record.kind,
              run.effects.whereType<Wake>().toList(),
            ],
            ['paused by Pause all', AgentKind.claude, <Wake>[]],
          );
        },
      );
    },
  );

  group(
    'Given an agent whose turn on "t1" a PC\'s restart cut short, its try to come,',
    () {
      late AgentRun run;

      setUp(() {
        run = cutByRestart();
      });

      test(
        'when you pull Pause all, and its try comes, '
        'then it stays paused by Pause all, nothing launched.',
        () {
          run
            ..ask(const Pause(why: PauseCause.pauseAll))
            ..ask(const NextTry());

          expect(
            [standsAs(run), launchesOf(run).length],
            [
              'paused by Pause all',
              1,
            ],
          );
        },
      );

      test(
        'when you pull Pause all, '
        'then its row says it goes on at no time.',
        () {
          run.ask(const Pause(why: PauseCause.pauseAll));

          expect(AgentMachine.rowOf(run.record).interruption, isNull);
        },
      );

      test(
        'when you pull Pause all, and Resume all brings it up on "t2", at rest, '
        'then it\'s told to continue.',
        () {
          run
            ..ask(const Pause(why: PauseCause.pauseAll))
            ..ask(const Resume(why: ResumeCause.all));
          comesUp(run, 't2');

          expect(typingsOf(run, 't2'), [Typing.resumeNote]);
        },
      );

      test(
        'when its try launches it, you pull Pause all before hc answers, it comes up on "t2", and Resume all comes before that one ended, '
        'then it\'s told to continue on the next.',
        () {
          run
            ..ask(const NextTry())
            ..ask(const Pause(why: PauseCause.pauseAll))
            ..ask(Launched(run.attempt, 't2'))
            ..ask(const Resume(why: ResumeCause.all))
            ..ask(const ProcessEnded('t2', killed: true));
          comesUp(run, 't3');

          expect(typingsOf(run, 't3'), [Typing.resumeNote]);
        },
      );

      test(
        'when you pull Pause all, resume it alone, hc refuses it, and its next try comes, '
        'then that one launches it.',
        () {
          run
            ..ask(const Pause(why: PauseCause.pauseAll))
            ..ask(const Resume())
            ..ask(LaunchRefused(run.attempt, 'no room'))
            ..ask(const NextTry());

          expect(launchesOf(run), hasLength(3));
        },
      );

      test(
        'when its try launches it, you pull Pause all before hc answers, it stops on "t2", and Resume all brings it up on "t3", at rest, '
        'then it\'s told to continue there alone.',
        () {
          run
            ..ask(const NextTry())
            ..ask(const Pause(why: PauseCause.pauseAll))
            ..ask(Launched(run.attempt, 't2'))
            ..ask(const ProcessEnded('t2', killed: true))
            ..ask(const Resume(why: ResumeCause.all));
          comesUp(run, 't3');

          expect(
            [typingsOf(run, 't2'), typingsOf(run, 't3')],
            [
              <Typing>[],
              [Typing.resumeNote],
            ],
          );
        },
      );
    },
  );

  group(
    'Given an agent whose terminal "t1" a PC\'s restart lost in its turn, its transcript still to be read,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1')..restart([]);
      });

      test(
        'when you pull Pause all, that read finds its turn open, and Resume all brings it up on "t2", at rest, '
        'then it\'s told to continue.',
        () {
          run
            ..ask(const Pause(why: PauseCause.pauseAll))
            ..ask(
              const TranscriptsRead(lost: 't1', atRest: false, forLoss: true),
            )
            ..ask(const Resume(why: ResumeCause.all));
          comesUp(run, 't2');

          expect(typingsOf(run, 't2'), [Typing.resumeNote]);
        },
      );

      test(
        'when you pull Pause all, and that read finds its turn over, '
        'then it stays paused by Pause all.',
        () {
          run
            ..ask(const Pause(why: PauseCause.pauseAll))
            ..ask(
              const TranscriptsRead(lost: 't1', atRest: true, forLoss: true),
            );

          expect(standsAs(run), 'paused by Pause all');
        },
      );
    },
  );

  group(
    'Given an agent a usage limit stopped on "t1", moving to another login, "t1" ending, and Pause all pulled,',
    () {
      late AgentRun run;

      setUp(() {
        run =
            AgentRun.interruptedOn(
                't1',
                interruptionOf(InterruptionCause.usageLimit, machineEpoch),
              )
              ..ask(const NextTry(restart: true))
              ..ask(const Pause(why: PauseCause.pauseAll));
      });

      test(
        'when "t1" has ended, and Resume all brings it up on "t2", at rest, '
        'then it launched there alone, and is told to continue.',
        () {
          run.ask(const ProcessEnded('t1', killed: true));
          final launched = launchesOf(run).length;
          run.ask(const Resume(why: ResumeCause.all));
          comesUp(run, 't2');

          expect(
            [launched, launchesOf(run).length, typingsOf(run, 't2')],
            [
              1,
              2,
              [Typing.resumeNote],
            ],
          );
        },
      );
    },
  );

  group(
    'Given a project being renamed, its agent on "t1" pausing for it, and Pause all pulled,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1')
          ..projectHeld = true
          ..ask(const Pause(why: PauseCause.rename))
          ..ask(const Pause(why: PauseCause.pauseAll));
      });

      test(
        'when nothing more comes, '
        'then its row counts it with those Pause all holds.',
        () {
          expect(AgentMachine.rowOf(run.record).inPauseAll, isTrue);
        },
      );

      test(
        'when it\'s paused, the folder moved, and the rename brings it back, '
        'then it stays paused by Pause all, nothing launched.',
        () {
          run
            ..ask(const TurnEnded('t1'))
            ..ask(const Reported('t1', AgentState.idle))
            ..ask(PauseCompacts(run.attempt, compacts: false))
            ..ask(const ProcessEnded('t1', killed: true))
            ..projectHeld = false
            ..ask(const Resume(why: ResumeCause.rename));

          expect(
            [standsAs(run), launchesOf(run).length],
            [
              'paused by Pause all',
              1,
            ],
          );
        },
      );

      test(
        'when Resume all comes first, then it\'s paused, the folder moved, and the rename brings it back, '
        'then it launches.',
        () {
          run
            ..ask(const Resume(why: ResumeCause.all))
            ..ask(const TurnEnded('t1'))
            ..ask(const Reported('t1', AgentState.idle))
            ..ask(PauseCompacts(run.attempt, compacts: false))
            ..ask(const ProcessEnded('t1', killed: true))
            ..projectHeld = false
            ..ask(const Resume(why: ResumeCause.rename));

          expect(launchesOf(run), hasLength(2));
        },
      );
    },
  );

  group(
    'Given a project being renamed, its agent paused for it,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.pausedFrom('t1', why: PauseCause.rename)
          ..projectHeld = true;
      });

      test(
        'when you pull Pause all, the folder moved, and the rename brings it back, '
        'then it stays paused by Pause all, nothing launched.',
        () {
          run
            ..ask(const Pause(why: PauseCause.pauseAll))
            ..projectHeld = false
            ..ask(const Resume(why: ResumeCause.rename));

          expect(
            [standsAs(run), launchesOf(run).length],
            [
              'paused by Pause all',
              1,
            ],
          );
        },
      );
    },
  );

  group(
    'Given a paused agent\'s terminal "t1" still ending, to resume after it as you asked,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..ask(const Pause(why: PauseCause.pauseAll));
        run
          ..ask(PauseCompacts(run.attempt, compacts: false))
          ..ask(const Resume(why: ResumeCause.all));
      });

      test(
        'when you pull Pause all again, and "t1" ends, '
        'then it\'s paused by Pause all, nothing launched.',
        () {
          run
            ..ask(const Pause(why: PauseCause.pauseAll))
            ..ask(const ProcessEnded('t1', killed: true));

          expect(
            [standsAs(run), launchesOf(run).length],
            [
              'paused by Pause all',
              1,
            ],
          );
        },
      );
    },
  );

  group('Given an agent in its turn on "t1", and Pause all pulled,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.workingOn('t1')
        ..ask(const Pause(why: PauseCause.pauseAll));
    });

    test(
      'when a rename brings back its project\'s agents, '
      'then it goes on pausing.',
      () {
        run.ask(const Resume(why: ResumeCause.rename));

        expect(standsAs(run), 'pausing for Pause all');
      },
    );
  });

  group('Given a member you had paused, and Pause all standing,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.pausedFrom('t1')..allPaused = true;
    });

    test(
      'when its coordinator starts it fresh, and Resume all comes, '
      'then it starts fresh only then.',
      () {
        run.ask(const StartFresh(by: Asker.agent));
        final held = (standsAs(run), launchesOf(run).length);
        run.ask(const Resume(why: ResumeCause.all));

        expect(
          [held, launchesOf(run).last.kind],
          [('paused by Pause all', 1), LaunchKind.fresh],
        );
      },
    );

    test(
      'when you start it fresh, '
      'then it starts.',
      () {
        run.ask(const StartFresh());

        expect(launchesOf(run).last.kind, LaunchKind.fresh);
      },
    );
  });

  group(
    'Given a member you had paused, Codex picked to take it over, and Pause all standing,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.pausedFrom('t1')
          ..ask(const PickAgent(NextChoice(AgentKind.codex)))
          ..allPaused = true;
      });

      test(
        'when another agent\'s message comes for Codex, '
        'then nothing launches.',
        () {
          run.ask(const TheirMessage(handsOver: true));

          expect([run.phase, launchesOf(run).length], [AgentPhase.paused, 1]);
        },
      );

      test(
        'when one of Ruddr\'s lines is held for Codex, '
        'then nothing launches.',
        () {
          run.ask(const Held(yours: false, handsOver: true));

          expect([run.phase, launchesOf(run).length], [AgentPhase.paused, 1]);
        },
      );

      test(
        'when your message moves it to Codex, '
        'then Codex launches.',
        () {
          run.ask(const YourMessage(handsOver: true));

          expect(launchesOf(run).last.next?.kind, AgentKind.codex);
        },
      );
    },
  );

  group('Given a member that ended, and Pause all standing,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.restingOn('t1')
        ..ask(const ProcessEnded('t1', exitCode: 0))
        ..allPaused = true;
    });

    test(
      'when its coordinator starts it fresh, and Resume all comes, '
      'then it starts fresh only then.',
      () {
        run.ask(const StartFresh(by: Asker.agent));
        final held = (standsAs(run), launchesOf(run).length);
        run.ask(const Resume(why: ResumeCause.all));

        expect(
          [held, launchesOf(run).last.kind],
          [('paused by Pause all', 1), LaunchKind.fresh],
        );
      },
    );
  });

  group('Given an agent a rename paused, and Pause all standing,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.pausedFrom('t1', why: PauseCause.rename)..allPaused = true;
    });

    test(
      'when the rename brings it back, '
      'then it\'s paused by Pause all, nothing launched.',
      () {
        run.ask(const Resume(why: ResumeCause.rename));

        expect(
          [standsAs(run), launchesOf(run).length],
          [
            'paused by Pause all',
            1,
          ],
        );
      },
    );
  });

  group('Given an agent you had paused, and Pause all standing,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.pausedFrom('t1')..allPaused = true;
    });

    test(
      'when its move to another agent failed and wakes it, '
      'then it waits for Resume all, nothing launched.',
      () {
        run.ask(const Resume(why: ResumeCause.handback));

        expect(
          [standsAs(run), launchesOf(run).length],
          [
            'paused by Pause all',
            1,
          ],
        );
      },
    );

    test(
      'when a restart finds a message waiting for it, '
      'then it waits for Resume all, nothing launched.',
      () {
        run.ask(const Resume(why: ResumeCause.restart));

        expect(
          [standsAs(run), launchesOf(run).length],
          [
            'paused by Pause all',
            1,
          ],
        );
      },
    );

    test(
      'when you resume it, '
      'then it launches.',
      () {
        run.ask(const Resume());

        expect(launchesOf(run), hasLength(2));
      },
    );

    test(
      'when you write to it, '
      'then it launches.',
      () {
        run.ask(const YourMessage());

        expect(launchesOf(run), hasLength(2));
      },
    );
  });

  group(
    'Given a Codex member up on "t1" that names its session as its first turn begins, its task waiting to go in,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.launched(kind: AgentKind.codex, by: Asker.agent)
          ..ask(const Held(yours: false));
        run.ask(Launched(run.attempt, 't1'));
      });

      test(
        'when hc says nothing of it in time, you archive it, and words typed in its terminal begin a turn as that ends, '
        'then it\'s ended, with nothing to resume.',
        () {
          run
            ..ask(NoStatus(run.attempt))
            ..ask(const Archive())
            ..ask(Typed('t1', at: run.now))
            ..ask(const ProcessEnded('t1', killed: true));

          expect(
            [run.record.stand, run.record.archived],
            [isA<Ended>(), true],
          );
        },
      );

      test(
        'when you pull Pause all, and Resume all starts it on "t2", at rest, '
        'then its task goes in there alone.',
        () {
          run
            ..ask(const Pause(why: PauseCause.pauseAll))
            ..ask(const ProcessEnded('t1', killed: true))
            ..ask(const Resume(why: ResumeCause.all));
          run
            ..ask(Launched(run.attempt, 't2'))
            ..ask(const Reported('t2', AgentState.idle));

          expect(
            [typingsOf(run, 't1'), typingsOf(run, 't2')],
            [
              <Typing>[],
              [Typing.held],
            ],
          );
        },
      );

      test(
        'when a rename pauses it, and brings it up on "t2", at rest, '
        'then its task goes in there alone.',
        () {
          run
            ..ask(const Pause(why: PauseCause.rename))
            ..ask(const ProcessEnded('t1', killed: true))
            ..ask(const Resume(why: ResumeCause.rename));
          run
            ..ask(Launched(run.attempt, 't2'))
            ..ask(const Reported('t2', AgentState.idle));

          expect(
            [typingsOf(run, 't1'), typingsOf(run, 't2')],
            [
              <Typing>[],
              [Typing.held],
            ],
          );
        },
      );

      test(
        'when its coordinator\'s pause stops it, and hc refuses its resume, '
        'then it stays paused, its task waiting still.',
        () {
          run
            ..ask(const Pause(why: PauseCause.team))
            ..ask(const ProcessEnded('t1', killed: true))
            ..ask(const Resume());
          run.ask(LaunchRefused(run.attempt, 'no room'));

          expect([run.phase, run.record.held], [AgentPhase.paused, 1]);
        },
      );

      test(
        'when Pause all stops it, your message moves it to Claude, and that one ends before it was in, '
        'then it stays paused, to start with its task.',
        () {
          run
            ..ask(const Pause(why: PauseCause.pauseAll))
            ..ask(const ProcessEnded('t1', killed: true))
            ..ask(const PickAgent(NextChoice(AgentKind.claude)))
            ..ask(const YourMessage(handsOver: true));
          run
            ..ask(Launched(run.attempt, 't2'))
            ..ask(const ProcessEnded('t2'));

          expect(
            [standsAs(run), run.record.kind],
            ['paused by Pause all', AgentKind.codex],
          );
        },
      );
    },
  );

  test(
    'Given an agent up afresh on "t2", another agent\'s message waiting to go in, its first turn there failed on a lost connection a minute ago, '
    'when its team\'s pause stops it now, '
    'then it\'s paused with no try of that failure left, to start fresh again.',
    () {
      final run = AgentRun.restingOn('t1')
        ..ask(const StartFresh())
        ..ask(const ProcessEnded('t1', killed: true))
        ..ask(const Held(yours: false));
      run
        ..ask(Launched(run.attempt, 't2'))
        ..ask(
          TurnFailed(
            't2',
            interruptionOf(InterruptionCause.connection, machineEpoch),
          ),
        )
        ..pass(const Duration(minutes: 1))
        ..ask(const Pause(why: PauseCause.team, now: true))
        ..ask(const ProcessEnded('t2', killed: true));

      expect(
        [run.phase, run.record.openInterruption, run.record.choices.fresh],
        [AgentPhase.paused, null, true],
      );
    },
  );

  group(
    'Given an agent whose turn a restart cut short, its try stopped by Pause all as it came up, and refused by hc once you resumed all,',
    () {
      late AgentRun run;

      setUp(() {
        run = cutByRestart()..ask(const Resume(why: ResumeCause.restart));
        run
          ..ask(Launched(run.attempt, 't2'))
          ..ask(const Pause(why: PauseCause.pauseAll))
          ..ask(const ProcessEnded('t2'))
          ..ask(const Resume(why: ResumeCause.all));
        run.ask(LaunchRefused(run.attempt, 'no room'));
      });

      test(
        'when you pause all again, and another agent sends it a message, '
        'then it keeps what the restart cut short, for its next try.',
        () {
          run
            ..ask(const Pause(why: PauseCause.pauseAll))
            ..ask(const TheirMessage());

          expect(
            run.record.openInterruption?.interruption.cause,
            InterruptionCause.restart,
          );
        },
      );
    },
  );

  group(
    'Given an agent you started fresh, hc\'s answer to its launch lost, and Pause all pulled as it was on its way,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..askAll([const StartFresh(), const ProcessEnded('t1')]);
        run
          ..askAll([
            LaunchLost(run.attempt),
            const Pause(why: PauseCause.pauseAll),
          ])
          ..effects.clear();
      });

      test(
        'when the server starts again with no terminal of it, and you resume all, '
        'then it starts fresh.',
        () {
          run
            ..restart([])
            ..ask(const Resume(why: ResumeCause.all));

          expect(launchesOf(run).map((it) => it.kind), [LaunchKind.fresh]);
        },
      );

      test(
        'when no terminal of it comes in its 5 minutes, and you resume all, '
        'then it starts fresh.',
        () {
          run.pass(AgentMachine.noTerminalAfter);
          run
            ..ask(NoTerminal(run.attempt))
            ..ask(const Resume(why: ResumeCause.all));

          expect(launchesOf(run).map((it) => it.kind), [LaunchKind.fresh]);
        },
      );
    },
  );

  test(
    'Given an agent your message moves to Codex, hc\'s answer to Codex\'s launch lost, and Pause all pulled as it was on its way, '
    'when the server starts again with no terminal of it, '
    'then it\'s paused as Codex\'s, its move not failed.',
    () {
      final run = AgentRun.restingOn('t1')
        ..ask(const PickAgent(NextChoice(AgentKind.codex)))
        ..ask(const YourMessage(handsOver: true))
        ..ask(const ProcessEnded('t1'));
      run
        ..ask(LaunchLost(run.attempt))
        ..ask(const Pause(why: PauseCause.pauseAll))
        ..restart([]);

      expect(
        [
          standsAs(run),
          run.record.kind,
          run.effects.whereType<HandoverFailed>().length,
        ],
        ['paused by Pause all', AgentKind.codex, 0],
      );
    },
  );

  group('Given an agent the weekly pause paused, and Pause all standing,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.pausedFrom('t1', why: PauseCause.weekly)..allPaused = true;
    });

    test(
      'when its routine comes, '
      'then nothing launches.',
      () {
        run.ask(const Resume(why: ResumeCause.routine));

        expect([run.phase, launchesOf(run).length], [AgentPhase.paused, 1]);
      },
    );
  });

  group(
    'Given an agent Pause all holds, paused from "t1" with `sleep 300` left running,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.pausedFrom(
          't1',
          why: PauseCause.pauseAll,
          leftRunning: 'sleep 300',
        )..allPaused = true;
      });

      test(
        'when a rename brings its project\'s agents back, '
        'then it\'s refused, its record as it was.',
        () {
          final before = run.record.toFullJson();

          final asked = run.ask(const Resume(why: ResumeCause.rename));

          expect([asked, run.record.toFullJson()], [isA<Refused>(), before]);
        },
      );

      test(
        'when you resume it, and hc refuses it, '
        'then it\'s paused by Pause all again.',
        () {
          run
            ..ask(const Resume())
            ..ask(LaunchRefused(run.attempt, 'no room'));

          expect(standsAs(run), 'paused by Pause all');
        },
      );

      test(
        'when Resume all is on its way to it, its coordinator starts it fresh, and Resume all comes, '
        'then it starts fresh only then.',
        () {
          run.allPaused = false;
          // Resume all was pressed: nothing stands, and this one is held yet.
          final asked = AgentMachine.ask(
            run.record,
            const StartFresh(by: Asker.agent),
            AgentWorld(now: run.now, hadTurn: true),
          );
          final launched = switch (asked) {
            Moved(:final record, :final effects) => () {
              run.record = record;
              return effects.whereType<Launch>().length;
            }(),
            Refused() => null,
          };
          final held = (standsAs(run), launched);
          run.ask(const Resume(why: ResumeCause.all));

          expect(
            [held, launchesOf(run).last.kind],
            [('paused by Pause all', 0), LaunchKind.fresh],
          );
        },
      );

      test(
        'when you archive it, '
        'then Pause all holds it no longer.',
        () {
          run.ask(const Archive());

          expect(AgentMachine.rowOf(run.record).inPauseAll, isFalse);
        },
      );

      test(
        'when Resume all lets it go, and you pull Pause all again before it\'s back, '
        'then the newer one holds it.',
        () {
          run
            ..ask(const LetGo())
            ..ask(const Pause(why: PauseCause.pauseAll));

          expect(AgentMachine.rowOf(run.record).inPauseAll, isTrue);
        },
      );
    },
  );

  group(
    'Given an agent Pause all held on "t1" with `sleep 300` left running, which Resume all let go of, its new terminal "t2" up and silent yet,',
    () {
      late AgentRun run;
      late int mark;

      setUp(() {
        run =
            AgentRun.pausedFrom(
                't1',
                why: PauseCause.pauseAll,
                leftRunning: 'sleep 300',
              )
              ..ask(const LetGo())
              ..ask(const Resume(why: ResumeCause.all));
        run.ask(Launched(run.attempt, 't2'));
        mark = run.effects.length;
      });

      test(
        'when the server starts again with hc running nothing of it, '
        'then it launches again, once, on its way still (S700).',
        () {
          run.restart(const []);

          expect(
            [
              run.effects.sublist(mark).whereType<Launch>().length,
              run.record.stand,
            ],
            [1, isA<Moving>()],
          );
        },
      );

      test(
        'when the server starts again with hc running nothing of it, and a process holds its session, '
        'then nothing launches, and it is Ended (S168).',
        () {
          run.restart(const [], sessionHeld: true);

          expect(
            [run.effects.sublist(mark).whereType<Launch>(), run.phase],
            [isEmpty, AgentPhase.ended],
          );
        },
      );

      test(
        'when hc loses "t2" while the server runs, '
        'then nothing launches, and it is Ended (S168).',
        () {
          run.ask(const TerminalLost('t2'));

          expect(
            [run.effects.sublist(mark).whereType<Launch>(), run.phase],
            [isEmpty, AgentPhase.ended],
          );
        },
      );
    },
  );
}
