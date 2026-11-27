import 'dart:async';
import 'dart:convert';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fake_terminals.dart';
import 'support/outside_homes.dart';

void main() {
  withServerpod('Session holds before hc replies', (builder, _) {
    group(
      'Given a session whose hold reached hc while its server was stopped,',
      () {
        const session = '0b0e5d9c-5151-4a1a-8a1a-000000000002';
        late AgentService restarted;
        late FakeHcCore core;
        late String folder;
        late FakeHcClient waiting;
        late String knownAgent;

        setUpAll(() async {
          final homes = await OutsideHomes.create();
          folder = await homes.folder('held-in-labels');
          final path = await homes.codexRollout(session, cwd: folder);
          core = await FakeHcCore.start();
          addTearDown(core.stop);
          final terminals = FakeTerminals(core, outside: homes.sessions);
          AgentService server() => AgentService(
            gateway: HcGateway(
              socketPath: core.socketPath,
              filter: ServerHc.filter,
              requiredFeatures: ServerHc.requiredFeatures,
              minBackoff: const Duration(milliseconds: 10),
              maxBackoff: const Duration(milliseconds: 40),
            ),
            hooksDirectory: '/scratch/hooks',
            withSession: <T>(action) => action(builder.build()),
            outside: OutsideSessions(
              homes: {
                AgentKind.claude: homes.claude,
                AgentKind.codex: homes.codex,
              },
            ),
          );
          final earlier = server();
          addTearDown(earlier.close);
          await earlier.start();
          await until(() => earlier.gateway.connected);
          final agent = await earlier.launch(
            LaunchRequest(kind: AgentKind.codex, cwd: folder),
          );
          knownAgent = agent.id;
          await earlier.close();
          // The agent's session-start hook runs while the server is away:
          // no chat_transcript row exists yet, only hc's durable label.
          terminals.label(agent.id, {
            'ruddr.session': session,
            'ruddr.transcript': path,
            'ruddr.s.$session': jsonEncode({
              'path': path,
              'source': 'startup',
              'at': DateTime.now().millisecondsSinceEpoch,
            }),
          });
          core.holdSubscribeReply = true;
          final subscribing = core.nextSubscriber();
          restarted = server();
          addTearDown(restarted.close);
          await restarted.start();
          waiting = await subscribing;
        });

        group(
          'when sessions and the fleet are read after the rows load but before hc answers,',
          () {
            late Object result;
            late List<AgentSession> afterSnapshot;
            late List<FleetEvent> fleetEvents;
            late List<Object> fleetErrors;
            var fleetEnded = false;

            setUpAll(() async {
              fleetEvents = [];
              fleetErrors = [];
              final watch = restarted.watchFleet().listen(
                fleetEvents.add,
                onError: fleetErrors.add,
                onDone: () => fleetEnded = true,
              );
              addTearDown(watch.cancel);
              final listing = outcome(
                restarted.sessions(AgentKind.codex, folder),
              );
              // A conforming implementation may wait for the snapshot or return
              // unavailable. Let either strategy finish after reconnecting below.
              await Future.any<Object>([
                listing,
                Future<void>.delayed(
                  const Duration(milliseconds: 100),
                ).then<Object>((_) => 'still waiting'),
              ]);
              core.holdSubscribeReply = false;
              waiting.drop();
              await until(() => restarted.gateway.connected);
              result = await listing;
              afterSnapshot = await restarted.sessions(AgentKind.codex, folder);
              await until(
                () =>
                    fleetEvents.isNotEmpty ||
                    fleetEnded ||
                    fleetErrors.isNotEmpty,
              );
              fleetEvents = List.of(fleetEvents);
              fleetErrors = List.of(fleetErrors);
            });

            test(
              'then the initial answer does not offer the held session.',
              () {
                if (result is List<AgentSession>) {
                  expect(
                    (result as List<AgentSession>).map((row) => row.id),
                    isNot(contains(session)),
                  );
                } else {
                  expect(
                    result,
                    isA<AgentException>().having(
                      (error) => error.kind,
                      'kind',
                      AgentErrorKind.unavailable,
                    ),
                  );
                }
              },
            );

            test(
              'then the confirmed snapshot also keeps the session out of the list.',
              () {
                expect(
                  afterSnapshot.map((row) => row.id),
                  isNot(contains(session)),
                );
              },
            );

            test(
              'then the fleet never begins with a false empty snapshot.',
              () {
                expect(fleetErrors, isEmpty);
                if (fleetEvents.isEmpty) {
                  expect(fleetEnded, isTrue);
                } else {
                  expect(
                    fleetEvents.first.agents?.map((agent) => agent.id),
                    contains(knownAgent),
                  );
                }
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

Future<Object> outcome(Future<Object> action) async {
  try {
    return await action;
  } on Object catch (error) {
    return error;
  }
}
