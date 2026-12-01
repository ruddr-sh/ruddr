import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'agent_service_test.dart' show startedService, watchedFleet;
import 'support/fake_terminals.dart';

// An agent service that closed takes nothing in (L292): what hc answers
// after its close began, such as a launch's terminal, adds no event to the
// fleet and arms no readiness watch, so nothing fires into it once it's
// closed (S285's land: "Bad state: Cannot add new events after calling
// close", from `_watchReadiness` through `_update`).

void main() {
  withServerpod('An agent service that closed', (sessionBuilder, endpoints) {
    group(
      "Given an agent service, its fleet watched, and Claude's launch, its terminal's answer from hc held,",
      () {
        late FakeHcCore core;
        late AgentService agents;
        late List<FleetEvent> events;
        late Completer<void> answering;

        setUp(() async {
          core = await FakeHcCore.start();
          addTearDown(core.stop);
          FakeTerminals(core);
          final normal = core.onCall;
          answering = Completer<void>();
          core.onCall = (method, params) => method == 'terminal.run'
              ? answering.future.then((_) => normal(method, params))
              : normal(method, params);
          agents = await startedService(core, sessionBuilder);
          events = await watchedFleet(agents);
        });

        test(
          'when its close begins, held before hc stops, and the launch is answered then, '
          'then the fleet tells nothing more of it.',
          () async {
            final folder = await Directory.systemTemp.createTemp('work.');
            addTearDown(() => folder.delete(recursive: true));
            final launching = agents
                .launch(LaunchRequest(kind: AgentKind.claude, cwd: folder.path))
                .then<void>((_) {}, onError: (Object _) {});
            await until(
              () => core.calls.any((call) => call.$1 == 'terminal.run'),
              what: 'the launch to reach hc',
            );
            final stopping = Completer<void>();
            agents.beforeHcStops = () => stopping.future;
            final closing = agents.close();
            addTearDown(() async {
              if (!stopping.isCompleted) stopping.complete();
              await closing;
            });
            final told = events.length;
            answering.complete();
            await launching;

            expect(events.skip(told), isEmpty);
          },
        );
      },
    );
  });
}
