@Timeout(Duration(minutes: 10))
library;

import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/chats/row_reads.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import '../transcripts/support/counted_reads.dart';
import '../transcripts/support/held_reads.dart';
import '../transcripts/support/large_transcripts.dart';
import 'support/chat_world.dart';
import 'support/model_world.dart';

/// The start's reads of the chats' transcripts, in one order (S520;
/// chat.md, *The server keeps every chat's current turn in memory*: "A page
/// never waits on older ones, even after the app or the phone restarts"):
/// the most recently active chat's first, the chat a device shows first of
/// all (`chats.seen`), and the warming behind them. Each server starts on the fake core and
/// the database the one before it left, its rows served from what that one
/// kept, as `run` starts after an install; every transcript is made up.
void main() {
  withServerpod('The start\'s reads', (sessionBuilder, endpoints) {
    /// Each made-up transcript's folder, deleted as the test ends.
    Future<String> scratch() async {
      final folder = await Directory.systemTemp.createTemp('start-reads.');
      addTearDown(() => folder.delete(recursive: true));
      return folder.path;
    }

    /// A server's chats on [after]'s core, its rows' reads kept, its start's
    /// reads run [atOnce] at a time, each taken once [pace] says, and its
    /// warming waiting for [warmingPace] before each chat.
    Future<ChatWorld> start({
      ChatWorld? after,
      int? atOnce,
      Future<void> Function()? pace,
      Future<void> Function()? warmingPace,
    }) => ChatWorld.start(
      sessionBuilder,
      core: after?.core,
      terminals: after?.terminals,
      keepsReads: true,
      startReadsAtOnce: atOnce,
      startPace: pace,
      warmingPace: warmingPace,
    );

    /// [world]'s chats, one for each of [paths], each labelled with its
    /// transcript and its row read through it, in order.
    Future<List<int>> chatsOf(ChatWorld world, List<String> paths) async {
      final ids = <int>[];
      for (final (n, path) in paths.indexed) {
        final agent = await world.launch();
        await world.labelSession(agent.id, sessionId: 'start-$n', path: path);
        await world.readThrough(agent.chatId, path);
        ids.add(agent.chatId);
      }
      return ids;
    }

    /// The chats [world]'s live tails follow, in the order each began to,
    /// from now until the test ends.
    List<int> tailsFollowing(ChatWorld world) {
      final followed = <int>[];
      final moves = world.list.tailMoves.listen((chatId) {
        if (world.list.follows(chatId) && !followed.contains(chatId)) {
          followed.add(chatId);
        }
      });
      addTearDown(moves.cancel);
      return followed;
    }

    /// A server's chats' models (S154) on [after]'s core and data, its
    /// rows' reads kept, its start's reads run [atOnce] at a time, each
    /// taken once [pace] says.
    Future<ModelWorld> startModels({
      ModelWorld? after,
      int? atOnce,
      Future<void> Function()? pace,
    }) => ModelWorld.start(
      sessionBuilder,
      after: after,
      reads: DatabaseRowReads(<T>(action) => action(sessionBuilder.build())),
      startReadsAtOnce: atOnce,
      startPace: pace,
    );

    /// The services of [world] behind the endpoints, until the test ends.
    void serve(ModelWorld world) {
      RuddrServices.chatList = world.chats.list;
      RuddrServices.chatModels = world.models;
      addTearDown(() {
        RuddrServices.chatList = null;
        RuddrServices.chatModels = null;
      });
    }

    /// [count] made-up chats, each its transcript's, made on a server that
    /// then stops: the first made the least recently active, its
    /// transcript older than every chat's, with a turn of [calls] calls
    /// still running. The server stopped, for the next to start after.
    Future<({List<int> ids, ModelWorld stopped})> madeUp(
      int count, {
      required int calls,
    }) async {
      final folder = await scratch();
      final paths = [for (var n = 0; n < count; n++) '$folder/chat-$n.jsonl'];
      for (final path in paths) {
        await writeTurns(path, turns: 1);
      }
      await appendRunningTurn(
        paths.first,
        calls: calls,
        startedAt: DateTime.now().subtract(const Duration(days: 2)),
      );
      final first = await startModels();
      final ids = await chatsOf(first.chats, paths);
      // As hc tells of an agent at work: a turn is kept for the next server
      // only once hc has said a word of its agent.
      final agents = first.chats.agents;
      await first.chats.report(agents.agentOf(ids.first)!.id, 'working');
      await until(
        () => agents.recordOf(ids.first)!.liveTerminal!.inTurn,
        what: 'the turn that runs to be kept',
      );
      await first.close();
      return (ids: ids, stopped: first);
    }

    group(
      'Given 200 made-up chats, the least recently active one with a turn still running, '
      'and the server started again on them, its start\'s reads taken one at a time once the test lets them go, '
      'and the desktop following the chats\' models through the server\'s endpoint,',
      () {
        late List<int> ids;
        late ModelWorld world;
        late Completer<void> letGo;
        late ModelStream device;
        late List<int> followed;
        late TestSessionBuilder desktop;

        setUpAll(() async {
          desktop = asOwner(sessionBuilder, app: 1);
          final made = await madeUp(200, calls: 200);
          ids = made.ids;
          letGo = Completer<void>();
          world = await startModels(
            after: made.stopped,
            atOnce: 1,
            pace: () => letGo.future,
          );
          serve(world);
          followed = tailsFollowing(world.chats);
          await world.chats.list.ready;
          device = ModelStream(endpoints.chats.watchModels(desktop, null));
        });

        group(
          'when the desktop tells the server, through `chats.seen`, the least recently active chat shows, '
          'and the start\'s reads go on,',
          () {
            late int followedAsItCame;

            setUpAll(() async {
              await endpoints.chats.seen(desktop, ids.first, shows: true);
              letGo.complete();
              await device.until(
                (events) => events.any(
                  (event) =>
                      event.kind == ChatModelEventKind.model &&
                      event.chatId == ids.first,
                ),
                what: 'its model',
              );
              followedAsItCame = followed.length;
              await world.chats.list.summarized;
              await until(
                () => followed.length == ids.length,
                what: 'every tail to follow',
              );
            });

            test(
              'then its tail follows first, before every other chat\'s.',
              () {
                expect(followed.first, ids.first);
              },
            );

            test(
              'then its model comes on the desktop\'s stream before the start\'s other reads end.',
              () {
                expect(followedAsItCame, lessThan(ids.length));
              },
            );
          },
        );
      },
    );

    group(
      'Given 200 made-up chats, the least recently active one with a turn still running, '
      'and the server started again on them, its start\'s reads taken one at a time once the test lets them go,',
      () {
        late List<int> ids;
        late ModelWorld world;
        late Completer<void> letGo;

        setUpAll(() async {
          final made = await madeUp(200, calls: 200);
          ids = made.ids;
          letGo = Completer<void>();
          world = await startModels(
            after: made.stopped,
            atOnce: 1,
            pace: () => letGo.future,
          );
        });

        group('when no device tells the server a chat shows, '
            'and the start\'s reads go on,', () {
          late List<int> followed;
          late List<int> newestFirst;

          setUpAll(() async {
            followed = tailsFollowing(world.chats);
            await world.chats.list.ready;
            newestFirst = [
              for (final row in world.chats.list.rows)
                if (ids.contains(row.chatId)) row.chatId,
            ];
            letGo.complete();
            await world.chats.list.summarized;
            await until(
              () => followed.length == ids.length,
              what: 'every tail to follow',
            );
          });

          test(
            'then the tails follow one after another, that of the chat at work first, then the most recently active chat\'s (S840).',
            () {
              final atWork = ids.first;

              expect(followed, [
                atWork,
                ...newestFirst.where((chatId) => chatId != atWork),
              ]);
            },
          );
        });
      },
    );

    group(
      'Given three made-up chats, '
      'and the server started again on them, its start\'s reads taken one at a time once the test lets them go,',
      () {
        late List<int> ids;
        late ChatWorld world;
        late Completer<void> letGo;

        setUpAll(() async {
          final folder = await scratch();
          final paths = [for (var n = 0; n < 3; n++) '$folder/chat-$n.jsonl'];
          for (final path in paths) {
            await writeTurns(path, turns: 1);
          }
          final first = await start();
          ids = await chatsOf(first, paths);
          await first.close();
          letGo = Completer<void>();
          world = await start(
            after: first,
            atOnce: 1,
            pace: () => letGo.future,
          );
        });

        group(
          'when a device tells the server the least recently active chat shows, then that it stopped showing, '
          'and the start\'s reads go on,',
          () {
            late List<int> followed;
            late List<int> newestFirst;

            setUpAll(() async {
              followed = tailsFollowing(world);
              await world.list.ready;
              newestFirst = [
                for (final row in world.list.rows)
                  if (ids.contains(row.chatId)) row.chatId,
              ];
              await world.list.seen(ids.first, shows: true);
              await world.list.seen(ids.first, shows: false);
              letGo.complete();
              await world.list.summarized;
              await until(
                () => followed.length == ids.length,
                what: 'every tail to follow',
              );
            });

            test(
              'then the tails follow one after another, the most recently active chat\'s first.',
              () {
                expect(followed, newestFirst);
              },
            );
          },
        );
      },
    );

    group(
      'Given three made-up chats at rest, '
      'and the server started again on them, its start\'s reads taken one at a time once the test lets them go,',
      () {
        late List<int> ids;
        late ChatWorld world;
        late Completer<void> letGo;

        setUp(() async {
          final folder = await scratch();
          final paths = [for (var n = 0; n < 3; n++) '$folder/chat-$n.jsonl'];
          for (final path in paths) {
            await writeTurns(path, turns: 1);
          }
          final first = await start();
          ids = await chatsOf(first, paths);
          await first.close();
          letGo = Completer<void>();
          world = await start(
            after: first,
            atOnce: 1,
            pace: () => letGo.future,
          );
        });

        test(
          'when something waits for the least recently active one\'s first read, and the start\'s reads go on, '
          'then its tail follows first, and the others\' after it, the most recently active one\'s before the last (S984).',
          () async {
            final followed = tailsFollowing(world);
            await world.list.ready;
            final newestFirst = [
              for (final row in world.list.rows)
                if (ids.contains(row.chatId)) row.chatId,
            ];
            final waited = newestFirst.last;

            final read = world.list.readOnce(waited);
            letGo.complete();
            await read;
            await world.list.summarized;
            await until(
              () => followed.length == ids.length,
              what: 'every tail to follow',
            );

            expect(followed, [
              waited,
              ...newestFirst.where((chatId) => chatId != waited),
            ]);
          },
        );
      },
    );

    group(
      'Given two made-up chats at rest, '
      'and the server started again on them, its start\'s reads taken one at a time and the first of them held,',
      () {
        late ChatWorld world;
        late int other;

        setUp(() async {
          final folder = await scratch();
          final paths = [for (var n = 0; n < 2; n++) '$folder/chat-$n.jsonl'];
          for (final path in paths) {
            await writeTurns(path, turns: 1);
          }
          final first = await start();
          final ids = await chatsOf(first, paths);
          await first.close();
          other = ids.first;
          final reads = HeldReads(paths.last)..hold();
          addTearDown(reads.release);
          world = await reads.run(
            () => ChatWorld.start(
              sessionBuilder,
              core: first.core,
              terminals: first.terminals,
              startReadsAtOnce: 1,
            ),
          );
          await untilDone(reads.held, 'the first read held');
        });

        test(
          'when something waits for the other\'s first read, '
          'then it\'s read while the first is held (S984).',
          () async {
            final before = world.list.transcriptsRead(other);

            await untilDone(world.list.readOnce(other), 'its first read');
            final after = world.list.transcriptsRead(other);

            expect([before, after], [false, true]);
          },
        );
      },
    );

    group(
      'Given three made-up chats, and the server stopped before it read the least recently active one, which a device showed, '
      'and started again, its start\'s reads taken one at a time once the test lets them go,',
      () {
        late List<int> ids;
        late ChatWorld world;
        late Completer<void> letGo;

        setUpAll(() async {
          final folder = await scratch();
          final paths = [for (var n = 0; n < 3; n++) '$folder/chat-$n.jsonl'];
          for (final path in paths) {
            await writeTurns(path, turns: 1);
          }
          final first = await start();
          ids = await chatsOf(first, paths);
          await first.close();
          final never = Completer<void>();
          final cut = await start(
            after: first,
            atOnce: 1,
            pace: () => never.future,
          );
          await cut.list.ready;
          await cut.list.seen(ids.first, shows: true);
          await cut.close();
          never.complete();
          letGo = Completer<void>();
          world = await start(
            after: cut,
            atOnce: 1,
            pace: () => letGo.future,
          );
        });

        group(
          'when the device tells the new server the same chat shows, '
          'and the start\'s reads go on,',
          () {
            late List<int> followed;

            setUpAll(() async {
              followed = tailsFollowing(world);
              await world.list.ready;
              await world.list.seen(ids.first, shows: true);
              letGo.complete();
              await world.list.summarized;
              await until(
                () => followed.length == ids.length,
                what: 'every tail to follow',
              );
            });

            test(
              'then its tail follows first, before every other chat\'s (S840).',
              () {
                expect(followed.first, ids.first);
              },
            );
          },
        );
      },
    );

    group(
      'Given three made-up chats, and the server started again on them, its start\'s reads taken one at a time once the test lets them go,',
      () {
        late List<int> ids;
        late ModelWorld world;
        late Completer<void> letGo;
        late List<int> followed;
        late TestSessionBuilder phone;

        setUp(() async {
          phone = asOwner(sessionBuilder, app: 2);
          final made = await madeUp(3, calls: 1);
          ids = made.ids;
          letGo = Completer<void>();
          world = await startModels(
            after: made.stopped,
            atOnce: 1,
            pace: () => letGo.future,
          );
          serve(world);
          followed = tailsFollowing(world.chats);
        });

        tearDown(() {
          if (!letGo.isCompleted) letGo.complete();
        });

        /// The start's reads, let go, once every chat's tail follows.
        Future<void> readsGoOn() async {
          letGo.complete();
          await world.chats.list.summarized;
          await until(
            () => followed.length == ids.length,
            what: 'every tail to follow',
          );
        }

        test(
          'when the phone opens its stream of the chats\' models, naming the second most recently active as the one it opens on, and tells none seen, '
          'then that chat\'s tail follows first, and it stays unseen (S840).',
          () async {
            final opened = ids[1];

            ModelStream(
              endpoints.chats.watchModels(phone, null, shows: opened),
            );
            await world.chats.list.ready;
            await pumpEventQueue();
            await readsGoOn();

            expect(
              (followed.first, world.chats.agents.chat(opened)!.seenAt),
              (opened, null),
            );
          },
        );

        test(
          'when the phone asks for the second most recently active chat\'s model alone, as it opens before a stream brought it, and tells none seen, '
          'then that chat\'s tail follows first, and it stays unseen (S840).',
          () async {
            final opened = ids[1];

            await world.chats.list.ready;
            final model = endpoints.chat.model(
              phone,
              opened,
              messagesFirst: true,
            );
            await pumpEventQueue();
            await readsGoOn();
            await model;

            expect(
              (followed.first, world.chats.agents.chat(opened)!.seenAt),
              (opened, null),
            );
          },
        );

        test(
          'when the phone opens its stream naming the second most recently active chat, and drops it before the start\'s reads go on, '
          'then the chat at work follows first, as with none shown (S840).',
          () async {
            // The phone's, of the models themselves: its end is over once
            // it's cancelled.
            final stream = ModelStream(
              world.models.watch(app: 2, shows: ids[1]),
            );
            await stream.until(
              (events) => events.isNotEmpty,
              what: 'the stream began',
            );
            await stream.cancel();
            await readsGoOn();

            expect(followed.first, ids.first);
          },
        );
      },
    );

    group(
      'Given three made-up chats, and the server started again on them by an update that can still be taken back, its start\'s reads taken one at a time once the test lets them go,',
      () {
        late List<int> ids;
        late ChatWorld world;
        late Completer<void> update;
        late Completer<void> letGo;

        setUpAll(() async {
          final folder = await scratch();
          final paths = [for (var n = 0; n < 3; n++) '$folder/chat-$n.jsonl'];
          for (final path in paths) {
            await writeTurns(path, turns: 1);
          }
          final first = await start();
          ids = await chatsOf(first, paths);
          await first.close();
          letGo = Completer<void>();
          world = await start(
            after: first,
            atOnce: 1,
            pace: () => letGo.future,
          );
          update = Completer<void>();
          world.list.writesStay = () => update.future;
        });

        group(
          'when a device tells the server the least recently active chat shows, the reads go on, and the update is done after them,',
          () {
            late List<int> followed;
            late DateTime? seenBefore;
            late DateTime? seenAfter;

            setUpAll(() async {
              followed = tailsFollowing(world);
              await world.list.ready;
              final seen = world.list.seen(ids.first, shows: true);
              letGo.complete();
              await world.list.summarized;
              await until(
                () => followed.length == ids.length,
                what: 'every tail to follow',
              );
              seenBefore = world.agents.chat(ids.first)!.seenAt;
              update.complete();
              await seen;
              seenAfter = world.agents.chat(ids.first)!.seenAt;
            });

            test(
              'then that chat\'s tail follows first, before every other chat\'s (S840).',
              () {
                expect(followed.first, ids.first);
              },
            );

            test(
              'then the chat is marked seen once the update is done, and not before (S871).',
              () {
                expect([seenBefore, seenAfter], [null, isNotNull]);
              },
            );
          },
        );
      },
    );

    group(
      'Given three made-up chats, the least recently active one with a turn still running, '
      'and the server started again on them, its start\'s reads done, its warming held before its second chat,',
      () {
        late List<int> ids;
        late ChatWorld world;
        late Completer<void> warmingWaits;
        late Completer<void> warmingGoesOn;

        setUpAll(() async {
          final folder = await scratch();
          final paths = [for (var n = 0; n < 3; n++) '$folder/chat-$n.jsonl'];
          for (final path in paths) {
            await writeTurns(path, turns: 1);
          }
          await appendRunningTurn(
            paths.first,
            calls: 200,
            startedAt: DateTime.now().subtract(const Duration(days: 2)),
          );
          final first = await start();
          ids = await chatsOf(first, paths);
          await first.close();
          warmingWaits = Completer<void>();
          warmingGoesOn = Completer<void>();
          var paces = 0;
          world = await start(
            after: first,
            warmingPace: () async {
              if (++paces != 2) return;
              warmingWaits.complete();
              await untilDone(
                warmingGoesOn.future,
                'the test to let the warming go on',
              );
            },
          );
          await world.list.summarized;
          world.warming.start();
          await untilDone(warmingWaits.future, 'the warming to wait');
        });

        group(
          'when a device tells the server the least recently active chat shows, '
          'and the warming goes on,',
          () {
            final kept = <int>[];

            setUpAll(() async {
              final keeps = world.transcripts.turnKept.listen((told) {
                if (!kept.contains(told.chatId)) kept.add(told.chatId);
              });
              addTearDown(keeps.cancel);
              await world.list.seen(ids.first, shows: true);
              warmingGoesOn.complete();
              await until(
                () => kept.contains(ids[1]),
                what: 'the warming to keep its second chat\'s turn',
              );
            });

            test(
              'then the shown chat\'s turn is kept before the warming keeps its second chat\'s.',
              () {
                expect(
                  [
                    for (final chatId in kept)
                      if (chatId == ids.first || chatId == ids[1]) chatId,
                  ],
                  [ids.first, ids[1]],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a made-up chat with a turn still running, the server started again on it, '
      'and its tail following its transcript to its end, its turn and map kept,',
      () {
        late ChatWorld world;
        late int chatId;
        late String path;
        late int turnStart;

        setUpAll(() async {
          final folder = await scratch();
          path = '$folder/chat.jsonl';
          await writeTurns(path, turns: 2, endedAgo: const Duration(days: 3));
          turnStart = File(path).lengthSync();
          await appendRunningTurn(
            path,
            calls: 200,
            startedAt: DateTime.now().subtract(const Duration(days: 2)),
          );
          final first = await start();
          chatId = (await chatsOf(first, [path])).single;
          await first.close();
          world = await start(after: first);
          await until(() => world.list.follows(chatId), what: 'its tail');
          await world.list.readToEnd(chatId);
          await world.transcripts.keptWhole(chatId);
          await world.transcripts.map(chatId);
        });

        group('when a device opens it, and its stream\'s first event comes,', () {
          late List<({String path, int start, int end})> read;

          setUpAll(() async {
            final counted = CountedReads(only: (file) => file == path);
            final opened = Completer<void>();
            final device = counted.run(
              () => world.streams.watch(chatId).listen((_) {
                if (!opened.isCompleted) opened.complete();
              }),
            );
            addTearDown(device.cancel);
            await untilDone(opened.future, 'its stream\'s first event');
            read = [...counted.ranges];
          });

          test(
            'then nothing it reads reaches back to its running turn\'s first line, read once, by its one tail.',
            () {
              expect(
                read.where((range) => range.start <= turnStart),
                isEmpty,
              );
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
