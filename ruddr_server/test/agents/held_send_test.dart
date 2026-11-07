import 'dart:io';

import 'package:command_server/src/agents/agent_service.dart';
import 'package:command_server/src/generated/protocol.dart';
import 'package:command_server/src/hc/gateway.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fake_terminals.dart';

/// Messages hc refuses to type while an agent's launch hasn't settled
/// (SPEC §9.6).
void main() {
  withServerpod('Held sends', (sessionBuilder, endpoints) {
    late FakeHcCore core;
    late FakeTerminals terminals;
    late AgentService agents;
    late List<HeldChange> changes;

    setUp(() async {
      core = await FakeHcCore.start();
      addTearDown(core.stop);
      terminals = FakeTerminals(core);
      agents = AgentService(
        gateway: HcGateway(
          socketPath: core.socketPath,
          minBackoff: const Duration(milliseconds: 10),
          maxBackoff: const Duration(milliseconds: 40),
        ),
        hooksDirectory: '/srv/command/hooks',
        withSession: <T>(action) => action(sessionBuilder.build()),
        heldRetry: const Duration(milliseconds: 50),
      );
      await agents.start();
      addTearDown(agents.close);
      await until(() => agents.gateway.connected);
      changes = [];
      final subscription = agents.heldChanges.listen(changes.add);
      addTearDown(subscription.cancel);
    });

    List<(String, String?)> sentTexts() => [
      for (final (method, params) in core.calls)
        if (method == 'terminal.send') (method, params['text'] as String?),
    ];

    group(
      'Given an agent working on its launch task, which hc will not type into yet,',
      () {
        late AgentView agent;

        setUp(() async {
          final folder = await Directory.systemTemp.createTemp('work.');
          addTearDown(() => folder.delete(recursive: true));
          agent = await agents.launch(
            LaunchRequest(kind: AgentKind.claude, cwd: folder.path),
          );
          await until(() => agents.agents.containsKey(agent.id));
          terminals.refuseSend = 'unavailable';
        });

        group('when two messages are sent,', () {
          setUp(() async {
            await agents.send(agent.id, 'First');
            await agents.send(agent.id, 'Second');
          });

          test(
            'then both wait in the server, queued, in the order sent.',
            () {
              expect(
                [
                  for (final item in agents.held(agent.id))
                    (item.text, item.queued, item.kind),
                ],
                [
                  ('First', true, ChatItemKind.userText),
                  ('Second', true, ChatItemKind.userText),
                ],
              );
            },
          );

          test(
            'then their ids are queued ids of their own.',
            () {
              final ids = [for (final item in agents.held(agent.id)) item.id];

              expect(ids.every((id) => id.startsWith('q:held:')), isTrue);
              expect(ids.toSet().length, 2);
            },
          );

          test(
            'then hc was offered only the first, since the second waits behind it.',
            () {
              expect(sentTexts().toSet(), {('terminal.send', 'First')});
            },
          );

          group('and hc takes what it is given,', () {
            late List<String> heldIds;

            setUp(() async {
              heldIds = [for (final item in agents.held(agent.id)) item.id];
              core.calls.clear();
              terminals.refuseSend = null;
              await until(() => agents.held(agent.id).isEmpty);
            });

            test('then both go in, in order.', () {
              expect(sentTexts().toSet().toList(), [
                ('terminal.send', 'First'),
                ('terminal.send', 'Second'),
              ]);
            });

            test('then each is told gone once it went in.', () {
              expect(
                [
                  for (final change in changes)
                    if (change.goneId != null) change.goneId,
                ],
                heldIds,
              );
            });
          });

          group('and the agent\'s terminal is removed,', () {
            setUp(() async {
              terminals.records.remove(agent.id);
              core.terminals = terminals.records.values.toList();
              terminals.push(agent.id, 'removed', <String, Object?>{});
              await until(() => !agents.agents.containsKey(agent.id));
            });

            test('then the held messages go with it.', () {
              expect(
                (
                  agents.held(agent.id).isEmpty,
                  changes.where((change) => change.goneId != null).length,
                ),
                (true, 2),
              );
            });
          });
        });
      },
    );

    group('Given an agent blocked on a card,', () {
      late AgentView agent;

      setUp(() async {
        final folder = await Directory.systemTemp.createTemp('work.');
        addTearDown(() => folder.delete(recursive: true));
        agent = await agents.launch(
          LaunchRequest(kind: AgentKind.claude, cwd: folder.path),
        );
        await until(() => agents.agents.containsKey(agent.id));
        terminals.refuseSend = 'blocked';
      });

      test(
        'when a message is sent, '
        'then the send fails as blocked and nothing is held.',
        () async {
          await expectLater(
            agents.send(agent.id, 'Go on'),
            throwsA(
              isA<AgentException>().having(
                (error) => error.kind,
                'kind',
                AgentErrorKind.blocked,
              ),
            ),
          );
          expect(agents.held(agent.id), isEmpty);
        },
      );
    });
    group('Given an agent whose terminal has finished,', () {
      late AgentView agent;

      setUp(() async {
        final folder = await Directory.systemTemp.createTemp('work.');
        addTearDown(() => folder.delete(recursive: true));
        agent = await agents.launch(
          LaunchRequest(kind: AgentKind.claude, cwd: folder.path),
        );
        await until(() => agents.agents.containsKey(agent.id));
        terminals.records[agent.id]!['state'] = 'finished';
        terminals.push(agent.id, 'finished', {
          'exit_code': 0,
          'finished_ms': DateTime.now().millisecondsSinceEpoch,
        });
        await until(() => agents.agents[agent.id]?.live == false);
        terminals.refuseSend = 'finished';
      });

      test('when a message is sent, '
          'then the send fails as stopped and nothing is held.', () async {
        AgentException? failure;

        try {
          await agents.send(agent.id, 'Go on');
        } on AgentException catch (error) {
          failure = error;
        }

        expect(failure?.kind, AgentErrorKind.stopped);
        expect(agents.held(agent.id), isEmpty);
      });
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
