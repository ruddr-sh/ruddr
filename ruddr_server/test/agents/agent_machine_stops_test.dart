import 'dart:convert';

import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// A stop, as the machine reads it (S213; shell.md, *At work is the
/// agent's own turn*): an exit its program made itself, with a code other
/// than 0 or none, stops it and waits for you, an end as every command
/// takes it; a block no Allow? answers is its Blocked's, read as its own
/// dialog until it goes on. Any other end, hc's kill, Stop's, a pause's or
/// a move's, is no stop of its own.
void main() {
  group('Given an agent at work on "t1",', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.workingOn('t1');
    });

    test(
      'when its process exits with code 1, '
      'then it is Stopped, its row saying its program exited.',
      () {
        run.ask(const ProcessEnded('t1', exitCode: 1));

        expect(
          [run.phase, AgentMachine.stopOf(run.record)],
          [AgentPhase.stopped, AgentStop.exited],
        );
      },
    );

    test(
      'when its process ends with no code hc told, '
      'then it is Stopped.',
      () {
        run.ask(const ProcessEnded('t1'));

        expect(run.phase, AgentPhase.stopped);
      },
    );

    test(
      'when hc kills its process, its code 137, '
      'then it is Ended: someone ended it.',
      () {
        run.ask(const ProcessEnded('t1', exitCode: 137, killed: true));

        expect(run.phase, AgentPhase.ended);
      },
    );

    test(
      'when you stop it, and its process then exits with code 1, '
      'then it is Ended: its end is Stop\'s.',
      () {
        run.askAll([const Stop(), const ProcessEnded('t1', exitCode: 1)]);

        expect(run.phase, AgentPhase.ended);
      },
    );

    test(
      'when hc says it is blocked on its own question, '
      'and its screen shows no usage limit\'s question, '
      'then it is Blocked, its row saying its own dialog stops it.',
      () {
        run
          ..ask(const Reported('t1', AgentState.blocked, ownBlock: true))
          ..ask(const BlockLooked('t1'));

        expect(
          [run.phase, AgentMachine.stopOf(run.record)],
          [AgentPhase.blocked, AgentStop.ownDialog],
        );
      },
    );

    test(
      'when hc says it is blocked on its own question its screen isn\'t looked at yet, '
      'then its row says no stop yet: a usage limit\'s question is no block (S219).',
      () {
        run.ask(const Reported('t1', AgentState.blocked, ownBlock: true));

        expect(AgentMachine.stopOf(run.record), isNull);
      },
    );

    test(
      'when an Allow? blocks it, '
      'then its row says no stop: the Allow? asks you.',
      () {
        run.ask(const Reported('t1', AgentState.blocked, asks: true));

        expect(
          [run.phase, AgentMachine.stopOf(run.record)],
          [AgentPhase.blocked, null],
        );
      },
    );
  });

  test(
    'Given a chat launched on Claude, its launch sent to hc, '
    'when hc says its terminal "t1" was killed before its answer came, '
    'then it is Ended: someone ended it.',
    () {
      final run = AgentRun.launched();

      run.ask(
        const AttemptEnded(1, terminal: 't1', exitCode: 137, killed: true),
      );

      expect(run.phase, AgentPhase.ended);
    },
  );

  group(
    'Given an agent on "t1" blocked on its own question, hc dating it 09:30, '
    'and its screen showing no usage limit\'s question,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1')
          ..ask(
            Reported(
              't1',
              AgentState.blocked,
              ownBlock: true,
              since: DateTime.utc(2026, 11, 21, 9, 30),
            ),
          )
          ..ask(const BlockLooked('t1'));
      });

      test(
        'when hc says it works again, '
        'then its row says no stop.',
        () {
          run.ask(const Reported('t1', AgentState.working));

          expect(AgentMachine.stopOf(run.record), isNull);
        },
      );

      test(
        'when hc says it again, dating it 09:31, '
        'then its block is still dated 09:30: one block, one stop.',
        () {
          run.ask(
            Reported(
              't1',
              AgentState.blocked,
              ownBlock: true,
              since: DateTime.utc(2026, 11, 21, 9, 31),
            ),
          );

          expect(
            run.record.liveTerminal!.blockedAt,
            DateTime.utc(2026, 11, 21, 9, 30),
          );
        },
      );

      test(
        'when the server restarts, hc dating its block 4 ms later, as its client\'s clock may, '
        'then its block is still dated 09:30: its stop keeps its name.',
        () {
          run.restart([
            HcTerminal(
              't1',
              createdAt: run.now,
              attempt: 1,
              status: AgentState.blocked,
              ownBlock: true,
              since: DateTime.utc(2026, 11, 21, 9, 30, 0, 4),
            ),
          ]);

          expect(
            run.record.liveTerminal!.blockedAt,
            DateTime.utc(2026, 11, 21, 9, 30),
          );
        },
      );

      test(
        'when the server restarts, hc saying it is still blocked on it, '
        'then its row says its own dialog stops it.',
        () {
          run.restart([
            HcTerminal(
              't1',
              createdAt: run.now,
              attempt: 1,
              status: AgentState.blocked,
              ownBlock: true,
            ),
          ]);

          expect(AgentMachine.stopOf(run.record), AgentStop.ownDialog);
        },
      );
    },
  );

  group('Given an agent on "t1" in error, hc dating it 09:30,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.workingOn('t1')
        ..ask(
          Reported(
            't1',
            AgentState.error,
            since: DateTime.utc(2026, 11, 21, 9, 30),
          ),
        );
    });

    test(
      'when hc says it again, dating it 09:31, '
      'then its error is still dated 09:30: one error, one stop.',
      () {
        run.ask(
          Reported(
            't1',
            AgentState.error,
            since: DateTime.utc(2026, 11, 21, 9, 31),
          ),
        );

        expect(
          run.record.liveTerminal!.errorAt,
          DateTime.utc(2026, 11, 21, 9, 30),
        );
      },
    );

    test(
      'when the server restarts, hc dating its error 4 ms later, '
      'then its error is still dated 09:30: its stop keeps its name.',
      () {
        run.restart([
          HcTerminal(
            't1',
            createdAt: run.now,
            attempt: 1,
            status: AgentState.error,
            since: DateTime.utc(2026, 11, 21, 9, 30, 0, 4),
          ),
        ]);

        expect(
          run.record.liveTerminal!.errorAt,
          DateTime.utc(2026, 11, 21, 9, 30),
        );
      },
    );
  });

  test(
    'Given an agent on "t1" blocked on its own question, as a server before S213 stored it with no date of its block, '
    'when the server restarts, hc dating its block 09:30, '
    'then its block is dated 09:30: the name that server called it by.',
    () {
      final run = _before213(
        AgentRun.workingOn('t1')
          ..ask(const Reported('t1', AgentState.blocked, ownBlock: true)),
        without: 'blockedAt',
      );

      run.restart([
        HcTerminal(
          't1',
          createdAt: run.now,
          attempt: 1,
          status: AgentState.blocked,
          ownBlock: true,
          since: DateTime.utc(2026, 11, 21, 9, 30),
        ),
      ]);

      expect(
        run.record.liveTerminal!.blockedAt,
        DateTime.utc(2026, 11, 21, 9, 30),
      );
    },
  );

  group(
    'Given an agent on "t1" in error, as a server before S213 stored it with no date of its error,',
    () {
      late AgentRun run;
      late int? counted;

      setUp(() {
        run = _before213(
          AgentRun.workingOn('t1')..ask(const Reported('t1', AgentState.error)),
          without: 'errorAt',
        );
        counted = run.record.liveTerminal!.errorSeq;
      });

      test(
        'when its stop is read before the server restarts, '
        'then it has none: an error with no date names no stop.',
        () {
          expect(AgentMachine.stopIdentityOf(run.record), isNull);
        },
      );

      group('when the server restarts, hc dating its error 09:30, '
          'and its transcript is read up to it,', () {
        setUp(() {
          run
            ..restart([
              HcTerminal(
                't1',
                createdAt: run.now,
                attempt: 1,
                status: AgentState.error,
                since: DateTime.utc(2026, 11, 21, 9, 30),
              ),
            ])
            ..ask(const ErrorRead('t1'));
        });

        test(
          'then its error is dated 09:30: the name that server called it by.',
          () {
            expect(
              run.record.liveTerminal!.errorAt,
              DateTime.utc(2026, 11, 21, 9, 30),
            );
          },
        );

        test('then its stop is that error on "t1", dated 09:30.', () {
          expect(AgentMachine.stopIdentityOf(run.record), (
            kind: AgentStop.error,
            terminal: 't1',
            at: DateTime.utc(2026, 11, 21, 9, 30),
          ));
        });

        test(
          'then its error keeps the place that server counted it in among its records.',
          () {
            expect(run.record.liveTerminal!.errorSeq, counted);
          },
        );
      });
    },
  );

  group('Given an agent on "t1" whose process exited with code 1,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.workingOn('t1')
        ..ask(const ProcessEnded('t1', exitCode: 1));
    });

    test(
      'when the server restarts, '
      'then it is still Stopped.',
      () {
        run.restart(const []);

        expect(run.phase, AgentPhase.stopped);
      },
    );

    test(
      'when you resume it, '
      'then it launches on its last session, as an ended agent does.',
      () {
        run.ask(const Resume());

        expect(run.effects.last, Launch(run.attempt, LaunchKind.resume));
      },
    );
  });

  test(
    'Given an agent on "t1" whose exit code 1 was saved before S213, '
    'when the server restarts and hc still lists its own exit with code 1, '
    'then the agent is Stopped.',
    () {
      final run = _legacyEnd(const ProcessEnded('t1', exitCode: 1));

      run.restart(
        const [],
        finished: [HcTerminal('t1', createdAt: run.now, exitCode: 1)],
      );

      expect(run.phase, AgentPhase.stopped);
    },
  );

  test(
    'Given an agent on "t1" whose exit code 137 was saved before S213, '
    'when the server restarts and hc still lists the terminal as killed, '
    'then the agent is Ended.',
    () {
      final run = _legacyEnd(
        const ProcessEnded('t1', exitCode: 137, killed: true),
      );

      run.restart(
        const [],
        finished: [
          HcTerminal('t1', createdAt: run.now, exitCode: 137, killed: true),
        ],
      );

      expect(run.phase, AgentPhase.ended);
    },
  );

  test(
    'Given an agent on "t1" whose exit code 1 was saved before S213, '
    'when the server restarts and hc no longer lists the terminal, '
    'then the agent is Ended.',
    () {
      final run = _legacyEnd(const ProcessEnded('t1', exitCode: 1));

      run.restart(const []);

      expect(run.phase, AgentPhase.ended);
    },
  );

  test(
    'Given an agent on "t1" whose end was saved before S213 without an exit code, '
    'when the server restarts and hc no longer lists the terminal, '
    'then the agent is Ended.',
    () {
      final run = _legacyEnd(const ProcessEnded('t1'));

      run.restart(const []);

      expect(run.phase, AgentPhase.ended);
    },
  );
}

AgentRun _legacyEnd(ProcessEnded end) =>
    _before213(AgentRun.workingOn('t1')..ask(end), without: 'ownEnd');

/// [run] as a server before S213 stored it: its terminal's [without] left
/// out, a key that server never wrote.
AgentRun _before213(AgentRun run, {required String without}) {
  final stored = (jsonDecode(jsonEncode(run.record.toJson())) as Map)
      .cast<String, Object?>();
  final terminal = (stored['terminals']! as List).single as Map;
  terminal.remove(without);
  return run..record = AgentRecord.fromJson(stored);
}
