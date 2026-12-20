import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// A resume owes its session's loop at its own pace, which Claude drops on
/// a resume (S532; goals.md, A resume brings each back as it ran; goals/p1
/// A): a launch that resumes a session whose terminal before it had a wake
/// pending as it ended, or owed that loop still, types `/loop <its words>`
/// once its agent first rests there, once. Its line taken, or a wake its
/// agent set there, and it's owed no more. hc and the transcript are told
/// as the service tells them.
void main() {
  const due = '2026-11-21T09:05:00.000Z';
  const later = '2026-11-21T09:10:00.000Z';

  /// The loop typings [run] asked of [terminal], in order (mechanics
  /// only).
  List<TypeIn> loopTypingsOf(AgentRun run, String terminal) => [
    for (final effect in run.effects)
      if (effect case TypeIn(
        what: Typing.loop,
        terminal: final into,
      ) when into == terminal)
        effect,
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

  /// [run], resting on [from], paused, its terminal ended (mechanics only).
  void pause(AgentRun run, String from) {
    run.ask(const Pause(why: PauseCause.you));
    run.askAll([
      PauseCompacts(run.attempt, compacts: false),
      ProcessEnded(from),
    ]);
  }

  /// [run] resumed by you on [into], its agent there reporting idle
  /// (mechanics only).
  void resumeOn(AgentRun run, String into) {
    run.ask(const Resume());
    run.askAll([
      Launched(run.attempt, into),
      SessionKnown(into),
      Reported(into, AgentState.idle),
    ]);
  }

  /// [run] sent your message, which resumes it on [into], its agent there
  /// reporting idle (mechanics only).
  void messageResumesOn(AgentRun run, String into) {
    run.ask(const YourMessage());
    run.askAll([
      Launched(run.attempt, into),
      SessionKnown(into),
      Reported(into, AgentState.idle),
    ]);
  }

  /// [run]'s held typing into [terminal], of your message [words], gone
  /// in and taken there, its agent working on it (mechanics only).
  void takesHeld(AgentRun run, String terminal, String words) {
    final held = run.lastAsk;
    run.askAll([
      Sending(terminal, ask: held, form: words),
      HeldGone(run.lastBatch),
      LaneAnswered(terminal, ask: held),
      Took(terminal, form: words, at: run.now),
      Reported(terminal, AgentState.working),
    ]);
  }

  group(
    'Given a resting Claude on "t1" whose loop at its own pace has its wake pending, due at 09:05, paused,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..ask(const BackgroundRead('t1', running: {}, wakes: {due}));
        pause(run, 't1');
      });

      test(
        'when you resume it on "t2" and its agent reports idle, '
        'then its loop is typed into "t2" once, as a turn of its own (goals/p1 A).',
        () {
          resumeOn(run, 't2');

          expect(
            (
              loopTypingsOf(run, 't2').length,
              run.record.liveAsks.single.isTurn,
            ),
            (1, true),
          );
        },
      );

      test(
        'when you resume it on "t2", whose process ends before it reports, and you resume it again on "t3", whose agent reports idle, '
        'then its loop, owed still, is typed into "t3" once.',
        () {
          run.ask(const Resume());
          run.askAll([
            Launched(run.attempt, 't2'),
            const ProcessEnded('t2', exitCode: 1),
          ]);
          resumeOn(run, 't3');

          expect(loopTypingsOf(run, 't3'), hasLength(1));
        },
      );

      test(
        'when you resume it on "t2" while the subscription it runs on has no room, and its agent reports idle, '
        'then no loop is typed into "t2": Ruddr types nothing of its own into it until it has.',
        () {
          run.subscriptionOut = true;
          resumeOn(run, 't2');

          expect(loopTypingsOf(run, 't2'), isEmpty);
        },
      );

      test(
        'when you resume it on "t2", the server restarts before its agent there reports, it reports idle, and its tasks read show a wake its agent set there, '
        'then no loop is typed into "t2": its agent set its loop again itself.',
        () {
          run.ask(const Resume());
          run.askAll([Launched(run.attempt, 't2'), SessionKnown('t2')]);
          run.restart([
            HcTerminal('t2', createdAt: run.now, status: AgentState.idle),
          ]);
          run.askAll([
            const Reported('t2', AgentState.idle),
            const BackgroundRead('t2', running: {}, wakes: {later}),
          ]);

          expect(loopTypingsOf(run, 't2'), isEmpty);
        },
      );

      test(
        'when you resume it on "t2", its agent reports idle, Ruddr finds no words of its loop to type, and its agent works and rests again, '
        'then its loop was asked of "t2" once only.',
        () {
          resumeOn(run, 't2');
          run.askAll([
            NotTyped('t2', ask: run.lastAsk, waits: false),
            const Reported('t2', AgentState.working),
            const Reported('t2', AgentState.idle),
          ]);

          expect(loopTypingsOf(run, 't2'), hasLength(1));
        },
      );

      test(
        'when you send it "Go on.", which resumes it on "t2", and its agent there reports idle, '
        'then your message alone goes into "t2": its loop waits for your message\'s turn to end.',
        () {
          messageResumesOn(run, 't2');

          expect(typingsOf(run, 't2'), [Typing.held]);
        },
      );

      test(
        'when you send it "Go on.", which resumes it on "t2", its agent there reports idle, and your message\'s turn ends, '
        'then its loop is typed into "t2" once, after your message (goals/p1 A).',
        () {
          messageResumesOn(run, 't2');
          takesHeld(run, 't2', 'Go on.');
          run.askAll([
            TurnEnded('t2', at: run.now),
            const Reported('t2', AgentState.idle),
          ]);

          expect(typingsOf(run, 't2'), [Typing.held, Typing.loop]);
        },
      );

      test(
        'when you send it "Go on.", which resumes it on "t2", its agent there reports idle, sets its next wake in your message\'s turn, and that turn ends, '
        'then no loop is typed into "t2": its agent set its loop again itself.',
        () {
          messageResumesOn(run, 't2');
          takesHeld(run, 't2', 'Go on.');
          run.askAll([
            const BackgroundRead('t2', running: {}, wakes: {later}),
            TurnEnded('t2', at: run.now),
            const Reported('t2', AgentState.idle),
          ]);

          expect(typingsOf(run, 't2'), [Typing.held]);
        },
      );

      test(
        'when you send it "Go on.", which resumes it on "t2", its agent there reports idle, you pause it in your message\'s turn, that turn ends, its process ends, and you resume it on "t3", whose agent reports idle, '
        'then its loop is typed into "t3" once, and none into "t2" as it paused.',
        () {
          messageResumesOn(run, 't2');
          takesHeld(run, 't2', 'Go on.');
          run.ask(const Pause(why: PauseCause.you));
          run.askAll([
            TurnEnded('t2', at: run.now),
            const Reported('t2', AgentState.idle),
            PauseCompacts(run.attempt, compacts: false),
            const ProcessEnded('t2'),
          ]);
          resumeOn(run, 't3');

          expect(
            (loopTypingsOf(run, 't2').length, loopTypingsOf(run, 't3').length),
            (0, 1),
          );
        },
      );
    },
  );

  group(
    'Given a resting Claude on "t1" whose loop at its own pace has its wake pending, paused, resumed on "t2", its loop typed there,',
    () {
      late AgentRun run;
      late int loop;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..ask(const BackgroundRead('t1', running: {}, wakes: {due}));
        pause(run, 't1');
        resumeOn(run, 't2');
        loop = run.lastAsk;
        run.askAll([
          Sending('t2', ask: loop, form: '/loop check the build'),
          LaneAnswered('t2', ask: loop),
          const Reported('t2', AgentState.working),
        ]);
      });

      test(
        'when its line is taken and its turn ends, and you pause it and resume it on "t3", its agent there reporting idle, '
        'then no loop is typed into "t3": it was set again, and its agent set no wake since.',
        () {
          run.askAll([
            Took('t2', form: '/loop check the build', at: run.now, line: 'l2'),
            TurnEnded('t2', at: run.now),
            const Reported('t2', AgentState.idle),
          ]);
          pause(run, 't2');
          resumeOn(run, 't3');

          expect(loopTypingsOf(run, 't3'), isEmpty);
        },
      );

      test(
        'when its agent sets its next wake, its line is taken and its turn ends, and you pause it and resume it on "t3", its agent there reporting idle, '
        'then its loop is typed into "t3" once: the wake pending owes it again.',
        () {
          run.askAll([
            Took('t2', form: '/loop check the build', at: run.now, line: 'l2'),
            const BackgroundRead('t2', running: {}, wakes: {due}),
            TurnEnded('t2', at: run.now),
            const Reported('t2', AgentState.idle),
          ]);
          pause(run, 't2');
          resumeOn(run, 't3');

          expect(loopTypingsOf(run, 't3'), hasLength(1));
        },
      );
    },
  );

  group(
    'Given a resting Claude on "t1" whose cron loop is set, its wakes none, paused,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..ask(
            const BackgroundRead('t1', running: {}, crons: {'bf38a3fb'}),
          );
        pause(run, 't1');
      });

      test(
        'when you resume it on "t2" and its agent reports idle, '
        'then no loop is typed into "t2": its cron loop comes back with its session.',
        () {
          resumeOn(run, 't2');

          expect(loopTypingsOf(run, 't2'), isEmpty);
        },
      );
    },
  );
}
