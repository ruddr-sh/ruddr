import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../chats/support/picks.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../support/sessions.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

/// What you pick in a question on a chat's state reaches its agent in that
/// agent's own form, as a message's in its chat does (S757; shortcuts.md,
/// What the agent gets), and the question keeps it as you picked it.
void main() {
  withServerpod(
    'What you pick in a question on a chat\'s state',
    (builder, endpoints) {
      group(
        'Given a Claude, a Codex and an Antigravity chat, each with the item s24 "Pause one agent" in its state,',
        () {
          late StateWorld world;
          late Teammate claude;
          late Teammate codex;
          late Teammate antigravity;

          setUp(() async {
            world = await StateWorld.start(
              builder,
              clock: DateTime(2026, 12, 24, 9),
            );
            RuddrServices.state = world.state;
            addTearDown(() => RuddrServices.state = null);
            final app = await scratchFolder('app');
            claude = await idleChatOf(world.chats, AgentKind.claude, cwd: app);
            codex = await idleChatOf(world.chats, AgentKind.codex, cwd: app);
            antigravity = await idleChatOf(
              world.chats,
              AgentKind.antigravity,
              cwd: app,
            );
            for (final chat in [claude, codex, antigravity]) {
              await world.state.set(
                chat.token,
                's24',
                title: 'Pause one agent',
                markdown: 'In review',
              );
            }
          });

          test(
            'when you ask "Is test in docs/my notes.md?" on each, the skill and the file picked, '
            'then each agent gets them in its own form.',
            () async {
              const words = 'Is test in docs/my notes.md?';
              for (final chat in [claude, codex, antigravity]) {
                await endpoints.state.ask(
                  asOwner(builder),
                  chat.chatId,
                  's24',
                  words,
                  chips: [
                    skillPicked(words, 'test'),
                    filePicked(words, 'docs/my notes.md'),
                  ],
                );
              }
              await until(
                () => [claude, codex, antigravity].every(
                  (chat) => world.typedInto(chat.agent.id).isNotEmpty,
                ),
                what: 'your question typed into each',
              );

              expect(
                [
                  world.typedInto(claude.agent.id).single,
                  world.typedInto(codex.agent.id).single,
                  world.typedInto(antigravity.agent.id).single,
                ],
                [
                  '<ruddr-watch>\n'
                      's24 question q1 · “Is /test in @"docs/my notes.md"?”\n'
                      '</ruddr-watch>',
                  '<ruddr-watch>\n'
                      's24 question q1 · “Is \$test in docs/my notes.md?”\n'
                      '</ruddr-watch>',
                  '<ruddr-watch>\n'
                      's24 question q1 · “Is /test in docs/my notes.md?”\n'
                      '</ruddr-watch>',
                ],
              );
            },
          );

          test(
            'when you ask "compact it" on Claude\'s, the command compact picked, '
            'then it\'s refused, a question taking no command, and none is asked.',
            () async {
              const words = 'compact it';
              final refused = await failureOf(
                () => endpoints.state.ask(
                  asOwner(builder),
                  claude.chatId,
                  's24',
                  words,
                  chips: [commandPicked(words, 'compact')],
                ),
              );
              final asked = (await world.wholeOf(claude, 's24')).thread;

              expect(
                [(refused as AgentException?)?.message, asked],
                [
                  'a note takes no command: its words reach the agent inside it',
                  isEmpty,
                ],
              );
            },
          );

          test(
            'when you ask "Is test in?" on Claude\'s, the skill picked, and the server starts again, '
            'then the question reads as you wrote it, with the skill where it stands.',
            () async {
              const words = 'Is test in?';
              await endpoints.state.ask(
                asOwner(builder),
                claude.chatId,
                's24',
                words,
                chips: [skillPicked(words, 'test')],
              );
              await world.restart();
              final asked = (await world.wholeOf(claude, 's24')).thread.single;

              expect(
                [
                  asked.text,
                  [
                    for (final chip in asked.chips ?? const <MessageChip>[])
                      '${chip.start}-${chip.end} ${chip.kind.name} ${chip.value}',
                  ],
                ],
                [
                  'Is test in?',
                  ['3-7 skill test'],
                ],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
