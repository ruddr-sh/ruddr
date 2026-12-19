import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart'
    show claudeReply, claudeTurnEnd, claudeCompaction;
import 'support/pause_chats.dart' show stopsAtTheKey, typedTurn;
import 'support/pause_world.dart';

void main() {
  withServerpod('Pause state and its history', (builder, _) {
    group(
      'Given an idle chat whose pause record cannot be written after its paused state,',
      () {
        late PauseWorld before;
        late AgentView agent;

        setUpAll(() async {
          before = await PauseWorld.start(
            builder,
            agentSessions: <T>(Future<T> Function(Session) action) {
              if (T == ChatPause || T == typeOf<ChatPause?>()) {
                throw StateError('scratch record write failed');
              }
              return action(builder.build());
            },
          );
          agent = await before.launch();
          final path = '${(await scratchFolder()).path}/pause-record.jsonl';
          final at = DateTime.now().toUtc().subtract(
            const Duration(seconds: 5),
          );
          await writeLines(path, [
            claudeReply('reply', 'Ready.', at, tokens: 40000),
            claudeTurnEnd('end', at),
          ]);
          await before.labelSession(
            agent.id,
            sessionId: 'review-pause-record',
            path: path,
          );
          await before.status(agent.id, 'idle');
          await before.pauses.pause(agent.chatId);
          await before.close();
        });

        group(
          'when the server restarts with storage accepting writes again,',
          () {
            late Chat stored;
            late List<ChatItemKind> lines;

            setUpAll(() async {
              final after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
              );
              stored = (await Chat.db.findById(builder.build(), agent.chatId))!;
              lines = [
                for (final item in (await after.streams.page(
                  agent.chatId,
                )).items)
                  if (item.kind == ChatItemKind.paused) item.kind,
              ];
            });

            test('then its paused state is still available.', () {
              expect(stored.agentState.pausedAt, isNotNull);
            });

            test('then its thread has the pause line once.', () {
              expect(lines, [ChatItemKind.paused]);
            });
          },
        );
      },
    );

    group(
      'Given a new chat whose terminal started over a minute ago without reporting readiness or a session,',
      () {
        late PauseWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await PauseWorld.start(
            builder,
            pausesNow: () => DateTime.now().add(const Duration(minutes: 2)),
          );
          agent = await world.launch(task: 'First');
        });

        group('when you pause it,', () {
          late List<String> stopped;
          late Chat stored;

          setUpAll(() async {
            unawaited(
              world.pauses
                  .pause(agent.chatId)
                  .then<void>((_) {}, onError: (Object _) {}),
            );
            try {
              await until(() => world.stateOf(agent.chatId).endedAt != null);
            } on TimeoutException {
              // An expired session wait must finish even without readiness.
            }
            await until(
              () => world.callsTo(agent.id).contains('terminal.rm'),
              what: 'hc hearing its terminal removed',
            );
            stopped = [
              for (final method in world.callsTo(agent.id))
                if (method == 'terminal.kill' || method == 'terminal.rm')
                  method,
            ];
            stored = (await Chat.db.findById(builder.build(), agent.chatId))!;
          });

          test('then it stops the terminal as Stop does.', () {
            expect(stopped, ['terminal.kill', 'terminal.rm']);
          });

          test('then its chat is ended rather than waiting forever.', () {
            expect(stored.agentState.endedAt, isNotNull);
            expect(stored.agentState.pausedAt, isNull);
          });
        });
      },
    );

    group(
      'Given a chat working on a typed message with context over 150000 tokens,',
      () {
        late PauseWorld world;
        late AgentView agent;
        late String path;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          agent = await world.launch();
          path = '${(await scratchFolder()).path}/pause-now.jsonl';
          final at = DateTime.now().toUtc().subtract(
            const Duration(seconds: 5),
          );
          await writeLines(path, [
            claudeReply('reply', 'Ready.', at, tokens: 160000),
            claudeTurnEnd('end', at),
          ]);
          await world.labelSession(
            agent.id,
            sessionId: 'review-pause-now',
            path: path,
          );
          await world.status(agent.id, 'idle');
          await until(
            () => world.list.rowOf(agent.chatId)?.contextTokens == 160000,
          );
          await typedTurn(world, agent, path, 'Continue');
          stopsAtTheKey(world, path);
          final answer = world.core.onCall;
          world.core.onCall = (method, params) async {
            final result = answer(method, params);
            if (method == 'terminal.send' && params['text'] == '/compact') {
              await appendLines(path, [
                claudeCompaction(
                  'compacted',
                  DateTime.now().toUtc(),
                  trigger: 'manual',
                  before: 160000,
                  after: 12000,
                ),
              ]);
            }
            return result;
          };
        });

        group(
          'when Pause now interrupts the turn without a transcript turn-end marker,',
          () {
            late List<String> typed;
            late bool paused;

            setUpAll(() async {
              await world.pauses.pause(agent.chatId, now: true);
              typed = world.typedInto(agent.id);
              paused = world.stateOf(agent.chatId).pausedAt != null;
            });

            test('then it compacts before ending its terminal.', () {
              expect(typed, ['Continue', '/compact']);
              expect(paused, isTrue);
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

Type typeOf<T>() => T;
