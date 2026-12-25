import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart'
    show hcMessageIn, isResumeNote, resumeLineIn;
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/compaction_world.dart'
    show
        claudeBackgroundCall,
        claudePrompt,
        claudeTaskNotice,
        claudeTaskStarted,
        claudeTurnEnd;
import 'support/fake_clock.dart';
import 'support/pause_chats.dart' show holdNoChat;
import 'support/resume_world.dart';

typedef _Agent = ({String agentId, int chatId, String path});

/// From the moment you pause, by Pause all or one chat's Pause, nothing new
/// goes into an agent but what you write yourself (S685; SPEC §21): what
/// another agent sends waits, and goes in as it's back, in its order. Its
/// turn's end stops it, with a command it left running or a turn that
/// command's end begins, a server's restart in between or not; and an agent
/// you had paused before Pause all stays so. The machine's own cases are
/// agent_machine_pull_test's, a unit's lines unit_pausing_member_test's,
/// your notes decision_typed_notes_test's, your questions
/// state_questions_test's and a routine's run routine_pauses_test's.
void main() {
  final startedAt = DateTime.utc(2026, 12, 24, 1, 5);
  final pulledAt = DateTime.utc(2026, 12, 24, 1, 10);
  final endedAt = DateTime.utc(2026, 12, 24, 1, 10, 40);

  /// Claude's screen as it writes a message: no working row stands on it.
  const writing = '❯ Check the parser.\n\n● The parser reads each line\n';

  withServerpod(
    'What a pause lets in',
    (builder, _) {
      // No chat an earlier scenario's Pause all held holds this one's.
      setUp(() => holdNoChat(builder));

      /// A world at 01:05 whose terminals are made then, before any line
      /// (mechanics only).
      Future<ResumeWorld> worldStarted() async {
        final world = await ResumeWorld.start(
          builder,
          clock: FakeClock(startedAt),
        );
        world.chats.terminals.createdAt = startedAt;
        return world;
      }

      /// [world]'s Claude chat of [session], in its turn on [prompt] since
      /// 01:05, [lines] in it, its screen reading [writing] (mechanics only).
      Future<_Agent> atWork(
        ResumeWorld world,
        String session, {
        required String prompt,
        List<String> lines = const [],
      }) async {
        final agent = await world.idleAgent(session);
        world.chats.terminals.screens[agent.agentId] = writing;
        await world.writes(agent.path, [
          claudePrompt('u1-$session', prompt, startedAt),
          ...lines,
        ]);
        await world.status(agent.agentId, 'working');
        await world.chats.agents.until(
          agent.chatId,
          (record) => record.liveTerminal?.inTurn ?? false,
          timeout: hangAfter,
        );
        return agent;
      }

      /// [agent]'s turn in [world] ends at 01:10:40, its agent at rest, unless
      /// its turn's end has stopped it already (mechanics only).
      Future<void> turnEnds(ResumeWorld world, _Agent agent) async {
        world.clock.moveTo(endedAt);
        await world.writes(agent.path, [
          claudeTurnEnd('end-${agent.chatId}', endedAt),
        ]);
        await world.readThrough(agent.chatId, agent.path);
        if (world.chats.terminals.records.containsKey(agent.agentId)) {
          world.chats.terminals.status(agent.agentId, 'idle');
        }
      }

      /// Waits until [agent] is paused in [world] (mechanics only).
      Future<void> untilPaused(ResumeWorld world, _Agent agent) =>
          world.chats.agents.until(
            agent.chatId,
            (record) => record.stand is m.Paused,
            timeout: hangAfter,
          );

      /// A pausing agent's step, as its [row] says it (mechanics only).
      String stepOf(ChatListRow row) => switch (row) {
        ChatListRow(pausedAt: _?) => 'stopped',
        ChatListRow(pausing: true, turnOpen: true) => 'ending its turn',
        ChatListRow(pausing: true) => 'pausing',
        _ => 'running',
      };

      /// [agent]'s new terminal in [world], once hc was asked to run it, its
      /// agent there at rest (mechanics only).
      Future<String> restsAgain(ResumeWorld world, _Agent agent) async {
        await until(
          () => world.runsFor(agent.chatId).length == 2,
          what: 'its resume',
        );
        final back = world.latestTerminalOf(agent.chatId);
        await world.status(back, 'idle');
        return back;
      }

      group(
        'Given a Claude chat writing in its turn on "Check the parser.", held by Pause all since 01:10, and "First.", then "Second.", sent to it since by another chat\'s agent,',
        () {
          group(
            'when its turn ends at 01:10:40, and Resume all brings it back, at rest,',
            () {
              late List<String> before;
              late List<String?> after;

              setUpAll(() async {
                await holdNoChat(builder);
                final world = await worldStarted();
                final agent = await atWork(
                  world,
                  's685-mail',
                  prompt: 'Check the parser.',
                );
                final other = await atWork(
                  world,
                  's685-sender',
                  prompt: 'Check the lexer.',
                );
                world.clock.moveTo(pulledAt);
                await world.pauses.pauseAll();
                for (final text in ['First.', 'Second.']) {
                  await world.chats.agents.sendToChat(
                    agent.chatId,
                    text,
                    caller: other.agentId,
                  );
                }

                await turnEnds(world, agent);
                await untilPaused(world, agent);
                before = world.typedInto(agent.agentId);
                await world.pauses.resumeAll();
                final back = await restsAgain(world, agent);
                await until(
                  () => world.typedInto(back).length == 2,
                  what: 'both messages',
                );
                after = [
                  for (final typed in world.typedInto(back))
                    hcMessageIn(typed)?.text,
                ];
              });

              test('then nothing went into it before it paused.', () {
                expect(before, isEmpty);
              });

              test('then both go in as it\'s back, in their order.', () {
                expect(after, ['First.', 'Second.']);
              });
            },
          );
        },
      );

      test(
        'Given a Claude chat in its turn on "Check the parser.", which you paused at 01:10, '
        'when you write "And the lexer." to it, and its turn ends at 01:10:40 with your message waiting in its queue, '
        'then your message went in, and it stays up for it.',
        () async {
          final world = await worldStarted();
          final agent = await atWork(
            world,
            's685-yours',
            prompt: 'Check the parser.',
          );
          world.clock.moveTo(pulledAt);
          await world.pauses.begin(agent.chatId);

          await world.chats.agents.sendToChat(agent.chatId, 'And the lexer.');
          world.clock.moveTo(endedAt);
          await world.writes(agent.path, [claudeTurnEnd('end', endedAt)]);
          await world.readThrough(agent.chatId, agent.path);
          // A move of the rules alone, through its record's own queue:
          // whatever that end brought is asked by then.
          await world.chats.agents.ask(agent.chatId, const m.TeamMoved());

          expect(
            [
              world.typedInto(agent.agentId),
              world.chats.agents.recordOf(agent.chatId)?.liveTerminal?.address,
            ],
            [
              ['And the lexer.'],
              agent.agentId,
            ],
          );
        },
      );

      test(
        'Given a Claude chat whose turn ended at 01:05 with `sleep 300` running, hc saying "1 shell still running", '
        'when you pull Pause all at 01:10, '
        'then it pauses with that command never ended.',
        () async {
          final world = await worldStarted();
          final agent = await atWork(
            world,
            's685-shell',
            prompt: 'Run the check.',
            lines: [
              claudeBackgroundCall('b1', 'sleep 300', startedAt),
              claudeTaskStarted('b1', startedAt),
              claudeTurnEnd('e1', startedAt),
            ],
          );
          await world.status(
            agent.agentId,
            'working',
            msg: '1 shell still running',
          );
          await world.readThrough(agent.chatId, agent.path);
          world.clock.moveTo(pulledAt);

          await world.pauses.pauseAll();
          await untilPaused(world, agent);

          expect(
            world.chats.agents
                .recordOf(agent.chatId)
                ?.latestTerminal
                ?.tasks
                .map((task) => task.split(' ').skip(1).join(' ')),
            ['sleep 300'],
          );
        },
      );

      group(
        'Given a Claude chat writing in its turn on "Run the check.", `sleep 300` running beside it, held by Pause all since 01:10,',
        () {
          group(
            'when that command reports back as its turn ends at 01:10:40, its notice beginning the next, and Resume all brings it back at 01:52, at rest,',
            () {
              late List<String> steps;
              late List<String?> lines;

              setUpAll(() async {
                await holdNoChat(builder);
                final world = await worldStarted();
                final agent = await atWork(
                  world,
                  's685-notice',
                  prompt: 'Run the check.',
                  lines: [
                    claudeBackgroundCall('b1', 'sleep 300', startedAt),
                    claudeTaskStarted('b1', startedAt),
                  ],
                );
                world.clock.moveTo(pulledAt);
                await world.pauses.pauseAll();
                steps = [stepOf(world.chats.list.rowOf(agent.chatId)!)];
                final rows = world.chats.list.changes.listen((event) {
                  final row = event.row;
                  if (row == null || row.chatId != agent.chatId) return;
                  final step = stepOf(row);
                  if (steps.last != step) steps.add(step);
                });

                world.clock.moveTo(endedAt);
                await world.writes(agent.path, [
                  claudeTurnEnd('e1', endedAt),
                  claudeTaskNotice(
                    'b1',
                    'Background command "sleep 300" completed',
                    endedAt.add(const Duration(milliseconds: 5)),
                  ),
                ]);
                await untilPaused(world, agent);
                await rowRead(
                  world.chats.list,
                  agent.chatId,
                  (row) => row.pausedAt != null,
                );
                await rows.cancel();
                await world.chats.agents.until(
                  agent.chatId,
                  (record) => !(record.latestTerminal?.lossUnread ?? true),
                  timeout: hangAfter,
                );
                world.clock.moveTo(DateTime.utc(2026, 12, 24, 1, 52));
                await world.pauses.resumeAll();
                final back = await restsAgain(world, agent);
                await until(
                  () => world.typedInto(back).any(isResumeNote),
                  what: 'its line',
                );
                lines = [
                  for (final it in world.typedInto(back)) resumeLineIn(it),
                ];
              });

              test(
                'then its row\'s step only went forward, from its turn to its stop.',
                () {
                  expect(
                    steps.where((step) => step != 'pausing'),
                    ['ending its turn', 'stopped'],
                  );
                },
              );

              test('then Ruddr\'s line tells it that its turn was cut.', () {
                expect(lines, [
                  'You were paused at 01:10, ending your turn: continue '
                      'where you stopped.',
                ]);
              });
            },
          );
        },
      );

      test(
        'Given a Claude chat writing in its turn on "Check the parser.", which you paused by itself as the server stopped, '
        'when the server starts again, and its turn ends at 01:10:40, '
        'then it pauses with its session.',
        () async {
          final before = await worldStarted();
          final agent = await atWork(
            before,
            's685-install',
            prompt: 'Check the parser.',
          );
          before.clock.moveTo(pulledAt);
          await before.pauses.begin(agent.chatId);
          await before.close();

          final world = await ResumeWorld.start(
            builder,
            clock: before.clock,
            core: before.chats.core,
            terminals: before.chats.terminals,
          );
          await turnEnds(world, agent);
          await untilPaused(world, agent);

          expect(
            [
              world.chats.agents.recordOf(agent.chatId)?.stand,
              world.chats.agents.chat(agent.chatId)?.sessionId,
            ],
            [const m.Paused(m.PauseCause.you), 's685-install'],
          );
        },
      );

      test(
        'Given a paused Claude chat that another chat\'s agent woke with "Wake up", at work before it took it, and which you then paused again, '
        'when the server starts again, '
        'then the chat is paused, "Wake up" waiting still and waking it no more.',
        () async {
          final before = await worldStarted();
          final agent = await before.idleAgent('s685-woken');
          final other = await before.idleAgent('s685-waker');
          await before.chats.pause(agent.chatId, session: 's685-woken');
          await before.chats.agents.sendToChat(
            agent.chatId,
            'Wake up',
            caller: other.agentId,
          );
          await until(
            () => before.runsFor(agent.chatId).length == 2,
            what: 'its resume',
          );
          final back = before.latestTerminalOf(agent.chatId);
          await before.chats.agents.until(
            agent.chatId,
            (record) => record.liveTerminal?.address == back,
            timeout: hangAfter,
          );
          before.chats.terminals.label(back, {'ruddr.session': 's685-woken'});
          await before.status(back, 'working');
          await before.pauses.begin(agent.chatId);
          before.chats.terminals.status(back, 'idle');
          await untilPaused(before, agent);
          await before.close();

          final world = await ResumeWorld.start(
            builder,
            clock: before.clock,
            core: before.chats.core,
            terminals: before.chats.terminals,
          );
          await world.chats.agents.ready;

          expect(
            [
              world.chats.agents.recordOf(agent.chatId)?.stand,
              world.chats.agents.wakingHeld(agent.chatId),
              await heldOnDisk(builder, agent.chatId),
            ],
            [
              const m.Paused(m.PauseCause.you),
              false,
              [('Wake up', HeldState.waiting)],
            ],
          );
        },
      );

      group(
        'Given a Claude chat you had paused by itself, and Pause all pulled since at 01:10, another chat in its turn still,',
        () {
          late ResumeWorld world;
          late _Agent paused;
          late _Agent other;

          setUp(() async {
            world = await worldStarted();
            paused = await world.idleAgent('s685-before');
            await world.chats.pause(paused.chatId, session: 's685-before');
            other = await atWork(
              world,
              's685-other',
              prompt: 'Check the lexer.',
            );
            world.clock.moveTo(pulledAt);
            await world.pauses.pauseAll();
          });

          test(
            'when that other chat\'s agent sends it "Wake up", '
            'then the message waits on disk, resuming nobody.',
            () async {
              await world.chats.agents.sendToChat(
                paused.chatId,
                'Wake up',
                caller: other.agentId,
              );

              expect(
                [
                  await heldOnDisk(builder, paused.chatId),
                  world.runsFor(paused.chatId).length,
                ],
                [
                  [('Wake up', HeldState.waiting)],
                  1,
                ],
              );
            },
          );

          test(
            'when you resume that other chat alone, and its agent sends it "Wake up", '
            'then it resumes for it, as ever.',
            () async {
              await world.chats.agents.ask(
                other.chatId,
                const m.CancelPause(),
              );

              await world.chats.agents.sendToChat(
                paused.chatId,
                'Wake up',
                caller: other.agentId,
              );
              await until(
                () => world.runsFor(paused.chatId).length == 2,
                what: 'its resume',
              );

              expect(
                world.chats.agents.recordOf(paused.chatId)?.stand,
                isA<m.Moving>(),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
