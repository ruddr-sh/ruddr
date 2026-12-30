import 'dart:async';
import 'dart:isolate';

import 'package:ruddr_server/src/chats/chat_warming.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/reads_aside.dart';
import 'package:ruddr_server/src/transcripts/chat_map.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show until;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/model_world.dart';

/// A stop ends the reads under way, and says so once, for them all (S968): the
/// chats they were for say nothing of it, however many they are. Every
/// transcript is made up.
void main() {
  withServerpod('A stop\'s ended reads', (sessionBuilder, endpoints) {
    /// A server started again on two chats whose maps are kept, which it
    /// reads back by [readAside], with their ids.
    Future<({ModelWorld world, List<int> ids})> startedAgain({
      required ReadAside readAside,
    }) async {
      final folder = (await scratchFolder()).path;
      final first = await ModelWorld.start(
        sessionBuilder,
        maps: MapKeeper(directory: folder),
      );
      final ids = await chatsOf(first, 2);
      for (final chatId in ids) {
        await first.chats.transcripts.map(chatId);
      }
      await first.close();
      final world = await ModelWorld.start(
        sessionBuilder,
        after: first,
        maps: MapKeeper(directory: folder, readAside: readAside),
      );
      await world.chats.list.summarized;
      return (world: world, ids: ids);
    }

    group('Given a server started again on two chats whose maps are kept,', () {
      late ReadsAside aside;
      late int underWay;
      late ModelWorld world;
      late List<int> ids;

      setUp(() async {
        aside = ReadsAside();
        underWay = 0;
        (:world, :ids) = await startedAgain(
          readAside: <R>(read) {
            underWay++;
            return aside.run(_heldOnceRead(read));
          },
        );
      });

      test(
        'when a device asks for both chats, and a stop ends its reads in the middle of both, '
        'then neither chat\'s log says that it could not be read.',
        () async {
          final device = world.watch();
          await until(
            () => underWay == ids.length,
            what: 'both chats\' maps to be read',
          );
          await aside.close();
          await device.until(
            (events) => ids.every(
              (chatId) => events.any(
                (event) =>
                    event.kind == ChatModelEventKind.gone &&
                    event.chatId == chatId,
              ),
            ),
            what: 'both chats\' reads to be refused',
          );

          expect(world.logLines, isEmpty);
        },
      );

      test(
        'when it reads both chats ahead of you, and a stop ends its reads in the middle of the first, '
        'then neither chat\'s log says that it could not be read.',
        () async {
          final said = <String>[];
          final ahead = ChatWarming(
            list: world.chats.list,
            transcripts: world.chats.transcripts,
            pace: () async {},
            log: said.add,
          );
          addTearDown(ahead.close);
          ahead.start();
          await until(
            () => underWay > 0,
            what: 'the first chat\'s map to be read',
          );
          await aside.close();
          await ahead.warmed;

          expect(said, [startsWith('kept the turns of ')]);
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// [read], made whole aside, and its answer never given: so a stop finds it
/// under way.
Future<R> Function() _heldOnceRead<R>(FutureOr<R> Function() read) =>
    () => Future.sync(read).then((_) => _never<R>());

/// What never comes: waiting for it keeps an isolate up.
Future<R> _never<R>() =>
    ReceivePort('never').first.then((answer) => answer as R);
