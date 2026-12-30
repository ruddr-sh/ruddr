import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/chats/compactions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart';

/// Every compaction is one ask of its agent's record (S190; compaction.md):
/// it goes in at rest, background shells running or not, and after an
/// interrupt; asks join, its line keeping its first ask's cause, with its
/// unit or its focus; one with no proof within its limit isn't seen, and
/// says so in its thread; the switch off stops what Ruddr starts on its
/// own.
void main() {
  withServerpod('One path for every compaction', (builder, _) {
    /// Launches [kind] in [world] on a transcript of [lines], labelled as
    /// its session's, and waits for its row to tell its turn's end; hc
    /// then tells it [state]. Returns it and the transcript's path.
    Future<(AgentView, String)> chatIn(
      CompactionWorld world,
      List<String> lines, {
      AgentKind kind = AgentKind.claude,
      String state = 'idle',
    }) async {
      final agent = await world.launch(kind: kind);
      final path = '${(await scratchFolder()).path}/transcript.jsonl';
      await writeLines(path, lines);
      await world.labelSession(agent.id, path);
      await rowRead(
        world.list,
        agent.chatId,
        (row) => row.lastTurnEndedAt != null,
      );
      await world.status(agent.id, state);
      return (agent, path);
    }

    /// The idle rule at 50 minutes in [world], in place of its own, which
    /// waits an hour: one compactor times each row, as the server's does.
    Future<void> idleRuleIn(CompactionWorld world) async {
      await world.compactor.close();
      final due = Compactor(
        agents: world.agents,
        transcripts: world.transcripts,
        list: world.list,
        log: world.log,
      );
      addTearDown(due.close);
      due.start();
    }

    /// [chatId]'s compaction lines, as its page reads them.
    Future<List<ChatItem>> compactionLinesIn(
      CompactionWorld world,
      int chatId,
    ) async => [
      for (final item in (await world.streams.page(chatId)).items)
        if (item.kind == ChatItemKind.compaction) item,
    ];

    group(
      'Given a Claude chat at 160000 tokens whose turn ended 51 minutes ago with two background shells running, hc saying "2 shells still running" as it works,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;
        final ended = DateTime.now().toUtc().subtract(
          const Duration(minutes: 51),
        );

        setUpAll(() async {
          world = await CompactionWorld.start(
            builder,
            idleAfter: const Duration(hours: 1),
          );
          (agent, path) = await chatIn(
            world,
            [
              claudeReply('r1', 'Started both.', ended, tokens: 160000),
              claudeTurnEnd('e1', ended),
            ],
          );
          await world.status(
            agent.id,
            'working',
            msg: '2 shells still running',
          );
        });

        group(
          'when the idle rule comes due, and both shells\' notices come after its compaction line,',
          () {
            late List<String> typed;
            late List<String> lines;

            setUpAll(() async {
              await idleRuleIn(world);
              await until(() => world.typedInto(agent.id).contains('/compact'));
              typed = world.typedInto(agent.id);
              final now = DateTime.now().toUtc();
              await appendLines(path, [
                claudeCompaction(
                  'c1',
                  now,
                  trigger: 'manual',
                  before: 160000,
                  after: 20000,
                ),
                claudeTaskNotice(
                  'n1',
                  'First shell done.',
                  now.add(const Duration(seconds: 1)),
                ),
                claudeTaskNotice(
                  'n2',
                  'Second shell done.',
                  now.add(const Duration(seconds: 2)),
                ),
              ]);
              await until(
                () => world.list.rowOf(agent.chatId)?.contextTokens == 20000,
              );
              lines = [
                for (final item in (await world.streams.page(
                  agent.chatId,
                )).items)
                  if (const {'c1', 'n1', 'n2'}.contains(item.id)) item.id,
              ];
            });

            test('then its /compact goes in while the shells run.', () {
              expect(typed, ['/compact']);
            });

            test(
              'then both shells\' notices reach its chat after its compaction line.',
              () {
                expect(lines, ['c1', 'n1', 'n2']);
              },
            );
          },
        );
      },
    );

    // A shell's notice begins a turn nothing typed, which hc reads as
    // working with the other shell still running: that turn holds rest
    // until its end (compaction.md, At rest).
    group(
      'Given a Claude chat at 160000 tokens whose turn ended with two background shells running, the first shell\'s notice since beginning a turn of its own, hc saying "1 shell still running" as it works,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;
        final ended = DateTime.now().toUtc().subtract(
          const Duration(minutes: 1),
        );
        final noticeAt = ended.add(const Duration(seconds: 5));

        setUpAll(() async {
          world = await CompactionWorld.start(builder);
          (agent, path) = await chatIn(
            world,
            [
              claudeReply('r1', 'Started both.', ended, tokens: 160000),
              claudeTurnEnd('e1', ended),
            ],
          );
          await world.status(
            agent.id,
            'working',
            msg: '2 shells still running',
          );
          await appendLines(path, [
            claudeTaskNotice('n1', 'First shell done.', noticeAt),
            claudeReply(
              'r2',
              'Reading the first result.',
              noticeAt.add(const Duration(seconds: 1)),
              tokens: 160100,
            ),
          ]);
          await until(
            () => world.list.rowOf(agent.chatId)?.contextTokens == 160100,
          );
          await world.status(agent.id, 'working', msg: '1 shell still running');
        });

        group('when you compact it, and the notice\'s turn then ends,', () {
          late m.CompactionPhase? whileItWorks;
          late List<String> typedWhileItWorks;
          late List<String> typed;

          setUpAll(() async {
            await world.compactor.compact(agent.chatId);
            final asked = await world.agents.until(
              agent.chatId,
              (record) => record.compaction != null,
            );
            whileItWorks = asked?.compaction?.phase;
            typedWhileItWorks = world.typedInto(agent.id);
            await appendLines(path, [
              claudeTurnEnd('e2', noticeAt.add(const Duration(seconds: 2))),
            ]);
            await until(() => world.typedInto(agent.id).contains('/compact'));
            typed = world.typedInto(agent.id);
          });

          test(
            'then its compaction is owed, nothing typed, while the notice\'s turn runs.',
            () {
              expect(
                [whileItWorks, typedWhileItWorks],
                [m.CompactionPhase.owed, isEmpty],
              );
            },
          );

          test('then its /compact goes in once that turn ends.', () {
            expect(typed, ['/compact']);
          });
        });
      },
    );

    group(
      'Given a Claude chat whose turn of yours you interrupted, hc saying idle,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await CompactionWorld.start(builder);
          final at = DateTime.now().toUtc().subtract(
            const Duration(seconds: 5),
          );
          String path;
          (agent, path) = await chatIn(world, [
            claudeReply('r1', 'Written.', at, tokens: 40000),
            claudeTurnEnd('e1', at),
          ]);
          await world.agents.sendToChat(agent.chatId, 'Go on.');
          await world.status(agent.id, 'working');
          final now = DateTime.now().toUtc();
          // Its line, as Claude takes it, then the interrupt (S207).
          await appendLines(path, [
            claudePrompt('p2', 'Go on.', now),
            claudeInterrupt('i1', now),
          ]);
          await world.status(agent.id, 'idle');
          await world.agents.until(
            agent.chatId,
            (record) => !record.liveTurns.any((it) => it.typed),
          );
        });

        test(
          'when you compact it, '
          'then its /compact goes in at once, no turn\'s end awaited.',
          () async {
            await world.compactor.compact(agent.chatId);
            await until(() => world.typedInto(agent.id).contains('/compact'));

            expect(world.typedInto(agent.id), ['Go on.', '/compact']);
          },
        );
      },
    );

    group(
      'Given a Codex chat whose turn of yours you interrupted, hc saying idle,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await CompactionWorld.start(builder);
          final at = DateTime.now().toUtc().subtract(
            const Duration(seconds: 5),
          );
          String path;
          (agent, path) = await chatIn(world, kind: AgentKind.codex, [
            codexSessionMeta('s190-codex', at),
            codexPrompt('p1', 'Write it.', at),
            codexReply('r1', 'Written.', at),
            codexTokenCount(40000, at),
            codexTurnEnd(at.add(const Duration(milliseconds: 1))),
          ]);
          await world.agents.sendToChat(agent.chatId, 'Go on.');
          await world.status(agent.id, 'working');
          final now = DateTime.now().toUtc();
          // Its line, as Codex takes it, then the interrupt (S207).
          await appendLines(path, [
            codexPrompt('p2', 'Go on.', now),
            codexTurnAborted(now),
          ]);
          await world.status(agent.id, 'idle');
          await world.agents.until(
            agent.chatId,
            (record) => !record.liveTurns.any((it) => it.typed),
          );
        });

        test(
          'when you compact it, '
          'then its /compact goes in at once, no turn\'s end awaited.',
          () async {
            await world.compactor.compact(agent.chatId);
            await until(() => world.typedInto(agent.id).contains('/compact'));

            expect(world.typedInto(agent.id), ['Go on.', '/compact']);
          },
        );
      },
    );

    group(
      'Given an idle Claude chat whose coordinator\'s /compact went in with nothing to prove it, a limit of half a second, and another agent\'s "Mail one." and "Mail two." held behind it,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late List<ChatEvent> events;
        late AgentView other;

        setUpAll(() async {
          world = await CompactionWorld.start(
            builder,
            compactionLimit: const Duration(milliseconds: 500),
          );
          final at = DateTime.now().toUtc().subtract(
            const Duration(seconds: 5),
          );
          (agent, _) = await chatIn(world, [
            claudeReply('r1', 'Written.', at, tokens: 40000),
            claudeTurnEnd('e1', at),
          ]);
          other = await world.launch();
          events = [];
          final watching = world.streams.watch(agent.chatId).listen(events.add);
          addTearDown(watching.cancel);
          await world.compactor.compactMember(agent.chatId);
          await until(() => world.typedInto(agent.id).contains('/compact'));
          // Its row says it compacts, as it does till it ends.
          await until(
            () => world.list.rowOf(agent.chatId)?.compactingSince != null,
          );
          for (final mail in ['Mail one.', 'Mail two.']) {
            await world.agents.sendToChat(
              agent.chatId,
              mail,
              caller: other.id,
            );
          }
          await until(() => world.agents.recordOf(agent.chatId)?.held == 2);
        });

        group('when its limit passes with no proof,', () {
          late m.CompactionPhase? phase;
          late List<String> typed;
          late DateTime? compactingSince;
          late List<(CompactionCause?, bool?)> lines;
          late List<bool?> told;

          setUpAll(() async {
            final record = await world.agents.until(
              agent.chatId,
              (record) => !record.compactions.any((it) => it.open),
            );
            phase = record?.compactions.last.phase;
            await until(
              () => world.typedInto(agent.id).join('\n').contains('Mail two.'),
            );
            await until(() => world.agents.unansweredIn(agent.id) == 0);
            typed = world.typedInto(agent.id);
            await until(
              () => world.list.rowOf(agent.chatId)?.compactingSince == null,
            );
            compactingSince = world.list.rowOf(agent.chatId)?.compactingSince;
            lines = [
              for (final it in await compactionLinesIn(world, agent.chatId))
                (it.compactionCause, it.compactionSeen),
            ];
            await until(
              () => events.any(
                (event) => (event.items ?? []).any(
                  (item) => item.kind == ChatItemKind.compaction,
                ),
              ),
            );
            told = [
              for (final event in events)
                for (final item in event.items ?? <ChatItem>[])
                  if (item.kind == ChatItemKind.compaction) item.compactionSeen,
            ];
          });

          test('then its record reads Not seen.', () {
            expect(phase, m.CompactionPhase.notSeen);
          });

          test('then the held mail goes in, in order.', () {
            expect(typed, [
              '/compact',
              '<hc from="${other.id}">Mail one.</hc>',
              '<hc from="${other.id}">Mail two.</hc>',
            ]);
          });

          test('then its row stops saying it compacts.', () {
            expect(compactingSince, isNull);
          });

          test(
            'then its thread\'s line says the coordinator\'s compaction wasn\'t seen.',
            () {
              expect(lines, [(CompactionCause.agent, false)]);
            },
          );

          test('then its chat\'s stream brings that line as it\'s known.', () {
            expect(told, [false]);
          });
        });
      },
    );

    group(
      'Given a Claude chat at 160000 tokens whose turn ended 51 minutes ago, hc still saying it works on its own, whose idle compaction is owed,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;

        setUpAll(() async {
          world = await CompactionWorld.start(
            builder,
            idleAfter: const Duration(hours: 1),
          );
          final ended = DateTime.now().toUtc().subtract(
            const Duration(minutes: 51),
          );
          (agent, path) = await chatIn(
            world,
            [
              claudeReply('r1', 'Ready.', ended, tokens: 160000),
              claudeTurnEnd('e1', ended),
            ],
            state: 'working',
          );
          await idleRuleIn(world);
          await world.agents.until(
            agent.chatId,
            (record) => record.compactions.any(
              (it) => it.open && it.asked(m.CompactionFor.idle),
            ),
          );
        });

        group(
          'when a unit asks to compact it for S163, its work then ends at rest, and its compaction line comes,',
          () {
            late List<String> typed;
            late List<(CompactionCause?, String?)> lines;

            setUpAll(() async {
              await world.agents.ask(
                agent.chatId,
                const m.UnitCompact('S163'),
              );
              final end = DateTime.now().toUtc();
              await appendLines(path, [
                claudeReply('r2', 'Done.', end, tokens: 160000),
                claudeTurnEnd('e2', end),
              ]);
              await world.status(agent.id, 'idle');
              await until(() => world.typedInto(agent.id).contains('/compact'));
              await appendLines(path, [
                claudeCompaction(
                  'c1',
                  DateTime.now().toUtc(),
                  trigger: 'manual',
                  before: 160000,
                  after: 20000,
                ),
              ]);
              await until(
                () => world.list.rowOf(agent.chatId)?.contextTokens == 20000,
              );
              typed = world.typedInto(agent.id);
              lines = [
                for (final it in await compactionLinesIn(world, agent.chatId))
                  (it.compactionCause, it.compactionUnit),
              ];
            });

            test('then one /compact goes in.', () {
              expect(typed, ['/compact']);
            });

            test(
              'then its line keeps the first ask\'s cause, the idle rule\'s.',
              () {
                expect(lines, [(CompactionCause.idle, null)]);
              },
            );
          },
        );
      },
    );

    group('Given an idle Claude chat at 40,000 tokens,', () {
      late CompactionWorld world;
      late AgentView agent;
      late String path;

      setUp(() async {
        world = await CompactionWorld.start(builder);
        final at = DateTime.now().toUtc().subtract(const Duration(seconds: 5));
        (agent, path) = await chatIn(world, [
          claudeReply('r1', 'Written.', at, tokens: 40000),
          claudeTurnEnd('e1', at),
        ]);
      });

      test(
        'when its coordinator compacts it with the focus "Keep the plan." and its compaction line comes, '
        'then its line is the coordinator\'s, with that focus.',
        () async {
          await world.compactor.compactMember(
            agent.chatId,
            focus: 'Keep the plan.',
          );
          await until(() => world.typedInto(agent.id).isNotEmpty);
          await appendLines(path, [
            claudeCompaction(
              'c1',
              DateTime.now().toUtc(),
              trigger: 'manual',
              before: 40000,
              after: 8000,
            ),
          ]);
          await until(
            () => world.list.rowOf(agent.chatId)?.contextTokens == 8000,
          );
          final lines = await compactionLinesIn(world, agent.chatId);

          expect(
            [
              for (final it in lines)
                (it.compactionCause, it.compactionFocus, it.compactionSeen),
            ],
            [(CompactionCause.agent, 'Keep the plan.', null)],
          );
        },
      );

      test(
        'when a unit asks to compact it for S163 and its compaction line comes, '
        'then its line is the unit\'s, naming S163.',
        () async {
          await world.agents.ask(agent.chatId, const m.UnitCompact('S163'));
          await until(() => world.typedInto(agent.id).isNotEmpty);
          await appendLines(path, [
            claudeCompaction(
              'c1',
              DateTime.now().toUtc(),
              trigger: 'manual',
              before: 40000,
              after: 8000,
            ),
          ]);
          await until(
            () => world.list.rowOf(agent.chatId)?.contextTokens == 8000,
          );
          final lines = await compactionLinesIn(world, agent.chatId);

          expect(
            [for (final it in lines) (it.compactionCause, it.compactionUnit)],
            [(CompactionCause.unit, 'S163')],
          );
        },
      );
    });

    group(
      'Given a working Claude chat whose coordinator\'s compaction is owed, another agent\'s "Mail." gone in meanwhile,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late AgentView other;

        setUpAll(() async {
          world = await CompactionWorld.start(builder);
          final at = DateTime.now().toUtc().subtract(
            const Duration(seconds: 5),
          );
          (agent, _) = await chatIn(world, [
            claudeReply('r1', 'Written.', at, tokens: 40000),
            claudeTurnEnd('e1', at),
          ], state: 'working');
          other = await world.launch();
          await world.compactor.compactMember(agent.chatId);
          await world.agents.sendToChat(
            agent.chatId,
            'Mail.',
            caller: other.id,
          );
          await until(
            () => world.typedInto(agent.id).isNotEmpty,
            what: 'the mail typed',
          );
        });

        group('when its agent is stopped for good,', () {
          late m.CompactionPhase? phase;
          late bool holds;
          late List<String> typed;

          setUpAll(() async {
            await world.agents.stop(agent.id);
            final record = await world.agents.until(
              agent.chatId,
              (record) => !record.compactions.any((it) => it.open),
            );
            phase = record?.compactions.single.phase;
            holds = await world.compactor.holds(agent.chatId);
            typed = world.typedInto(agent.id);
          });

          test('then its compaction closes, its /compact never typed.', () {
            expect(
              [phase, typed],
              [
                m.CompactionPhase.refused,
                ['<hc from="${other.id}">Mail.</hc>'],
              ],
            );
          });

          test('then nothing holds what came for it.', () {
            expect(holds, isFalse);
          });
        });
      },
    );

    // An Allow? at the idle rule's mark no longer costs it the stretch
    // (compaction.md, Each compactor).
    group(
      'Given a Claude chat at 160000 tokens whose turn ended 51 minutes ago, waiting on an Allow? for Bash, hc saying blocked, when the idle rule comes due,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUp(() async {
          world = await CompactionWorld.start(
            builder,
            idleAfter: const Duration(hours: 1),
          );
          final ended = DateTime.now().toUtc().subtract(
            const Duration(minutes: 51),
          );
          (agent, _) = await chatIn(world, [
            claudeReply('r1', 'Ready.', ended, tokens: 160000),
            claudeTurnEnd('e1', ended),
          ]);
          await world.status(agent.id, 'blocked');
          await world.askAllow(agent.id, 'a1');
          await idleRuleIn(world);
          await world.agents.until(
            agent.chatId,
            (record) => record.compactions.any(
              (it) => it.asked(m.CompactionFor.idle),
            ),
          );
        });

        test(
          'when the Allow? is answered and hc then says idle, '
          'then the idle rule\'s /compact goes in.',
          () async {
            await world.answerAllow(agent.id, 'a1');
            await world.status(agent.id, 'idle');
            await until(() => world.typedInto(agent.id).isNotEmpty);

            expect(world.typedInto(agent.id), ['/compact']);
          },
        );

        test(
          'when the Allow? is answered, and you send "Next.", which starts a new turn, before hc says idle, '
          'then only "Next." goes in, the idle rule\'s ask ending with its stretch.',
          () async {
            await world.answerAllow(agent.id, 'a1');
            await world.agents.sendToChat(agent.chatId, 'Next.');
            await world.status(agent.id, 'idle');
            final record = await world.agents.until(
              agent.chatId,
              (record) => !record.compactions.any((it) => it.open),
            );

            expect(
              [
                world.typedInto(agent.id),
                record?.compactions.single.phase,
              ],
              [
                ['Next.'],
                m.CompactionPhase.skipped,
              ],
            );
          },
        );
      },
    );

    group(
      'Given an idle Claude chat at 160000 tokens whose turn ended 51 minutes ago, its compaction switch off,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUp(() async {
          world = await CompactionWorld.start(
            builder,
            idleAfter: const Duration(hours: 1),
          );
          final ended = DateTime.now().toUtc().subtract(
            const Duration(minutes: 51),
          );
          (agent, _) = await chatIn(world, [
            claudeReply('r1', 'Ready.', ended, tokens: 160000),
            claudeTurnEnd('e1', ended),
          ]);
          await world.agents.setAutoCompact(agent.chatId, false);
          await until(
            () => world.list.rowOf(agent.chatId)?.autoCompact == false,
          );
        });

        test(
          'when the idle rule comes due and a unit asks to compact it for S163, '
          'then nothing is typed into it.',
          () async {
            await idleRuleIn(world);
            final asked = await world.agents.ask(
              agent.chatId,
              const m.UnitCompact('S163'),
            );
            try {
              await until(
                () => world.typedInto(agent.id).isNotEmpty,
                within: absentFor,
              );
            } on TimeoutException {
              // Neither went in.
            }

            expect(
              [asked, world.typedInto(agent.id)],
              [
                isA<m.Refused>(),
                isEmpty,
              ],
            );
          },
        );

        test('when you compact it, '
            'then its /compact goes in.', () async {
          await world.compactor.compact(agent.chatId);
          await until(() => world.typedInto(agent.id).isNotEmpty);

          expect(world.typedInto(agent.id), ['/compact']);
        });

        test('when its coordinator compacts it, '
            'then its /compact goes in.', () async {
          await world.compactor.compactMember(agent.chatId);
          await until(() => world.typedInto(agent.id).isNotEmpty);

          expect(world.typedInto(agent.id), ['/compact']);
        });
      },
    );

    // Its second look and its handoff come in its lane, right before it
    // goes in, after what holds the lane (compaction.md, One path).
    group('Given an idle Claude chat whose queue\'s pull holds its lane,', () {
      late CompactionWorld world;
      late AgentView agent;
      late Completer<void> release;
      late Future<void> pull;

      setUp(() async {
        world = await CompactionWorld.start(builder);
        agent = await world.launch();
        await world.status(agent.id, 'idle');
        await world.agents.until(
          agent.chatId,
          (record) => record.phase == m.AgentPhase.resting,
        );
        final started = Completer<void>();
        release = Completer<void>();
        pull = world.agents.pulling<void>(agent.id, () async {
          started.complete();
          await release.future;
        });
        addTearDown(() async {
          if (!release.isCompleted) release.complete();
          await pull;
        });
        await untilDone(started.future, 'its queue\'s pull to start');
      });

      test(
        'when you compact it, and it starts work before the pull ends, '
        'then nothing goes in after the pull, and no limit counted while it held.',
        () async {
          await world.compactor.compact(agent.chatId);
          await world.status(agent.id, 'working');
          final whileHeld = await world.agents.until(
            agent.chatId,
            (record) => record.liveTerminal?.status == AgentState.working,
          );
          release.complete();
          await pull;
          try {
            await until(
              () => world.typedInto(agent.id).isNotEmpty,
              within: absentFor,
            );
          } on TimeoutException {
            // Its /compact waits for the work's rest.
          }

          expect(
            [whileHeld?.compactions.single.deadline, world.typedInto(agent.id)],
            [isNull, isEmpty],
          );
        },
      );
    });

    group(
      'Given a Claude chat at 160000 tokens whose turn ended 49 minutes ago, a turn of yours started since, on a clock the test moves,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;
        late DateTime now;

        setUp(() async {
          now = DateTime.now().toUtc();
          world = await CompactionWorld.start(
            builder,
            idleAfter: const Duration(hours: 1),
            now: () => now,
          );
          agent = await world.launch();
          path = '${(await scratchFolder()).path}/transcript.jsonl';
          final ended = now.subtract(const Duration(minutes: 49));
          await writeLines(path, [
            claudeReply('r1', 'Ready.', ended, tokens: 160000),
            claudeTurnEnd('e1', ended),
          ]);
          await world.labelSession(agent.id, path);
          await world.status(agent.id, 'idle');
          await rowRead(
            world.list,
            agent.chatId,
            (row) => row.lastTurnEndedAt == ended,
          );
          await world.agents.sendToChat(agent.chatId, 'Start the next task.');
          await world.status(agent.id, 'working');
          await world.agents.until(
            agent.chatId,
            (record) => record.liveTurns.any((it) => it.typed),
          );
        });

        test(
          'when the idle rule at 50 minutes comes due two minutes later, in that turn, and the turn then ends, '
          'then no compaction is asked in either stretch.',
          () async {
            now = now.add(const Duration(minutes: 2));
            await world.compactor.close();
            final due = Compactor(
              agents: world.agents,
              transcripts: world.transcripts,
              list: world.list,
              log: world.log,
              now: () => now,
            );
            addTearDown(due.close);
            due.start();
            final asked = await world.agents.until(
              agent.chatId,
              (record) => record.compactions.isNotEmpty,
              timeout: absentFor,
            );
            await appendLines(path, [
              claudePrompt('p2', 'Start the next task.', now),
              claudeReply('r2', 'Done.', now, tokens: 170000),
              claudeTurnEnd('e2', now),
            ]);
            await world.status(agent.id, 'idle');
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.lastTurnEndedAt == now,
            );
            final rested = await world.agents.until(
              agent.chatId,
              (record) => record.liveTurns.isEmpty,
            );

            expect([asked, rested?.compactions], [isNull, isEmpty]);
          },
        );
      },
    );

    group(
      'Given a Claude chat at 160000 tokens whose turn ended 51 minutes ago, a task notice\'s turn begun since, hc saying it works,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUp(() async {
          world = await CompactionWorld.start(
            builder,
            idleAfter: const Duration(hours: 1),
          );
          final ended = DateTime.now().toUtc().subtract(
            const Duration(minutes: 51),
          );
          String path;
          (agent, path) = await chatIn(world, [
            claudeReply('r1', 'Started it.', ended, tokens: 160000),
            claudeTurnEnd('e1', ended),
          ]);
          final notice = DateTime.now().toUtc();
          await appendLines(path, [
            claudeTaskNotice('n1', 'The shell is done.', notice),
          ]);
          await until(
            () => world.list.wroteSinceEnd(agent.chatId),
            what: 'its row to read the notice after its turn\'s end',
          );
          await world.status(agent.id, 'working');
        });

        test(
          'when the idle rule comes due, '
          'then no compaction is asked: the notice\'s turn ended its stretch.',
          () async {
            await idleRuleIn(world);
            final asked = await world.agents.until(
              agent.chatId,
              (record) => record.compactions.isNotEmpty,
              timeout: absentFor,
            );

            expect(asked, isNull);
          },
        );
      },
    );

    group(
      'Given an idle Codex chat whose coordinator\'s compaction ended on its line, on a clock the test moves,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;
        late DateTime now;

        setUp(() async {
          now = DateTime.now().toUtc();
          world = await CompactionWorld.start(builder, now: () => now);
          agent = await world.launch(kind: AgentKind.codex);
          path = '${(await scratchFolder()).path}/transcript.jsonl';
          await writeLines(path, []);
          await world.labelSession(agent.id, path);
          await world.status(agent.id, 'idle');
          await world.untilTailReads(agent.chatId, path);
          await world.compactor.compactMember(
            agent.chatId,
            focus: 'Keep the plan.',
          );
          await world.agents.until(
            agent.chatId,
            (record) => record.compactions.any(
              (it) => it.phase == m.CompactionPhase.typed,
            ),
          );
          now = now.add(const Duration(seconds: 1));
          await appendLines(path, [codexCompaction('first', now)]);
          await world.agents.until(
            agent.chatId,
            (record) => record.compactions.any(
              (it) => it.phase == m.CompactionPhase.compacted,
            ),
          );
        });

        test(
          'when Codex compacts its full window a minute later, '
          'then that line is its own, not the coordinator\'s.',
          () async {
            now = now.add(const Duration(minutes: 1));
            await appendLines(path, [codexCompaction('full-window', now)]);
            final lines = await compactionLinesIn(world, agent.chatId);

            expect(
              [for (final it in lines) it.compactionCause],
              [CompactionCause.agent, CompactionCause.fullWindow],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
