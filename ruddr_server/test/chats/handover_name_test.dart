import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles;
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/compaction_world.dart' show claudeReply;
import 'support/handover_fixtures.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/relaunch_fixtures.dart';

/// A chat that moves to another agent keeps its name (other-agents.md, *A
/// chat moves to another agent*: "The chat stays itself"), one you never
/// named too (S656): the title it stands under is its own name from the
/// move on, as a Start fresh keeps it (L553), so no agent's next title
/// renames it.
void main() {
  withServerpod(
    'A moved chat keeps its name',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      /// A world whose models let a chat move between Claude and Codex.
      Future<PauseWorld> startWorld() async => PauseWorld.start(
        builder,
        roles: await teamRoles(),
        models: await listing(handoverModels),
      );

      /// Claude's session at [path] titles itself [title], and chat
      /// [chatId] of [world] is named so on the list.
      Future<void> titles(
        PauseWorld world,
        int chatId, {
        required String path,
        required String title,
      }) async {
        await appendLines(path, [
          jsonEncode({'type': 'ai-title', 'aiTitle': title}),
        ]);
        await until(
          () => world.list.shownNameOf(chatId) == title,
          what: 'chat $chatId to be named "$title"',
        );
      }

      group(
        'Given a chat you never named on Claude, its session titled "Parser work",',
        () {
          late PauseWorld world;
          late AgentView claude;
          late String claudeFile;

          setUpAll(() async {
            world = await startWorld();
            claude = await claudeIn(world, session: 's656-n1', state: 'idle');
            claudeFile = transcriptOf(world, claude);
            await titles(
              world,
              claude.chatId,
              path: claudeFile,
              title: 'Parser work',
            );
          });

          group(
            'when it moves to Codex and back to Claude, whose session then titles itself "Lexer work",',
            () {
              late String? shown;
              late Chat stored;

              setUpAll(() async {
                final codex = await moveTo(
                  world,
                  claude.chatId,
                  left: claude,
                  kind: AgentKind.codex,
                  message: 'Look again.',
                  session: 's656-n1-codex',
                  path: await newTranscript('s656-n1-codex'),
                );
                await moveTo(
                  world,
                  claude.chatId,
                  left: codex,
                  kind: AgentKind.claude,
                  message: 'Back to you.',
                  session: 's656-n1',
                  path: claudeFile,
                );
                await appendLines(claudeFile, [
                  jsonEncode({'type': 'ai-title', 'aiTitle': 'Lexer work'}),
                  claudeReply(
                    's656-n1-last',
                    'The lexer is done.',
                    DateTime.now().toUtc(),
                    tokens: 10,
                  ),
                ]);
                await until(
                  () =>
                      world.list.rowOf(claude.chatId)?.latestMessage ==
                      'The lexer is done.',
                  what: 'the row to show "The lexer is done."',
                );
                shown = world.list.shownNameOf(claude.chatId);
                stored = (await Chat.db.findById(
                  builder.build(),
                  claude.chatId,
                ))!;
              });

              test('then it is still named "Parser work".', () {
                expect(shown, 'Parser work');
              });

              test('then "Parser work" is stored as its own name.', () {
                expect(stored.name, 'Parser work');
              });
            },
          );
        },
      );

      group(
        'Given a chat you never named, moved from Claude to Codex and back before any session titled itself, and Claude\'s then titled "Parser work",',
        () {
          late PauseWorld world;
          late AgentView claude;
          late AgentView claudeBack;
          late String codexFile;

          setUpAll(() async {
            world = await startWorld();
            claude = await claudeIn(world, session: 's656-n2', state: 'idle');
            final claudeFile = transcriptOf(world, claude);
            codexFile = await newTranscript('s656-n2-codex');
            final codex = await moveTo(
              world,
              claude.chatId,
              left: claude,
              kind: AgentKind.codex,
              message: 'Look again.',
              session: 's656-n2-codex',
              path: codexFile,
            );
            claudeBack = await moveTo(
              world,
              claude.chatId,
              left: codex,
              kind: AgentKind.claude,
              message: 'Back to you.',
              session: 's656-n2',
              path: claudeFile,
            );
            await titles(
              world,
              claude.chatId,
              path: claudeFile,
              title: 'Parser work',
            );
          });

          group('when it goes back to Codex\'s session,', () {
            late Chat stored;

            setUpAll(() async {
              await moveTo(
                world,
                claude.chatId,
                left: claudeBack,
                kind: AgentKind.codex,
                message: 'Your turn.',
                session: 's656-n2-codex',
                path: codexFile,
              );
              stored = (await Chat.db.findById(
                builder.build(),
                claude.chatId,
              ))!;
            });

            test('then "Parser work" is stored as its own name.', () {
              expect(stored.name, 'Parser work');
            });
          });
        },
      );
    },
  );
}
