import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/pause_chats.dart' show holdNoChat;
import '../chats/support/pause_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/outside_homes.dart';

/// Sessions that ran where they were load here four at a time, however many
/// you bring in at once (S944; agents.md, *Bring in*): the rest go on there
/// till their turn, the chat you open first among them, a restart of the
/// server included, whose agents go on loading in hc. The line's own cases are
/// load_line_test's.
void main() {
  withServerpod(
    'Sessions brought in at once',
    (builder, _) {
      var brought = 0;

      /// A session id of its own for each scenario: the database is shared.
      String newSession() =>
          '5e55e944-0000-4a1a-8a1b-${'${++brought}'.padLeft(12, '0')}';

      late OutsideHomes homes;
      late PauseWorld world;

      /// Brings in Claude sessions, each in a process of its own, in order:
      /// [idle] at rest there, then [working] in a turn there. Each one's
      /// session, chat and process, once four agents are up here, yet to load
      /// theirs, and the rest wait: for their turn to load, or for that
      /// turn's end (mechanics only).
      Future<List<_Brought>> bringsIn({
        required int idle,
        int working = 0,
      }) async {
        await holdNoChat(builder);
        homes = await OutsideHomes.create();
        world = await PauseWorld.start(
          builder,
          outside: homes.sessions,
          sessionPoll: const Duration(milliseconds: 20),
        );
        world.terminals
          ..outside = homes.sessions
          ..nextLoads = false
          ..onRun = (terminal) {
            world.terminals
              ..status(terminal, 'idle')
              ..nextLoads = false;
          };
        final chats = <_Brought>[];
        for (var i = 0; i < idle + working; i++) {
          final session = newSession();
          final folder = await homes.folder('line-$i');
          await homes.claudeSession(session, cwd: folder);
          final there = await homes.claudeRuns(session, working: i >= idle);
          final start = await world.agents.beginBringIn(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: session,
            ),
          );
          chats.add((session: session, chatId: start.chatId, there: there));
        }
        await until(
          () =>
              chats
                  .take(4)
                  .every((chat) => world.agents.agentOf(chat.chatId) != null) &&
              chats.indexed
                  .skip(4)
                  .every(
                    (chat) =>
                        world.list.rowOf(chat.$2.chatId)?.comingIn ==
                        (chat.$1 < idle
                            ? ComingIn.loading
                            : ComingIn.afterTurn),
                  ),
          what: 'four agents up, the rest waiting',
        );
        return chats;
      }

      /// Starts the server again on the hc the one before left, that one
      /// closed (mechanics only).
      Future<void> startsAgain() async {
        world = await PauseWorld.start(
          builder,
          core: world.core,
          terminals: world.terminals,
          outside: homes.sessions,
          sessionPoll: const Duration(milliseconds: 20),
        );
        await world.agents.ready;
      }

      group(
        'Given five Claude sessions that ran where they were, brought in, none loaded yet,',
        () {
          late List<_Brought> chats;

          setUp(() async => chats = await bringsIn(idle: 5));

          test(
            'when none loads, '
            'then the fifth has no agent here, its process there running on, its row saying it\'s brought in.',
            () {
              expect(
                (
                  world.runsOf(chats[4].chatId).length,
                  chats[4].there.running,
                  world.list.rowOf(chats[4].chatId)?.comingIn,
                ),
                (0, true, ComingIn.loading),
              );
            },
          );

          test('when the second loads its session, '
              'then the fifth comes in, its process there ended.', () async {
            world.terminals.loadLate(world.agents.agentOf(chats[1].chatId)!.id);
            await until(
              () => world.runsOf(chats[4].chatId).isNotEmpty,
              what: 'the fifth\'s agent',
            );

            expect(chats[4].there.running, isFalse);
          });

          test('when the second\'s agent ends as it loads, '
              'then the fifth comes in.', () async {
            world.terminals.exit(world.agents.agentOf(chats[1].chatId)!.id);
            await until(
              () => world.runsOf(chats[4].chatId).isNotEmpty,
              what: 'the fifth\'s agent',
            );

            expect(world.runsOf(chats[4].chatId), hasLength(1));
          });

          test(
            'when you pull Pause all, and the four agents are stopped, '
            'then the fifth is paused, its process there running on.',
            () async {
              await world.pauses.pauseAll();
              await until(
                () => chats.every(
                  (chat) =>
                      world.list.rowOf(chat.chatId)?.pausedAt != null &&
                      !(world.agents.agentOf(chat.chatId)?.live ?? false),
                ),
                what: 'each paused, its agent stopped',
              );

              expect(
                (
                  world.list.rowOf(chats[4].chatId)?.pausedAt != null,
                  chats[4].there.running,
                  world.runsOf(chats[4].chatId).length,
                ),
                (true, true, 0),
              );
            },
          );

          test(
            'when you pull Pause all, then Resume all, '
            'then the fifth comes in, launched once, its process there ended.',
            () async {
              await world.pauses.pauseAll();
              await until(
                () => world.list.rowOf(chats[4].chatId)?.inPauseAll ?? false,
                what: 'the fifth held',
              );
              await world.pauses.resumeAll();
              await until(
                () => world.agents.rowOf(chats[4].chatId)?.hcAddress != null,
                what: 'the fifth\'s terminal',
              );

              expect(
                (world.runsOf(chats[4].chatId).length, chats[4].there.running),
                (1, false),
              );
            },
          );
        },
      );

      group(
        'Given six Claude sessions that ran where they were, brought in, none loaded yet,',
        () {
          late List<_Brought> chats;

          setUp(() async => chats = await bringsIn(idle: 6));

          test('when the first loads its session, '
              'then the fifth comes in, and the sixth waits.', () async {
            world.terminals.loadLate(world.agents.agentOf(chats[0].chatId)!.id);
            await until(
              () => world.runsOf(chats[4].chatId).isNotEmpty,
              what: 'the fifth\'s agent',
            );

            expect(
              (world.runsOf(chats[5].chatId).length, chats[5].there.running),
              (0, true),
            );
          });

          test('when you open the sixth and the first loads its session, '
              'then the sixth comes in, and the fifth waits.', () async {
            await world.list.seen(chats[5].chatId, shows: true);
            world.terminals.loadLate(world.agents.agentOf(chats[0].chatId)!.id);
            await until(
              () => world.runsOf(chats[5].chatId).isNotEmpty,
              what: 'the sixth\'s agent',
            );

            expect(
              (world.runsOf(chats[4].chatId).length, chats[4].there.running),
              (0, true),
            );
          });
        },
      );

      group(
        'Given four Claude sessions brought in, their agents yet to load them, and two more at work where they run, waiting for their turns there, whose turns end while the server is stopped,',
        () {
          late List<_Brought> chats;

          setUp(() async {
            chats = await bringsIn(idle: 4, working: 2);
            await world.close();
            for (final (:session, chatId: _, :there) in chats.skip(4)) {
              await homes.claudeRests(session, there);
            }
          });

          /// Waits until chat [chatId], one of the two, waits for its turn to
          /// load (mechanics only).
          Future<void> waitsInLine(int chatId) => until(
            () => world.list.rowOf(chatId)?.comingIn == ComingIn.loading,
            what: 'chat $chatId waiting for its turn to load',
          );

          test(
            'when the server starts again, '
            'then both wait for their turn to load, their processes running on.',
            () async {
              await startsAgain();
              await waitsInLine(chats[4].chatId);
              await waitsInLine(chats[5].chatId);

              expect(
                [
                  for (final (session: _, :chatId, :there) in chats.skip(4))
                    (world.runsOf(chatId).length, there.running),
                ],
                [(0, true), (0, true)],
              );
            },
          );

          test(
            'when the server starts again and the second loads its session, '
            'then the fifth comes in, and the sixth waits.',
            () async {
              await startsAgain();
              await waitsInLine(chats[4].chatId);
              await waitsInLine(chats[5].chatId);
              world.terminals.loadLate(
                world.agents.agentOf(chats[1].chatId)!.id,
              );
              await until(
                () => world.runsOf(chats[4].chatId).isNotEmpty,
                what: 'the fifth\'s agent',
              );

              expect(
                (world.runsOf(chats[5].chatId).length, chats[5].there.running),
                (0, true),
              );
            },
          );

          test(
            'when the server starts again and the second\'s agent ends as it loads, '
            'then the fifth comes in, and the sixth waits.',
            () async {
              await startsAgain();
              await waitsInLine(chats[4].chatId);
              await waitsInLine(chats[5].chatId);
              world.terminals.exit(
                world.agents.agentOf(chats[1].chatId)!.id,
              );
              await until(
                () => world.runsOf(chats[4].chatId).isNotEmpty,
                what: 'the fifth\'s agent',
              );

              expect(
                (world.runsOf(chats[5].chatId).length, chats[5].there.running),
                (0, true),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// A Claude session brought in: its id, its chat and the process it ran in.
typedef _Brought = ({String session, int chatId, OutsideProcess there});
