import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

/// The migration, by combination (S167; `s156-stages-ask2.md`, "The
/// migration, by combination"): the record each combination of a chat
/// row's state columns makes, as today's writers reach them, and its
/// projection, which gives them back.
void main() {
  final paused = DateTime.utc(2026, 11, 23, 9);
  final ended = DateTime.utc(2026, 11, 23, 10);
  final archived = DateTime.utc(2026, 11, 23, 11);
  final owed = DateTime.utc(2026, 11, 23, 12);
  final failed = Interruption(
    cause: InterruptionCause.capacity,
    since: DateTime.utc(2026, 11, 23, 8),
    lastAt: DateTime.utc(2026, 11, 23, 8),
    attempt: 1,
    nextTryAt: DateTime.utc(2026, 11, 23, 8, 5),
  );
  final givenUp = failed.copyWith(
    waitsForYouSince: DateTime.utc(2026, 11, 23, 14),
  );

  AgentRecord recordOf(AgentColumns columns, {required bool session}) =>
      AgentMachine.recordOf(
        columns,
        kind: AgentKind.claude,
        session: session,
        at: DateTime.utc(2026, 11, 23, 15),
        cause: const Cause(Asker.server, 'its row'),
      );

  group(
    'Given a row Start fresh marked freshing, its terminal "t1" running, its mark not yet written,',
    () {
      const columns = AgentColumns(hcAddress: 't1', freshing: true);

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test(
          'then it moves, a fresh start from running, stopping "t1" once its mark is written.',
          () {
            expect(
              (record.stand, record.openMove!.stops, record.openMove!.unmarked),
              (
                const Moving(
                  MoveKind.fresh,
                  from: Running(),
                  step: MoveStep.stopping,
                ),
                't1',
                true,
              ),
            );
          },
        );

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group(
    'Given a row Start fresh marked freshing, pausing and relaunching, its terminal "t1" running,',
    () {
      const columns = AgentColumns(
        hcAddress: 't1',
        freshing: true,
        pausing: true,
        relaunching: true,
      );

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test(
          'then it moves, a fresh start from running, stopping "t1", its mark written.',
          () {
            expect(
              (record.stand, record.openMove!.stops, record.openMove!.unmarked),
              (
                const Moving(
                  MoveKind.fresh,
                  from: Running(),
                  step: MoveStep.stopping,
                ),
                't1',
                false,
              ),
            );
          },
        );

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group(
    'Given a row starting fresh from running whose old terminal ended, freshing, relaunching and paused at 9:00,',
    () {
      final columns = AgentColumns(
        freshing: true,
        relaunching: true,
        pausedAt: paused,
      );

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test(
          'then it moves, a fresh start from running, launching nothing yet.',
          () {
            expect(
              record.stand,
              const Moving(
                MoveKind.fresh,
                from: Running(),
                step: MoveStep.launching,
              ),
            );
            expect(record.launchOf(record.openMove!.attempt), isNull);
          },
        );

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group(
    'Given a row starting fresh from running whose launch went to hc, freshing, relaunching, resuming and paused at 9:00,',
    () {
      final columns = AgentColumns(
        freshing: true,
        relaunching: true,
        resuming: true,
        pausedAt: paused,
      );

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test('then it moves, a fresh start launching, its launch sent.', () {
          expect(
            record.stand,
            const Moving(
              MoveKind.fresh,
              from: Running(),
              step: MoveStep.launching,
            ),
          );
          expect(
            record.launchOf(record.openMove!.attempt)!.phase,
            LaunchPhase.sent,
          );
        });

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group(
    'Given a row Start fresh marked on a paused agent, freshing and paused at 9:00,',
    () {
      final columns = AgentColumns(freshing: true, pausedAt: paused);

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test('then it moves, a fresh start from paused, launching.', () {
          expect(
            record.stand,
            const Moving(
              MoveKind.fresh,
              from: Paused(PauseCause.you),
              step: MoveStep.launching,
            ),
          );
        });

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group(
    'Given a row starting fresh from paused whose launch went to hc, freshing, resuming and paused at 9:00,',
    () {
      final columns = AgentColumns(
        freshing: true,
        resuming: true,
        pausedAt: paused,
      );

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test('then it moves, a fresh start from paused, its launch sent.', () {
          expect(
            record.stand,
            const Moving(
              MoveKind.fresh,
              from: Paused(PauseCause.you),
              step: MoveStep.launching,
            ),
          );
          expect(
            record.launchOf(record.openMove!.attempt)!.phase,
            LaunchPhase.sent,
          );
        });

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group(
    'Given a row Start fresh marked on an agent that ended at 10:00, its terminal "t1" kept, freshing,',
    () {
      final columns = AgentColumns(
        hcAddress: 't1',
        endedAt: ended,
        freshing: true,
      );

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test(
          'then it moves, a fresh start from ended: freshing is read first.',
          () {
            expect(
              record.stand,
              const Moving(
                MoveKind.fresh,
                from: Ended(),
                step: MoveStep.launching,
              ),
            );
          },
        );

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group(
    'Given a row starting fresh from ended whose launch went to hc, ended at 10:00, freshing and resuming, with no terminal kept,',
    () {
      final columns = AgentColumns(
        endedAt: ended,
        freshing: true,
        resuming: true,
      );

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test('then it moves, a fresh start from ended, its launch sent.', () {
          expect(
            record.stand,
            const Moving(
              MoveKind.fresh,
              from: Ended(),
              step: MoveStep.launching,
            ),
          );
          expect(
            record.launchOf(record.openMove!.attempt)!.phase,
            LaunchPhase.sent,
          );
        });

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group(
    'Given a row a relaunch marked relaunching and pausing, its terminal "t1" running,',
    () {
      const columns = AgentColumns(
        hcAddress: 't1',
        relaunching: true,
        pausing: true,
      );

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test('then it moves, a relaunch stopping "t1".', () {
          expect(
            record.stand,
            const Moving(
              MoveKind.relaunch,
              from: Running(),
              step: MoveStep.stopping,
            ),
          );
          expect(record.openMove!.stops, 't1');
        });

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group(
    'Given a row relaunching whose old terminal ended, relaunching and paused at 9:00,',
    () {
      final columns = AgentColumns(relaunching: true, pausedAt: paused);

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test('then it moves, a relaunch launching nothing yet.', () {
          expect(
            record.stand,
            const Moving(
              MoveKind.relaunch,
              from: Running(),
              step: MoveStep.launching,
            ),
          );
          expect(record.launchOf(record.openMove!.attempt), isNull);
        });

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group(
    'Given a row relaunching whose launch went to hc, relaunching, resuming and paused at 9:00,',
    () {
      final columns = AgentColumns(
        relaunching: true,
        resuming: true,
        pausedAt: paused,
      );

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test('then it moves, a relaunch launching, its launch sent.', () {
          expect(
            record.stand,
            const Moving(
              MoveKind.relaunch,
              from: Running(),
              step: MoveStep.launching,
            ),
          );
          expect(
            record.launchOf(record.openMove!.attempt)!.phase,
            LaunchPhase.sent,
          );
        });

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group('Given a row your Resume marked resuming, paused at 9:00,', () {
    final columns = AgentColumns(resuming: true, pausedAt: paused);

    group('when its record is made,', () {
      late AgentRecord record;

      setUpAll(() => record = recordOf(columns, session: true));

      test('then it moves, a resume from paused, its launch sent.', () {
        expect(
          record.stand,
          const Moving(
            MoveKind.resume,
            from: Paused(PauseCause.you),
            step: MoveStep.launching,
          ),
        );
        expect(
          record.launchOf(record.openMove!.attempt)!.phase,
          LaunchPhase.sent,
        );
      });

      test('then its projection gives back its columns.', () {
        expect(AgentMachine.rowOf(record), columns);
      });
    });
  });

  group(
    'Given a row Resume all marked resuming, paused at 9:00 by Pause all, which holds it still,',
    () {
      final columns = AgentColumns(
        resuming: true,
        pausedAt: paused,
        inPauseAll: true,
      );

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test('then it moves, a resume from what Pause all paused.', () {
          expect(
            record.stand,
            const Moving(
              MoveKind.resume,
              from: Paused(PauseCause.pauseAll),
              step: MoveStep.launching,
            ),
          );
        });

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group(
    'Given a row your pause marked pausing, its terminal "t1" running,',
    () {
      const columns = AgentColumns(hcAddress: 't1', pausing: true);

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test('then it pauses, its mark in.', () {
          expect(
            record.stand,
            const Pausing(
              PauseCause.you,
              goal: PauseGoal.paused,
              step: PauseStep.stop,
              back: Running(),
            ),
          );
        });

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group(
    'Given a row Pause all marked pausing and holds, its terminal "t1" running,',
    () {
      const columns = AgentColumns(
        hcAddress: 't1',
        pausing: true,
        inPauseAll: true,
      );

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test('then it pauses for Pause all, its mark in.', () {
          expect(
            record.stand,
            const Pausing(
              PauseCause.pauseAll,
              goal: PauseGoal.paused,
              step: PauseStep.stop,
              back: Running(),
            ),
          );
        });

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group(
    'Given a row Pause all holds while its terminal "t1" runs, its pause not yet marked,',
    () {
      const columns = AgentColumns(hcAddress: 't1', inPauseAll: true);

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test('then it pauses for Pause all, its mark not yet in.', () {
          expect(
            record.stand,
            const Pausing(
              PauseCause.pauseAll,
              goal: PauseGoal.paused,
              step: PauseStep.turnEnd,
              back: Running(),
            ),
          );
        });

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group('Given a row paused at 9:00,', () {
    final columns = AgentColumns(pausedAt: paused);

    group('when its record is made,', () {
      late AgentRecord record;

      setUpAll(() => record = recordOf(columns, session: true));

      test('then it is paused, by you, with its session to resume.', () {
        expect(record.stand, const Paused(PauseCause.you));
        expect(record.hasSession, isTrue);
      });

      test('then its projection gives back its columns.', () {
        expect(AgentMachine.rowOf(record), columns);
      });
    });
  });

  group('Given a row paused at 9:00 by Pause all, which holds it,', () {
    final columns = AgentColumns(pausedAt: paused, inPauseAll: true);

    group('when its record is made,', () {
      late AgentRecord record;

      setUpAll(() => record = recordOf(columns, session: true));

      test('then it is paused by Pause all.', () {
        expect(record.stand, const Paused(PauseCause.pauseAll));
      });

      test('then its projection gives back its columns.', () {
        expect(AgentMachine.rowOf(record), columns);
      });
    });
  });

  group(
    'Given a row of a session coming in once its turn ends where it runs,',
    () {
      const columns = AgentColumns(comingIn: ComingIn.afterTurn);

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test('then it starts, waiting after its turn.', () {
          expect(record.stand, const Starting(comingIn: ComingIn.afterTurn));
        });

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group(
    'Given a row of a session coming in once it stopped where it ran, its launch unanswered,',
    () {
      const columns = AgentColumns(
        comingIn: ComingIn.stopping,
        launchUnanswered: true,
      );

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test('then it starts, its launch\'s answer lost to it.', () {
          expect(
            record.stand,
            const Starting(comingIn: ComingIn.stopping, lost: true),
          );
        });

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group(
    'Given a row of a session coming in, loading in its terminal "t1",',
    () {
      const columns = AgentColumns(hcAddress: 't1', comingIn: ComingIn.loading);

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test('then it starts, on "t1", which hasn\'t come in yet.', () {
          expect(record.stand, const Starting());
          expect(record.liveTerminal!.address, 't1');
        });

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group('Given a row whose launch hc hasn\'t answered,', () {
    const columns = AgentColumns(launchUnanswered: true);

    group('when its record is made,', () {
      late AgentRecord record;

      setUpAll(() => record = recordOf(columns, session: true));

      test('then it starts, its launch\'s answer lost to it.', () {
        expect(record.stand, const Starting(lost: true));
      });

      test('then its projection gives back its columns.', () {
        expect(AgentMachine.rowOf(record), columns);
      });
    });
  });

  group('Given a new chat\'s row, its launch sent, with no session,', () {
    const columns = AgentColumns();

    group('when its record is made,', () {
      late AgentRecord record;

      setUpAll(() => record = recordOf(columns, session: false));

      test('then it starts.', () {
        expect(record.stand, const Starting());
      });

      test('then its projection gives back its columns.', () {
        expect(AgentMachine.rowOf(record), columns);
      });
    });
  });

  group('Given a row ended at 10:00, its terminal "t1" kept,', () {
    final columns = AgentColumns(hcAddress: 't1', endedAt: ended);

    group('when its record is made,', () {
      late AgentRecord record;

      setUpAll(() => record = recordOf(columns, session: true));

      test('then it is ended.', () {
        expect(record.stand, const Ended());
      });

      test('then its projection gives back its columns.', () {
        expect(AgentMachine.rowOf(record), columns);
      });
    });
  });

  group('Given a row ended at 10:00 with no terminal,', () {
    final columns = AgentColumns(endedAt: ended);

    group('when its record is made,', () {
      late AgentRecord record;

      setUpAll(() => record = recordOf(columns, session: false));

      test('then it is ended, and had no terminal.', () {
        expect(record.stand, const Ended());
        expect(record.hadTerminal, isFalse);
      });

      test('then its projection gives back its columns.', () {
        expect(AgentMachine.rowOf(record), columns);
      });
    });
  });

  group(
    'Given a row ended at 10:00 whose launch hc hasn\'t answered, which holds its session,',
    () {
      final columns = AgentColumns(endedAt: ended, launchUnanswered: true);

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test('then it has ended, at 10:00.', () {
          expect((record.stand, record.endedAt), (const Ended(), ended));
        });

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group('Given a row interrupted on capacity, its terminal "t1" running,', () {
    final columns = AgentColumns(hcAddress: 't1', interruption: failed);

    group('when its record is made,', () {
      late AgentRecord record;

      setUpAll(() => record = recordOf(columns, session: true));

      test('then it is interrupted.', () {
        expect(record.stand, const Interrupted());
      });

      test('then its projection gives back its columns.', () {
        expect(AgentMachine.rowOf(record), columns);
      });
    });
  });

  group(
    'Given a row interrupted on capacity and given up at 14:00, its terminal "t1" running,',
    () {
      final columns = AgentColumns(hcAddress: 't1', interruption: givenUp);

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test('then it is stopped, waiting for you.', () {
          expect(record.stand, const Stopped(StopWhy.gaveUp));
        });

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group(
    'Given a row paused at 9:00 whose interruption on capacity isn\'t cleared yet,',
    () {
      final columns = AgentColumns(pausedAt: paused, interruption: failed);

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test('then it is paused, its interruption kept as the row has it.', () {
          expect(record.stand, const Paused(PauseCause.you));
          expect(record.interruption!.toJson(), failed.toJson());
        });

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group(
    'Given a row your pause marked pausing, its terminal "t1" running, whose interruption on capacity isn\'t cleared yet,',
    () {
      final columns = AgentColumns(
        hcAddress: 't1',
        pausing: true,
        interruption: failed,
      );

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test('then it pauses, its mark in.', () {
          expect(
            record.stand,
            const Pausing(
              PauseCause.you,
              goal: PauseGoal.paused,
              step: PauseStep.stop,
              back: Interrupted(),
            ),
          );
        });

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group(
    'Given a row ended at 10:00, with no terminal, whose interruption on capacity isn\'t cleared yet,',
    () {
      final columns = AgentColumns(endedAt: ended, interruption: failed);

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test(
          'then it is interrupted, as an open interruption reads with no terminal.',
          () {
            expect(record.stand, const Interrupted());
          },
        );

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group('Given a row with its terminal "t1" running,', () {
    const columns = AgentColumns(hcAddress: 't1');

    group('when its record is made,', () {
      late AgentRecord record;

      setUpAll(() => record = recordOf(columns, session: true));

      test('then it runs on "t1".', () {
        expect(record.stand, const Running());
        expect(record.liveTerminal!.address, 't1');
      });

      test('then its projection gives back its columns.', () {
        expect(AgentMachine.rowOf(record), columns);
      });
    });
  });

  group(
    'Given a row you archived at 11:00 while its terminal "t1" runs, its pause not yet begun,',
    () {
      final columns = AgentColumns(hcAddress: 't1', archivedAt: archived);

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test('then it pauses for the archive, its mark not yet in.', () {
          expect(
            record.stand,
            const Pausing(
              PauseCause.archive,
              goal: PauseGoal.archived,
              step: PauseStep.turnEnd,
              back: Running(),
            ),
          );
          expect(record.archivedAt, archived);
        });

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group(
    'Given a row you archived at 11:00, its pause marked pausing, its terminal "t1" running,',
    () {
      final columns = AgentColumns(
        hcAddress: 't1',
        pausing: true,
        archivedAt: archived,
      );

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test('then it pauses for the archive, its mark in.', () {
          expect(
            record.stand,
            const Pausing(
              PauseCause.archive,
              goal: PauseGoal.archived,
              step: PauseStep.stop,
              back: Running(),
            ),
          );
        });

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group('Given a row paused at 9:00 and archived at 11:00,', () {
    final columns = AgentColumns(pausedAt: paused, archivedAt: archived);

    group('when its record is made,', () {
      late AgentRecord record;

      setUpAll(() => record = recordOf(columns, session: true));

      test('then it is paused under the archived mark.', () {
        expect(record.stand, const Paused(PauseCause.archive));
        expect(record.archivedAt, archived);
      });

      test('then its projection gives back its columns.', () {
        expect(AgentMachine.rowOf(record), columns);
      });
    });
  });

  group(
    'Given a row ended at 10:00 and archived at 11:00, its terminal "t1" kept,',
    () {
      final columns = AgentColumns(
        hcAddress: 't1',
        endedAt: ended,
        archivedAt: archived,
      );

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test('then it is ended under the archived mark.', () {
          expect(record.stand, const Ended());
          expect(record.archivedAt, archived);
        });

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group('Given a row Pause all holds with no terminal, its launch sent,', () {
    const columns = AgentColumns(inPauseAll: true);

    group('when its record is made,', () {
      late AgentRecord record;

      setUpAll(() => record = recordOf(columns, session: true));

      test('then Pause all\'s pause is under way.', () {
        expect(record.openPause!.cause, PauseCause.pauseAll);
      });

      test('then its projection gives back its columns.', () {
        expect(AgentMachine.rowOf(record), columns);
      });
    });
  });

  group(
    'Given a row with its terminal "t1" running and your pick of Opus · high waiting,',
    () {
      final columns = AgentColumns(
        hcAddress: 't1',
        pick: RunsOn(model: 'claude-opus-5-5', effort: 'high'),
      );

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test('then Opus · high waits for its rest.', () {
          expect(
            record.pending.pick!.toJson(),
            RunsOn(model: 'claude-opus-5-5', effort: 'high').toJson(),
          );
        });

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group(
    'Given a row relaunching for the role "reviewer" it was given, resuming and paused at 9:00,',
    () {
      final columns = AgentColumns(
        relaunching: true,
        resuming: true,
        pausedAt: paused,
        takesRole: const RoleChoice('reviewer'),
      );

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test('then "reviewer" waits for its launch.', () {
          expect(record.pending.role, const RoleChoice('reviewer'));
        });

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group(
    'Given a row of a Codex agent whose launch on "t1" owes its role\'s compaction since 12:00,',
    () {
      final columns = AgentColumns(hcAddress: 't1', compactsForRole: owed);

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test('then it owes its role\'s compaction.', () {
          expect(record.pending.compactForRole, isTrue);
        });

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );
  group(
    'Given a row Start fresh marked freshing, pausing and relaunching, its terminal "t1" running, which Pause all took as hc ended "t1",',
    () {
      const columns = AgentColumns(
        hcAddress: 't1',
        freshing: true,
        pausing: true,
        relaunching: true,
        inPauseAll: true,
      );

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test(
          'then it moves, a fresh start from running, Pause all\'s hold beside it.',
          () {
            expect(
              record.stand,
              const Moving(
                MoveKind.fresh,
                from: Running(),
                step: MoveStep.stopping,
              ),
            );
            expect(
              [for (final it in record.pauses) (it.cause, it.phase, it.open)],
              [(PauseCause.pauseAll, PausePhase.done, false)],
            );
          },
        );

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group(
    'Given a row Start fresh marked freshing, its terminal "t1" running, its mark not yet written, which Pause all took,',
    () {
      const columns = AgentColumns(
        hcAddress: 't1',
        freshing: true,
        inPauseAll: true,
      );

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group(
    'Given a row relaunching whose old terminal ended, paused at 9:00, which Pause all took,',
    () {
      final columns = AgentColumns(
        relaunching: true,
        pausedAt: paused,
        inPauseAll: true,
      );

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test(
          'then it moves, a relaunch from running, Pause all\'s hold beside it.',
          () {
            expect(
              record.stand,
              const Moving(
                MoveKind.relaunch,
                from: Running(),
                step: MoveStep.launching,
              ),
            );
            expect(
              [for (final it in record.pauses) (it.cause, it.phase)],
              [(PauseCause.pauseAll, PausePhase.done)],
            );
          },
        );

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );

  group(
    'Given a row ended at 10:00, its terminal "t1" kept, whose launch hc hasn\'t answered,',
    () {
      final columns = AgentColumns(
        hcAddress: 't1',
        endedAt: ended,
        launchUnanswered: true,
      );

      group('when its record is made,', () {
        late AgentRecord record;

        setUpAll(() => record = recordOf(columns, session: true));

        test('then it has ended, at 10:00.', () {
          expect((record.stand, record.endedAt), (const Ended(), ended));
        });

        test('then its projection gives back its columns.', () {
          expect(AgentMachine.rowOf(record), columns);
        });
      });
    },
  );
}
