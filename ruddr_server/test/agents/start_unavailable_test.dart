import 'dart:async';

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
  withServerpod('Startup without a snapshot', (builder, _) {
    group(
      'Given loaded chat rows, an idle outside Claude session and hc holding its first snapshot,',
      () {
        const session = '0b0e5d9c-1818-4a1a-8a1a-000000000001';
        late FakeHcCore core;
        late AgentService agents;
        late OutsideProcess process;
        late Future<Object> launching;
        late Future<Object> listing;
        late String folder;
        late List<FleetEvent> fleet;
        late List<Object> fleetErrors;
        late Completer<void> fleetEnded;

        // Each outcome starts with fresh state, so the two ways startup
        // ends cannot affect one another.
        setUp(() async {
          final homes = await OutsideHomes.create();
          folder = await homes.folder('first-snapshot');
          await homes.claudeSession(session, cwd: folder);
          process = await OutsideProcess.start();
          await homes.record(
            process.pid,
            sessionId: session,
            procStart: process.procStart,
            status: 'idle',
          );
          core = await FakeHcCore.start();
          addTearDown(core.stop);
          FakeTerminals(core, outside: homes.sessions);
          core.holdSubscribeReply = true;
          agents = AgentService(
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
              claudeHome: homes.claude,
              codexHome: homes.codex,
            ),
          );
          addTearDown(agents.close);
          final subscribing = core.nextSubscriber();
          await agents.start();
          await subscribing;
          fleet = [];
          fleetErrors = [];
          fleetEnded = Completer<void>();
          final watch = agents.watchFleet().listen(
            fleet.add,
            onError: fleetErrors.add,
            onDone: fleetEnded.complete,
          );
          addTearDown(watch.cancel);
          launching = _outcome(
            agents.launch(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: folder,
                session: session,
                stop: true,
              ),
            ),
          );
          listing = _outcome(agents.sessions(AgentKind.claude, folder));
        });

        group('when hc disconnects before giving its snapshot,', () {
          late Object launch;
          late Object sessions;
          late bool alive;
          late List<FleetEvent> beforeRecovery;
          late List<AgentSession> recovered;

          setUp(() async {
            await core.down();
            launch = await launching.timeout(const Duration(seconds: 5));
            sessions = await listing.timeout(const Duration(seconds: 5));
            alive = process.running;
            beforeRecovery = List.of(fleet);
            core.holdSubscribeReply = false;
            await core.listen();
            await until(() => agents.gateway.connected && fleet.isNotEmpty);
            recovered = await agents.sessions(AgentKind.claude, folder);
          });

          test(
            'then both calls report unavailable without stopping the agent.',
            () {
              expect(launch, _unavailable);
              expect(sessions, _unavailable);
              expect(alive, isTrue);
            },
          );

          test('then the fleet waits for the successful retry.', () {
            expect(beforeRecovery, isEmpty);
            expect(fleetErrors, isEmpty);
            expect(fleet.first.kind, FleetEventKind.snapshot);
            expect(recovered.map((item) => item.id), [session]);
          });
        });

        group('when the server stops before hc gives its snapshot,', () {
          late Object launch;
          late Object sessions;
          late bool alive;
          late List<FleetEvent> received;
          late List<Object> errors;

          setUp(() async {
            await agents.close();
            launch = await launching.timeout(const Duration(seconds: 5));
            sessions = await listing.timeout(const Duration(seconds: 5));
            await fleetEnded.future.timeout(const Duration(seconds: 5));
            alive = process.running;
            received = List.of(fleet);
            errors = List.of(fleetErrors);
          });

          test(
            'then both calls report unavailable without stopping the agent.',
            () {
              expect(launch, _unavailable);
              expect(sessions, _unavailable);
              expect(alive, isTrue);
            },
          );

          test('then the fleet ends without an event or an error.', () {
            expect(received, isEmpty);
            expect(errors, isEmpty);
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

final _unavailable = isA<AgentException>().having(
  (error) => error.kind,
  'kind',
  AgentErrorKind.unavailable,
);

Future<Object> _outcome(Future<Object> call) async {
  try {
    return await call;
  } on Object catch (error) {
    return error;
  }
}
