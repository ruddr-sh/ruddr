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
            'then the tails follow one after another, the most recently active chat\'s first.',
            () {
              expect(followed, newestFirst);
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
