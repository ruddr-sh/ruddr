import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

void main() {
  withServerpod('An agent\'s screen', (sessionBuilder, endpoints) {
    /// What [call] threw, or null.
    Future<Object?> failureOf(Future<void> Function() call) async {
      try {
        await call();
      } catch (error) {
        return error;
      }
      return null;
    }

    AgentErrorKind? kindOf(Object? error) =>
        error is AgentException ? error.kind : null;

    group('Given a live Claude agent whose screen shows its own dialog,', () {
      late ChatWorld world;
      late AgentView agent;
      const dialogScreen = '''
 Bash command
   git push origin fix/sync-retry
 Do you want to proceed?
 ❯ 1. Yes
   2. No
''';

      setUpAll(() async {
        world = await ChatWorld.start(sessionBuilder);
        agent = await world.launch();
        world.terminals.screens[agent.id] = dialogScreen;
      });

      test(
        'when the server reads its screen, '
        'then it gets the screen\'s text.',
        () async {
          final screen = await world.agents.screen(agent.id);

          expect(screen, dialogScreen);
        },
      );
    });

    group('Given a terminal of another server\'s chat on the same core,', () {
      late ChatWorld world;

      setUpAll(() async {
        world = await ChatWorld.start(sessionBuilder);
        final record = terminalRecord(
          't90',
          labels: {'app': 'ruddr', 'ruddr.chat': '987654321'},
        );
        world.terminals.records['t90'] = record;
        world.terminals.screens['t90'] = 'Another server\'s screen';
        world.core.terminals = world.terminals.records.values.toList();
        world.terminals.push('t90', 'created', record);
        await hcHolds(world.agents.gateway, address: 't90');
      });

      test(
        'when the server reads its screen, '
        'then it is refused as not found.',
        () async {
          final failure = await failureOf(() => world.agents.screen('t90'));

          expect(kindOf(failure), AgentErrorKind.notFound);
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
