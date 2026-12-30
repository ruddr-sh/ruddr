import 'dart:io';

import 'package:ruddr_server/src/agents/agents_here.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show tokenOf;
import 'support/held_sessions.dart';
import 'support/pause_chats.dart' show holdNoChat;
import 'support/pause_world.dart';

/// A chat whose agent's own program is gone from the machine, as one you
/// removed (S864): nothing starts there, and what would start it says so, your
/// message left Not sent (S766), as with its folder gone (S831). Once the
/// program is back, all goes as ever.
void main() {
  const gone = "its agent is gone: Claude Code isn't installed";

  /// Waits until chat [chatId] shows a message Not sent, and returns it
  /// (mechanics only).
  Future<ChatItem> notSentIn(PauseWorld world, int chatId) async {
    ChatItem? found() => world.agents
        .heldOf(chatId)
        .where((item) => item.notSent != null)
        .firstOrNull;
    await until(() => found() != null, what: 'a message Not sent');
    return found()!;
  }

  /// Why [asked] is refused (mechanics only): it fails when it isn't.
  Future<String> refusalOf(Future<Object?> asked) async {
    try {
      await asked;
    } on AgentException catch (error) {
      return error.message;
    }
    throw StateError('it was taken');
  }

  withServerpod(
    'A chat whose agent is gone',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      // No chat an earlier scenario's Pause all held holds this one's.
      setUp(() => holdNoChat(builder));

      /// [world]'s machine has [here] alone from now on, looked for as each is
      /// asked.
      void machineHas(PauseWorld world, Set<AgentKind> here) =>
          world.agents.here = AgentsHere(
            has: here.contains,
            signedIn: (_) => true,
            gone: (kind) async => !here.contains(kind),
          );

      group('Given a paused Claude chat, and Claude removed from the PC since,', () {
        late HeldSessions sessions;
        late PauseWorld world;
        late AgentView paused;

        setUp(() async {
          sessions = HeldSessions(builder);
          addTearDown(sessions.release);
          world = await PauseWorld.start(builder, agentSessions: sessions.call);
          (paused, _) = await world.pausedChat(
            's864-gone-${DateTime.now().microsecondsSinceEpoch}',
          );
          machineHas(world, {AgentKind.codex});
        });

        test(
          'when you send it "Fix the parser.", '
          'then your message is Not sent, saying that Claude is gone, and nothing ran.',
          () async {
            await world.agents.sendToChat(paused.chatId, 'Fix the parser.');
            final notSent = await notSentIn(world, paused.chatId);

            expect(
              (
                text: notSent.text,
                why: notSent.notSent,
                runs: world.runsOf(paused.chatId).length,
              ),
              (text: 'Fix the parser.', why: gone, runs: 1),
            );
          },
        );

        test(
          'when you send it "Fix the parser.", its start refused before the server hears that the message is written, '
          'then your message is Not sent, saying that Claude is gone.',
          () async {
            sessions.holdAnswer((answer) => answer is HeldMessage);
            final sent = world.agents.sendToChat(
              paused.chatId,
              'Fix the parser.',
            );
            await untilDone(sessions.held, 'its message written');
            await until(
              () => world.agents.waitingCount(paused.chatId) == 0,
              what: 'its start refused',
            );
            sessions.release();
            await sent;

            expect(
              [
                for (final item in world.agents.heldOf(paused.chatId))
                  (item.text, item.notSent),
              ],
              [('Fix the parser.', gone)],
            );
          },
        );

        test(
          'when you send it "Fix the parser." and, Claude installed again, send it again, '
          'then it goes into its agent.',
          () async {
            await world.agents.sendToChat(paused.chatId, 'Fix the parser.');
            final notSent = await notSentIn(world, paused.chatId);
            machineHas(world, {AgentKind.claude});

            await world.agents.sendAgain(paused.chatId, notSent.id);
            final back = await world.readyResumed(paused);
            await until(
              () => world.typedInto(back.id).isNotEmpty,
              what: 'your message typed',
            );

            expect(world.typedInto(back.id), ['Fix the parser.']);
          },
        );

        test(
          'when you resume it, '
          "then it's refused, saying that Claude is gone, and the chat is paused still.",
          () async {
            final refused = await refusalOf(world.agents.resume(paused.chatId));

            expect(
              (
                refused: refused,
                paused: world.stateOf(paused.chatId).pausedAt != null,
              ),
              (refused: gone, paused: true),
            );
          },
        );

        test(
          'when another agent sends it "Look at the parser.", '
          'then that agent is told that Claude is gone, and nothing waits.',
          () async {
            machineHas(world, {AgentKind.claude});
            final other = await world.launch();
            machineHas(world, {AgentKind.codex});

            final refused = await refusalOf(
              world.team.send(
                tokenOf(world.core, other.chatId),
                'chat:${paused.chatId}',
                'Look at the parser.',
              ),
            );

            expect(
              (
                refused: refused,
                waiting: world.agents.heldOf(paused.chatId).length,
              ),
              (refused: gone, waiting: 0),
            );
          },
        );
      });

      group(
        'Given a Claude chat that runs, and Claude removed from the PC since,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUp(() async {
            world = await PauseWorld.start(builder);
            final session =
                's864-runs-${DateTime.now().microsecondsSinceEpoch}';
            agent = await world.launch();
            await world.labelSession(
              agent.id,
              sessionId: session,
              path: '${Directory.systemTemp.path}/$session.jsonl',
            );
            await world.status(agent.id, 'idle');
            machineHas(world, {AgentKind.codex});
          });

          test('when you send it "Fix the parser.", '
              'then it goes into its agent, which runs still.', () async {
            await world.agents.sendToChat(agent.chatId, 'Fix the parser.');
            await until(
              () => world.typedInto(agent.id).isNotEmpty,
              what: 'your message typed',
            );

            expect(world.typedInto(agent.id), ['Fix the parser.']);
          });

          test(
            'when you start it fresh, '
            "then it's refused, saying that Claude is gone, and its agent runs on.",
            () async {
              final refused = await refusalOf(
                world.agents.startFresh(agent.chatId),
              );

              expect(
                (refused: refused, runs: world.agentOf(agent.chatId)?.id),
                (refused: gone, runs: agent.id),
              );
            },
          );
        },
      );

      test(
        'Given a PC with Codex alone, '
        "when a new chat is started on Claude, as by a phone whose lists are old, "
        "then it's refused, saying that Claude Code isn't installed.",
        () async {
          final world = await PauseWorld.start(builder);
          machineHas(world, {AgentKind.codex});

          final refused = await refusalOf(world.launch());

          expect(refused, "Claude Code isn't installed here");
        },
      );
    },
  );
}
