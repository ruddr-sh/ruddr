import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show sends;

/// A message's chips reach its agent in the agent's own form (S230;
/// shortcuts.md, What the agent gets, p3 A): the box sends what you picked,
/// and the server writes it as the agent's contract says, a file as its
/// path, never its contents; and a command the agent's terminal keeps
/// never reaches it from the box (p2 A).
void main() {
  withServerpod('A message\'s chips', (sessionBuilder, _) {
    late ChatWorld world;

    setUp(() async {
      world = await ChatWorld.start(sessionBuilder);
    });

    /// A chat of [kind] in [world], its agent idle.
    Future<AgentView> idleChat(AgentKind kind) async {
      final agent = await world.launch(kind: kind);
      world.terminals.status(agent.id, 'idle');
      return agent;
    }

    /// What [agent]'s terminal was typed, in order.
    List<String> typedInto(AgentView agent) => [
      for (final (terminal, text, _) in sends(world.core))
        if (terminal == agent.id) '$text',
    ];

    /// [text] sent to [agent]'s chat with [chips], once it reached its
    /// terminal: what it was typed.
    Future<List<String>> sent(
      AgentView agent,
      String text,
      List<MessageChip> chips,
    ) async {
      await world.agents.sendToChat(agent.chatId, text, chips: chips);
      await until(() => typedInto(agent).isNotEmpty, what: 'its message');
      return typedInto(agent);
    }

    /// The chips of "compact then use test on docs/notes.md": the command
    /// compact, the skill test and the file docs/notes.md.
    const message = 'compact then use test on docs/notes.md';
    final chips = [
      MessageChip(
        kind: MessageChipKind.command,
        start: 0,
        end: 7,
        value: 'compact',
      ),
      MessageChip(
        kind: MessageChipKind.skill,
        start: 17,
        end: 21,
        value: 'test',
      ),
      MessageChip(
        kind: MessageChipKind.file,
        start: 25,
        end: 38,
        value: 'docs/notes.md',
      ),
    ];

    group('Given an idle Claude chat,', () {
      late AgentView agent;

      setUp(() async {
        agent = await idleChat(AgentKind.claude);
      });

      test(
        'when you send "compact then use test on docs/notes.md" with the command compact, the skill test and the file docs/notes.md picked, '
        'then Claude gets "/compact then use /test on @docs/notes.md".',
        () async {
          final typed = await sent(agent, message, chips);

          expect(typed, ['/compact then use /test on @docs/notes.md']);
        },
      );

      test(
        'when you send "Read my notes.md" with the file "docs/my notes.md" picked, '
        'then Claude gets the path quoted, as "Read @"docs/my notes.md"".',
        () async {
          final typed = await sent(agent, 'Read my notes.md', [
            MessageChip(
              kind: MessageChipKind.file,
              start: 5,
              end: 16,
              value: 'docs/my notes.md',
            ),
          ]);

          expect(typed, ['Read @"docs/my notes.md"']);
        },
      );

      test(
        'when you send "/config/harbor.yaml needs a look.", a path that starts as a command its terminal keeps, '
        'then its agent gets it as you wrote it.',
        () async {
          const words = '/config/harbor.yaml needs a look.';

          final typed = await sent(agent, words, const []);

          expect(typed, [words]);
        },
      );

      group('when you send "/config" from the box,', () {
        late Object? refused;

        setUp(() async {
          try {
            await world.agents.sendToChat(agent.chatId, '/config');
            refused = null;
          } on AgentException catch (error) {
            refused = error;
          }
        });

        test(
          'then it\'s refused as Claude Code\'s terminal\'s.',
          () {
            expect(
              refused,
              isA<AgentException>()
                  .having((error) => error.kind, 'kind', AgentErrorKind.invalid)
                  .having(
                    (error) => error.message,
                    'message',
                    'config is for Claude Code\'s terminal',
                  ),
            );
          },
        );

        test('then nothing reaches its terminal.', () {
          expect(typedInto(agent), isEmpty);
        });
      });
    });

    group('Given a new Claude chat\'s box,', () {
      test(
        'when you start the chat with "use test on docs/notes.md", the skill test and the file docs/notes.md picked, '
        'then its first message reaches Claude as "use /test on @docs/notes.md".',
        () async {
          const first = 'use test on docs/notes.md';
          final agent = await world.launch(
            kind: AgentKind.claude,
            task: first,
            chips: [
              MessageChip(
                kind: MessageChipKind.skill,
                start: 4,
                end: 8,
                value: 'test',
              ),
              MessageChip(
                kind: MessageChipKind.file,
                start: 12,
                end: first.length,
                value: 'docs/notes.md',
              ),
            ],
          );
          world.terminals.status(agent.id, 'idle');
          await until(() => typedInto(agent).isNotEmpty, what: 'its task');

          expect(typedInto(agent), ['use /test on @docs/notes.md']);
        },
      );

      group('when you start the chat with "/config",', () {
        late Object? refused;

        setUp(() async {
          try {
            await world.launch(kind: AgentKind.claude, task: '/config');
            refused = null;
          } on AgentException catch (error) {
            refused = error;
          }
        });

        test(
          'then it\'s refused as Claude Code\'s terminal\'s.',
          () {
            expect(
              refused,
              isA<AgentException>()
                  .having((error) => error.kind, 'kind', AgentErrorKind.invalid)
                  .having(
                    (error) => error.message,
                    'message',
                    'config is for Claude Code\'s terminal',
                  ),
            );
          },
        );

        test('then no agent runs.', () {
          expect(
            world.core.calls.where((call) => call.$1 == 'terminal.run'),
            isEmpty,
          );
        });
      });
    });

    group('Given an idle Codex chat,', () {
      late AgentView agent;

      setUp(() async {
        agent = await idleChat(AgentKind.codex);
      });

      test(
        'when you send "compact then use test on docs/notes.md" with the command compact, the skill test and the file docs/notes.md picked, '
        'then Codex gets "/compact then use \$test on docs/notes.md".',
        () async {
          final typed = await sent(agent, message, chips);

          expect(typed, [r'/compact then use $test on docs/notes.md']);
        },
      );

      test(
        'when you send "/goal Ship the parser", '
        'then Codex gets it as you typed it.',
        () async {
          final typed = await sent(agent, '/goal Ship the parser', const []);

          expect(typed, ['/goal Ship the parser']);
        },
      );

      group('when you send "/goal" alone, which opens a menu there,', () {
        late Object? refused;

        setUp(() async {
          try {
            await world.agents.sendToChat(agent.chatId, '/goal');
            refused = null;
          } on AgentException catch (error) {
            refused = error;
          }
        });

        test('then it\'s refused as Codex\'s terminal\'s.', () {
          expect(
            refused,
            isA<AgentException>()
                .having((error) => error.kind, 'kind', AgentErrorKind.invalid)
                .having(
                  (error) => error.message,
                  'message',
                  'goal is for Codex\'s terminal',
                ),
          );
        });

        test('then nothing reaches its terminal.', () {
          expect(typedInto(agent), isEmpty);
        });
      });
    });

    group('Given an idle Antigravity chat,', () {
      late AgentView agent;

      setUp(() async {
        agent = await idleChat(AgentKind.antigravity);
      });

      test(
        'when you send "compact then use test on docs/notes.md" with the command compact, the skill test and the file docs/notes.md picked, '
        'then Antigravity gets "/compact then use /test on docs/notes.md".',
        () async {
          final typed = await sent(agent, message, chips);

          expect(typed, ['/compact then use /test on docs/notes.md']);
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
