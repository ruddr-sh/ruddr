import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// A message no line of its agent's transcript shows (S752), in the agent's
/// record: once the server saw that its agent took it, as [TookUnseen] says,
/// its ask closes, the agent rests, and what you sent stands in its chat, as
/// [WentInUnseen] has the server draw it. So does one closed any other way
/// with no line that draws it.
void main() {
  const second = Duration(seconds: 1);

  /// What [run] asked the server to draw, as its store would have it.
  List<WentInUnseen> unseenOf(AgentRun run) =>
      run.effects.whereType<WentInUnseen>().toList();

  group(
    'Given an agent at rest on "t1", your message typed into it as app-1, hc answering it, no line of it read,',
    () {
      late AgentRun run;
      late DateTime asked;
      late int ask;

      setUp(() {
        run = AgentRun.restingOn('t1')..ask(const YourMessage());
        ask = run.lastAsk;
        asked = run.now;
        run
          ..askAll([
            Sending('t1', ask: ask, form: 'your message', send: 'app-1'),
            LaneAnswered('t1', ask: ask),
          ])
          ..pass(second);
      });

      test('when its agent is seen to have taken it with no line, '
          'then it is Resting.', () {
        run.ask(TookUnseen('t1', ask: ask));

        expect(run.phase, AgentPhase.resting);
      });

      test('when its agent is seen to have taken it with no line, '
          'then app-1 stands in its chat, as it was typed.', () {
        run.ask(TookUnseen('t1', ask: ask));

        expect(
          [for (final it in unseenOf(run)) (it.ask, it.send, it.at)],
          [(ask, 'app-1', asked)],
        );
      });

      test(
        'when hc says it works, and its agent is seen to have taken it with no line, '
        'then nothing of it stands in its chat yet: its line may be on its way.',
        () {
          run.askAll([
            const Reported('t1', AgentState.working),
            TookUnseen('t1', ask: ask),
          ]);

          expect(unseenOf(run), isEmpty);
        },
      );

      test('when its transcript shows it taken, its turn ended, '
          'then its own line draws app-1.', () {
        run
          ..ask(Took('t1', form: 'your message', at: run.now, line: 'line-1'))
          ..pass(second)
          ..ask(TurnEnded('t1', at: run.now));

        expect(
          [
            for (final it in run.effects)
              if (it is SendTyped || it is WentInUnseen) it,
          ],
          [const SendTyped('app-1', 'line-1')],
        );
      });

      test(
        'when its transcript shows it, a command its agent ran itself, on a line that draws nothing, '
        'then app-1 stands in its chat, no other line looked for.',
        () {
          run.ask(
            Took(
              't1',
              form: 'your message',
              at: run.now,
              line: 'line-1',
              whole: true,
              draws: false,
            ),
          );

          expect(
            [for (final it in unseenOf(run)) (it.send, it.after)],
            [('app-1', null)],
          );
        },
      );

      test(
        'when your next message, as app-2, is taken by its line, '
        'then app-1 stands in its chat, and app-2 by its line.',
        () {
          run.ask(const YourMessage());
          final next = run.lastAsk;
          run
            ..askAll([
              Sending('t1', ask: next, form: 'the next', send: 'app-2'),
              LaneAnswered('t1', ask: next),
            ])
            ..pass(second)
            ..ask(Took('t1', form: 'the next', at: run.now, line: 'line-2'));

          expect(
            [
              for (final it in run.effects)
                if (it
                    case SendTyped(:final send) || WentInUnseen(:final send?))
                  (it is SendTyped, send),
            ],
            [(true, 'app-2'), (false, 'app-1')],
          );
        },
      );

      test(
        'when the server starts again and reads a turn\'s end past it with no line of it, '
        'then its ask stays open: its agent\'s box tells, once the server looks.',
        () {
          run
            ..restart([
              HcTerminal('t1', createdAt: run.now, status: AgentState.idle),
            ])
            ..ask(AsksRead('t1', endedAt: run.now));

          expect(run.record.liveAsks.single.send, 'app-1');
        },
      );

      test(
        'when hc says it works beside its turn\'s background shells, and its agent is seen to have taken it with no line, '
        'then app-1 stands in its chat.',
        () {
          run.askAll([
            const Reported('t1', AgentState.working, shells: true),
            TookUnseen('t1', ask: ask),
          ]);

          expect([for (final it in unseenOf(run)) it.send], ['app-1']);
        },
      );

      test('when it is found left in its agent\'s box, '
          'then nothing of it stands in its chat.', () {
        run.ask(LeftInBox('t1', ask: ask));

        expect(unseenOf(run), isEmpty);
      });

      test('when its terminal ends, '
          'then nothing of it stands in its chat.', () {
        run.ask(const ProcessEnded('t1'));

        expect(unseenOf(run), isEmpty);
      });
    },
  );

  test(
    'Given an agent at rest on "t1", your message typed into it, hc\'s answer lost, '
    'when the server starts again and its agent is seen to have taken it with no line, '
    'then its ask stays open: nothing says it was typed.',
    () {
      final run = AgentRun.restingOn('t1')..ask(const YourMessage());
      final ask = run.lastAsk;
      run
        ..askAll([
          Sending('t1', ask: ask, form: 'your message', send: 'app-1'),
          LaneAnswered('t1', ask: ask, unsure: true),
        ])
        ..restart([
          HcTerminal('t1', createdAt: run.now, status: AgentState.idle),
        ])
        ..ask(TookUnseen('t1', ask: ask));

      expect(
        run.record.asks.singleWhere((it) => it.id == ask).phase,
        AskPhase.typed,
      );
    },
  );

  test(
    'Given an agent at rest on "t1", your message typed into it as app-1, hc\'s answer lost, '
    'when your next message, as app-2, is taken by its line, '
    'then nothing of app-1 stands in its chat: nothing says it was typed.',
    () {
      final run = AgentRun.restingOn('t1')..ask(const YourMessage());
      run
        ..askAll([
          Sending('t1', ask: run.lastAsk, form: 'your message', send: 'app-1'),
          LaneAnswered('t1', ask: run.lastAsk, unsure: true),
        ])
        ..pass(second)
        ..ask(const YourMessage())
        ..askAll([
          Sending('t1', ask: run.lastAsk, form: 'the next', send: 'app-2'),
          LaneAnswered('t1', ask: run.lastAsk),
        ])
        ..pass(second)
        ..ask(Took('t1', form: 'the next', at: run.now, line: 'line-2'));

      expect(unseenOf(run), isEmpty);
    },
  );

  test(
    'Given an agent launched on "t1", a message that waited for it typed in as it first rests, no line of it read, '
    'when the server starts again and reads a turn\'s end past it with no line of it, '
    'then its ask stays open: its agent\'s box tells, once the server looks.',
    () {
      final run = AgentRun.launched()
        ..askAll([
          const YourMessage(),
          const Launched(1, 't1'),
          const Reported('t1', AgentState.idle),
        ]);
      run
        ..askAll([
          Sending('t1', ask: run.lastAsk, form: 'your message'),
          LaneAnswered('t1', ask: run.lastAsk),
        ])
        ..pass(second)
        ..restart([
          HcTerminal('t1', createdAt: run.now, status: AgentState.idle),
        ])
        ..ask(AsksRead('t1', endedAt: run.now));

      expect(
        [for (final it in run.record.liveAsks) (it.what, it.phase)],
        [(Typing.held, AskPhase.typed)],
      );
    },
  );

  group(
    'Given an agent at work on "t1", your message typed into it a second in, hc answering it, no line of it read,',
    () {
      late AgentRun run;
      late int ask;

      setUp(() {
        run = AgentRun.restingOn('t1');
        run
          ..ask(TurnBegan('t1', at: run.now))
          ..ask(const Reported('t1', AgentState.working))
          ..pass(second)
          ..ask(const YourMessage());
        ask = run.lastAsk;
        run
          ..askAll([
            Sending('t1', ask: ask, form: 'your message', send: 'app-1'),
            LaneAnswered('t1', ask: ask),
          ])
          ..pass(second);
      });

      test(
        'when that turn ends, and its agent, at rest, is seen to have taken it with no line, '
        'then it stands in its chat as that turn ended.',
        () {
          final ended = run.now;
          run
            ..askAll([
              TurnEnded('t1', at: ended),
              const Reported('t1', AgentState.idle),
            ])
            ..pass(second)
            ..ask(TookUnseen('t1', ask: ask));

          expect([for (final it in unseenOf(run)) it.at], [ended]);
        },
      );

      test(
        'when that turn ends, one more begins and ends, and its agent, at rest, is seen to have taken it with no line, '
        'then it stands in its chat before that last turn.',
        () {
          run.ask(TurnEnded('t1', at: run.now));
          run.pass(second);
          final begun = run.now;
          run
            ..ask(TurnBegan('t1', at: begun))
            ..pass(second)
            ..askAll([
              TurnEnded('t1', at: run.now),
              const Reported('t1', AgentState.idle),
              TookUnseen('t1', ask: ask),
            ]);

          expect(
            [for (final it in unseenOf(run)) it.at.isBefore(begun)],
            [true],
          );
        },
      );
    },
  );
}
