import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart';
import '../chats/support/resume_world.dart' show claudeApiError;
import '../hc/support/waits.dart' show until, untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/held_reads.dart';
import 'support/figures_world.dart';

/// A subscription's figures are as old as the answer they came with (S823):
/// Claude's status line tells no time of them, and is drawn again long after
/// them, so the newest answer's stand, whichever agent draws last. Every
/// agent here is on Main unless said, whose five hours end at 21:00.
void main() {
  withServerpod('Figures dated by their answers', (
    sessionBuilder,
    endpoints,
  ) {
    DateTime at(int hour, int minute, [int second = 0]) =>
        DateTime.utc(2026, 12, 27, hour, minute, second);
    final fiveHoursEnd = at(21, 0);
    final weekEnd = DateTime.utc(2027, 1, 1, 12);

    group(
      'Given an agent at rest since 16:14, whose line drew 24% of the five hours at 16:13:30 and 25% at 16:14, within the minute of its label, '
      'and a server started since, on which another agent\'s answer of 16:37 brought 61%,',
      () {
        late FiguresWorld world;
        late AgentView atRest;

        setUp(() async {
          final before = await FiguresWorld.start(
            sessionBuilder,
            now: at(16, 13),
          );
          atRest = await before.agent(answered: [at(16, 13, 30), at(16, 14)]);
          for (final (drawn, used) in [
            (at(16, 13, 30), 24),
            (at(16, 14), 25),
          ]) {
            await before.draws(
              atRest,
              at: drawn,
              fiveHours: used,
              fiveHoursEnd: fiveHoursEnd,
              week: 44,
              weekEnd: weekEnd,
            );
          }
          await before.close();
          world = await FiguresWorld.start(
            sessionBuilder,
            now: at(16, 21),
            after: before,
          );
          final atWork = await world.agent(answered: [at(16, 37)]);
          await world.draws(
            atWork,
            at: at(16, 37),
            fiveHours: 61,
            fiveHoursEnd: fiveHoursEnd,
            week: 49,
            weekEnd: weekEnd,
          );
        });

        test(
          'when the one at rest draws its line again at 16:37:40, still at 25%, '
          'then Providers shows 61%, read at 16:37.',
          () async {
            await world.draws(
              atRest,
              at: at(16, 37, 40),
              fiveHours: 25,
              fiveHoursEnd: fiveHoursEnd,
              week: 44,
              weekEnd: weekEnd,
            );
            final shown = await world.shown(UsageWindowKind.fiveHours);

            expect((shown.usedPercent, shown.readAt), (61, at(16, 37)));
          },
        );
      },
    );

    group(
      'Given an agent in a command since its answer of 16:14, whose line at 25% of the five hours never reached the server, '
      'and another\'s answer of 16:37, which brought 61%,',
      () {
        late FiguresWorld world;
        late AgentView inCommand;

        setUp(() async {
          world = await FiguresWorld.start(sessionBuilder, now: at(16, 10));
          inCommand = await world.agent(answered: [at(16, 10)]);
          await world.draws(
            inCommand,
            at: at(16, 10),
            fiveHours: 20,
            fiveHoursEnd: fiveHoursEnd,
            week: 44,
            weekEnd: weekEnd,
          );
          await world.writes(inCommand, [
            claudeReply(
              'long-asks',
              'Now the tests.',
              at(16, 14),
              tokens: 21000,
            ),
            claudeCommandCall('long', 'dart test', at(16, 14)),
          ]);
          final other = await world.agent(answered: [at(16, 37)]);
          await world.draws(
            other,
            at: at(16, 37),
            fiveHours: 61,
            fiveHoursEnd: fiveHoursEnd,
            week: 49,
            weekEnd: weekEnd,
          );
        });

        test(
          'when the command ends at 16:37:40 and its line is drawn at 25%, '
          'then Providers shows 61%.',
          () async {
            await world.writes(inCommand, [
              claudeCommandEnded('long', 'All tests passed.', at(16, 37, 40)),
            ]);
            await world.draws(
              inCommand,
              at: at(16, 37, 40),
              fiveHours: 25,
              fiveHoursEnd: fiveHoursEnd,
              week: 44,
              weekEnd: weekEnd,
            );
            final shown = await world.shown(UsageWindowKind.fiveHours);

            expect(shown.usedPercent, 61);
          },
        );
      },
    );

    group(
      'Given an agent whose answer of 16:37 brought 61% of the five hours, and the subscription reset by hand since,',
      () {
        late FiguresWorld world;
        late AgentView agent;

        setUp(() async {
          world = await FiguresWorld.start(sessionBuilder, now: at(16, 37));
          agent = await world.agent(answered: [at(16, 37)]);
          await world.draws(
            agent,
            at: at(16, 37),
            fiveHours: 61,
            fiveHoursEnd: fiveHoursEnd,
            week: 49,
            weekEnd: weekEnd,
          );
        });

        test(
          'when its answer of 16:40 brings 3%, '
          'then Providers shows 3% at once.',
          () async {
            await world.writes(agent, [
              claudeReply(
                'reset',
                'Low water at noon.',
                at(16, 40),
                tokens: 21000,
              ),
            ]);
            await world.draws(
              agent,
              at: at(16, 40),
              fiveHours: 3,
              fiveHoursEnd: fiveHoursEnd,
              week: 49,
              weekEnd: weekEnd,
            );
            final shown = await world.shown(UsageWindowKind.fiveHours);

            expect(shown.usedPercent, 3);
          },
        );
      },
    );

    group(
      'Given an agent at rest since 16:14, which brought 44% of the week, and another whose answer of 20:59 brought 49%,',
      () {
        late FiguresWorld world;
        late AgentView atRest;

        setUp(() async {
          world = await FiguresWorld.start(sessionBuilder, now: at(16, 14));
          atRest = await world.agent(answered: [at(16, 14)]);
          await world.draws(
            atRest,
            at: at(16, 14),
            fiveHours: 25,
            fiveHoursEnd: fiveHoursEnd,
            week: 44,
            weekEnd: weekEnd,
          );
          final atWork = await world.agent(answered: [at(20, 59)]);
          await world.draws(
            atWork,
            at: at(20, 59),
            fiveHours: 80,
            fiveHoursEnd: fiveHoursEnd,
            week: 49,
            weekEnd: weekEnd,
          );
        });

        test(
          'when the five hours end, and the one at rest draws its line again without them, its week still 44%, '
          'then Providers shows 49% of the week.',
          () async {
            await world.draws(
              atRest,
              at: at(21, 0, 6),
              fiveHours: null,
              fiveHoursEnd: fiveHoursEnd,
              week: 44,
              weekEnd: weekEnd,
            );
            final shown = await world.shown(UsageWindowKind.week);

            expect(shown.usedPercent, 49);
          },
        );
      },
    );

    group(
      'Given thirty agents at rest, their last answers a minute apart from 16:00, each bringing 1% more of the five hours, from 10%, within the minute of its label, '
      'and a server that starts at 16:45 and hasn\'t read their transcripts yet,',
      () {
        late FiguresWorld world;
        late List<AgentView> agents;
        late Completer<void> reads;

        setUp(() async {
          final before = await FiguresWorld.start(
            sessionBuilder,
            now: at(15, 59),
          );
          agents = [];
          for (var n = 0; n < 30; n++) {
            final last = at(16, n);
            final labelled = last.subtract(const Duration(seconds: 30));
            final agent = await before.agent(answered: [labelled, last]);
            for (final (drawn, used) in [(labelled, 9 + n), (last, 10 + n)]) {
              await before.draws(
                agent,
                at: drawn,
                fiveHours: used,
                fiveHoursEnd: fiveHoursEnd,
                week: 44,
                weekEnd: weekEnd,
              );
            }
            agents.add(agent);
          }
          await before.close();
          reads = Completer<void>();
          world = await FiguresWorld.start(
            sessionBuilder,
            now: at(16, 45),
            after: before,
            startPace: () => reads.future,
          );
        });

        test(
          'when each line is drawn again, the newest answer\'s first, and the server then reads their transcripts, '
          'then Providers shows that answer\'s 39%, read at 16:29.',
          () async {
            final taken = [
              for (var n = 29; n >= 0; n--)
                world.draws(
                  agents[n],
                  at: at(16, 45, 29 - n),
                  fiveHours: 10 + n,
                  fiveHoursEnd: fiveHoursEnd,
                  week: 44,
                  weekEnd: weekEnd,
                ),
            ];
            await Future.wait(taken);
            reads.complete();
            for (final (n, agent) in agents.indexed) {
              await world.untilLabelled(agent, fiveHours: 10 + n);
            }
            final shown = await world.shown(UsageWindowKind.fiveHours);

            expect((shown.usedPercent, shown.readAt), (39, at(16, 29)));
          },
        );
      },
    );

    group(
      'Given an agent on Haiku 5.5 whose answer of 16:10 brought 20% of the five hours, and which answered at 16:14 with no server up, '
      'and a server started since, which hasn\'t read its transcript yet,',
      () {
        late FiguresWorld world;
        late AgentView agent;
        late Completer<void> reads;

        setUp(() async {
          final before = await FiguresWorld.start(
            sessionBuilder,
            now: at(16, 10),
          );
          agent = await before.agent(answered: [at(16, 10)]);
          await before.draws(
            agent,
            at: at(16, 10),
            fiveHours: 20,
            fiveHoursEnd: fiveHoursEnd,
            week: 44,
            weekEnd: weekEnd,
            model: 'claude-haiku-5-5',
          );
          await before.close();
          await before.writes(agent, [
            claudeReply('away', 'Bay nine next.', at(16, 14), tokens: 21000),
          ]);
          reads = Completer<void>();
          world = await FiguresWorld.start(
            sessionBuilder,
            now: at(16, 15),
            after: before,
            startPace: () => reads.future,
          );
          addTearDown(() {
            if (!reads.isCompleted) reads.complete();
          });
        });

        test(
          'when its line is drawn on Opus 5.6, '
          'then the line is answered with nothing read, and hc has its model.',
          () async {
            await untilDone(
              world.draws(
                agent,
                at: at(16, 15),
                fiveHours: 22,
                fiveHoursEnd: fiveHoursEnd,
                week: 44,
                weekEnd: weekEnd,
                model: 'claude-opus-5-6',
              ),
              'its line answered',
            );

            expect(
              (
                world.chats.list.transcriptsRead(agent.chatId),
                world.labelsOf(agent)['ruddr.model'],
              ),
              (false, 'claude-opus-5-6'),
            );
          },
        );

        test(
          'when its line is drawn at 22%, then at 23%, and the server then reads its transcript, '
          'then Providers shows 23%, read at 16:14.',
          () async {
            final taken = [
              for (final (drawn, used) in [
                (at(16, 15), 22),
                (at(16, 15, 5), 23),
              ])
                world.draws(
                  agent,
                  at: drawn,
                  fiveHours: used,
                  fiveHoursEnd: fiveHoursEnd,
                  week: 44,
                  weekEnd: weekEnd,
                ),
            ];
            await untilDone(Future.wait(taken), 'its lines answered');
            reads.complete();
            await world.untilLabelled(agent, fiveHours: 23);
            final shown = await world.shown(UsageWindowKind.fiveHours);

            expect((shown.usedPercent, shown.readAt), (23, at(16, 14)));
          },
        );
      },
    );

    group(
      'Given an agent whose answer of 16:12 brought 30% of the five hours, and which answered at 16:20 with no server up, another at rest since 16:10, '
      'and a server started since, which has read the first one\'s transcript and is still reading the other\'s,',
      () {
        late FiguresWorld world;
        late AgentView agent;

        setUp(() async {
          final before = await FiguresWorld.start(
            sessionBuilder,
            now: at(16, 10),
          );
          final atRest = await before.agent(answered: [at(16, 10)]);
          agent = await before.agent(answered: [at(16, 12)]);
          await before.draws(
            agent,
            at: at(16, 12),
            fiveHours: 30,
            fiveHoursEnd: fiveHoursEnd,
            week: 44,
            weekEnd: weekEnd,
          );
          await before.close();
          await before.writes(agent, [
            claudeReply('away', 'Bay nine next.', at(16, 20), tokens: 21000),
          ]);
          final other = HeldReads(before.transcriptOf(atRest))..hold();
          world = await other.run(
            () => FiguresWorld.start(
              sessionBuilder,
              now: at(16, 22),
              after: before,
            ),
          );
          addTearDown(other.release);
          await untilDone(other.held, 'the other one\'s transcript read');
          await until(
            () => world.chats.list.transcriptsRead(agent.chatId),
            what: 'its own transcript read',
          );
        });

        test(
          'when its line is drawn at 31%, '
          'then Providers shows 31%, read at 16:20.',
          () async {
            await untilDone(
              world.draws(
                agent,
                at: at(16, 24),
                fiveHours: 31,
                fiveHoursEnd: fiveHoursEnd,
                week: 44,
                weekEnd: weekEnd,
              ),
              'its line answered',
            );
            final shown = await world.shown(UsageWindowKind.fiveHours);

            expect((shown.usedPercent, shown.readAt), (31, at(16, 20)));
          },
        );
      },
    );

    group(
      'Given an agent whose answer of 16:10 brought 20% of the five hours, and whose line drew 22% at 16:12, before its transcript held the answer that brought it,',
      () {
        late FiguresWorld world;
        late AgentView agent;

        setUp(() async {
          world = await FiguresWorld.start(sessionBuilder, now: at(16, 10));
          agent = await world.agent(answered: [at(16, 10)]);
          for (final (drawn, used) in [(at(16, 10), 20), (at(16, 12), 22)]) {
            await world.draws(
              agent,
              at: drawn,
              fiveHours: used,
              fiveHoursEnd: fiveHoursEnd,
              week: 44,
              weekEnd: weekEnd,
            );
          }
        });

        test(
          'when its transcript holds that answer, and its line is drawn again at 16:14, still at 22%, '
          'then Providers shows 22%, read at 16:12.',
          () async {
            await world.writes(agent, [
              claudeReply('late', 'Bay eight next.', at(16, 12), tokens: 21000),
            ]);
            await world.draws(
              agent,
              at: at(16, 14),
              fiveHours: 22,
              fiveHoursEnd: fiveHoursEnd,
              week: 44,
              weekEnd: weekEnd,
            );
            final shown = await world.shown(UsageWindowKind.fiveHours);

            expect((shown.usedPercent, shown.readAt), (22, at(16, 12)));
          },
        );
      },
    );

    group(
      'Given Main at 52% of its week, and Second at 47% by an agent\'s answer of 16:30, another of whose agents, at 44% since 16:11, its answer of 16:20 too, drew 48% at 16:40, before its transcript held the answer that brought it,',
      () {
        late FiguresWorld world;
        late AgentView busy;

        setUp(() async {
          world = await FiguresWorld.start(
            sessionBuilder,
            now: at(16, 10),
            besideMain: 'Second',
          );
          final main = await world.agent(answered: [at(16, 10)]);
          busy = await world.agent(answered: [at(16, 11)], on: 'Second');
          final peer = await world.agent(answered: [at(16, 30)], on: 'Second');
          await world.draws(
            main,
            at: at(16, 10),
            fiveHours: 55,
            fiveHoursEnd: fiveHoursEnd,
            week: 52,
            weekEnd: weekEnd,
          );
          await world.draws(
            busy,
            at: at(16, 11),
            fiveHours: 20,
            fiveHoursEnd: fiveHoursEnd,
            week: 44,
            weekEnd: weekEnd,
          );
          await world.writes(busy, [
            claudeReply(
              'same',
              'The tide is steady.',
              at(16, 20),
              tokens: 21000,
            ),
          ]);
          for (final (agent, drawn, fiveHours, week) in [
            (busy, at(16, 20), 20, 44),
            (peer, at(16, 30), 26, 47),
            (busy, at(16, 40), 30, 48),
          ]) {
            await world.draws(
              agent,
              at: drawn,
              fiveHours: fiveHours,
              fiveHoursEnd: fiveHoursEnd,
              week: week,
              weekEnd: weekEnd,
            );
          }
        });

        test(
          'when its transcript holds that answer, and its line is drawn again at 17:05, still at 48%, '
          'then Providers shows Second at 48%, read at 16:40, and Main as it was.',
          () async {
            await world.writes(busy, [
              claudeReply(
                'late',
                'High water at dawn.',
                at(16, 40),
                tokens: 22000,
              ),
            ]);
            await world.draws(
              busy,
              at: at(17, 5),
              fiveHours: 30,
              fiveHoursEnd: fiveHoursEnd,
              week: 48,
              weekEnd: weekEnd,
            );
            final shown = await world.shownOnEach(UsageWindowKind.week);

            expect(shown, {
              'Main': (52.0, at(16, 10)),
              'Second': (48.0, at(16, 40)),
            });
          },
        );
      },
    );

    group(
      'Given one agent, whose own last answer, of 16:10, brought 20% of the five hours, and its subagent at work since,',
      () {
        late FiguresWorld world;
        late AgentView agent;

        setUp(() async {
          world = await FiguresWorld.start(sessionBuilder, now: at(16, 10));
          agent = await world.agent(answered: [at(16, 10)]);
          await world.draws(
            agent,
            at: at(16, 10),
            fiveHours: 20,
            fiveHoursEnd: fiveHoursEnd,
            week: 44,
            weekEnd: weekEnd,
          );
        });

        test(
          'when its subagent\'s answer of 16:30 brings 35%, '
          'then Providers shows 35%, read at 16:30.',
          () async {
            final session = world
                .transcriptOf(agent)
                .replaceFirst('.jsonl', '');
            final subagent = File('$session/subagents/agent-a1.jsonl');
            await subagent.create(recursive: true);
            await subagent.writeAsString(
              '${claudeReply('sub', 'Bay seven is read.', at(16, 30), tokens: 9000)}\n',
            );
            await subagent.setLastModified(at(16, 30));
            await world.draws(
              agent,
              at: at(16, 30, 1),
              fiveHours: 35,
              fiveHoursEnd: fiveHoursEnd,
              week: 45,
              weekEnd: weekEnd,
            );
            final shown = await world.shown(UsageWindowKind.fiveHours);

            expect((shown.usedPercent, shown.readAt), (35, at(16, 30)));
          },
        );
      },
    );

    group(
      'Given one agent, at rest since 16:14, which brought 25% of the five hours,',
      () {
        late FiguresWorld world;
        late AgentView agent;

        setUp(() async {
          world = await FiguresWorld.start(sessionBuilder, now: at(16, 14));
          agent = await world.agent(answered: [at(16, 14)]);
          await world.draws(
            agent,
            at: at(16, 14),
            fiveHours: 25,
            fiveHoursEnd: fiveHoursEnd,
            week: 44,
            weekEnd: weekEnd,
          );
        });

        test(
          'when those five hours end, and its Claude reads the next, at 0%, with no answer, '
          'then Providers shows 0%, read as the next five hours began.',
          () async {
            await world.draws(
              agent,
              at: at(21, 0, 23),
              fiveHours: 0,
              fiveHoursEnd: fiveHoursEnd.add(const Duration(hours: 5)),
              week: 54,
              weekEnd: weekEnd,
            );
            final shown = await world.shown(UsageWindowKind.fiveHours);

            expect((shown.usedPercent, shown.readAt), (0, at(21, 0)));
          },
        );
      },
    );

    group(
      'Given an agent whose answer of 16:50 brought 99% of the five hours, and another\'s of 16:51, which brought 99% too,',
      () {
        late FiguresWorld world;
        late AgentView agent;

        setUp(() async {
          world = await FiguresWorld.start(sessionBuilder, now: at(16, 50));
          agent = await world.agent(answered: [at(16, 50)]);
          final other = await world.agent(answered: [at(16, 51)]);
          for (final (one, drawn) in [
            (agent, at(16, 50)),
            (other, at(16, 51)),
          ]) {
            await world.draws(
              one,
              at: drawn,
              fiveHours: 99,
              fiveHoursEnd: fiveHoursEnd,
              week: 49,
              weekEnd: weekEnd,
            );
          }
        });

        test(
          'when the first is refused at 16:52 for its limit, its line at 100%, '
          'then Providers shows 100%.',
          () async {
            await world.writes(agent, [
              claudeApiError(
                'refused',
                'You\'ve hit your session limit · resets 9pm (UTC)',
                at(16, 52),
                error: 'rate_limit',
                resetsAt: fiveHoursEnd,
                rateLimitType: 'five_hour',
              ),
            ]);
            await world.draws(
              agent,
              at: at(16, 52),
              fiveHours: 100,
              fiveHoursEnd: fiveHoursEnd,
              week: 49,
              weekEnd: weekEnd,
            );
            final shown = await world.shown(UsageWindowKind.fiveHours);

            expect(shown.usedPercent, 100);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
