import 'dart:async';

import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';
import 'package:serverpod/serverpod.dart' show Session;

import '../hc/support/waits.dart';
import '../hc/support/fake_core.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

void main() {
  withServerpod('Relaunch completion ordering', (builder, _) {
    group(
      'Given a relaunch whose replacement is running when the server restarts, and its adoption write held,',
      () {
        late PauseWorld world;
        late Chat chat;
        late Completer<void> release;

        setUpAll(() async {
          final before = await PauseWorld.start(builder);
          final old = await claudeIn(
            before,
            session: 'review-adopt-mark',
            model: 'opus',
            effort: 'max',
            state: 'done',
          );
          await before.close();
          chat = (await Chat.db.findById(builder.build(), old.chatId))!;
          await Chat.db.updateRow(
            builder.build(),
            chat.copyWith(
              pausedAt: DateTime.now().toUtc(),
              hcAddress: null,
              relaunching: true,
              resuming: true,
              sessionId: 'review-adopt-mark',
            ),
            columns: (t) => [
              t.pausedAt,
              t.hcAddress,
              t.relaunching,
              t.resuming,
              t.sessionId,
            ],
          );
          before.terminals.records.clear();
          before.terminals.records['t71'] = terminalRecord(
            't71',
            labels: {
              'app': 'ruddr',
              'ruddr.chat': '${chat.id}',
              'ruddr.agent': 'claude',
              'ruddr.launch': '${LaunchRecipe.version}',
              'ruddr.session': 'review-adopt-mark',
            },
            status: {'state': 'done'},
          );
          // Run for its resume, so after its pause (S168: an unlabelled
          // terminal made before it isn't the resume's).
          before.terminals.records['t71']!['created_ms'] =
              DateTime.now().millisecondsSinceEpoch;
          before.core.terminals = before.terminals.records.values.toList();
          final writing = Completer<void>();
          release = Completer<void>();
          addTearDown(() {
            if (!release.isCompleted) release.complete();
          });
          var armed = true;
          world = await PauseWorld.start(
            builder,
            core: before.core,
            terminals: before.terminals,
            relaunching: true,
            agentSessions: <T>(Future<T> Function(Session) action) async {
              if (armed && T == Chat) {
                armed = false;
                writing.complete();
                await release.future;
              }
              return action(builder.build());
            },
          );
          await writing.future;
        });

        group('when a device watches the fleet before adoption finishes,', () {
          late List<String> joined;

          setUpAll(() async {
            await world.agents.watchFleet().first;
            release.complete();
            await until(() => !world.chatOf(chat.id!).relaunching);
            await until(() => world.agents.agents['t71']?.live ?? false);
            joined = [
              for (final a in world.agents.agents.values)
                if (a.chatId == chat.id) a.id,
            ];
          });

          test('then it joins once its row is back.', () {
            expect(joined, ['t71']);
          });
        });
      },
    );

    group(
      'Given an old Claude agent whose replacement was reported before its revival write completes,',
      () {
        late PauseWorld world;
        late AgentView old;
        late String replacement;
        late Completer<void> release;

        setUpAll(() async {
          final before = await PauseWorld.start(builder);
          old = await claudeIn(
            before,
            session: 'review-fleet-write',
            model: 'opus',
            effort: 'max',
            state: 'done',
          );
          await asLaunchedBefore(builder, before, old);
          await before.close();
          var armed = false;
          final writing = Completer<void>();
          release = Completer<void>();
          addTearDown(() {
            if (!release.isCompleted) release.complete();
          });
          before.terminals.onRun = (address) {
            replacement = address;
            armed = true;
          };
          world = await PauseWorld.start(
            builder,
            core: before.core,
            terminals: before.terminals,
            relaunching: true,
            agentSessions: <T>(Future<T> Function(Session) action) async {
              if (armed && T == Chat) {
                armed = false;
                writing.complete();
                await release.future;
              }
              return action(builder.build());
            },
          );
          await writing.future;
          await until(
            () => world.agents.gateway.terminals.containsKey(replacement),
          );
        });

        group('when the device watches while the revival is written,', () {
          late List<String> early;
          late Chat storedBefore;
          late Chat storedAfter;
          late List<String> joined;

          setUpAll(() async {
            final snapshot = await world.agents.watchFleet().first;
            early = [
              for (final agent in snapshot.agents ?? <AgentView>[])
                if (agent.chatId == old.chatId && agent.live) agent.id,
            ];
            storedBefore = (await Chat.db.findById(
              builder.build(),
              old.chatId,
            ))!;
            release.complete();
            await until(() => world.resumedAgentOf(old) != null);
            await until(() => !world.chatOf(old.chatId).relaunching);
            storedAfter = (await Chat.db.findById(
              builder.build(),
              old.chatId,
            ))!;
            joined = [
              for (final agent in world.agents.agents.values)
                if (agent.chatId == old.chatId && agent.live) agent.id,
            ];
          });

          test('then no replacement is shown before its durable revival.', () {
            expect(early, isEmpty);
            expect(storedBefore.relaunching, isTrue);
            expect(storedBefore.pausedAt, isNotNull);
          });

          test(
            'then the replacement joins with its row live and its marks clear.',
            () {
              expect(joined, [replacement]);
              expect(
                (
                  storedAfter.hcAddress,
                  storedAfter.pausedAt,
                  storedAfter.relaunching,
                  storedAfter.resuming,
                ),
                (replacement, null, false, false),
              );
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
