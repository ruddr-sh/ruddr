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
/// tells nothing must never be the last. A question Ruddr has the answer to, a
/// look answers, once (S534). panel_open_test.dart has what a chat shows of it,
/// and goal_questions_test.dart Codex's own questions.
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

  group(
    'Given an agent whose terminal asks "Go on?", which Ruddr answers with 2,',
    () {
      late AgentPanels panels;
      late String agent;

      setUp(() async {
        final started = await gateway.run(
          argv: ['codex'],
          labels: const {'app': 'ruddr'},
        );
        agent = started.address;
        panels = AgentPanels(
          gateway,
          panelOn: (_) =>
              (screen) => screen != 'its box',
          answerOn: (_, screen) => screen == 'Go on?' ? ['2'] : null,
          onChange: (_) {},
          drawnWithin: const Duration(milliseconds: 400),
          drawnEvery: const Duration(milliseconds: 5),
        );
        addTearDown(panels.close);
        terminals.screens[agent] = 'Go on?';
      });

      /// Has the question go [reads] reads of its screen after its answer
      /// (mechanics only).
      void goesAfter(int reads) {
        var left = reads;
        terminals.onKeys = (terminal, _) {
          terminals.onRead = (_) {
            if (left-- == 0) terminals.screens[terminal] = 'its box';
          };
        };
      }

      test(
        'when it is looked at, the question gone 3 reads after its answer, '
        'then it is answered once, and stands clear.',
        () async {
          goesAfter(3);

          final found = await panels.look(agent);

          expect(
            [found, terminals.pressed],
            [
              PanelLook.clear,
              ['$agent 2'],
            ],
          );
        },
      );

      test(
        'when two look at it at once, '
        'then it is answered once.',
        () async {
          goesAfter(1);

          await Future.wait([panels.look(agent), panels.look(agent)]);

          expect(terminals.pressed, ['$agent 2']);
        },
      );

      test(
        'when it is looked at, and the question stays through its answer, '
        'then a panel stands there.',
        () async {
          final found = await panels.look(agent);

          expect(found, PanelLook.stands);
        },
      );
    },
  );

  group(
    'Given an agent at its box, about to ask "Go on?", which Ruddr answers with 2,',
    () {
      late AgentPanels panels;
      late String agent;

      setUp(() async {
        final started = await gateway.run(
          argv: ['codex'],
          labels: const {'app': 'ruddr'},
        );
        agent = started.address;
        panels = AgentPanels(
          gateway,
          panelOn: (_) =>
              (screen) => screen != 'its box',
          answerOn: (_, screen) => screen == 'Go on?' ? ['2'] : null,
          onChange: (_) {},
          drawnWithin: const Duration(milliseconds: 400),
          drawnEvery: const Duration(milliseconds: 5),
        );
        addTearDown(panels.close);
        terminals.screens[agent] = 'its box';
        terminals.onKeys = (terminal, _) =>
            terminals.screens[terminal] = 'its box';
      });

      test(
        'when it is expected to, looked at, and asks 4 reads later, '
        'then the look tells it clear only once it is answered.',
        () async {
          var reads = 0;
          terminals.onRead = (terminal) {
            if (++reads == 4) terminals.screens[terminal] = 'Go on?';
          };
          panels.expect(agent);

          final found = await panels.look(agent);

          expect(
            [found, terminals.pressed],
            [
              PanelLook.clear,
              ['$agent 2'],
            ],
          );
        },
      );

      test(
        'when it is expected to and never asks, '
        'then a look tells it clear in the end, with nothing pressed.',
        () async {
          panels.expect(agent);

          final found = await panels.look(agent);

          expect([found, ...terminals.pressed], [PanelLook.clear]);
        },
      );
    },
  );
}
