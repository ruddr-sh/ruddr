import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/codex/codex_thread_names.dart';
import 'package:ruddr_server/src/transcripts/session_titles.dart';
import 'package:test/test.dart';

import '../agents/support/outside_homes.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import '../transcripts/support/held_reads.dart';
import 'support/chat_world.dart';

/// A chat's name, else its session's title, the agent contract's tenth
/// part (S197; other-agents.md, Ten parts): a Codex chat's is the name its
/// thread's newest line in Codex's index gives, `session_index.jsonl`
/// beside its sessions, live as Codex writes it; Claude's, its
/// transcript's last `ai-title`. Your own name shows over both, and a chat
/// with none is New chat. The index's lines are a probe's
/// (test/contract/kits/README.md); its rollouts are made up, in scratch
/// homes.
void main() {
  withServerpod(
    'A chat named by its session\'s title',
    (builder, _) {
      /// This file's own threads, named as the probe's were: one Codex named
      /// "Count fruit.txt lines", then you "Fruit line count", and one it
      /// named "Reply with blue".
      const fruit = '5100d000-0000-4a1a-8a1a-000000000001';
      const blue = '5100d000-0000-4a1a-8a1a-000000000002';

      /// [list]'s rail row of chat [chatId].
      ChatListRow rowOf(ChatList list, int chatId) =>
          list.rows.firstWhere((row) => row.chatId == chatId);

      /// Codex's index in [homes], read for a world, closed after the test.
      SessionTitles titlesIn(OutsideHomes homes) {
        final titles = SessionTitles({
          AgentKind.codex: CodexThreadNames(homes.codex),
        });
        addTearDown(titles.close);
        return titles;
      }

      /// A live Codex chat in [world] whose agent runs thread [session], its
      /// rollout in [homes] holding your first message [message], once its
      /// row shows that message.
      Future<AgentView> codexChat(
        ChatWorld world,
        OutsideHomes homes,
        String session, {
        required String message,
      }) async {
        final folder = await homes.folder(session);
        final rollout = await homes.codexRollout(
          session,
          cwd: folder,
          firstMessage: message,
        );
        final agent = await world.launch(kind: AgentKind.codex, cwd: folder);
        await world.labelSession(agent.id, sessionId: session, path: rollout);
        await until(
          () => rowOf(world.list, agent.chatId).latestMessage == message,
        );
        return agent;
      }

      group(
        'Given a live Codex chat whose thread Codex\'s index names "Count fruit.txt lines",',
        () {
          late OutsideHomes homes;
          late SessionTitles titles;
          late ChatWorld world;
          late AgentView agent;

          setUp(() async {
            homes = await OutsideHomes.create();
            await homes.codexIndex([
              codexIndexLine('Count fruit.txt lines', thread: fruit),
            ]);
            titles = titlesIn(homes);
            world = await ChatWorld.start(builder, titles: titles);
            agent = await codexChat(
              world,
              homes,
              fruit,
              message: 'Read fruit.txt and reply with how many lines it has.',
            );
            await until(
              () =>
                  rowOf(world.list, agent.chatId).name ==
                  'Count fruit.txt lines',
            );
          });

          test(
            'when the index gains the line that renames it "Fruit line count", '
            'then its row is named "Fruit line count" while its agent runs.',
            () async {
              await homes.codexIndex([
                codexIndexLine('Fruit line count', thread: fruit),
              ]);
              await until(
                () =>
                    rowOf(world.list, agent.chatId).name == 'Fruit line count',
              );

              expect(rowOf(world.list, agent.chatId).name, 'Fruit line count');
            },
          );

          test(
            'when you rename it "Lexer" and the index then gains the line that renames it "Fruit line count", '
            'then its row stays "Lexer".',
            () async {
              await world.agents.rename(agent.chatId, 'Lexer');
              await until(
                () => rowOf(world.list, agent.chatId).name == 'Lexer',
              );
              // The rail, which heard the index from its start, has taken
              // it by now: it takes each line as it's told.
              final renamed = titles
                  .indexOf(AgentKind.codex)!
                  .titled
                  .firstWhere(
                    (session) => session == fruit,
                  );
              await homes.codexIndex([
                codexIndexLine('Fruit line count', thread: fruit),
              ]);
              await renamed.timeout(hangAfter);

              expect(rowOf(world.list, agent.chatId).name, 'Lexer');
            },
          );
        },
      );

      group(
        'Given Codex\'s index naming one thread "Count fruit.txt lines",',
        () {
          late OutsideHomes homes;
          late ChatWorld world;

          setUp(() async {
            homes = await OutsideHomes.create();
            await homes.codexIndex([
              codexIndexLine('Count fruit.txt lines', thread: fruit),
            ]);
            world = await ChatWorld.start(builder, titles: titlesIn(homes));
          });

          test(
            'when a live Codex chat on another thread shows your first message, '
            'then its row has no name, which the app shows as New chat.',
            () async {
              final agent = await codexChat(
                world,
                homes,
                blue,
                message: 'Reply with the word blue.',
              );

              expect(rowOf(world.list, agent.chatId).name, isNull);
            },
          );

          test(
            'when a live Codex chat on another thread shows your first message and the index then gains the line naming its thread "Reply with blue", '
            'then its row is named "Reply with blue".',
            () async {
              final agent = await codexChat(
                world,
                homes,
                blue,
                message: 'Reply with the word blue.',
              );
              await homes.codexIndex([
                codexIndexLine('Reply with blue', thread: blue),
              ]);
              await until(
                () => rowOf(world.list, agent.chatId).name == 'Reply with blue',
              );

              expect(rowOf(world.list, agent.chatId).name, 'Reply with blue');
            },
          );

          test(
            'when a live Codex chat\'s agent moves from another thread to the one it names, as a resume of it does, '
            'then its row is named "Count fruit.txt lines".',
            () async {
              final agent = await codexChat(
                world,
                homes,
                blue,
                message: 'Reply with the word blue.',
              );
              final rollout = await homes.codexRollout(
                fruit,
                cwd: await homes.folder(fruit),
                firstMessage:
                    'Read fruit.txt and reply with how many lines it has.',
              );
              await world.labelSession(
                agent.id,
                sessionId: fruit,
                path: rollout,
                source: 'resume',
              );
              await until(
                () =>
                    rowOf(world.list, agent.chatId).name ==
                    'Count fruit.txt lines',
              );

              expect(
                rowOf(world.list, agent.chatId).name,
                'Count fruit.txt lines',
              );
            },
          );
        },
      );

      group(
        'Given a Codex chat that ended, the index naming its thread "Count fruit.txt lines" then "Fruit line count" while the server was away,',
        () {
          late OutsideHomes homes;
          late int chatId;

          setUp(() async {
            homes = await OutsideHomes.create();
            final before = await ChatWorld.start(
              builder,
              titles: titlesIn(homes),
            );
            final agent = await before.launch(kind: AgentKind.codex);
            chatId = agent.chatId;
            // Its rollout, kept as its chat's for the next start.
            await before.recordFor(
              agent,
              fixtureLines('codex/turn.jsonl'),
              session: fruit,
            );
            await before.agents.gateway.kill(agent.id);
            await before.agents.gateway.rm(agent.id);
            await until(() => before.agents.rowOf(chatId)?.endedAt != null);
            await before.close();
            await homes.codexIndex([
              codexIndexLine('Count fruit.txt lines', thread: fruit),
              codexIndexLine('Fruit line count', thread: fruit),
            ]);
          });

          test(
            'when the server starts again, '
            'then its row is named "Fruit line count", its newest line\'s.',
            () async {
              final world = await ChatWorld.start(
                builder,
                titles: titlesIn(homes),
              );
              await until(
                () => world.list.rows.any(
                  (row) => row.chatId == chatId && row.name != null,
                ),
              );

              expect(rowOf(world.list, chatId).name, 'Fruit line count');
            },
          );
        },
      );

      group(
        'Given a Codex chat that ended, its thread named "Count fruit.txt lines" by the index,',
        () {
          late OutsideHomes homes;
          late ChatWorld world;
          late int chatId;

          setUp(() async {
            homes = await OutsideHomes.create();
            await homes.codexIndex([
              codexIndexLine('Count fruit.txt lines', thread: fruit),
            ]);
            world = await ChatWorld.start(builder, titles: titlesIn(homes));
            final agent = await world.launch(kind: AgentKind.codex);
            chatId = agent.chatId;
            await world.recordFor(
              agent,
              fixtureLines('codex/turn.jsonl'),
              session: fruit,
            );
            await until(
              () => rowOf(world.list, chatId).name == 'Count fruit.txt lines',
            );
            await world.agents.gateway.kill(agent.id);
            await world.agents.gateway.rm(agent.id);
            await until(() => rowOf(world.list, chatId).agentId == null);
          });

          test(
            'when the index then gains the line renaming it "Fruit line count", '
            'then its row is named "Fruit line count", its agent gone.',
            () async {
              await homes.codexIndex([
                codexIndexLine('Fruit line count', thread: fruit),
              ]);
              await until(
                () => rowOf(world.list, chatId).name == 'Fruit line count',
              );

              expect(rowOf(world.list, chatId).name, 'Fruit line count');
            },
          );
        },
      );

      group(
        'Given a Codex chat running as the server stops, the index naming its thread "Count fruit.txt lines" then "Fruit line count" while the server was away,',
        () {
          late OutsideHomes homes;
          late ChatWorld before;
          late int chatId;

          setUp(() async {
            homes = await OutsideHomes.create();
            before = await ChatWorld.start(builder, titles: titlesIn(homes));
            final agent = await before.launch(kind: AgentKind.codex);
            chatId = agent.chatId;
            await before.recordFor(
              agent,
              fixtureLines('codex/turn.jsonl'),
              session: fruit,
            );
            await before.close();
            await homes.codexIndex([
              codexIndexLine('Count fruit.txt lines', thread: fruit),
              codexIndexLine('Fruit line count', thread: fruit),
            ]);
          });

          test(
            'when the server starts again on the hc it left, '
            'then its row is named "Fruit line count" while its agent runs.',
            () async {
              final world = await ChatWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                titles: titlesIn(homes),
              );
              await until(
                () => world.list.rows.any(
                  (row) => row.chatId == chatId && row.name != null,
                ),
              );

              expect(
                (
                  rowOf(world.list, chatId).name,
                  world.agents.agentOf(chatId)?.live,
                ),
                ('Fruit line count', true),
              );
            },
          );
        },
      );

      group(
        'Given a live Claude chat its transcript titled "Parser work",',
        () {
          late HeldReads held;
          late ChatWorld world;
          late int chatId;
          late String path;

          setUp(() async {
            path = '${(await scratchFolder()).path}/titled.jsonl';
            held = HeldReads(path);
            world = await held.run(() => ChatWorld.start(builder));
            addTearDown(held.release);
            final agent = await world.launch();
            chatId = agent.chatId;
            await writeLines(path, [
              _claudeMessage('Check the parser'),
              _claudeTitle('Parser work'),
            ]);
            await world.labelSession(agent.id, sessionId: 'titled', path: path);
            // Its session's start read too: the rail's read is the next.
            await until(
              () =>
                  rowOf(world.list, chatId).name == 'Parser work' &&
                  rowOf(world.list, chatId).sessionSince != null,
            );
          });

          test(
            'when the rail reads its transcript again as hc comes back, and Claude titles it "Later work" while that read waits, '
            'then its row is named "Later work" once the read ends, never the one before.',
            () async {
              // A time of its own, which the read's end puts on the row.
              final writtenAt = DateTime.utc(2030);
              await File(path).setLastModified(writtenAt);
              held.holdNext();
              await world.core.down();
              await until(() => !world.agents.gateway.connected);
              await world.core.listen();
              await held.held.timeout(hangAfter);
              await appendLines(path, [_claudeTitle('Later work')]);
              await until(() => rowOf(world.list, chatId).name == 'Later work');
              held.release();
              await until(
                () => rowOf(world.list, chatId).latestLineAt == writtenAt,
              );

              expect(rowOf(world.list, chatId).name, 'Later work');
            },
          );
        },
      );

      group(
        'Given a Claude chat that ended, its transcript titling it "Parser work" then "Later work",',
        () {
          late int chatId;

          setUp(() async {
            final before = await ChatWorld.start(builder);
            final agent = await before.launch();
            chatId = agent.chatId;
            await before.recordFor(agent, [
              _claudeMessage('Check the parser'),
              _claudeTitle('Parser work'),
              _claudeTitle('Later work'),
            ], session: 'titled');
            await until(() => rowOf(before.list, chatId).name == 'Later work');
            await before.agents.gateway.kill(agent.id);
            await before.agents.gateway.rm(agent.id);
            await until(() => before.agents.rowOf(chatId)?.endedAt != null);
            await before.close();
          });

          test(
            'when the server starts again, '
            'then its row is named "Later work", the last, never the one before.',
            () async {
              final world = await ChatWorld.start(builder);
              await until(
                () => world.list.rows.any(
                  (row) => row.chatId == chatId && row.name != null,
                ),
              );

              expect(rowOf(world.list, chatId).name, 'Later work');
            },
          );
        },
      );

      group(
        'Given a Claude chat that ended, its transcript titling it "Parser work" before 5 MiB of later output,',
        () {
          late int chatId;

          setUp(() async {
            final before = await ChatWorld.start(builder);
            final agent = await before.launch();
            chatId = agent.chatId;
            await before.recordFor(agent, [
              _claudeMessage('Check the parser'),
              _claudeTitle('Parser work'),
              // 80 lines of 64 KiB.
              for (var line = 0; line < 80; line++) _laterOutput,
            ], session: 'titled-far');
            await before.agents.gateway.kill(agent.id);
            await before.agents.gateway.rm(agent.id);
            await until(() => before.agents.rowOf(chatId)?.endedAt != null);
            await before.close();
          });

          test(
            'when the server starts again, '
            'then its row is named "Parser work", as its transcript\'s start tells.',
            () async {
              final world = await ChatWorld.start(builder);
              await until(() => world.list.transcriptsRead(chatId));

              expect(rowOf(world.list, chatId).name, 'Parser work');
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// A line of Claude's later output, 64 KiB, that the chat shows none of.
final _laterOutput = jsonEncode({'type': 'progress', 'text': 'x' * 65536});

/// Claude's line titling its session [title], as `ai-title` holds it.
String _claudeTitle(String title) =>
    jsonEncode({'type': 'ai-title', 'aiTitle': title, 'sessionId': 'titled'});

/// Your message [text] in Claude's transcript.
String _claudeMessage(String text) => jsonEncode({
  'type': 'user',
  'uuid': 'titled-u1',
  'timestamp': '2026-11-24T10:00:00.000Z',
  'sessionId': 'titled',
  'message': {'role': 'user', 'content': text},
});
