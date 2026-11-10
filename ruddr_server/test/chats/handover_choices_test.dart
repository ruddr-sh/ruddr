import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/compaction_world.dart'
    show claudePermissionMode, claudeReply, claudeTurnEnd;
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// S48: a handover keeps the session's choices before its terminal ends,
/// including a server restart while hc keeps its agent alive.
void main() {
  withServerpod('Choices through a handover', (builder, _) {
    group(
      'Given Claude launched on haiku at low whose last reply ran claude-sonnet-5-5 at high in plan mode, '
      'with its pause marked before the server stopped while hc kept its agent alive,',
      () {
        late PauseWorld before;
        late AgentView agent;

        setUpAll(() async {
          before = await PauseWorld.start(builder);
          final at = DateTime.now().toUtc().subtract(
            const Duration(seconds: 5),
          );
          agent = await claudeIn(
            before,
            session: 'handover-core-kept',
            model: 'haiku',
            effort: 'low',
            state: 'idle',
            lines: [
              claudePermissionMode('plan'),
              claudeReply(
                'new-choice',
                'Ready to pause.',
                at,
                tokens: 40000,
                requestedModel: 'claude-sonnet-5-5',
                effort: 'high',
              ),
              claudeTurnEnd('new-choice-end', at),
            ],
          );
          await before.agents.markPausing(
            agent.chatId,
            'handover-core-kept',
            ready: () => true,
          );
          await before.close();
        });

        group('when the server finishes the pause and you resume it,', () {
          late List<String> resumed;

          setUpAll(() async {
            final after = await PauseWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
            );
            await until(() => after.chatOf(agent.chatId).pausedAt != null);
            await after.agents.resume(agent.chatId);
            final argv = after.runsOf(agent.chatId).last;
            resumed = argv.sublist(argv.indexOf('--model'));
          });

          test('then the new agent receives the latest session choices.', () {
            expect(resumed, [
              '--model',
              'claude-sonnet-5-5',
              '--effort',
              'high',
              '--permission-mode',
              'plan',
              '--resume',
              'handover-core-kept',
            ]);
          });
        });
      },
    );

    group(
      'Given an idle Claude chat whose status line now names claude-sonnet-5-5 at high and whose transcript names plan mode, '
      'with its pause marked and the next row write held at storage,',
      () {
        late PauseWorld world;
        late AgentView agent;
        final writing = Completer<void>();
        final release = Completer<void>();
        var hold = false;

        setUpAll(() async {
          world = await PauseWorld.start(
            builder,
            agentSessions: <T>(Future<T> Function(Session) action) async {
              if (hold && T == Chat) {
                hold = false;
                writing.complete();
                await release.future;
              }
              return action(builder.build());
            },
          );
          agent = await claudeIn(
            world,
            session: 'handover-write',
            model: 'haiku',
            effort: 'low',
            state: 'idle',
            lines: [claudePermissionMode('plan')],
          );
          world.terminals.label(agent.id, {
            'ruddr.model': 'claude-sonnet-5-5',
            'ruddr.effort': 'high',
          });
          await until(
            () =>
                world
                    .agents
                    .gateway
                    .terminals[agent.id]
                    ?.labels['ruddr.effort'] ==
                'high',
          );
          await world.agents.markPausing(
            agent.chatId,
            'handover-write',
            ready: () => true,
          );
          hold = true;
          addTearDown(() {
            if (!release.isCompleted) release.complete();
          });
        });

        group(
          'when its terminal is asked to end and storage then finishes the write,',
          () {
            late bool liveWhileWriting;
            late Chat onDiskBeforeKill;
            late Chat stored;

            setUpAll(() async {
              final handler = world.core.onCall;
              Chat? atKill;
              world.core.onCall = (method, params) async {
                if (method == 'terminal.kill') {
                  atKill = await Chat.db.findById(
                    builder.build(),
                    agent.chatId,
                  );
                }
                return handler(method, params);
              };
              final ending = world.agents.endForPause(agent.chatId);
              await writing.future.timeout(const Duration(seconds: 5));
              // A core round trip while storage is held exposes a kill
              // that got ahead of the write, without a timing delay.
              await world.agents.gateway.get(agent.id);
              liveWhileWriting = world.agents.gateway.terminals[agent.id]!.live;
              release.complete();
              await ending;
              onDiskBeforeKill = atKill!;
              stored = (await Chat.db.findById(builder.build(), agent.chatId))!;
            });

            test(
              'then its agent stays alive until the choices are durable.',
              () {
                expect(liveWhileWriting, isTrue);
                expect(
                  (
                    onDiskBeforeKill.model,
                    onDiskBeforeKill.effort,
                    onDiskBeforeKill.permissionMode,
                  ),
                  ('claude-sonnet-5-5', 'high', 'plan'),
                );
              },
            );

            test('then the paused chat retains those choices.', () {
              expect(stored.pausedAt, isNotNull);
              expect(
                (stored.model, stored.effort, stored.permissionMode),
                ('claude-sonnet-5-5', 'high', 'plan'),
              );
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
