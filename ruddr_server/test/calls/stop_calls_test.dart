import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/call_world.dart';

/// A stop that Needs you calls (S51's rule, 2), each time one starts: an
/// error, no status, a block no Allow? answers, or an exit the program made
/// itself other than code 0. An end hc reports `killed` never calls.
void main() {
  withServerpod('Calls for a stop', (sessionBuilder, _) {
    group('Given a working chat,', () {
      late CallWorld world;
      late AgentView agent;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder);
        agent = await world.launch();
      });

      test(
        'when its agent reports the error "API Error: 500", '
        'then one stopped call is made for its chat.',
        () async {
          await world.statusOf(agent, 'error', msg: 'API Error: 500');

          expect(
            [for (final call in await world.made()) (call.type, call.chatId)],
            [(CallType.stopped, agent.chatId)],
          );
        },
      );

      test(
        'when its program exits on its own with code 3, '
        'then one stopped call is made for its chat.',
        () async {
          await world.exit(agent, 3);

          expect(
            [for (final call in await world.made()) (call.type, call.chatId)],
            [(CallType.stopped, agent.chatId)],
          );
        },
      );

      test(
        'when its program exits on its own with code 0, '
        'then no call is made.',
        () async {
          await world.exit(agent, 0);

          expect(await world.made(), isEmpty);
        },
      );

      test(
        'when hc kills its program, '
        'then no call is made.',
        () async {
          await world.kill(agent);

          expect(await world.made(), isEmpty);
        },
      );

      test(
        'when Claude blocks on a question, '
        'then one stopped call is made for its chat.',
        () async {
          await world.statusOf(agent, 'blocked', kind: 'question');

          expect(
            [for (final call in await world.made()) (call.type, call.chatId)],
            [(CallType.stopped, agent.chatId)],
          );
        },
      );
    });

    group('Given a working Codex chat,', () {
      late CallWorld world;
      late AgentView agent;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder);
        agent = await world.chats.launch(kind: AgentKind.codex);
        await world.statusOf(agent, 'working');
      });

      test(
        'when Codex blocks on a permission, '
        'then one stopped call is made for its chat.',
        () async {
          await world.statusOf(agent, 'blocked', kind: 'permission');

          expect(
            [for (final call in await world.made()) (call.type, call.chatId)],
            [(CallType.stopped, agent.chatId)],
          );
        },
      );
    });

    group('Given a chat whose agent\'s error called,', () {
      late CallWorld world;
      late AgentView agent;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder);
        agent = await world.launch();
        await world.statusOf(agent, 'error', msg: 'API Error: 500');
        await world.made();
      });

      test(
        'when it works again, and reports the error again, '
        'then a second stopped call is made.',
        () async {
          await world.statusOf(agent, 'working');
          await world.statusOf(agent, 'error', msg: 'API Error: 500');

          expect(
            [for (final call in await world.made()) call.type],
            [CallType.stopped, CallType.stopped],
          );
        },
      );

      test(
        'when the server restarts, '
        'then no second call is made.',
        () async {
          await world.restart();

          expect(await world.made(), hasLength(1));
        },
      );
    });

    group('Given agents that stop with no status 200 ms after launch,', () {
      late CallWorld world;

      setUp(() async {
        world = await CallWorld.start(
          sessionBuilder,
          attentionAfter: const Duration(milliseconds: 200),
        );
      });

      test(
        'when a chat\'s agent never reports, '
        'then one stopped call is made for its chat.',
        () async {
          final agent = await world.chats.launch();
          await until(
            () =>
                world.chats.list.rowOf(agent.chatId)?.stopped ==
                AgentStop.noStatus,
          );

          expect(
            [for (final call in await world.made()) (call.type, call.chatId)],
            [(CallType.stopped, agent.chatId)],
          );
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
