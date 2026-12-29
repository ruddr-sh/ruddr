import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles;
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart' show claudePrompt;
import 'support/handover_fixtures.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';

/// A message the server keeps for a chat's agent is told under an id no
/// other had, though the database gives its row the number of one that went
/// (A525): an app that took the first as gone takes no later one for it, and
/// says under it that it waits.
void main() {
  withServerpod(
    'The id of a message that waits',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      group(
        'Given a Claude chat that took your "First", kept for it while it was paused, and works on it,',
        () {
          late PauseWorld world;
          late AgentView paused;
          late String first;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
            );
            final String path;
            (paused, path) = await world.pausedChat('a525-ids');
            await world.agents.sendToChat(paused.chatId, 'First');
            first = world.agents.heldOf(paused.chatId).single.id;
            final resumed = await world.readyResumed(paused);
            await untilHeld(builder, paused.chatId, [
              ('First', HeldState.typed),
            ]);
            await world.labelSession(
              resumed.id,
              sessionId: 'a525-ids',
              path: path,
              source: 'resume',
            );
            await appendLines(path, [
              claudePrompt('first', 'First', DateTime.now().toUtc()),
            ]);
            await untilHeld(builder, paused.chatId, []);
            await world.status(resumed.id, 'working');
          });

          group(
            'when Codex is picked to take it over and you send it "Second",',
            () {
              late ChatItem second;

              setUpAll(() async {
                await world.agents.pickAgent(
                  paused.chatId,
                  NextAgent(agentKind: AgentKind.codex),
                );
                await world.agents.sendToChat(paused.chatId, 'Second');
                await until(
                  () => world.agents.heldOf(paused.chatId).isNotEmpty,
                  what: '"Second" kept',
                );
                second = world.agents.heldOf(paused.chatId).single;
              });

              test('then "Second" waits under an id "First" never had.', () {
                expect(second.text, 'Second');
                expect(second.id, isNot(first));
              });
            },
          );
        },
      );
    },
  );
}
