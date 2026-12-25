import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../agents/support/timer_gate.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart'
    show
        claudeCompaction,
        claudePrompt,
        claudeReply,
        claudeTurnEnd,
        codexCompaction,
        codexPrompt,
        codexReply,
        codexSessionMeta,
        codexTokenCount,
        codexTurnEnd;
import 'support/pause_world.dart';

/// A compaction across a pause (S190; compaction.md, Each compactor): an ask
/// the pause meets is kept, its focus with it (compaction-path/p4 A); over
/// the threshold the `/compact` of a Pause all that compacts first takes it
/// (S708), else it goes first once the agent is back. The switch off stops
/// the pause's own (compaction-path/p3 A). A pause after a Codex compaction marks once the
/// note of its focus, proven by its own line, has had its turn, and a
/// restart's settle reads that line too, typing the note once (S296).
void main() {
  withServerpod('A compaction across a pause', (builder, _) {
    /// Launches Claude in [world], reporting [session], at a transcript of
    /// one turn at [tokens], ended 5 seconds ago, hc saying [state].
    /// Returns its agent and its transcript's path.
    Future<(AgentView, String)> chatOf(
      PauseWorld world, {
      required String session,
      required int tokens,
      String state = 'idle',
    }) async {
      final agent = await world.launch();
      final at = DateTime.now().toUtc().subtract(const Duration(seconds: 5));
      final path = '${(await scratchFolder()).path}/chat.jsonl';
      await writeLines(path, [
        claudeReply('reply', 'Ready.', at, tokens: tokens),
        claudeTurnEnd('end', at),
      ]);
      await world.labelSession(agent.id, sessionId: session, path: path);
      await rowRead(
        world.list,
        agent.chatId,
        (row) => row.lastTurnEndedAt == at,
      );
      await world.status(agent.id, state);
      return (agent, path);
    }

    /// [future]'s error, or null once it completes.
    Future<Object?> outcomeOf(Future<void> future) =>
        future.then<Object?>((_) => null, onError: (Object error) => error);

    /// Pauses [agent], working, with [pause], and ends its turn in its
    /// transcript at [path] at [tokens], hc then saying idle; returns the
    /// pause under way (mechanics only).
    Future<Future<Object?>> pausedAtItsTurnEnd(
      PauseWorld world,
      AgentView agent,
      String path, {
      required Future<void> Function() pause,
      required int tokens,
    }) async {
      final pausing = outcomeOf(pause());
      final end = DateTime.now().toUtc();
      await appendLines(path, [
        claudeReply('reply-2', 'Done.', end, tokens: tokens),
        claudeTurnEnd('end-2', end),
      ]);
      await rowRead(
        world.list,
        agent.chatId,
        (row) => row.lastTurnEndedAt == end,
      );
      await world.status(agent.id, 'idle');
      return pausing;
    }

    group(
      'Given a working Claude chat at 120,000 tokens reporting session "s190-under", its coordinator\'s ask with the focus "Keep the plan." owed, another agent\'s "Mail." gone in meanwhile, its line in its transcript,',
      () {
        late PauseWorld world;
        late AgentView agent;
        late String path;
        late AgentView other;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          (agent, path) = await chatOf(
            world,
            session: 's190-under',
            tokens: 120000,
            state: 'working',
          );
          other = await world.launch();
          await world.compactor.compactMember(
            agent.chatId,
            focus: 'Keep the plan.',
          );
          await world.agents.sendToChat(
            agent.chatId,
            'Mail.',
            caller: other.id,
          );
          await until(
            () => world.typedInto(agent.id).isNotEmpty,
            what: 'the mail typed',
          );
          await appendLines(path, [
            claudePrompt(
              'mail',
              world.typedInto(agent.id).single,
              DateTime.now().toUtc(),
            ),
          ]);
        });

        group('when you pause it at its turn\'s end, and then resume it,', () {
          late List<String> typedAsItPaused;
          late List<String> typed;

          setUpAll(() async {
            await await pausedAtItsTurnEnd(
              world,
              agent,
              path,
              pause: () => world.pauses.pause(agent.chatId),
              tokens: 120000,
            );
            typedAsItPaused = world.typedInto(agent.id);
            await world.agents.resume(agent.chatId);
            final back = await world.readyResumed(agent);
            await until(() => world.typedInto(back.id).isNotEmpty);
            typed = world.typedInto(back.id);
          });

          test('then only the mail was typed before it paused.', () {
            expect(typedAsItPaused, [
              '<hc from="${other.id}">Mail.</hc>',
            ]);
          });

          test(
            'then on its resume its bare /compact goes in first, its focus kept for its note (S483 A).',
            () {
              expect(typed, ['/compact']);
            },
          );
        });
      },
    );

    group(
      'Given a Claude chat at 200,000 tokens writing its reply, reporting session "s190-over", its coordinator\'s ask with the focus "Keep the plan." owed,',
      () {
        late PauseWorld world;
        late AgentView agent;
        late String path;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          (agent, path) = await chatOf(
            world,
            session: 's190-over',
            tokens: 200000,
            state: 'working',
          );
          // Its working row gone, as it writes.
          world.terminals.screens[agent.id] =
              '❯ Write it.\n\n● The parser reads each line\n';
          await world.compactor.compactMember(
            agent.chatId,
            focus: 'Keep the plan.',
          );
        });

        group(
          'when Pause all takes it at its turn\'s end, compacting large contexts first, and its compaction lands,',
          () {
            late List<String> typed;
            late Object? outcome;

            setUpAll(() async {
              final pausing = await pausedAtItsTurnEnd(
                world,
                agent,
                path,
                pause: () async {
                  await world.pauses.pauseAll(compactFirst: true);
                  await world.agents.until(
                    agent.chatId,
                    (record) => record.phase == m.AgentPhase.paused,
                    timeout: hangAfter,
                  );
                },
                tokens: 200000,
              );
              await until(() => world.typedInto(agent.id).isNotEmpty);
              await appendLines(path, [
                claudeCompaction(
                  'compacted',
                  DateTime.now().toUtc(),
                  trigger: 'manual',
                  before: 200000,
                  after: 20000,
                ),
              ]);
              outcome = await pausing;
              typed = world.typedInto(agent.id);
            });

            test(
              'then the pause\'s own /compact goes in alone and bare, its focus never typed into the pause (S483 A).',
              () {
                expect(typed, ['/compact']);
              },
            );

            test('then its pause completes.', () {
              expect(outcome, isNull);
            });

            group('when you then resume it,', () {
              late List<String> typedBack;

              setUpAll(() async {
                await world.agents.resume(agent.chatId);
                final back = await world.readyResumed(agent);
                await until(
                  () => world.typedInto(back.id).isNotEmpty,
                  what: 'its resumed agent to be typed its note',
                );
                typedBack = world.typedInto(back.id);
              });

              test(
                'then the note of its focus goes in first once it is back.',
                () {
                  expect(typedBack, [
                    '<ruddr-watch>\n'
                        'compacted as asked, to carry on from this focus:\n'
                        'Keep the plan.\n'
                        '</ruddr-watch>',
                  ]);
                },
              );
            });
          },
        );
      },
    );

    group(
      'Given an idle Claude chat at 160000 tokens reporting session "s190-off", its compaction switch off,',
      () {
        late PauseWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          (agent, _) = await chatOf(
            world,
            session: 's190-off',
            tokens: 160000,
          );
          await world.agents.setAutoCompact(agent.chatId, false);
          await until(
            () => world.list.rowOf(agent.chatId)?.autoCompact == false,
          );
        });

        group('when Pause all takes it, compacting large contexts first,', () {
          late m.AgentRecord? paused;
          late List<String> typed;

          setUpAll(() async {
            await world.pauses.pauseAll(compactFirst: true);
            paused = await world.agents.until(
              agent.chatId,
              (record) => record.phase == m.AgentPhase.paused,
              timeout: hangAfter,
            );
            typed = world.typedInto(agent.id);
          });

          test('then it pauses with no /compact typed.', () {
            expect([paused != null, typed], [true, isEmpty]);
          });
        });
      },
    );
    group(
      'Given an idle Codex chat reporting session "s296-note", its coordinator\'s /compact with the focus "Keep the plan." gone in, its compaction line come, and its focus\'s note gone in once it compacted,',
      () {
        const note =
            '<ruddr-watch>\n'
            'compacted as asked, to carry on from this focus:\n'
            'Keep the plan.\n'
            '</ruddr-watch>';
        late PauseWorld world;
        late AgentView agent;
        late String path;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          agent = await world.launch(kind: AgentKind.codex);
          final at = DateTime.now().toUtc().subtract(
            const Duration(seconds: 5),
          );
          path = '${(await scratchFolder()).path}/chat.jsonl';
          await writeLines(path, [
            codexSessionMeta('s296-note', at),
            codexPrompt('prompt', 'Write it.', at),
            codexReply('reply', 'Written.', at),
            codexTokenCount(40000, at),
            codexTurnEnd(at),
          ]);
          await world.labelSession(
            agent.id,
            sessionId: 's296-note',
            path: path,
          );
          await rowRead(
            world.list,
            agent.chatId,
            (row) => row.lastTurnEndedAt == at,
          );
          await world.status(agent.id, 'idle');
          await world.compactor.compactMember(
            agent.chatId,
            focus: 'Keep the plan.',
          );
          await until(() => world.typedInto(agent.id).contains('/compact'));
          await world.status(agent.id, 'working');
          final compacted = DateTime.now().toUtc();
          await appendLines(path, [
            codexCompaction('compaction', compacted),
            codexTokenCount(8000, compacted),
          ]);
          await world.status(agent.id, 'idle');
          await until(() => world.typedInto(agent.id).contains(note));
        });

        group(
          'when you pause it, and its transcript then shows the note taken and its turn ended,',
          () {
            late m.AgentPhase? phase;

            setUpAll(() async {
              final pausing = outcomeOf(world.pauses.pause(agent.chatId));
              final at = DateTime.now().toUtc();
              await appendLines(path, [
                codexPrompt('note', note, at),
                codexReply('carried', 'Carrying on.', at),
                codexTokenCount(9000, at),
                codexTurnEnd(at.add(const Duration(milliseconds: 1))),
              ]);
              await pausing;
              final record = await world.agents.until(
                agent.chatId,
                (record) => record.phase == m.AgentPhase.paused,
                timeout: hangAfter,
              );
              phase = record?.phase;
            });

            test(
              'then it pauses: its wait for its turn\'s end ends, the note\'s line proving its ask (S296, R1).',
              () {
                expect(phase, m.AgentPhase.paused);
              },
            );
          },
        );
      },
    );
    group(
      'Given an idle Codex chat reporting session "s296-focus", its compaction\'s focus "Keep the plan." kept first for it as the server\'s note, typed in while hc\'s answer to it was lost,',
      () {
        const note = '<ruddr-watch>\nKeep the plan.\n</ruddr-watch>';
        late PauseWorld world;
        late AgentView agent;
        late String path;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          agent = await world.launch(kind: AgentKind.codex);
          path = '${(await scratchFolder()).path}/chat.jsonl';
          await writeLines(path, [
            codexSessionMeta('s296-focus', DateTime.now().toUtc()),
          ]);
          await world.labelSession(
            agent.id,
            sessionId: 's296-focus',
            path: path,
          );
          await world.untilTailReads(agent.chatId, path);
          await world.status(agent.id, 'idle');
          final answer = world.core.onCall;
          world.core.onCall = (method, params) =>
              method == 'terminal.send' && params['text'] == note
              ? FakeHcCore.noReply
              : answer(method, params);
          addTearDown(() => world.core.onCall = answer);
          await world.agents.keepFirstWith(agent.chatId, [
            note,
          ], (_, _) async {});
          await until(() => world.typedInto(agent.id).contains(note));
          await untilHeld(builder, agent.chatId, [(note, HeldState.going)]);
        });

        group(
          'when the server stops, Codex\'s transcript shows the note taken and its turn ended meanwhile, and the server starts again and settles what went in,',
          () {
            late List<String> typed;

            setUpAll(() async {
              final answer = world.core.onCall;
              await world.close();
              final took = DateTime.now().toUtc();
              await appendLines(path, [
                codexPrompt('focus', note, took),
                codexTurnEnd(took.add(const Duration(milliseconds: 1))),
              ]);
              world.core.onCall = answer;
              final settle = TimerGate(const Duration(hours: 1));
              final now = DateTime.now();
              final again = await settle.run(
                () => PauseWorld.start(
                  builder,
                  core: world.core,
                  terminals: world.terminals,
                  now: () => now,
                  settleAfter: settle.delay,
                ),
              );
              if (settle.pending) settle.fire();
              await untilHeld(builder, agent.chatId, []);
              typed = again.typedInto(agent.id);
            });

            test(
              'then the note went in once: its line, which draws nothing, settles it (S296).',
              () {
                expect(typed, [note]);
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
