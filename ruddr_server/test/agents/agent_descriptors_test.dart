import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';

/// The server's descriptor of each agent (S180; other-agents.md, *The
/// contract*): its kind, its name, its program's, its own mark, what it can
/// do of what an agent may lack and whether it compacts when idle (L238),
/// which the app reads once as it starts (A147).
void main() {
  withServerpod('The agents\' descriptors', (sessionBuilder, endpoints) {
    group('Given the server, when the app reads the agents\' descriptors,', () {
      late List<AgentDescriptor> descriptors;

      setUpAll(() async {
        descriptors = await endpoints.agents.descriptors(sessionBuilder);
      });

      test(
        'then they name Claude, Codex, Cursor and Antigravity, in the registry\'s order.',
        () {
          expect(
            [
              for (final descriptor in descriptors)
                (descriptor.kind, descriptor.name),
            ],
            [
              (AgentKind.claude, 'Claude'),
              (AgentKind.codex, 'Codex'),
              (AgentKind.cursor, 'Cursor'),
              (AgentKind.antigravity, 'Antigravity'),
            ],
          );
        },
      );

      test(
        'then Claude can do all an agent may lack but reset its usage.',
        () {
          expect(descriptors.first.can, [
            AgentCan.allowHook,
            AgentCan.questions,
            AgentCan.limitQuestion,
            AgentCan.subscriptions,
            AgentCan.warmCache,
            AgentCan.historyExpiry,
            AgentCan.queuePull,
            AgentCan.lists,
          ]);
        },
      );

      test(
        'then Codex can only reset its usage and list its skills and commands.',
        () {
          expect(descriptors[1].can, [AgentCan.resets, AgentCan.lists]);
        },
      );

      test(
        'then Cursor can only bring its own asking to Allow?\'s card (other-agents/p12 A), and list its skills and commands.',
        () {
          expect(descriptors[2].can, [AgentCan.allowHook, AgentCan.lists]);
        },
      );

      test(
        'then Antigravity can only bring its own asking to Allow?\'s card, and list its skills.',
        () {
          expect(descriptors[3].can, [AgentCan.allowHook, AgentCan.lists]);
        },
      );

      test(
        'then each names the marks a skill, a command and a file take in a message for it (S230, p3 A): Claude\'s /, / and @, Codex\'s \$, / and none, Cursor\'s and Antigravity\'s /, / and none.',
        () {
          expect(
            [
              for (final descriptor in descriptors)
                (
                  descriptor.skillMark,
                  descriptor.commandMark,
                  descriptor.fileMark,
                ),
            ],
            [
              ('/', '/', '@'),
              (r'$', '/', null),
              ('/', '/', null),
              ('/', '/', null),
            ],
          );
        },
      );

      test(
        'then Claude\'s names its program "Claude Code", and it compacts when idle.',
        () {
          expect(
            (descriptors.first.program, descriptors.first.compactsWhenIdle),
            ('Claude Code', true),
          );
        },
      );

      test(
        'then Codex\'s names its program "Codex", and it doesn\'t compact when idle.',
        () {
          expect(
            (descriptors[1].program, descriptors[1].compactsWhenIdle),
            ('Codex', false),
          );
        },
      );

      test(
        'then Cursor\'s names its program "Cursor Agent", and it doesn\'t compact when idle.',
        () {
          expect(
            (descriptors[2].program, descriptors[2].compactsWhenIdle),
            ('Cursor Agent', false),
          );
        },
      );

      test(
        'then Antigravity\'s names its program "Antigravity CLI", and it doesn\'t compact when idle.',
        () {
          expect(
            (descriptors[3].program, descriptors[3].compactsWhenIdle),
            ('Antigravity CLI', false),
          );
        },
      );

      test(
        'then each carries a mark of its own, an SVG on a 24-unit grid.',
        () {
          expect(
            [
              for (final descriptor in descriptors)
                (
                  descriptor.mark.startsWith('<svg '),
                  descriptor.mark.contains('viewBox="0 0 24 24"'),
                ),
            ],
            [(true, true), (true, true), (true, true), (true, true)],
          );
          expect({
            for (final descriptor in descriptors) descriptor.mark,
          }, hasLength(4));
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
