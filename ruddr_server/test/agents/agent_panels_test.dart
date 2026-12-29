import 'dart:async';

import 'package:hc_client/hc_client.dart' show HcGateway;
import 'package:ruddr_server/src/agents/agent_panels.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart' show until;
import 'support/fake_terminals.dart';

/// The looks at a panel open in an agent's terminal (S775; AgentPanels),
/// against a core of the test's own: hc tells nothing of one, so a look that
/// tells nothing must never be the last. panel_open_test.dart has what a chat
/// shows of it.
void main() {
  late FakeHcCore core;
  late FakeTerminals terminals;
  late HcGateway gateway;

  setUp(() async {
    core = await FakeHcCore.start();
    addTearDown(core.stop);
    terminals = FakeTerminals(core);
    gateway = ServerGateway.follow(core.socketPath).gateway;
    addTearDown(gateway.stop);
    gateway.start();
    await gateway.firstTry;
  });

  group(
    'Given an agent whose terminal shows a panel, found there by a look,',
    () {
      late AgentPanels panels;
      late String agent;
      // Whether hc tells of a permission of the agent's own meanwhile.
      late bool blocked;
      late int told;

      setUp(() async {
        final started = await gateway.run(
          argv: ['codex'],
          labels: const {'app': 'ruddr'},
        );
        agent = started.address;
        blocked = false;
        told = 0;
        panels = AgentPanels(
          gateway,
          panelOn: (_) => blocked ? null : (screen) => screen == 'a panel',
          onChange: (_) => told++,
          every: const Duration(milliseconds: 10),
        );
        addTearDown(panels.close);
        terminals.screens[agent] = 'a panel';
        await panels.look(agent);
      });

      test(
        'when hc tells of a permission as its next look comes, '
        'then the panel holds nothing back any more.',
        () async {
          blocked = true;
          await until(() => told == 2, what: 'the panel let go');

          expect(panels.since(agent), isNull);
        },
      );

      test(
        'when hc answers its next look with no screen, and the panel is closed, '
        'then it waits for a readable screen before letting the panel go.',
        () async {
          final answers = core.onCall;
          var unread = 0;
          final retry = Completer<void>();
          final shown = Completer<void>();
          addTearDown(() {
            if (!shown.isCompleted) shown.complete();
          });
          terminals.answeringRead = (_) {
            if (!retry.isCompleted) retry.complete();
            return shown.future;
          };
          core.onCall = (method, params) {
            if (method != 'terminal.read' || unread > 0) {
              return answers(method, params);
            }
            unread++;
            terminals.screens[agent] = 'its box';
            return 'no screen';
          };
          await until(
            () => retry.isCompleted || told == 2,
            what: 'a fresh screen read or the panel let go',
          );
          final stoodWhileUnreadable = panels.since(agent) != null;
          shown.complete();
          await until(() => told == 2, what: 'the panel let go');

          expect(
            (unread, stoodWhileUnreadable, panels.since(agent)),
            (1, true, null),
          );
        },
      );
    },
  );
}
