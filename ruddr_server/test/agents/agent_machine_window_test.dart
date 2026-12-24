import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// The auto-compact window a running Claude's settings save for the model
/// it runs on reaches its session at its rest (S596; docs/probes/
/// s596-probe.md): a running session takes its settings' windows as it
/// starts and keeps them, but by its own `/autocompact`. Its record types
/// that command once the window saved is another than its session's, never
/// mid-turn, nor while it waits on you, once for each window saved; one
/// that resumes starts with it already. hc and the transcript are told as
/// the service tells them: hc's answer to the typing, and its output.
void main() {
  const opus = 'claude-opus-5-6';
  const haiku = 'claude-haiku-5-5';
  const second = Duration(seconds: 1);

  /// [run]'s window typings into [terminal], in order (mechanics only).
  List<TypeIn> windowTypingsOf(AgentRun run, String terminal) => [
    for (final effect in run.effects)
      if (effect case TypeIn(
        what: Typing.window,
        terminal: final into,
      ) when into == terminal)
        effect,
  ];

  /// The window [run]'s latest window typing asked for (mechanics only).
  ({String? model, int tokens})? lastAskedOf(AgentRun run) =>
      run.record.asks.lastWhere((it) => it.what == Typing.window).window;

  /// A Claude launched on [terminal] while its settings saved [saved], on
  /// [model], its agent there reporting idle (mechanics only).
  AgentRun restingOn(
    String terminal, {
    required CompactWindows saved,
    required String model,
  }) {
    final run = AgentRun.launched()
      ..windows = saved
      ..model = model;
    return run..askAll([
      Launched(1, terminal),
      SessionKnown(terminal),
      Reported(terminal, AgentState.idle),
    ]);
  }

  /// [run]'s settings saving [saved] now, told (mechanics only).
  void saves(AgentRun run, CompactWindows saved) {
    run.windows = saved;
    run.ask(const WindowChanged());
  }

  /// [run]'s turn on [terminal] ending, its agent there reporting idle
  /// (mechanics only).
  void turnEnds(AgentRun run, String terminal) {
    run.pass(second);
    run.askAll([
      TurnEnded(terminal, at: run.now),
      Reported(terminal, AgentState.idle),
    ]);
  }

  group(
    'Given a resting Claude on "t1" on claude-opus-5-6, launched while its settings saved 600000 for it and 400000 for any other model,',
    () {
      late AgentRun run;

      setUp(() {
        run = restingOn(
          't1',
          saved: const CompactWindows({opus: 600000}, other: 400000),
          model: opus,
        );
      });

      test(
        'when its settings save 100000 for claude-opus-5-6, '
        'then its window is typed into "t1" once, for 100000 on claude-opus-5-6.',
        () {
          saves(run, const CompactWindows({opus: 100000}, other: 400000));

          expect(
            (windowTypingsOf(run, 't1').length, lastAskedOf(run)),
            (1, (model: opus, tokens: 100000)),
          );
        },
      );

      test(
        'when its settings save 100000 for claude-haiku-5-5, another model, '
        'then nothing is typed into "t1".',
        () {
          saves(
            run,
            const CompactWindows({opus: 600000, haiku: 100000}, other: 400000),
          );

          expect(windowTypingsOf(run, 't1'), isEmpty);
        },
      );

      test(
        'when its settings are told with the windows it launched with, '
        'then nothing is typed into "t1": its session runs with them already.',
        () {
          saves(run, const CompactWindows({opus: 600000}, other: 400000));

          expect(windowTypingsOf(run, 't1'), isEmpty);
        },
      );

      test(
        'when its settings save 100000 for claude-opus-5-6 while the subscription it runs on has no room, '
        'then nothing is typed into "t1": Ruddr types nothing of its own into it until it has.',
        () {
          run.subscriptionOut = true;
          saves(run, const CompactWindows({opus: 100000}, other: 400000));

          expect(windowTypingsOf(run, 't1'), isEmpty);
        },
      );

      test(
        'when its settings save 100000 and then 200000 for claude-opus-5-6, hc answering neither typing yet, '
        'then its window is typed into "t1" once, for 100000: one asked is open.',
        () {
          saves(run, const CompactWindows({opus: 100000}, other: 400000));
          saves(run, const CompactWindows({opus: 200000}, other: 400000));

          expect(
            (windowTypingsOf(run, 't1').length, lastAskedOf(run)),
            (1, (model: opus, tokens: 100000)),
          );
        },
      );

      test(
        'when its settings save 100000 for claude-opus-5-6, hc takes its typing, and it rests again after a turn, '
        'then its window is typed into "t1" once: once for each window saved.',
        () {
          saves(run, const CompactWindows({opus: 100000}, other: 400000));
          run.ask(LaneAnswered('t1', ask: run.lastAsk));
          run.askAll([
            const Typed('t1'),
            const LaneAnswered('t1'),
            const Reported('t1', AgentState.working),
          ]);
          turnEnds(run, 't1');

          expect(windowTypingsOf(run, 't1'), hasLength(1));
        },
      );

      test(
        'when its settings save 100000 for claude-opus-5-6, hc takes its typing, and its output reads 100000, '
        'then its session runs with 100000 on claude-opus-5-6, and 400000 on any other model still.',
        () {
          saves(run, const CompactWindows({opus: 100000}, other: 400000));
          run.askAll([
            LaneAnswered('t1', ask: run.lastAsk),
            const WindowRead('t1', 100000),
          ]);

          expect(
            (
              run.record.liveTerminal?.windows?.of(opus),
              run.record.liveTerminal?.windows?.of(haiku),
            ),
            (100000, 400000),
          );
        },
      );

      test(
        'when its settings save 100000 for claude-opus-5-6, hc refuses its typing, and it rests again after a turn, '
        'then its window is typed into "t1" twice, the second at that rest.',
        () {
          saves(run, const CompactWindows({opus: 100000}, other: 400000));
          run.ask(NotTyped('t1', ask: run.lastAsk));
          final afterRefusal = windowTypingsOf(run, 't1').length;
          run.askAll([
            const Typed('t1'),
            const LaneAnswered('t1'),
            const Reported('t1', AgentState.working),
          ]);
          turnEnds(run, 't1');

          expect(
            (afterRefusal, windowTypingsOf(run, 't1').length),
            (1, 2),
          );
        },
      );
    },
  );

  group(
    'Given a working Claude on "t1" on claude-opus-5-6, launched while its settings saved 600000 for it,',
    () {
      late AgentRun run;

      setUp(() {
        run =
            restingOn(
              't1',
              saved: const CompactWindows({opus: 600000}, other: 400000),
              model: opus,
            )..askAll([
              const Typed('t1'),
              const LaneAnswered('t1'),
              const Reported('t1', AgentState.working),
            ]);
      });

      test(
        'when its settings save 100000 for claude-opus-5-6, '
        'then nothing is typed into "t1" mid-turn.',
        () {
          saves(run, const CompactWindows({opus: 100000}, other: 400000));

          expect(windowTypingsOf(run, 't1'), isEmpty);
        },
      );

      test(
        'when its settings save 100000 for claude-opus-5-6 and its turn ends, '
        'then its window is typed into "t1" once, at that rest, for 100000.',
        () {
          saves(run, const CompactWindows({opus: 100000}, other: 400000));
          turnEnds(run, 't1');

          expect(
            (windowTypingsOf(run, 't1').length, lastAskedOf(run)),
            (1, (model: opus, tokens: 100000)),
          );
        },
      );

      test(
        'when its settings save 100000 and then 200000 for claude-opus-5-6, and its turn ends, '
        'then its window is typed into "t1" once, for 200000, the newest.',
        () {
          saves(run, const CompactWindows({opus: 100000}, other: 400000));
          saves(run, const CompactWindows({opus: 200000}, other: 400000));
          turnEnds(run, 't1');

          expect(
            (windowTypingsOf(run, 't1').length, lastAskedOf(run)),
            (1, (model: opus, tokens: 200000)),
          );
        },
      );
    },
  );

  group(
    'Given a Claude on "t1" on claude-opus-5-6 whose Allow? waits for you, launched while its settings saved 600000 for it,',
    () {
      late AgentRun run;

      setUp(() {
        run =
            restingOn(
              't1',
              saved: const CompactWindows({opus: 600000}, other: 400000),
              model: opus,
            )..askAll([
              const Typed('t1'),
              const LaneAnswered('t1'),
              const Reported('t1', AgentState.working),
              const Reported('t1', AgentState.blocked, asks: true),
            ]);
      });

      test(
        'when its settings save 100000 for claude-opus-5-6, '
        'then nothing is typed into "t1" while it waits on you.',
        () {
          saves(run, const CompactWindows({opus: 100000}, other: 400000));

          expect(windowTypingsOf(run, 't1'), isEmpty);
        },
      );

      test(
        'when its settings save 100000 for claude-opus-5-6, you answer, and its turn ends, '
        'then its window is typed into "t1" once, at that rest.',
        () {
          saves(run, const CompactWindows({opus: 100000}, other: 400000));
          run.ask(const Reported('t1', AgentState.working));
          turnEnds(run, 't1');

          expect(windowTypingsOf(run, 't1'), hasLength(1));
        },
      );
    },
  );

  group(
    'Given a Claude on claude-opus-5-6 paused from "t1", launched while its settings saved 600000 for it,',
    () {
      late AgentRun run;

      setUp(() {
        run = restingOn(
          't1',
          saved: const CompactWindows({opus: 600000}, other: 400000),
          model: opus,
        );
        run.ask(const Pause(why: PauseCause.you));
        run.askAll([
          PauseCompacts(run.attempt, compacts: false),
          const ProcessEnded('t1'),
        ]);
      });

      test(
        'when its settings save 100000 for claude-opus-5-6, '
        'then nothing is typed: it runs no session.',
        () {
          saves(run, const CompactWindows({opus: 100000}, other: 400000));

          expect(
            [
              for (final effect in run.effects)
                if (effect case TypeIn(what: Typing.window)) effect,
            ],
            isEmpty,
          );
        },
      );

      group(
        'when its settings save 100000 for claude-opus-5-6, you resume it on "t2", and its agent there reports idle,',
        () {
          setUp(() {
            saves(run, const CompactWindows({opus: 100000}, other: 400000));
            run.ask(const Resume());
            run.askAll([
              Launched(run.attempt, 't2'),
              const SessionKnown('t2'),
              const Reported('t2', AgentState.idle),
            ]);
          });

          test(
            'then its session on "t2" runs with 100000 on claude-opus-5-6, as it started with it.',
            () {
              expect(run.record.liveTerminal?.windows?.of(opus), 100000);
            },
          );

          test('then nothing is typed into "t2".', () {
            expect(windowTypingsOf(run, 't2'), isEmpty);
          });
        },
      );
    },
  );

  group(
    'Given a resting Claude on "t1" on claude-opus-5-6, whose launch no server since S596 saw, and its settings saving 600000 for it,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..windows = const CompactWindows({opus: 600000}, other: 400000)
          ..model = opus;
      });

      test(
        'when the rules look again, '
        'then its window is typed into "t1" once, for 600000: its session\'s own is known by its command alone.',
        () {
          run.ask(const WindowChanged());

          expect(
            (windowTypingsOf(run, 't1').length, lastAskedOf(run)),
            (1, (model: opus, tokens: 600000)),
          );
        },
      );
    },
  );

  group(
    'Given a resting Claude on "t1" on claude-opus-5-6, launched while its settings saved 600000 for it and 400000 for any other model, whose session moves to claude-haiku-5-5,',
    () {
      late AgentRun run;

      setUp(() {
        run = restingOn(
          't1',
          saved: const CompactWindows({opus: 600000}, other: 400000),
          model: opus,
        )..model = haiku;
      });

      test(
        'when the rules look again, '
        'then nothing is typed into "t1": its session took claude-haiku-5-5\'s 400000 as it started.',
        () {
          run.ask(const WindowChanged());

          expect(windowTypingsOf(run, 't1'), isEmpty);
        },
      );
    },
  );

  group(
    'Given a resting Claude on "t1" on claude-opus-5-6, launched while its settings saved 200000 for every model and none for claude-opus-5-6 itself,',
    () {
      late AgentRun run;

      setUp(() {
        run = restingOn(
          't1',
          saved: const CompactWindows({}, other: 200000),
          model: opus,
        );
      });

      test(
        'when they save 300000 for every model, '
        'then nothing is typed into "t1": Claude would save it back as claude-opus-5-6\'s own (S596, round 1, 1 A).',
        () {
          saves(run, const CompactWindows({}, other: 300000));

          expect(windowTypingsOf(run, 't1'), isEmpty);
        },
      );
    },
  );

  group(
    'Given a resting Claude on "t1" on claude-opus-5-6, whose launch no server since S596 saw, and its settings saving 200000 for every model and none for claude-opus-5-6 itself,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..windows = const CompactWindows({}, other: 200000)
          ..model = opus;
      });

      test(
        'when the rules look again, '
        'then nothing is typed into "t1" (S596, round 1, 1 A).',
        () {
          run.ask(const WindowChanged());

          expect(windowTypingsOf(run, 't1'), isEmpty);
        },
      );
    },
  );

  group(
    'Given a resting Claude on "t1" on claude-opus-5-6, launched while its settings saved 600000 for it, '
    'and its window of 100000 typed before the server restarted, with hc yet to answer,',
    () {
      late AgentRun run;

      setUp(() {
        run = restingOn(
          't1',
          saved: const CompactWindows({opus: 600000}),
          model: opus,
        );
        saves(run, const CompactWindows({opus: 100000}));
        run.restart([
          HcTerminal(
            't1',
            attempt: 1,
            status: AgentState.idle,
            createdAt: run.now,
          ),
        ]);
      });

      test(
        'when a turn of its ends and its agent rests, '
        'then its window is typed into "t1" again, for 100000.',
        () {
          run.ask(const Reported('t1', AgentState.working));
          turnEnds(run, 't1');

          expect(
            (windowTypingsOf(run, 't1').length, lastAskedOf(run)),
            (2, (model: opus, tokens: 100000)),
          );
        },
      );

      test(
        'when its settings save 200000 for it, '
        'then its window is typed into "t1" at once, for 200000.',
        () {
          saves(run, const CompactWindows({opus: 200000}));

          expect(
            (windowTypingsOf(run, 't1').length, lastAskedOf(run)),
            (2, (model: opus, tokens: 200000)),
          );
        },
      );
    },
  );

  group(
    'Given a resting Claude on "t1" on claude-opus-5-6, launched while its settings saved 600000 for it, '
    'and its window of 100000 gone in as hc said, its output written while no server ran,',
    () {
      late AgentRun run;

      setUp(() {
        run = restingOn(
          't1',
          saved: const CompactWindows({opus: 600000}),
          model: opus,
        );
        saves(run, const CompactWindows({opus: 100000}));
        final ask = run.record.asks
            .lastWhere((it) => it.what == Typing.window)
            .id;
        run.askAll([Typed('t1', ask: ask), LaneAnswered('t1', ask: ask)]);
        run.restart([
          HcTerminal(
            't1',
            attempt: 1,
            status: AgentState.idle,
            createdAt: run.now,
          ),
        ]);
      });

      test(
        'when a turn of its ends and its agent rests, '
        'then its window is typed into "t1" again, for 100000, so that its output tells it.',
        () {
          run.ask(const Reported('t1', AgentState.working));
          turnEnds(run, 't1');

          expect(
            (windowTypingsOf(run, 't1').length, lastAskedOf(run)),
            (2, (model: opus, tokens: 100000)),
          );
        },
      );
    },
  );
}
