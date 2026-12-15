import 'package:ruddr_server/src/agents/shortcut_lists.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';

/// A box's lists on the wire (S230; SPEC §12.1): each in the stream's one
/// envelope, its kind saying what it holds, so an app from before a new
/// kind survives it.
void main() {
  withServerpod('A box\'s lists on the wire', (sessionBuilder, endpoints) {
    group(
      'Given an Antigravity chat, its lists asked of Antigravity as its kit recorded them,',
      () {
        late AgentView agent;

        setUp(() async {
          final world = await ChatWorld.start(sessionBuilder);
          final lists = ShortcutLists(
            programs: {
              AgentKind.antigravity: Player(
                Kit.named('antigravity'),
              ).programTaking('shortcuts.jsonl'),
            },
          );
          addTearDown(lists.close);
          world.agents.shortcutLists = lists;
          RuddrServices.agents = world.agents;
          addTearDown(() => RuddrServices.agents = null);
          agent = await world.launch(kind: AgentKind.antigravity);
        });

        test(
          'when the app watches its box\'s lists, '
          'then they come as one lists event holding Antigravity\'s.',
          () async {
            final events = await endpoints.agents
                .watchShortcuts(asOwner(sessionBuilder), agent.chatId)
                .toList();

            expect(
              [
                for (final event in events)
                  (event.kind, event.shortcuts?.agent),
              ],
              [(ShortcutsEventKind.lists, AgentKind.antigravity)],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
