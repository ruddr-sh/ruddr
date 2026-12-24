import 'dart:io';
import 'dart:math';

import 'package:ruddr_server/src/codex/codex_sessions.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/team/worktrees.dart';
import 'package:ruddr_server/src/codex/codex_thread_names.dart';
import 'package:ruddr_server/src/transcripts/session_titles.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart';
import 'support/outside_homes.dart';

/// A session brought in with no name you typed takes none of yours (S197;
/// SPEC §8.5): a titled one's chat follows its agent's title as it
/// changes, an untitled one is named after its first message, and one
/// dropped onto a chat is its member named after its title. Codex's titles
/// are its index's lines, a probe's (test/contract/kits/README.md); the
/// transcripts are made up, in scratch homes.
void main() {
  withServerpod(
    'A session brought in by its title',
    (sessionBuilder, _) {
      final random = Random();

      /// A session id of its own for each scenario: the database is shared
      /// and kept across runs, and a chat holds the sessions it brought in.
      String newSession() =>
          '5100c000-0000-4a1a-8a1a-'
          '${[for (var i = 0; i < 12; i++) random.nextInt(16).toRadixString(16)].join()}';

      /// The chat services reading [homes] and Codex's index there, their
      /// projects found with git.
      Future<ChatWorld> worldOn(OutsideHomes homes) async {
        final titles = SessionTitles({
          AgentKind.codex: CodexThreadNames(homes.codex),
        });
        addTearDown(titles.close);
        return ChatWorld.start(
          sessionBuilder,
          outside: OutsideSessions(
            homes: {
              AgentKind.claude: homes.claude,
              AgentKind.codex: homes.codex,
            },
            titles: titles,
          ),
          titles: titles,
          projects: ProjectService(
            withSession: <T>(action) => action(sessionBuilder.build()),
            environment: scratchGit,
          ),
          sessionPoll: const Duration(milliseconds: 20),
        );
      }

      group(
        'Given Codex\'s session the index names "Count fruit.txt lines", running nowhere,',
        () {
          late OutsideHomes homes;
          late ChatWorld world;
          late String session;
          late String folder;
          late String rollout;

          setUp(() async {
            homes = await OutsideHomes.create();
            session = newSession();
            folder = await homes.folder('fruit');
            rollout = await homes.codexRollout(
              session,
              cwd: folder,
              firstMessage:
                  'Read fruit.txt and reply with how many lines it has.',
            );
            await homes.codexIndex([
              codexIndexLine('Count fruit.txt lines', thread: session),
            ]);
            world = await worldOn(homes);
          });

          test(
            'when you bring it in with no name you typed, '
            'then its chat holds no name of yours.',
            () async {
              final started = await world.agents.beginBringIn(
                LaunchRequest(
                  kind: AgentKind.codex,
                  cwd: folder,
                  session: session,
                ),
              );

              expect(world.agents.chat(started.chatId)?.name, isNull);
            },
          );

          test(
            'when you bring it in with no name you typed and the index then gains the line renaming it "Fruit line count", '
            'then its row is named "Fruit line count".',
            () async {
              final started = await world.agents.beginBringIn(
                LaunchRequest(
                  kind: AgentKind.codex,
                  cwd: folder,
                  session: session,
                ),
              );
              final chatId = started.chatId;
              await until(() => world.agents.agentOf(chatId)?.live ?? false);
              await world.labelSession(
                world.agents.agentOf(chatId)!.id,
                sessionId: session,
                path: rollout,
                source: 'resume',
              );
              await until(
                () => world.list.rowOf(chatId)?.name == 'Count fruit.txt lines',
              );
              await homes.codexIndex([
                codexIndexLine('Fruit line count', thread: session),
              ]);
              await until(
                () => world.list.rowOf(chatId)?.name == 'Fruit line count',
              );

              expect(world.list.rowOf(chatId)?.name, 'Fruit line count');
            },
          );
        },
      );

      group(
        'Given Codex\'s session with no line in the index, running nowhere,',
        () {
          late ChatWorld world;
          late String session;
          late String folder;

          setUp(() async {
            final homes = await OutsideHomes.create();
            session = newSession();
            folder = await homes.folder('blue');
            await homes.codexRollout(
              session,
              cwd: folder,
              firstMessage: 'Reply with the word blue.',
            );
            world = await worldOn(homes);
          });

          test(
            'when you bring it in with no name you typed, '
            'then its chat is named after its first message with no closing full stop, "Reply with the word blue" (L605).',
            () async {
              final started = await world.agents.beginBringIn(
                LaunchRequest(
                  kind: AgentKind.codex,
                  cwd: folder,
                  session: session,
                ),
              );

              expect(
                world.agents.chat(started.chatId)?.name,
                'Reply with the word blue',
              );
            },
          );
        },
      );

      group(
        'Given Claude\'s session titled "Design pages" by its AI title, running nowhere,',
        () {
          late ChatWorld world;
          late String session;
          late String folder;

          setUp(() async {
            final homes = await OutsideHomes.create();
            session = newSession();
            folder = await homes.folder('design');
            await homes.claudeSession(
              session,
              cwd: folder,
              firstMessage: 'Draw the design pages',
              aiTitle: 'Design pages',
            );
            world = await worldOn(homes);
          });

          test(
            'when you bring it in with no name you typed, '
            'then its chat holds no name of yours.',
            () async {
              final started = await world.agents.beginBringIn(
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: folder,
                  session: session,
                ),
              );

              expect(world.agents.chat(started.chatId)?.name, isNull);
            },
          );

          test(
            'when you bring it in named "Design", '
            'then its chat is named "Design", yours.',
            () async {
              final started = await world.agents.beginBringIn(
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: folder,
                  session: session,
                  name: 'Design',
                ),
              );

              expect(world.agents.chat(started.chatId)?.name, 'Design');
            },
          );
        },
      );

      group(
        'Given Codex\'s session the index names "Count fruit.txt lines", open in another process,',
        () {
          late ChatWorld world;
          late String session;
          late String folder;

          setUp(() async {
            final homes = await OutsideHomes.create();
            session = newSession();
            folder = await homes.folder('fruit');
            await homes.codexRollout(
              session,
              cwd: folder,
              firstMessage:
                  'Read fruit.txt and reply with how many lines it has.',
            );
            await homes.codexIndex([
              codexIndexLine('Count fruit.txt lines', thread: session),
            ]);
            await OutsideProcess.start(
              holding:
                  (homes.sessions.storeOf(AgentKind.codex)! as CodexSessions)
                      .lockOf(session),
            );
            world = await worldOn(homes);
          });

          test(
            'when you bring it in with no name you typed, '
            'then its row, waiting for that process to close it, is named "Count fruit.txt lines".',
            () async {
              final started = await world.agents.beginBringIn(
                LaunchRequest(
                  kind: AgentKind.codex,
                  cwd: folder,
                  session: session,
                ),
              );
              final chatId = started.chatId;
              await until(
                () =>
                    world.list.rowOf(chatId)?.comingIn == ComingIn.onceClosed &&
                    world.list.transcriptsRead(chatId),
              );

              expect(
                (
                  world.list.rowOf(chatId)?.comingIn,
                  world.list.rowOf(chatId)?.name,
                ),
                (ComingIn.onceClosed, 'Count fruit.txt lines'),
              );
            },
          );
        },
      );

      group(
        'Given Claude\'s session titled "Design pages" by its AI title, busy in a process of its own,',
        () {
          late ChatWorld world;
          late String session;
          late String folder;

          setUp(() async {
            final homes = await OutsideHomes.create();
            session = newSession();
            folder = await homes.folder('design');
            await homes.claudeSession(
              session,
              cwd: folder,
              firstMessage: 'Draw the design pages',
              aiTitle: 'Design pages',
            );
            final process = await OutsideProcess.start();
            await homes.record(
              process.pid,
              sessionId: session,
              procStart: process.procStart,
              status: 'busy',
            );
            world = await worldOn(homes);
          });

          test(
            'when you bring it in with no name you typed, '
            'then its row, waiting for its turn there to end, is named "Design pages".',
            () async {
              final started = await world.agents.beginBringIn(
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: folder,
                  session: session,
                ),
              );
              final chatId = started.chatId;
              await until(
                () =>
                    world.list.rowOf(chatId)?.comingIn == ComingIn.afterTurn &&
                    world.list.transcriptsRead(chatId),
              );

              expect(
                (
                  world.list.rowOf(chatId)?.comingIn,
                  world.list.rowOf(chatId)?.name,
                ),
                (ComingIn.afterTurn, 'Design pages'),
              );
            },
          );
        },
      );

      group(
        'Given Claude\'s session titled "Design pages" by its AI title, then 5 MiB of later output, running nowhere,',
        () {
          late ChatWorld world;
          late String session;
          late String folder;
          late String transcript;

          setUp(() async {
            final homes = await OutsideHomes.create();
            session = newSession();
            folder = await homes.folder('design');
            transcript = await homes.claudeSession(
              session,
              cwd: folder,
              firstMessage: 'Draw the design pages',
              aiTitle: 'Design pages',
            );
            await homes.claudeOutput(transcript, mebibytes: 5);
            await File(transcript).setLastModified(_written);
            world = await worldOn(homes);
          });

          test(
            'when you bring it in with no name you typed and it resumes, '
            'then its row is named "Design pages".',
            () async {
              final started = await world.agents.beginBringIn(
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: folder,
                  session: session,
                ),
              );
              final chatId = started.chatId;
              await until(() => world.agents.agentOf(chatId)?.live ?? false);
              await world.labelSession(
                world.agents.agentOf(chatId)!.id,
                sessionId: session,
                path: transcript,
                source: 'resume',
              );
              // Its row read the transcript it resumed.
              await until(
                () => world.list.rowOf(chatId)?.latestLineAt == _written,
              );

              expect(world.list.rowOf(chatId)?.name, 'Design pages');
            },
          );
        },
      );

      group(
        'Given a chat in the repository app, and Codex\'s session in app\'s worktree "fruit" that the index names "Count fruit.txt lines", running nowhere,',
        () {
          late ChatWorld world;
          late Teammate coordinator;
          late String session;
          late String worktree;

          setUp(() async {
            final homes = await OutsideHomes.create();
            session = newSession();
            final app = await gitRepository(name: 'app');
            worktree = await Worktrees(
              environment: scratchGit,
            ).add(app, 'fruit');
            await homes.codexRollout(
              session,
              cwd: worktree,
              firstMessage:
                  'Read fruit.txt and reply with how many lines it has.',
            );
            await homes.codexIndex([
              codexIndexLine('Count fruit.txt lines', thread: session),
            ]);
            world = await worldOn(homes);
            coordinator = await coordinatorIn(world, cwd: app);
          });

          test(
            'when you drop it onto that chat with no name you typed, '
            'then it comes in as that chat\'s member named after its title, with no name of yours.',
            () async {
              final started = await world.team.bringInDropped(
                LaunchRequest(
                  kind: AgentKind.codex,
                  cwd: worktree,
                  session: session,
                  coordinatorChatId: coordinator.chatId,
                ),
              );
              final member = world.agents.chat(started.chatId)!;

              expect(
                (member.coordinatorChatId, member.memberName, member.name),
                (coordinator.chatId, 'count-fruit-txt-lines', null),
              );
            },
          );
        },
      );

      group(
        'Given a chat in the repository app, and Claude\'s session in app\'s worktree "nav" titled "Design pages" then "Review the nav" by its AI titles, running nowhere,',
        () {
          late ChatWorld world;
          late Teammate coordinator;
          late String session;
          late String worktree;

          setUp(() async {
            final homes = await OutsideHomes.create();
            session = newSession();
            final app = await gitRepository(name: 'app');
            worktree = await Worktrees(environment: scratchGit).add(app, 'nav');
            final transcript = await homes.claudeSession(
              session,
              cwd: worktree,
              firstMessage: 'Draw the design pages',
              aiTitle: 'Design pages',
            );
            await homes.claudeRetitle(transcript, session, 'Review the nav');
            world = await worldOn(homes);
            coordinator = await coordinatorIn(world, cwd: app);
          });

          test(
            'when you drop it onto that chat with no name you typed, '
            'then it comes in as that chat\'s member named after its last title, review-the-nav.',
            () async {
              final started = await world.team.bringInDropped(
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: worktree,
                  session: session,
                  coordinatorChatId: coordinator.chatId,
                ),
              );
              final member = world.agents.chat(started.chatId)!;

              expect(
                (member.coordinatorChatId, member.memberName),
                (coordinator.chatId, 'review-the-nav'),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// When the transcripts the tests resume were last written, which a row
/// takes from the transcript it reads: a time no tail tells.
final _written = DateTime.utc(2030, 1, 2, 3, 4, 5);
