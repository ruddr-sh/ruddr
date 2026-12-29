import 'package:ruddr_server/src/codex/codex_program.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';

/// The server's descriptor of each agent (S180; other-agents.md, *The
/// contract*): its kind, its name, its program's, its own mark, what it can
/// do of what an agent may lack, what a role leaves out on it among it
/// (S386), and whether it compacts when idle (L238), which the app reads
/// once as it starts (A147).
void main() {
  group(
    'Given Codex, whose goal its models\' persistent mode takes from it,',
    () {
      const luna = (
        id: 'gpt-6-luna',
        name: 'GPT-6-Luna',
        efforts: ['low', 'high'],
      );
      const astra = (
        id: 'gpt-6.3-astra',
        name: 'GPT-6.3-Astra',
        efforts: ['low', 'high', 'persistent'],
      );

      test(
        'when it is described on an account that lists no model with that mode, '
        'then it keeps a goal.',
        () {
          final described = const CodexProgram().descriptorFor(const [luna]);

          expect(described.can, contains(AgentCan.goals));
        },
      );

      test(
        'when it is described on an account that lists one with that mode, '
        'then it keeps none.',
        () {
          final described = const CodexProgram().descriptorFor(const [
            luna,
            astra,
          ]);

          expect(described.can, isNot(contains(AgentCan.goals)));
        },
      );

      test(
        'when it is described with its account\'s models never read, '
        'then it keeps none.',
        () {
          final described = const CodexProgram().descriptorFor(null);

          expect(described.can, isNot(contains(AgentCan.goals)));
        },
      );
    },
  );

  withServerpod('The agents\' descriptors', (sessionBuilder, endpoints) {
    group('Given the server, when the app reads the agents\' descriptors,', () {
      late List<AgentDescriptor> descriptors;

      setUpAll(() async {
        descriptors = await endpoints.agents.descriptors(
          asOwner(sessionBuilder),
        );
      });

      test(
        'then they name Claude, Codex, Antigravity and Grok, in the registry\'s order.',
        () {
          expect(
            [
              for (final descriptor in descriptors)
                (descriptor.kind, descriptor.name),
            ],
            [
              (AgentKind.claude, 'Claude'),
              (AgentKind.codex, 'Codex'),
              (AgentKind.antigravity, 'Antigravity'),
              (AgentKind.grok, 'Grok'),
            ],
          );
        },
      );

      test(
        'then Claude can do all an agent may lack but reset its usage, leave out a feature (S386) and save a launch\'s pick as your default, its switch saving it (other-agents/p9 C), keeps a goal and a loop (S531), and takes a chat over from another agent and gives one up (handover/p1 A).',
        () {
          expect(descriptors.first.can, [
            AgentCan.allowHook,
            AgentCan.permissionHook,
            AgentCan.questions,
            AgentCan.limitQuestion,
            AgentCan.subscriptions,
            AgentCan.warmCache,
            AgentCan.historyExpiry,
            AgentCan.queuePull,
            AgentCan.lists,
            AgentCan.skillsOff,
            AgentCan.toolsOff,
            AgentCan.connectorsOff,
            AgentCan.switchSavesDefault,
            AgentCan.goals,
            AgentCan.loops,
            AgentCan.takesOver,
          ]);
        },
      );

      test(
        'then Codex can ask through Allow? from its permission hook while it works (S385), run on its subscriptions, each a login in a home of its own (S572), reset its usage, list its skills and commands, and leave out skills, its connectors and features (S386), its switch saving a pick as your default and its launch not (other-agents/p9 C), with no Allow? card for a permission it\'s blocked on, whose screen is forwarded, and takes a chat over from another agent and gives one up (handover/p1 A).',
        () {
          expect(descriptors[1].can, [
            AgentCan.permissionHook,
            AgentCan.resets,
            AgentCan.lists,
            AgentCan.skillsOff,
            AgentCan.connectorsOff,
            AgentCan.featuresOff,
            AgentCan.loginSubscriptions,
            AgentCan.switchSavesDefault,
            AgentCan.takesOver,
          ]);
        },
      );

      test(
        'then Antigravity can only bring its own asking to Allow?\'s card, list its skills, leave out tools (S386), and take a chat over from another agent and give one up (handover/p1 A).',
        () {
          expect(descriptors[2].can, [
            AgentCan.allowHook,
            AgentCan.lists,
            AgentCan.toolsOff,
            AgentCan.takesOver,
          ]);
        },
      );

      test(
        'then Grok can only bring its own asking to Allow?\'s card, list its skills and commands, leave out tools and its connectors (S386), run on its subscriptions, which are login files (S383), save a pick as your default by its switch and its launch alike (other-agents/p9 C), keep a goal and a loop (S531), ask how you sign in before its sign-in\'s link (A449), and take a chat over from another agent and give one up (handover/p1 A).',
        () {
          expect(descriptors[3].can, [
            AgentCan.allowHook,
            AgentCan.lists,
            AgentCan.toolsOff,
            AgentCan.connectorsOff,
            AgentCan.loginSubscriptions,
            AgentCan.switchSavesDefault,
            AgentCan.launchSavesDefault,
            AgentCan.goals,
            AgentCan.loops,
            AgentCan.signInMenu,
            AgentCan.takesOver,
          ]);
        },
      );

      test(
        'then each names the marks a skill, a command and a file take in a message for it (S230, p3 A): Claude\'s /, / and @, Codex\'s \$, / and none, Antigravity\'s /, / and none, Grok\'s /, / and @.',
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
              ('/', '/', '@'),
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
        'then Antigravity\'s names its program "Antigravity CLI", and it doesn\'t compact when idle.',
        () {
          expect(
            (descriptors[2].program, descriptors[2].compactsWhenIdle),
            ('Antigravity CLI', false),
          );
        },
      );

      test(
        'then Grok\'s names its program "Grok Build", and it doesn\'t compact when idle.',
        () {
          expect(
            (descriptors[3].program, descriptors[3].compactsWhenIdle),
            ('Grok Build', false),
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
