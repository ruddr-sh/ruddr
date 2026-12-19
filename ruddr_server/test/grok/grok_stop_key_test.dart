import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/pause_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../transcripts/support/fixtures.dart';
import 'support/grok_lines.dart';

/// Ruddr stops a Grok turn with the key Grok takes (S535;
/// AgentProgram.stopKey): Ctrl+C, since Grok's Esc, which hc's interrupt
/// presses, never cancels a turn (S530's probe). A Claude turn still takes
/// hc's interrupt, as pause_one_test, pause_all_test and
/// agent_service_test pin.
void main() {
  withServerpod(
    'Stopping a Grok turn',
    (builder, _) {
      /// Launches Grok in [world] reporting [session], at a transcript of
      /// one turn that ended, then has the server type [text], its
      /// transcript take it and hc say it works on it: its agent and its
      /// transcript's path (mechanics only).
      Future<(AgentView, String)> grokInTurn(
        PauseWorld world,
        String session,
        String text,
      ) async {
        final agent = await world.launch(kind: AgentKind.grok);
        final at = DateTime.now().toUtc().subtract(const Duration(seconds: 5));
        final path = '${(await scratchFolder()).path}/$session.jsonl';
        await writeLines(path, [
          grokUser(session, 1, 'Ready?', at),
          grokReply(session, 2, 'Ready.', at),
          grokTurn(session, 1, at),
        ]);
        await world.labelSession(agent.id, sessionId: session, path: path);
        await world.status(agent.id, 'idle');
        await world.agents.send(agent.id, text);
        await appendLines(path, [
          grokUser(session, 3, text, DateTime.now().toUtc()),
        ]);
        await world.status(agent.id, 'working');
        return (agent, path);
      }

      /// Has Grok in [world], reporting [session] at [path], stop its turn
      /// at Ctrl+C once hc answered the press, as it does: its transcript
      /// tells its turn's end as the server's mirror writes it at its rest,
      /// and hc's count of its turns moves as it leaves working. Esc
      /// changes nothing, nor does hc's interrupt, which presses it (S530's
      /// probe).
      void stopsAtCtrlC(PauseWorld world, String session, String path) {
        world.terminals.onKeys = (address, keys) {
          if (keys.contains('ctrl+c')) {
            final turn = world.terminals.records[address]!['turn']! as int;
            unawaited(
              Future<void>.delayed(Duration.zero, () async {
                await appendLines(path, [
                  grokTurn(session, 2, DateTime.now().toUtc()),
                ]);
                world.terminals.status(address, 'idle', turn: turn + 1);
              }),
            );
          }
        };
      }

      /// What hc was asked to do in [agentId]'s terminal that stops or
      /// types, in order: `interrupt` for its interrupt, each stop key it
      /// pressed by its name, the text it typed, and `kill` for its end.
      List<String> callsOf(PauseWorld world, String agentId) => [
        for (final (method, params) in world.core.calls)
          if (params['terminal'] == agentId)
            ...switch (method) {
              'terminal.interrupt' => ['interrupt'],
              'terminal.keys' => [
                for (final key in params['keys']! as List)
                  if (key == 'ctrl+c' || key == 'esc') key as String,
              ],
              'terminal.send' => [params['text']! as String],
              'terminal.kill' => ['kill'],
              _ => const <String>[],
            },
      ];

      group(
        'Given a Grok chat reporting session "g-now", in the turn of "Go on", which stops at Ctrl+C,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            final String path;
            (agent, path) = await grokInTurn(world, 'g-now', 'Go on');
            stopsAtCtrlC(world, 'g-now', path);
          });

          group('when you pause it now,', () {
            late List<String> calls;
            late Chat stored;

            setUpAll(() async {
              await world.pauses.pause(agent.chatId, now: true);
              await until(
                () => world.stateOf(agent.chatId).pausedAt != null,
                what: 'its chat to pause',
              );
              calls = callsOf(world, agent.id);
              stored = (await Chat.db.findById(builder.build(), agent.chatId))!;
            });

            test('then Ctrl+C stops its turn before its terminal ends.', () {
              expect(calls, ['Go on', 'ctrl+c', 'kill']);
            });

            test('then its chat is paused on disk with its session.', () {
              expect(
                (stored.agentState.pausedAt != null, stored.sessionId),
                (true, 'g-now'),
              );
            });
          });
        },
      );

      group(
        'Given a Grok chat reporting session "g-all", in the turn of "Go on", which stops at Ctrl+C,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            final String path;
            (agent, path) = await grokInTurn(world, 'g-all', 'Go on');
            stopsAtCtrlC(world, 'g-all', path);
          });

          group('when you pull Pause all now,', () {
            late List<String> calls;
            late Chat stored;

            setUpAll(() async {
              await world.pauses.pauseAll(now: true);
              await until(
                () => world.stateOf(agent.chatId).pausedAt != null,
                what: 'its chat to pause',
              );
              calls = callsOf(world, agent.id);
              stored = (await Chat.db.findById(builder.build(), agent.chatId))!;
            });

            test('then Ctrl+C stops its turn before its terminal ends.', () {
              expect(calls, ['Go on', 'ctrl+c', 'kill']);
            });

            test('then its chat is paused on disk with its session.', () {
              expect(
                (stored.agentState.pausedAt != null, stored.sessionId),
                (true, 'g-all'),
              );
            });
          });
        },
      );

      group(
        'Given a Grok chat reporting session "g-stop", in the turn of "Go on", which stops at Ctrl+C,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUp(() async {
            world = await PauseWorld.start(builder);
            final String path;
            (agent, path) = await grokInTurn(world, 'g-stop', 'Go on');
            stopsAtCtrlC(world, 'g-stop', path);
          });

          test('when you press Stop, '
              'then Ctrl+C stops its turn.', () async {
            await world.agents.interrupt(agent.id);

            expect(callsOf(world, agent.id), ['Go on', 'ctrl+c']);
          });

          test(
            'when the server sends it "Do this instead" with interrupt, '
            'then Ctrl+C stops its turn before the message is typed.',
            () async {
              await world.agents.send(
                agent.id,
                'Do this instead',
                interrupt: true,
              );

              expect(callsOf(world, agent.id), [
                'Go on',
                'ctrl+c',
                'Do this instead',
              ]);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
