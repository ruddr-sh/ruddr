import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../agents/support/pull_world.dart' show claudeScreen;
import '../agents/support/timer_gate.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles;
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import 'support/handover_fixtures.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/relaunch_fixtures.dart';

/// A chat that left an agent and came back to it, before that agent writes
/// there again (S674; S648): its row and its messages go by what came last,
/// the other agent's, never by where the first one's transcript stands.

/// [line], an agent's, as [version] of its program writes it, which its
/// chat's record takes from the read that reaches it.
String versioned(String line, String version) => jsonEncode({
  ...jsonDecode(line) as Map<String, Object?>,
  'version': version,
});

/// Claude in a chat of [world], on [session], idle, its transcript holding
/// your "Review the routing." and its "Two findings.", dated [found], that
/// turn ended.
Future<AgentView> claudeFinding(
  PauseWorld world,
  String session, {
  required DateTime found,
}) => claudeIn(
  world,
  session: session,
  state: 'idle',
  lines: [
    claudePrompt('ask-$session', 'Review the routing.', found),
    versioned(
      claudeReply('found-$session', 'Two findings.', found, tokens: 10),
      '2.1.99',
    ),
    claudeTurnEnd('reviewed-$session', found),
  ],
);

/// Picks Claude for chat [chatId], whose agent is [left], and sends it
/// [message]: Claude is in on [session], whose transcript is at [path], idle,
/// nothing written there yet. Returns its agent.
Future<AgentView> backOnClaude(
  PauseWorld world,
  int chatId, {
  required AgentView left,
  required String message,
  required String session,
  required String path,
}) async {
  await world.agents.pickAgent(
    chatId,
    NextAgent(agentKind: AgentKind.claude),
  );
  await world.agents.sendToChat(chatId, message);
  final claude = await movedAgentIn(
    world,
    chatId,
    left: left,
    session: session,
    path: path,
    labelledNow: true,
  );
  await until(
    () => world.typedInto(claude.id).isNotEmpty,
    what: 'its first message',
  );
  return claude;
}

void main() {
  withServerpod(
    'A chat back on an agent it left',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      group(
        'Given a chat on Claude, which said "Two findings.", moved to Codex with "Look again.", which said "One more finding.",',
        () {
          late PauseWorld world;
          late AgentView codex;
          late int chatId;
          late String claudeFile;
          late DateTime codexEnded;

          setUp(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
            );
            final claude = await claudeFinding(
              world,
              's674-back',
              found: DateTime.now().toUtc().subtract(
                const Duration(seconds: 4),
              ),
            );
            chatId = claude.chatId;
            claudeFile = transcriptOf(world, claude);
            codex = await moveTo(
              world,
              chatId,
              left: claude,
              kind: AgentKind.codex,
              message: 'Look again.',
              reply: 'One more finding.',
              session: 's674-codex',
              path: await newTranscript('s674-codex'),
              labelledNow: true,
            );
            await rowRead(
              world.list,
              chatId,
              (row) => row.latestMessage == 'One more finding.',
              what: 'Codex\'s answer on the row',
            );
            await world.list.readToEnd(chatId);
            codexEnded = world.list.rowOf(chatId)!.lastTurnEndedAt!;
          });

          group(
            'when Claude is picked again and "Back to you." sent, nothing written there yet,',
            () {
              setUp(() async {
                await backOnClaude(
                  world,
                  chatId,
                  left: codex,
                  message: 'Back to you.',
                  session: 's674-back',
                  path: claudeFile,
                );
                // The version its transcript names, which its record takes
                // from the read of the row it goes with.
                await world.agents.until(
                  chatId,
                  (record) => record.liveTerminal?.version != null,
                  timeout: hangAfter,
                );
              });

              test(
                'then its row still shows Codex\'s "One more finding." as its latest.',
                () {
                  expect(
                    world.list.rowOf(chatId)?.latestMessage,
                    'One more finding.',
                  );
                },
              );

              test('then its last turn\'s end is still Codex\'s.', () {
                expect(
                  world.list.rowOf(chatId)?.lastTurnEndedAt,
                  codexEnded,
                );
              });
            },
          );

          group(
            'when Claude is picked again and "Back to you." sent, nothing written there yet, and the server starts again, its rows read whole,',
            () {
              late PauseWorld after;

              setUp(() async {
                await backOnClaude(
                  world,
                  chatId,
                  left: codex,
                  message: 'Back to you.',
                  session: 's674-back',
                  path: claudeFile,
                );
                await world.close();
                after = await PauseWorld.start(
                  builder,
                  core: world.core,
                  terminals: world.terminals,
                  roles: await teamRoles(),
                  models: await listing(handoverModels),
                );
                await after.list.summarized;
              });

              test(
                'then its row shows Codex\'s "One more finding." as its latest.',
                () {
                  expect(
                    after.list.rowOf(chatId)?.latestMessage,
                    'One more finding.',
                  );
                },
              );

              test('then its last turn\'s end is Codex\'s.', () {
                expect(
                  after.list.rowOf(chatId)?.lastTurnEndedAt,
                  codexEnded,
                );
              });
            },
          );

          group(
            'then back on Claude, which said "Welcome back.", paused, and resumed by "Look again.", the server stopped before hc answered its typing,',
            () {
              setUp(() async {
                final claude = await moveTo(
                  world,
                  chatId,
                  left: codex,
                  kind: AgentKind.claude,
                  message: 'Back to you.',
                  reply: 'Welcome back.',
                  session: 's674-back',
                  path: claudeFile,
                  labelledNow: true,
                );
                await world.pauses.pause(chatId);
                final answer = world.core.onCall;
                world.core.onCall = (method, params) =>
                    method == 'terminal.send' && params['text'] == 'Look again.'
                    ? FakeHcCore.noReply
                    : answer(method, params);
                await world.agents.sendToChat(chatId, 'Look again.');
                final resumed = await world.readyResumed(claude);
                world.terminals.screens[resumed.id] = claudeScreen('');
                await world.labelSession(
                  resumed.id,
                  sessionId: 's674-back',
                  path: claudeFile,
                  source: 'resume',
                  at: DateTime.now().toUtc(),
                );
                // Going on disk before hc is asked to type it: a server that
                // stops between the two leaves it waiting, never typed.
                await until(
                  () => world.typedInto(resumed.id).contains('Look again.'),
                  what: 'hc to be asked to type "Look again."',
                );
                await untilHeld(builder, chatId, [
                  ('Look again.', HeldState.going),
                ]);
                await world.close();
                world.core.onCall = answer;
              });

              test(
                'when the server starts again and its settle time passes, nothing more written, '
                'then the message is typed again, Codex\'s old line of the same words never taken for it.',
                () async {
                  final settle = TimerGate(const Duration(hours: 1));
                  final clock = DateTime.now();
                  final roles = await teamRoles();
                  final models = await listing(handoverModels);
                  await settle.run(
                    () => PauseWorld.start(
                      builder,
                      core: world.core,
                      terminals: world.terminals,
                      now: () => clock,
                      settleAfter: settle.delay,
                      roles: roles,
                      models: models,
                    ),
                  );
                  await until(
                    () => settle.pending,
                    what: 'the settle to wait',
                  );
                  settle.fire();
                  late List<(String, HeldState)> held;
                  await until(
                    () async {
                      held = await heldOnDisk(builder, chatId);
                      return held.isEmpty || held.single.$2 == HeldState.typed;
                    },
                    what: 'the message let go, or typed again',
                  );

                  expect(held, [('Look again.', HeldState.typed)]);
                },
              );
            },
          );
        },
      );
    },
  );
}
