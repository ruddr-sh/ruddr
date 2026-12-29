import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/outside_homes.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart' show claudePrompt;
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// Start fresh keeps the chat's name (agents.md, A chat's menu, Start
/// fresh: "a new session in the same chat, its name, face, place, role,
/// model and effort kept"), one you never named too (L553): the title it
/// stands under is its own name from then on, and Undo brings back what it
/// had.
void main() {
  withServerpod('Start fresh keeps the name', (builder, _) {
    /// What [world]'s list names chat [chatId] now.
    String? shownIn(PauseWorld world, int chatId) =>
        world.list.shownNameOf(chatId);

    /// Claude in [world] reporting [session], its turn ended, its chat on
    /// the list under [title], the one that session gave it.
    Future<AgentView> titled(
      PauseWorld world, {
      required String session,
      required String title,
    }) async {
      final agent = await claudeIn(
        world,
        session: session,
        state: 'idle',
        lines: [_title(title)],
      );
      await until(
        () => shownIn(world, agent.chatId) == title,
        what: 'the chat to be named "$title"',
      );
      return agent;
    }

    /// Reports [agent]'s [session] in [world], whose transcript has your
    /// message [says] once the session titled itself [title], and waits for
    /// the chat's row to show that message. Returns the transcript's path.
    Future<String> firstMessage(
      PauseWorld world,
      AgentView agent, {
      required String session,
      required String title,
      required String says,
    }) async {
      final path = '${(await scratchFolder()).path}/$session.jsonl';
      await writeLines(path, []);
      await world.labelSession(agent.id, sessionId: session, path: path);
      await world.status(agent.id, 'idle');
      await appendLines(path, [
        _title(title),
        claudePrompt('prompt-$session', says, DateTime.now()),
      ]);
      await until(
        () => world.list.rowOf(agent.chatId)?.latestMessage == says,
        what: 'the row to show "$says"',
      );
      return path;
    }

    group(
      'Given a chat you never named, which its session titled "Parser work",',
      () {
        late PauseWorld world;
        late AgentView old;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          old = await titled(world, session: 'l553-a', title: 'Parser work');
        });

        group(
          'when it is started fresh and its first message brings the title "Lexer work",',
          () {
            late String? shown;
            late Chat stored;

            setUpAll(() async {
              final fresh = await world.agents.startFresh(old.chatId);
              await firstMessage(
                world,
                fresh,
                session: 'l553-a-fresh',
                title: 'Lexer work',
                says: 'Now the lexer',
              );
              shown = shownIn(world, old.chatId);
              stored = (await Chat.db.findById(builder.build(), old.chatId))!;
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
      'Given a chat you never named, titled "Parser work", started fresh, its new session titled "Lexer work",',
      () {
        late PauseWorld world;
        late AgentView old;
        late String earlier;

        setUp(() async {
          world = await PauseWorld.start(builder);
          old = await titled(world, session: 'l553-b', title: 'Parser work');
          earlier = transcriptOf(world, old);
          final fresh = await world.agents.startFresh(old.chatId);
          await firstMessage(
            world,
            fresh,
            session: 'l553-b-fresh',
            title: 'Lexer work',
            says: 'Now the lexer',
          );
        });

        group(
          'when its Start fresh is undone and its earlier session goes on,',
          () {
            late String? shown;
            late Chat stored;
            late String? retitled;

            setUp(() async {
              final back = await world.agents.undoFresh(old.chatId);
              await world.labelSession(
                back.id,
                sessionId: 'l553-b',
                path: earlier,
                source: 'resume',
              );
              await world.untilTailReads(old.chatId, earlier);
              await until(
                () => shownIn(world, old.chatId) == 'Parser work',
                what: 'the chat to be named by its earlier session',
              );
              shown = shownIn(world, old.chatId);
              stored = (await Chat.db.findById(builder.build(), old.chatId))!;
              await appendLines(earlier, [
                _title('Parser rework'),
                claudePrompt('prompt-back', 'Back to it', DateTime.now()),
              ]);
              await until(
                () =>
                    world.list.rowOf(old.chatId)?.latestMessage == 'Back to it',
                what: 'the row to show "Back to it"',
              );
              retitled = shownIn(world, old.chatId);
            });

            test('then it is named "Parser work".', () {
              expect(shown, 'Parser work');
            });

            test('then it has no name of its own again.', () {
              expect(stored.name, isNull);
            });

            test('then its session\'s next title names it.', () {
              expect(retitled, 'Parser rework');
            });
          },
        );

        test(
          'when you rename it "Mine" and undo its Start fresh, '
          'then it keeps your name.',
          () async {
            await world.agents.rename(old.chatId, 'Mine');
            await world.agents.undoFresh(old.chatId);

            expect(world.chatOf(old.chatId).name, 'Mine');
          },
        );

        test(
          'when it is started fresh again and that is undone, '
          'then it keeps the name its first Start fresh gave it.',
          () async {
            final again = await world.agents.startFresh(old.chatId);
            await world.status(again.id, 'idle');
            await world.agents.undoFresh(old.chatId);

            expect(world.chatOf(old.chatId).name, 'Parser work');
          },
        );
      },
    );

    group(
      'Given a chat you never named, titled "Parser work", started fresh, and the server started again before its first message,',
      () {
        late PauseWorld world;
        late AgentView fresh;

        setUp(() async {
          final before = await PauseWorld.start(builder);
          final old = await titled(
            before,
            session: 'l553-c',
            title: 'Parser work',
          );
          fresh = await before.agents.startFresh(old.chatId);
          await before.status(fresh.id, 'idle');
          await before.close();
          world = await PauseWorld.start(
            builder,
            core: before.core,
            terminals: before.terminals,
          );
          await until(
            () => world.agentOf(fresh.chatId) != null,
            what: 'the server started again to hold the fresh agent',
          );
        });

        test(
          'when its first message brings the title "Lexer work", '
          'then it is still named "Parser work".',
          () async {
            await firstMessage(
              world,
              fresh,
              session: 'l553-c-fresh',
              title: 'Lexer work',
              says: 'Now the lexer',
            );

            expect(shownIn(world, fresh.chatId), 'Parser work');
          },
        );

        test(
          'when its Start fresh is undone, '
          'then it has no name of its own again.',
          () async {
            await world.agents.undoFresh(fresh.chatId);

            expect(world.chatOf(fresh.chatId).name, isNull);
          },
        );
      },
    );

    group(
      'Given a chat you never named, titled "Parser work", started fresh twice with nothing said between,',
      () {
        late PauseWorld world;
        late int chatId;

        setUp(() async {
          world = await PauseWorld.start(
            builder,
            outside: (await OutsideHomes.create()).sessions,
          );
          final old = await titled(
            world,
            session: 'l553-f',
            title: 'Parser work',
          );
          chatId = old.chatId;
          final first = await world.agents.startFresh(chatId);
          await world.labelSession(
            first.id,
            sessionId: 'l553-f-empty',
            path: '${(await scratchFolder()).path}/l553-f-empty.jsonl',
          );
          await world.status(first.id, 'idle');
          final second = await world.agents.startFresh(chatId);
          await world.status(second.id, 'idle');
        });

        test(
          'when its last Start fresh is undone, '
          'then it has no name of its own again.',
          () async {
            await world.agents.undoFresh(chatId);

            expect(world.chatOf(chatId).name, isNull);
          },
        );
      },
    );

    group(
      'Given a chat you named "Lexer", which its session titled "Parser work",',
      () {
        late PauseWorld world;
        late AgentView old;

        setUp(() async {
          world = await PauseWorld.start(builder);
          old = await titled(world, session: 'l553-d', title: 'Parser work');
          await world.agents.rename(old.chatId, 'Lexer');
        });

        test(
          'when it is started fresh and its first message brings the title "Later work", '
          'then it is still named "Lexer".',
          () async {
            final fresh = await world.agents.startFresh(old.chatId);
            await firstMessage(
              world,
              fresh,
              session: 'l553-d-fresh',
              title: 'Later work',
              says: 'Next step',
            );

            expect(shownIn(world, old.chatId), 'Lexer');
          },
        );

        test(
          'when it is started fresh and that is undone, '
          'then it is still named "Lexer".',
          () async {
            final fresh = await world.agents.startFresh(old.chatId);
            await world.status(fresh.id, 'idle');
            await world.agents.undoFresh(old.chatId);

            expect(world.chatOf(old.chatId).name, 'Lexer');
          },
        );
      },
    );

    group('Given a chat you never named, with no title yet,', () {
      late PauseWorld world;
      late AgentView old;

      setUp(() async {
        world = await PauseWorld.start(builder);
        old = await claudeIn(world, session: 'l553-e', state: 'idle');
      });

      test(
        'when it is started fresh and its first message brings the title "Lexer work", '
        'then it is named "Lexer work".',
        () async {
          final fresh = await world.agents.startFresh(old.chatId);
          await firstMessage(
            world,
            fresh,
            session: 'l553-e-fresh',
            title: 'Lexer work',
            says: 'Now the lexer',
          );

          expect(shownIn(world, old.chatId), 'Lexer work');
        },
      );
    });

    group(
      'Given a paused member, review, whose session is titled "Parser work",',
      () {
        late PauseWorld world;
        late Chat member;

        setUp(() async {
          world = await PauseWorld.start(builder, roles: await teamRoles());
          final coordinator = await world.launch();
          await world.status(coordinator.id, 'idle');
          member = await world.pausedMember(
            coordinator,
            name: 'review',
            session: 'l553-review',
            title: 'Parser work',
          );
        });

        test(
          'when it is started fresh, '
          'then it goes by review, with no name beside it.',
          () async {
            await world.agents.startFresh(member.id!);

            expect(
              [
                shownIn(world, member.id!),
                world.chatOf(member.id!).name,
              ],
              ['review', null],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

String _title(String title) =>
    jsonEncode({'type': 'ai-title', 'aiTitle': title});
