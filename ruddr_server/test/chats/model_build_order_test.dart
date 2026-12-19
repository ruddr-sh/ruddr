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
import '../transcripts/support/large_transcripts.dart';
import 'support/model_world.dart';

/// Each device's stream builds its chats' models in the start's order
/// (S520; StartReads.alike), at a launch or a reconnect as right after a
/// start: the chat a device shows first, then the rest, the most recently
/// active first, a few at a time; a chat shown as it builds goes before
/// every build not begun. Every transcript is made up.
void main() {
  withServerpod('A stream\'s builds', (sessionBuilder, endpoints) {
    /// The services of [world] behind the endpoints, until the test ends.
    void serve(ModelWorld world) {
      RuddrServices.chatList = world.chats.list;
      RuddrServices.chatModels = world.models;
      addTearDown(() {
        RuddrServices.chatList = null;
        RuddrServices.chatModels = null;
      });
    }

    /// [world]'s chats, one for each of [count] made-up transcripts, the
    /// first made the least recently active: each labelled with its
    /// transcript, its row read through it, in order.
    Future<List<int>> chatsOf(ModelWorld world, int count) async {
      final folder = await Directory.systemTemp.createTemp('build-order.');
      addTearDown(() => folder.delete(recursive: true));
      final ids = <int>[];
      for (var n = 0; n < count; n++) {
        final path = '${folder.path}/chat-$n.jsonl';
        await writeTurns(
          path,
          turns: 1,
          endedAgo: Duration(minutes: count - n),
        );
        final agent = await world.chats.launch();
        await world.chats.labelSession(
          agent.id,
          sessionId: 'order-$n',
          path: path,
        );
        await world.chats.readThrough(agent.chatId, path);
        ids.add(agent.chatId);
      }
      return ids;
    }

    /// Brief and Triage, made-up chats, Triage the most recently active, on
    /// a server started again on them that builds [buildsAtOnce] models at a
    /// time, Brief's tail held opening till [briefTailOpens] completes, and
    /// Triage's following; their ids, Brief's first.
    Future<List<int>> restartedHoldingBrief({
      required int buildsAtOnce,
      required Completer<void> briefTailOpens,
    }) async {
      final reads = DatabaseRowReads(
        <T>(action) => action(sessionBuilder.build()),
      );
      final first = await ModelWorld.start(sessionBuilder, reads: reads);
      final ids = await chatsOf(first, 2);
      final [brief, triage] = ids;
      await first.close();
      final briefTailWaits = Completer<void>();
      addTearDown(() {
        if (!briefTailOpens.isCompleted) briefTailOpens.complete();
      });
      final world = await ModelWorld.start(
        sessionBuilder,
        after: first,
        reads: reads,
        buildsAtOnce: buildsAtOnce,
        tailPace: (chatId) {
          if (chatId != brief) return null;
          if (!briefTailWaits.isCompleted) briefTailWaits.complete();
          return briefTailOpens.future;
        },
      );
      serve(world);
      await untilDone(briefTailWaits.future, 'Brief\'s tail to wait');
      await until(
        () => world.chats.list.follows(triage),
        what: 'Triage\'s tail to follow',
      );
      return ids;
    }

    /// Whether [stream] listed its chats.
    bool listed(List<ChatModelEvent> events) =>
        events.any((event) => event.kind == ChatModelEventKind.listed);

    /// The chats among [ids] whose models [stream] told, in the order it
    /// told them: a chat an earlier group made is listed too.
    List<int> toldOf(ModelStream stream, List<int> ids) => [
      for (final event in stream.events)
        if (event.kind == ChatModelEventKind.model &&
            ids.contains(event.chatId))
          event.chatId!,
    ];

    group(
      'Given 41 made-up chats, the least recently active one shown on a device,',
      () {
        late List<int> ids;
        late ModelWorld world;

        setUpAll(() async {
          world = await ModelWorld.start(sessionBuilder);
          ids = await chatsOf(world, 41);
          await world.chats.list.seen(ids.first, shows: true);
        });

        group('when a device opens its stream of the chats\' models,', () {
          late List<int> told;

          setUpAll(() async {
            final device = ModelStream(world.models.watch());
            await device.until(
              (_) => toldOf(device, ids).length == ids.length,
              what: 'every chat\'s model',
            );
            told = toldOf(device, ids);
          });

          test(
            'then the least recently active chat\'s model is told first.',
            () {
              expect(told.first, ids.first);
            },
          );
        });
      },
    );

    group(
      'Given 41 made-up chats, none shown, '
      'and a device\'s stream of their models built one at a time, held once its first is taken,',
      () {
        late List<int> ids;
        late ModelWorld world;
        late ModelStream device;
        late Completer<void> held;
        late Completer<void> goesOn;

        setUpAll(() async {
          held = Completer<void>();
          goesOn = Completer<void>();
          var paces = 0;
          world = await ModelWorld.start(
            sessionBuilder,
            buildsAtOnce: 1,
            buildPace: () async {
              if (++paces != 2) return;
              held.complete();
              await untilDone(goesOn.future, 'the test to let it go on');
            },
          );
          ids = await chatsOf(world, 41);
          device = ModelStream(world.models.watch());
          await untilDone(held.future, 'the stream\'s second build');
        });

        group('when the device shows the least recently active chat, '
            'and the builds go on,', () {
          late List<int> told;

          setUpAll(() async {
            await world.chats.list.seen(ids.first, shows: true);
            goesOn.complete();
            await device.until(
              (_) => toldOf(device, ids).length == ids.length,
              what: 'every chat\'s model',
            );
            told = toldOf(device, ids);
          });

          test(
            'then its model is told second, right after the most recently active chat\'s, built before it showed.',
            () {
              expect(told.take(2), [ids.last, ids.first]);
            },
          );
        });
      },
    );

    group(
      'Given Brief and Triage, made-up chats, Triage the most recently active, '
      'and the desktop showing Brief and the phone Triage, each through `chats.seen`, their models built one at a time,',
      () {
        late List<int> ids;
        late TestSessionBuilder desktop;
        late TestSessionBuilder phone;

        setUpAll(() async {
          desktop = asOwner(sessionBuilder, app: 1);
          phone = asOwner(sessionBuilder, app: 2);
          final world = await ModelWorld.start(sessionBuilder, buildsAtOnce: 1);
          serve(world);
          ids = await chatsOf(world, 2);
          final [brief, triage] = ids;
          await endpoints.chats.seen(desktop, brief, shows: true);
          await endpoints.chats.seen(phone, triage, shows: true);
        });

        group('when each opens its stream of the chats\' models,', () {
          late List<List<int>> told;

          setUpAll(() async {
            final streams = [
              ModelStream(endpoints.chats.watchModels(desktop, null)),
              ModelStream(endpoints.chats.watchModels(phone, null)),
            ];
            for (final stream in streams) {
              await stream.until(
                (_) => toldOf(stream, ids).length == ids.length,
                what: 'both chats\' models',
              );
            }
            told = [for (final stream in streams) toldOf(stream, ids)];
          });

          test(
            'then each stream tells its own device\'s shown chat first: Brief on the desktop, Triage on the phone.',
            () {
              final [brief, triage] = ids;
              expect(told, [
                [brief, triage],
                [triage, brief],
              ]);
            },
          );
        });
      },
    );

    group(
      'Given Brief and Triage, made-up chats, Triage the most recently active, '
      'and the server started again on them, its models built one at a time, Brief\'s tail held opening while Triage\'s follows, '
      'and the desktop showing Brief through `chats.seen`,',
      () {
        late List<int> ids;
        late Completer<void> briefTailOpens;
        late TestSessionBuilder desktop;

        setUpAll(() async {
          desktop = asOwner(sessionBuilder, app: 1);
          briefTailOpens = Completer<void>();
          ids = await restartedHoldingBrief(
            buildsAtOnce: 1,
            briefTailOpens: briefTailOpens,
          );
          final [brief, _] = ids;
          await endpoints.chats.seen(desktop, brief, shows: true);
        });

        group('when the desktop opens its stream of the chats\' models, '
            'and Brief\'s tail opens once the stream lists them,', () {
          late List<int> told;

          setUpAll(() async {
            final stream = ModelStream(
              endpoints.chats.watchModels(desktop, null),
            );
            await stream.until(listed, what: 'the chats listed');
            briefTailOpens.complete();
            await stream.until(
              (_) => toldOf(stream, ids).length == ids.length,
              what: 'both chats\' models',
            );
            told = toldOf(stream, ids);
          });

          test(
            'then Brief\'s model is told first, Triage\'s waiting for Brief\'s tail.',
            () {
              expect(told, ids);
            },
          );
        });
      },
    );

    group(
      'Given Brief and Triage, made-up chats, Triage the most recently active, '
      'and the server started again on them, its models built one at a time, Brief\'s tail held opening while Triage\'s follows, '
      'and the desktop showing Brief through `chats.seen`, its stream of the chats\' models open, its builds asked,',
      () {
        late List<int> ids;
        late Completer<void> briefTailOpens;
        late TestSessionBuilder desktop;
        late ModelStream stream;

        setUpAll(() async {
          desktop = asOwner(sessionBuilder, app: 1);
          briefTailOpens = Completer<void>();
          ids = await restartedHoldingBrief(
            buildsAtOnce: 1,
            briefTailOpens: briefTailOpens,
          );
          final [brief, _] = ids;
          await endpoints.chats.seen(desktop, brief, shows: true);
          stream = ModelStream(endpoints.chats.watchModels(desktop, null));
          await stream.until(listed, what: 'the chats listed');
          await pumpEventQueue();
        });

        group(
          'when the desktop shows Triage in Brief\'s place, through `chats.seen`, '
          'and Brief\'s tail opens then,',
          () {
            late List<int> told;

            setUpAll(() async {
              final [brief, triage] = ids;
              await endpoints.chats.seen(desktop, brief, shows: false);
              await endpoints.chats.seen(desktop, triage, shows: true);
              briefTailOpens.complete();
              await stream.until(
                (_) => toldOf(stream, ids).length == ids.length,
                what: 'both chats\' models',
              );
              told = toldOf(stream, ids);
            });

            test('then Triage\'s model is told first.', () {
              final [brief, triage] = ids;
              expect(told, [triage, brief]);
            });
          },
        );
      },
    );

    group(
      'Given Brief and Triage, made-up chats, Triage the most recently active, their models built one at a time, '
      'and the phone\'s stream of the chats\' models open, the phone showing Brief through `chats.seen`,',
      () {
        late List<int> ids;
        late TestSessionBuilder phone;
        late ModelStream old;

        setUpAll(() async {
          phone = asOwner(sessionBuilder, app: 2);
          final world = await ModelWorld.start(sessionBuilder, buildsAtOnce: 1);
          serve(world);
          ids = await chatsOf(world, 2);
          final [brief, _] = ids;
          old = ModelStream(endpoints.chats.watchModels(phone, null));
          await old.modelOf(brief);
          await endpoints.chats.seen(phone, brief, shows: true);
        });

        group(
          'when the phone opens another stream, Brief left meanwhile, its connection back before the server saw the old one drop, '
          'and the old stream ends then,',
          () {
            late List<int> told;

            setUpAll(() async {
              final again = ModelStream(
                endpoints.chats.watchModels(phone, null),
              );
              await again.until(listed, what: 'the chats listed again');
              await old.cancel();
              await again.until(
                (_) => toldOf(again, ids).length == ids.length,
                what: 'both chats\' models',
              );
              told = toldOf(again, ids);
            });

            test(
              'then the new stream tells Triage\'s model first: the phone shows none till it tells again.',
              () {
                final [brief, triage] = ids;
                expect(told, [triage, brief]);
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
