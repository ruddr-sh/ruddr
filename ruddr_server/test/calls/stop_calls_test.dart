import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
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
        'when its program exits on its own with code 3, '
        'then its row\'s news and its event for you are both its end: the stop that called (S213).',
        () async {
          await world.exit(agent, 3);
          await world.made();

          final end = DateTime.fromMillisecondsSinceEpoch(
            world.chats.terminals.records[agent.id]!['finished_ms']! as int,
            isUtc: true,
          );
          final row = world.chats.list.rowOf(agent.chatId)!;
          expect((row.newsAt, row.forYouAt), (end, end));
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

    group(
      'Given a chat just launched, its agent not reported yet and no turn of its own opened (L237),',
      () {
        late CallWorld world;
        late AgentView agent;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          agent = await world.chats.launch();
        });

        test(
          'when its program exits on its own with code 3, '
          'then one stopped call is made for its chat, its row reading that its program exited.',
          () async {
            await world.exit(agent, 3);
            final made = await world.made();

            expect(
              [for (final call in made) (call.type, call.chatId)],
              [(CallType.stopped, agent.chatId)],
            );
            expect(
              world.chats.list.rowOf(agent.chatId)!.stopped,
              AgentStop.exited,
            );
          },
        );
      },
    );

    group(
      'Given a chat whose program exited on its own with code 3, its stop called,',
      () {
        late CallWorld world;
        late int chatId;
        late List<Call> before;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          final agent = await world.launch();
          chatId = agent.chatId;
          await world.exit(agent, 3);
          before = await world.made();
        });

        test(
          'when the calls start again, '
          'then the stop has the same call without a second one.',
          () async {
            await world.restart();
            final after = await world.made();

            expect(
              [
                for (final call in before) (call.type, call.chatId),
              ],
              [(CallType.stopped, chatId)],
            );
            expect(after.map((call) => call.id), before.map((call) => call.id));
          },
        );
      },
    );

    group(
      'Given a chat whose agent blocked on a question while the server was down, '
      'and a server before S213 called it by hc\'s date,',
      () {
        late CallWorld world;
        late Call called;

        setUp(() async {
          final since = DateTime.fromMillisecondsSinceEpoch(
            DateTime.now().millisecondsSinceEpoch,
            isUtc: true,
          );
          final (hc, agent) = await _statusWhileDown(sessionBuilder, {
            'state': 'blocked',
            'kind': 'question',
          }, since);
          world = await CallWorld.start(
            sessionBuilder,
            calling: false,
            core: hc,
          );
          called = await Call.db.insertRow(
            sessionBuilder.build(),
            Call(
              type: CallType.stopped,
              item:
                  '${agent.chatId}:blocked:${agent.id}:${since.millisecondsSinceEpoch}',
              chatId: agent.chatId,
              at: since,
              pushedTo: [1],
            ),
          );
          await until(
            () =>
                world.chats.agents.stopOf(agent.chatId) == AgentStop.ownDialog,
          );
        });

        test(
          'when the calls start on this server, hc still saying it is blocked, '
          'then they keep that call, with no second one, no push and no clear.',
          () async {
            await world.restart();
            final made = await world.made();

            expect(made.map((call) => call.id), [called.id]);
            expect(world.pushes, isEmpty);
            expect(world.gones, isEmpty);
          },
        );
      },
    );

    group(
      'Given a chat whose agent hit the error "API Error: 500" while the server was down, '
      'and a server before S213 called it by hc\'s date,',
      () {
        late CallWorld world;
        late Call called;

        setUp(() async {
          final since = DateTime.fromMillisecondsSinceEpoch(
            DateTime.now().millisecondsSinceEpoch,
            isUtc: true,
          );
          final (hc, agent) = await _statusWhileDown(sessionBuilder, {
            'state': 'error',
            'msg': 'API Error: 500',
          }, since);
          world = await CallWorld.start(
            sessionBuilder,
            calling: false,
            core: hc,
          );
          called = await Call.db.insertRow(
            sessionBuilder.build(),
            Call(
              type: CallType.stopped,
              item:
                  '${agent.chatId}:error:${agent.id}:${since.millisecondsSinceEpoch}',
              chatId: agent.chatId,
              at: since,
              pushedTo: [1],
            ),
          );
          await until(
            () => world.chats.agents.stopOf(agent.chatId) == AgentStop.error,
          );
        });

        test(
          'when the calls start on this server, hc still saying the error, '
          'then they keep that call, with no second one, no push and no clear.',
          () async {
            await world.restart();
            final made = await world.made();

            expect(made.map((call) => call.id), [called.id]);
            expect(world.pushes, isEmpty);
            expect(world.gones, isEmpty);
          },
        );
      },
    );

    group(
      'Given a chat whose agent\'s error "API Error: 500" called a device, '
      'and a server before S213 that kept that error with no date,',
      () {
        late Call called;
        late FakeHcCore hc;
        late DateTime since;
        late int chatId;

        setUp(() async {
          final before = await CallWorld.start(sessionBuilder);
          final agent = await before.launch();
          chatId = agent.chatId;
          before.reaches = [1];
          await before.statusOf(agent, 'error', msg: 'API Error: 500');
          called = (await before.made()).single;
          since = before.chats.list.rowOf(chatId)!.status!.since!;
          // hc dates that error as it did then.
          final terminal = Map.of(before.chats.terminals.records[agent.id]!)
            ..['status_ms'] = since.millisecondsSinceEpoch;
          await before.stop();
          await before.chats.close();
          await _errorUndated(sessionBuilder, chatId);
          hc = await FakeHcCore.start();
          addTearDown(hc.stop);
          hc
            ..terminals = [terminal]
            ..holdSubscribeReply = true;
        });

        test(
          'when the server starts again, its calls running before hc sends that same snapshot, '
          'then they keep that call, with no second one, no push and no clear.',
          () async {
            final world = await CallWorld.start(
              sessionBuilder,
              calling: false,
              core: hc,
              waitsForHc: false,
            );
            // Pushed as the server before left it.
            await Call.db.updateRow(
              sessionBuilder.build(),
              called,
              columns: (t) => [t.pushedTo],
            );
            await world.restart();
            await until(() => hc.subscribers.isNotEmpty);
            hc.holdSubscribeReply = false;
            for (final client in hc.subscribers) {
              client.drop();
            }
            await world.chats.agents.until(
              chatId,
              (record) => record.liveTerminal?.errorAt == since,
            );
            final made = await world.made();
            final kept = await Call.db.find(
              sessionBuilder.build(),
              where: (t) => t.chatId.equals(chatId),
            );

            expect(made, isEmpty);
            expect(
              [for (final call in kept) (call.id, call.item)],
              [(called.id, called.item)],
            );
            expect(kept.single.pushedTo, [1]);
            expect(world.pushes, isEmpty);
            expect(world.gones, isEmpty);
          },
        );
      },
    );

    group(
      'Given a chat whose agent hit the error "API Error: 500" while its calls were down, '
      'and that error over by the time the server starts again, hc saying it works,',
      () {
        late FakeHcCore hc;
        late int chatId;

        setUp(() async {
          final before = await CallWorld.start(sessionBuilder, calling: false);
          final agent = await before.launch();
          chatId = agent.chatId;
          await before.statusOf(agent, 'error', msg: 'API Error: 500');
          final terminal = Map.of(before.chats.terminals.records[agent.id]!)
            ..['status'] = {'state': 'working'}
            ..['status_ms'] = DateTime.now().millisecondsSinceEpoch;
          await before.chats.close();
          hc = await FakeHcCore.start();
          addTearDown(hc.stop);
          hc
            ..terminals = [terminal]
            ..holdSubscribeReply = true;
        });

        test(
          'when the server starts again, its calls running before hc sends its snapshot, '
          'then no call is made, and nothing is pushed or cleared.',
          () async {
            final world = await CallWorld.start(
              sessionBuilder,
              calling: false,
              core: hc,
              waitsForHc: false,
            );
            world.reaches = [1];
            await world.restart();
            await until(() => hc.subscribers.isNotEmpty);
            hc.holdSubscribeReply = false;
            for (final client in hc.subscribers) {
              client.drop();
            }
            await world.chats.agents.until(
              chatId,
              (record) => record.liveTerminal?.errorSeq == null,
            );
            final made = await world.made();

            expect(made, isEmpty);
            expect(world.pushes, isEmpty);
            expect(world.gones, isEmpty);
          },
        );
      },
    );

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

    // A start says so at once when it fails or asks, never for its time
    // alone (S677).
    group('Given a Codex chat launched, hc telling nothing of it yet,', () {
      late CallWorld world;
      late AgentView agent;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder);
        agent = await world.chats.launch(kind: AgentKind.codex);
      });

      test(
        'when it asks about its folder, '
        'then one stopped call is made for its chat.',
        () async {
          world.chats.terminals.record(
            agent.id,
            'startup/trust',
            'blocked',
            kind: 'permission',
          );
          await until(
            () => world.chats.list.rowOf(agent.chatId)?.stopped != null,
            what: 'its question told',
          );

          expect(
            [for (final call in await world.made()) (call.type, call.chatId)],
            [(CallType.stopped, agent.chatId)],
          );
        },
      );

      test(
        'when its program ends with code 1, '
        'then one stopped call is made for its chat.',
        () async {
          world.chats.terminals.exit(agent.id);
          await until(
            () => world.chats.list.rowOf(agent.chatId)?.stopped != null,
            what: 'its end told',
          );

          expect(
            [for (final call in await world.made()) (call.type, call.chatId)],
            [(CallType.stopped, agent.chatId)],
          );
        },
      );
    });

    group('Given agents whose start is given 200 ms,', () {
      late CallWorld world;

      setUp(() async {
        world = await CallWorld.start(
          sessionBuilder,
          startLimit: const Duration(milliseconds: 200),
        );
      });

      test(
        'when a chat\'s agent hangs as it starts, telling nothing, '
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

/// A Claude chat launched on a server since stopped, and the hc core it
/// comes back to: its terminal there [status]ed at [since], as hc says
/// while the server was down.
Future<(FakeHcCore, AgentView)> _statusWhileDown(
  TestSessionBuilder sessionBuilder,
  Map<String, Object?> status,
  DateTime since,
) async {
  final before = await CallWorld.start(sessionBuilder);
  final agent = await before.launch();
  final terminal = Map.of(before.chats.terminals.records[agent.id]!);
  await before.stop();
  await before.chats.close();
  terminal
    ..['status'] = status
    ..['status_ms'] = since.millisecondsSinceEpoch
    ..['reported'] = true;
  final hc = await FakeHcCore.start();
  addTearDown(hc.stop);
  hc.terminals = [terminal];
  return (hc, agent);
}

/// Writes chat [chatId]'s record as a server before S213 kept it: its
/// error with no date.
Future<void> _errorUndated(
  TestSessionBuilder sessionBuilder,
  int chatId,
) async {
  final session = sessionBuilder.build();
  final chat = (await Chat.db.findById(session, chatId))!;
  final record = jsonDecode(chat.agentRecord!) as Map<String, Object?>;
  for (final terminal in record['terminals']! as List<Object?>) {
    (terminal! as Map<String, Object?>).remove('errorAt');
  }
  await Chat.db.updateRow(
    session,
    chat.copyWith(agentRecord: jsonEncode(record)),
    columns: (t) => [t.agentRecord],
  );
}
