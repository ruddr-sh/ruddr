import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// An agent rests once its turn has ended, across restarts (S207): a turn
/// ask closes when its transcript proves the agent took it into a turn and
/// that turn ended or failed; an earlier ask of its lane closes, as
/// superseded, once a later one is proven taken; one pulled back out of
/// Claude's queue untaken closes as pulled; one a start's read of its
/// transcript finds at rest after it, with no line of it, closes as
/// unproven, at once or once it rests as `/compact` takes it, its shells
/// running or not, whichever word brings that rest (S296, R4). hc and the transcript are told as the service
/// tells them: the lane's form of what it types first, hc's answer, each
/// message's line, each turn's end.
void main() {
  const second = Duration(seconds: 1);

  group(
    'Given a resting agent on "t1" your message is typed into, its line known as "your message",',
    () {
      late AgentRun run;
      late int yours;

      setUp(() {
        run = AgentRun.restingOn('t1')..ask(const YourMessage());
        yours = run.lastAsk;
        run.ask(Sending('t1', ask: yours, form: 'your message'));
      });

      test(
        'when hc answers, and then its transcript shows it taken and its turn ends, '
        'then it is Resting.',
        () {
          run.askAll([
            LaneAnswered('t1', ask: yours),
            const Reported('t1', AgentState.working),
            Took('t1', form: 'your message', at: run.now),
          ]);
          run.pass(second);
          run.askAll([
            TurnEnded('t1', at: run.now),
            const Reported('t1', AgentState.idle),
          ]);

          expect(run.phase, AgentPhase.resting);
        },
      );

      test(
        'when its transcript shows it taken and its turn ends, and then hc answers, '
        'then it is Resting: the late answer reopens nothing.',
        () {
          run.askAll([
            const Reported('t1', AgentState.working),
            Took('t1', form: 'your message', at: run.now),
          ]);
          run.pass(second);
          run.askAll([
            TurnEnded('t1', at: run.now),
            const Reported('t1', AgentState.idle),
            LaneAnswered('t1', ask: yours),
          ]);

          expect(run.phase, AgentPhase.resting);
        },
      );

      test(
        'when hc\'s answer is lost, as for an error that isn\'t a refusal, and its transcript shows it taken and its turn ends, '
        'then it is Resting.',
        () {
          run.askAll([
            const Reported('t1', AgentState.working),
            Took('t1', form: 'your message', at: run.now),
          ]);
          run.pass(second);
          run.askAll([
            TurnEnded('t1', at: run.now),
            const Reported('t1', AgentState.idle),
          ]);

          expect(run.phase, AgentPhase.resting);
        },
      );

      test(
        'when hc answers, and its transcript shows it taken, and its turn ended on the next line, dated the same, '
        'then it is Resting: its line stands before that end.',
        () {
          run.askAll([
            LaneAnswered('t1', ask: yours),
            const Reported('t1', AgentState.working),
            Took('t1', form: 'your message', at: run.now),
            TurnEnded('t1', at: run.now),
            const Reported('t1', AgentState.idle),
          ]);

          expect(run.phase, AgentPhase.resting);
        },
      );

      test(
        'when hc answers, the server restarts with hc saying "t1" is idle, and its transcript, read again, shows its turn ended, and it taken on the line before, dated the same, '
        'then it is Resting: its line stands before that end.',
        () {
          run.ask(LaneAnswered('t1', ask: yours));
          run.restart([
            HcTerminal('t1', createdAt: run.now, status: AgentState.idle),
          ]);
          final taken = run.writtenNow();
          final ended = run.writtenNow();
          run.askAll([
            TurnEnded('t1', at: run.now, place: ended, read: true),
            Took('t1', form: 'your message', at: run.now, place: taken),
          ]);

          expect(run.phase, AgentPhase.resting);
        },
      );

      test(
        'when hc answers and a turn ends with no line of it in its transcript, '
        'then it is still Working: an end alone proves no ask.',
        () {
          run.askAll([
            LaneAnswered('t1', ask: yours),
            const Reported('t1', AgentState.working),
          ]);
          run.pass(second);
          run.askAll([
            TurnEnded('t1', at: run.now),
            const Reported('t1', AgentState.idle),
          ]);

          expect(run.phase, AgentPhase.working);
        },
      );

      test(
        'when its transcript shows another message taken and its turn ends, '
        'then it is still Working: a later start alone proves no ask.',
        () {
          run.askAll([
            LaneAnswered('t1', ask: yours),
            Took('t1', form: 'someone else\'s message', at: run.now),
          ]);
          run.pass(second);
          run.askAll([
            TurnEnded('t1', at: run.now),
            const Reported('t1', AgentState.idle),
          ]);

          expect(run.phase, AgentPhase.working);
        },
      );

      test(
        'when hc answers, its transcript shows a line of the same words written a second before it was asked, and a turn ends, '
        'then it is still Working: a line older than its ask proves it not.',
        () {
          run.askAll([
            LaneAnswered('t1', ask: yours),
            Took('t1', form: 'your message', at: run.now.subtract(second)),
          ]);
          run.pass(second);
          run.askAll([
            TurnEnded('t1', at: run.now),
            const Reported('t1', AgentState.idle),
          ]);

          expect(run.phase, AgentPhase.working);
        },
      );

      group(
        'when hc answers, the server restarts with hc saying "t1" is idle, and its transcript, read again, shows it taken and its turn ended,',
        () {
          late List<TypeIn> typed;

          setUp(() {
            run.ask(LaneAnswered('t1', ask: yours));
            final took = run.now;
            run.pass(second);
            final ended = run.now;
            final mark = run.effects.length;
            run.restart([
              HcTerminal('t1', createdAt: run.now, status: AgentState.idle),
            ]);
            run.askAll([
              TurnEnded('t1', at: ended, read: true),
              Took('t1', form: 'your message', at: took),
            ]);
            typed = run.effects.sublist(mark).whereType<TypeIn>().toList();
          });

          test('then it is Resting.', () {
            expect(run.phase, AgentPhase.resting);
          });

          test('then nothing is typed again.', () {
            expect(typed, isEmpty);
          });
        },
      );

      group(
        'when its transcript shows it taken and its turn ends before hc answers, and the server restarts with hc saying "t1" is idle,',
        () {
          late List<TypeIn> typed;

          setUp(() {
            run.ask(Took('t1', form: 'your message', at: run.now));
            run.pass(second);
            run.ask(TurnEnded('t1', at: run.now));
            final mark = run.effects.length;
            run.restart([
              HcTerminal('t1', createdAt: run.now, status: AgentState.idle),
            ]);
            typed = run.effects.sublist(mark).whereType<TypeIn>().toList();
          });

          test('then it is Resting.', () {
            expect(run.phase, AgentPhase.resting);
          });

          test('then nothing is typed again.', () {
            expect(typed, isEmpty);
          });
        },
      );

      group(
        'when hc answers, and the server restarts with hc saying "t1" is idle before its transcript shows it,',
        () {
          late List<TypeIn> typed;

          setUp(() {
            run.ask(LaneAnswered('t1', ask: yours));
            final mark = run.effects.length;
            run.restart([
              HcTerminal('t1', createdAt: run.now, status: AgentState.idle),
            ]);
            typed = run.effects.sublist(mark).whereType<TypeIn>().toList();
          });

          test(
            'then it is still Working: hc at rest proves nothing.',
            () {
              expect(run.phase, AgentPhase.working);
            },
          );

          test('then nothing is typed again.', () {
            expect(typed, isEmpty);
          });
        },
      );
    },
  );

  group(
    'Given an agent at work on "t1" your message hc answered was typed into, Claude\'s queue holding it,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1')..ask(const YourMessage());
        final yours = run.lastAsk;
        run.askAll([
          Sending('t1', ask: yours, form: 'your message'),
          LaneAnswered('t1', ask: yours),
          Took('t1', form: 'your message', at: run.now, queued: true),
        ]);
        run.pass(second);
      });

      test(
        'when the turn under way ends, '
        'then it is still Working: the queued message\'s ask stays open.',
        () {
          run.askAll([
            TurnEnded('t1', at: run.now),
            const Reported('t1', AgentState.idle),
          ]);

          expect(run.phase, AgentPhase.working);
        },
      );

      test(
        'when Up pulls it back out of Claude\'s queue, and the turn under way ends, '
        'then it is Resting: no turn of it will come.',
        () {
          run.ask(Pulled('t1', form: 'your message', at: run.now));
          run.askAll([
            TurnEnded('t1', at: run.now),
            const Reported('t1', AgentState.idle),
          ]);

          expect(run.phase, AgentPhase.resting);
        },
      );

      test(
        'when the turn under way ends, and then its transcript shows your message taken and that turn ends, '
        'then it is Resting.',
        () {
          run.askAll([
            TurnEnded('t1', at: run.now),
            const Reported('t1', AgentState.idle),
          ]);
          run.pass(second);
          run.askAll([
            Took('t1', form: 'your message', at: run.now),
            const Reported('t1', AgentState.working),
          ]);
          run.pass(second);
          run.askAll([
            TurnEnded('t1', at: run.now),
            const Reported('t1', AgentState.idle),
          ]);

          expect(run.phase, AgentPhase.resting);
        },
      );

      test(
        'when the turn under way ends, and a turn then begins and ends with no line of your message, as when Claude ran it as a command of its own, '
        'then it is Resting: the turn begun after it was queued began with it gone.',
        () {
          run.askAll([
            TurnEnded('t1', at: run.now),
            const Reported('t1', AgentState.idle),
          ]);
          run.pass(second);
          run.askAll([
            TurnBegan('t1', at: run.now),
            const Reported('t1', AgentState.working),
          ]);
          run.pass(second);
          run.askAll([
            TurnEnded('t1', at: run.now),
            const Reported('t1', AgentState.idle),
          ]);

          expect(run.phase, AgentPhase.resting);
        },
      );
    },
  );

  group(
    'Given an agent at work on "t1" your message hc answered was typed into, Claude\'s queue holding it, its record stored before S220, with no time of its queueing,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1')..ask(const YourMessage());
        final yours = run.lastAsk;
        run.pass(second);
        run.askAll([
          Sending('t1', ask: yours, form: 'your message'),
          LaneAnswered('t1', ask: yours),
          Took('t1', form: 'your message', at: run.now, queued: true),
        ]);
        run.record = storedBeforeS220(run.record);
        run.pass(second);
      });

      test(
        'when a turn begins and ends with no line of your message, '
        'then it is Resting: the turn began after it was asked.',
        () {
          run.askAll([
            TurnEnded('t1', at: run.now),
            const Reported('t1', AgentState.idle),
          ]);
          run.pass(second);
          run.askAll([
            TurnBegan('t1', at: run.now),
            const Reported('t1', AgentState.working),
          ]);
          run.pass(second);
          run.askAll([
            TurnEnded('t1', at: run.now),
            const Reported('t1', AgentState.idle),
          ]);

          expect(run.phase, AgentPhase.resting);
        },
      );
    },
  );

  group(
    'Given a resting agent on "t1" your messages "first" and "second" were typed into, both answered,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')..ask(const YourMessage());
        final first = run.lastAsk;
        run.askAll([
          Sending('t1', ask: first, form: 'first'),
          LaneAnswered('t1', ask: first),
          const YourMessage(),
        ]);
        final secondAsk = run.lastAsk;
        run.askAll([
          Sending('t1', ask: secondAsk, form: 'second'),
          LaneAnswered('t1', ask: secondAsk),
        ]);
      });

      test(
        'when its transcript shows "first" taken, "second" queued, and the first turn ends, '
        'then only "second"\'s ask is open.',
        () {
          run.askAll([
            Took('t1', form: 'first', at: run.now),
            Took('t1', form: 'second', at: run.now, queued: true),
          ]);
          run.pass(second);
          run.ask(TurnEnded('t1', at: run.now));

          expect(
            [for (final it in run.record.liveAsks) it.form],
            ['second'],
          );
        },
      );

      test(
        'when its transcript shows "first" taken, "second" queued, the first turn ending, then "second" taken and its turn ending, '
        'then it is Resting.',
        () {
          run.askAll([
            Took('t1', form: 'first', at: run.now),
            Took('t1', form: 'second', at: run.now, queued: true),
          ]);
          run.pass(second);
          run.ask(TurnEnded('t1', at: run.now));
          run.pass(second);
          run.ask(Took('t1', form: 'second', at: run.now));
          run.pass(second);
          run.askAll([
            TurnEnded('t1', at: run.now),
            const Reported('t1', AgentState.idle),
          ]);

          expect(run.phase, AgentPhase.resting);
        },
      );

      test(
        'when its transcript shows both taken into one turn, and that turn ends, '
        'then it is Resting.',
        () {
          run.askAll([
            Took('t1', form: 'first', at: run.now),
            Took('t1', form: 'second', at: run.now),
          ]);
          run.pass(second);
          run.askAll([
            TurnEnded('t1', at: run.now),
            const Reported('t1', AgentState.idle),
          ]);

          expect(run.phase, AgentPhase.resting);
        },
      );

      test(
        'when its transcript shows "second" taken and its turn ends, no line of "first" in it, '
        'then it is Resting: "first" is superseded.',
        () {
          run.ask(Took('t1', form: 'second', at: run.now));
          run.pass(second);
          run.askAll([
            TurnEnded('t1', at: run.now),
            const Reported('t1', AgentState.idle),
          ]);

          expect(run.phase, AgentPhase.resting);
        },
      );

      test(
        'when its transcript shows "first" queued, then "second" taken and its turn ending, '
        'then "first"\'s ask is still open: one waiting in Claude\'s queue is never superseded.',
        () {
          run.askAll([
            Took('t1', form: 'first', at: run.now, queued: true),
            Took('t1', form: 'second', at: run.now),
          ]);
          run.pass(second);
          run.ask(TurnEnded('t1', at: run.now));

          expect(
            [for (final it in run.record.liveAsks) it.form],
            ['first'],
          );
        },
      );
    },
  );

  group(
    'Given an agent at work on "t1" your two messages "your message" were asked at once into, the first typed and queued in Claude\'s queue, then pulled back out of it by Up\'s line "pull-1", and the second typed and queued after,',
    () {
      late AgentRun run;
      late int secondAsk;
      late DateTime firstQueuedAt;

      setUp(() {
        run = AgentRun.workingOn('t1')..ask(const YourMessage());
        final first = run.lastAsk;
        run.ask(const YourMessage());
        secondAsk = run.lastAsk;
        run.pass(second);
        firstQueuedAt = run.now;
        run.askAll([
          Sending('t1', ask: first, form: 'your message'),
          LaneAnswered('t1', ask: first),
          Took('t1', form: 'your message', at: firstQueuedAt, queued: true),
        ]);
        run.pass(second);
        run.ask(
          Pulled(
            't1',
            form: 'your message',
            at: firstQueuedAt,
            line: 'pull-1',
          ),
        );
        run.pass(second);
        run.askAll([
          Sending('t1', ask: secondAsk, form: 'your message'),
          LaneAnswered('t1', ask: secondAsk),
          Took('t1', form: 'your message', at: run.now, queued: true),
        ]);
      });

      test(
        'when a start reads the line "pull-1" again, '
        'then the second\'s ask is still open: a line pulls one ask only.',
        () {
          run.ask(
            Pulled(
              't1',
              form: 'your message',
              at: firstQueuedAt,
              line: 'pull-1',
            ),
          );

          expect([for (final it in run.record.liveAsks) it.id], [secondAsk]);
        },
      );
    },
  );

  group(
    'Given a resting agent on "t1" a held message was typed into, hc answering it, its transcript showing none of it yet,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')..ask(const Held());
        final held = run.lastAsk;
        run.askAll([
          Sending('t1', ask: held, form: 'held message'),
          LaneAnswered('t1', ask: held),
        ]);
      });

      test(
        'when another message is held for it, '
        'then it is typed at once: one held typing waits for hc\'s answer to the last, not for its turn\'s proof.',
        () {
          final mark = run.effects.length;
          run.ask(const Held());

          expect(
            [
              for (final it in run.effects.sublist(mark).whereType<TypeIn>())
                it.what,
            ],
            [Typing.held],
          );
        },
      );
    },
  );

  group(
    'Given an agent on "t1" whose record, stored before S207, holds your message asked with no line known, its turn ended before hc answered, and the server restarted with hc saying "t1" is idle,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')..ask(const YourMessage());
        run.pass(second);
        run.askAll([
          const Reported('t1', AgentState.working),
          TurnEnded('t1', at: run.now),
          const Reported('t1', AgentState.idle),
        ]);
        run.restart([
          HcTerminal('t1', createdAt: run.now, status: AgentState.idle),
        ]);
      });

      test('when nothing else comes, '
          'then it is still Working: nothing proves its ask.', () {
        run.pass(const Duration(hours: 1));

        expect(run.phase, AgentPhase.working);
      });

      test(
        'when its transcript shows a message taken after it, whose line no ask knows, and that turn ends, '
        'then it is Resting: the first line after it took it, its form unknown (the coordinator\'s ruling).',
        () {
          run.askAll([
            Took('t1', form: 'a message', at: run.now),
            const Reported('t1', AgentState.working),
          ]);
          run.pass(second);
          run.askAll([
            TurnEnded('t1', at: run.now),
            const Reported('t1', AgentState.idle),
          ]);

          expect(run.phase, AgentPhase.resting);
        },
      );

      test(
        'when its transcript shows a message queued after it, whose line no ask knows, pulled back out of Claude\'s queue, '
        'then it is still Working: a pull proves nothing of an ask from before S207.',
        () {
          run.ask(
            Pulled('t1', form: 'a message', at: run.now, line: 'pull-1'),
          );

          expect(run.phase, AgentPhase.working);
        },
      );

      test(
        'when another agent\'s message goes in, its transcript shows it taken and its turn ends, '
        'then it is Resting: the earlier ask is superseded.',
        () {
          run.ask(const TheirMessage());
          final theirs = run.lastAsk;
          run.askAll([
            Sending('t1', ask: theirs, form: 'their message'),
            LaneAnswered('t1', ask: theirs),
            Took('t1', form: 'their message', at: run.now),
            const Reported('t1', AgentState.working),
          ]);
          run.pass(second);
          run.askAll([
            TurnEnded('t1', at: run.now),
            const Reported('t1', AgentState.idle),
          ]);

          expect(run.phase, AgentPhase.resting);
        },
      );
    },
  );

  group(
    'Given an agent on "t1" your message was typed into, hc answering it, no line of it read, and the server restarted with hc saying "t1" is idle,',
    () {
      late AgentRun run;
      late DateTime asked;

      setUp(() {
        run = AgentRun.restingOn('t1')..ask(const YourMessage());
        final yours = run.lastAsk;
        asked = run.now;
        run.askAll([
          Sending('t1', ask: yours, form: 'your message'),
          LaneAnswered('t1', ask: yours),
        ]);
        run.pass(second);
        run.restart([
          HcTerminal('t1', createdAt: run.now, status: AgentState.idle),
        ]);
      });

      test(
        'when its start reads its transcript at rest after a turn\'s end a second after it, '
        'then it is Resting, its ask closed unproven: it is carried forward no more (S296, R4).',
        () {
          run.ask(AsksRead('t1', endedAt: asked.add(second)));

          expect(
            [run.phase, run.record.asks.single.phase],
            [AgentPhase.resting, AskPhase.unproven],
          );
        },
      );

      test(
        'when its start reads its transcript at rest after a turn\'s end a second before it, '
        'then it is still Working: its line may still come.',
        () {
          run.ask(AsksRead('t1', endedAt: asked.subtract(second)));

          expect(
            [run.phase, run.record.asks.single.phase],
            [AgentPhase.working, AskPhase.typed],
          );
        },
      );
    },
  );

  test(
    'Given an agent on "t1" your message was typed into, hc answering it, no line of it read, and the server restarted with hc saying "t1" stopped on an error, '
    'when its start reads its transcript after a turn\'s end a second after it, '
    'then its ask is closed unproven: its box may be read as at rest (S853).',
    () {
      final run = AgentRun.restingOn('t1')..ask(const YourMessage());
      final yours = run.lastAsk;
      final asked = run.now;
      run
        ..askAll([
          Sending('t1', ask: yours, form: 'your message'),
          LaneAnswered('t1', ask: yours),
        ])
        ..pass(second)
        ..restart([
          HcTerminal('t1', createdAt: run.now, status: AgentState.error),
        ])
        ..ask(AsksRead('t1', endedAt: asked.add(second)));

      expect(
        run.record.asks.singleWhere((it) => it.id == yours).phase,
        AskPhase.unproven,
      );
    },
  );

  group(
    'Given an agent on "t1" your message was typed into, hc answering it, no line of it read, and the server restarted with hc saying "t1" is working,',
    () {
      late AgentRun run;
      late DateTime asked;

      setUp(() {
        run = AgentRun.restingOn('t1')..ask(const YourMessage());
        final yours = run.lastAsk;
        asked = run.now;
        run.askAll([
          Sending('t1', ask: yours, form: 'your message'),
          LaneAnswered('t1', ask: yours),
        ]);
        run.pass(second);
        run.restart([
          HcTerminal('t1', createdAt: run.now, status: AgentState.working),
        ]);
      });

      test(
        'when its start reads its transcript at rest after a turn\'s end a second after it, '
        'then its ask stays open: hc says it works on.',
        () {
          run.ask(AsksRead('t1', endedAt: asked.add(second)));

          expect(run.record.asks.single.phase, AskPhase.typed);
        },
      );

      test(
        'when its start reads its transcript at rest after a turn\'s end a second after it, and hc then says it works beside its turn\'s background shells, '
        'then its ask closes unproven: it rests as /compact takes it (S296, R4).',
        () {
          run.askAll([
            AsksRead('t1', endedAt: asked.add(second)),
            const Reported('t1', AgentState.working, shells: true),
          ]);

          expect(run.record.asks.single.phase, AskPhase.unproven);
        },
      );
    },
  );

  group(
    'Given an agent on "t1" your message was typed into, hc answering it, no line of it read, and the server restarted with hc saying "t1" is idle and a task\'s notice in Claude\'s queue,',
    () {
      late AgentRun run;
      late DateTime asked;

      setUp(() {
        run = AgentRun.restingOn('t1')..ask(const YourMessage());
        final yours = run.lastAsk;
        asked = run.now;
        run.askAll([
          Sending('t1', ask: yours, form: 'your message'),
          LaneAnswered('t1', ask: yours),
        ]);
        run.pass(second);
        run.restart([
          HcTerminal('t1', createdAt: run.now, status: AgentState.idle),
        ]);
        run.ask(const Queued('t1', queued: true));
      });

      test(
        'when its start reads its transcript after a turn\'s end a second after it, and its queue then empties with no word from hc, '
        'then its ask closes unproven: hc\'s word was at rest already (S296, R4).',
        () {
          run.askAll([
            AsksRead('t1', endedAt: asked.add(second)),
            const Queued('t1', queued: false),
          ]);

          expect(run.record.asks.single.phase, AskPhase.unproven);
        },
      );
    },
  );

  group(
    'Given an agent on "t1" your message was typed into, hc answering it, its transcript showing it in Claude\'s queue, and the server restarted with hc saying "t1" is idle,',
    () {
      late AgentRun run;
      late DateTime asked;

      setUp(() {
        run = AgentRun.workingOn('t1')..ask(const YourMessage());
        final yours = run.lastAsk;
        asked = run.now;
        run.askAll([
          Sending('t1', ask: yours, form: 'your message'),
          LaneAnswered('t1', ask: yours),
          Took('t1', form: 'your message', at: run.now, queued: true),
        ]);
        run.pass(second);
        run.restart([
          HcTerminal('t1', createdAt: run.now, status: AgentState.idle),
        ]);
      });

      test(
        'when its start reads its transcript at rest after a turn\'s end a second after it, '
        'then its ask stays open: a turn begun after it is queued takes it (S220).',
        () {
          run.ask(AsksRead('t1', endedAt: asked.add(second)));

          expect(
            [
              for (final it in run.record.asks)
                if (it.waiting) it.phase,
            ],
            [AskPhase.typed],
          );
        },
      );
    },
  );
}
