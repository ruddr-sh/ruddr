@Timeout(Duration(minutes: 10))
library;

import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/chats/row_reads.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import '../transcripts/support/fixtures.dart' show appendLines, scratchFolder;
import 'support/compaction_world.dart' show claudeReply;
import 'support/model_world.dart';

/// Each device's stream builds its chats' models in the start's order
/// (S520; StartReads.alike), at a launch or a reconnect as right after a
/// start: the chat a device shows first, then the rest, the most recently
/// active first, a few at a time; a chat shown as it builds goes before
/// every build not begun. Each chat's map, which only its scrollbar draws,
/// goes once every chat's model did (S617). Every transcript is made up.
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

    /// Brief and Triage, made-up chats, Triage the most recently active, on
    /// a server started again on them that builds [buildsAtOnce] models at a
    /// time, Brief's tail held opening till [briefTailOpens] completes, and
    /// Triage's following; with their ids, Brief's first.
    Future<({ModelWorld world, List<int> ids})> restartedHoldingBrief({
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
      return (world: world, ids: ids);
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

    /// The chats whose maps [stream] told on their own, in the order it
    /// told them, from its [from]th event on.
    List<int> mapsOf(ModelStream stream, {int from = 0}) => [
      for (final event in stream.events.skip(from))
        if (event.kind == ChatModelEventKind.map) event.chatId!,
    ];

    /// The chats whose models [stream] told, in the order it told them, each
    /// with how many stretches of its map its model held.
    List<(int, int)> modelsOf(ModelStream stream) => [
      for (final event in stream.events)
        if (event.model case final model?)
          (model.chatId, model.map.stretches.length),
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
          (world: _, :ids) = await restartedHoldingBrief(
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
          (world: _, :ids) = await restartedHoldingBrief(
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

    group(
      'Given Harbor, a coordinator\'s chat, with its member Tide, and Atlas, a newer chat of no team, '
      'and the server started again on them, its reads and its models\' builds one at a time, Atlas\'s tail held as it opens,',
      () {
        late ModelWorld world;
        late int harbor;
        late int tide;
        late int atlas;
        late Completer<void> atlasOpens;
        late TestSessionBuilder phone;

        setUpAll(() async {
          phone = asOwner(sessionBuilder, app: 2);
          final reads = DatabaseRowReads(
            <T>(action) => action(sessionBuilder.build()),
          );
          final first = await ModelWorld.start(sessionBuilder, reads: reads);
          List<String> said(String id, String words, {required int hour}) => [
            claudeReply(
              id,
              words,
              DateTime.utc(2026, 12, 17, hour),
              tokens: 1000,
            ),
          ];
          final lead = await first.chatWith(
            'harbor',
            said('h1', 'The pier is drawn.', hour: 9),
            last: 'The pier is drawn.',
          );
          final member = await first.world.memberIn(
            lead,
            (await scratchFolder()).path,
            name: 'Tide',
          );
          await first.world.recordFor(
            member,
            said('t1', 'The tables are in.', hour: 10),
            session: 'tide-session',
          );
          await until(
            () =>
                first.chats.list.rowOf(member.chatId)?.latestMessage ==
                'The tables are in.',
            what: 'Tide\'s row to read its line',
          );
          final other = await first.chatWith(
            'atlas',
            said('a1', 'The map is up.', hour: 11),
            last: 'The map is up.',
          );
          (harbor, tide, atlas) = (lead.chatId, member.chatId, other.chatId);
          await first.close();

          atlasOpens = Completer<void>();
          addTearDown(() {
            if (!atlasOpens.isCompleted) atlasOpens.complete();
          });
          final atlasWaits = Completer<void>();
          world = await ModelWorld.start(
            sessionBuilder,
            after: first,
            reads: reads,
            startReadsAtOnce: 1,
            buildsAtOnce: 1,
            tailPace: (chatId) {
              if (chatId != atlas) return null;
              if (!atlasWaits.isCompleted) atlasWaits.complete();
              return atlasOpens.future;
            },
          );
          serve(world);
          await untilDone(atlasWaits.future, 'Atlas\'s tail to wait');
        });

        group(
          'when the phone opens its stream of the chats\' models on Harbor, Atlas\'s tail held still,',
          () {
            late List<int> told;
            late List<String?> tideSaid;

            setUpAll(() async {
              final stream = ModelStream(
                endpoints.chats.watchModels(phone, null, shows: harbor),
              );
              await stream.until(
                (_) => toldOf(stream, [harbor, tide]).length == 2,
                what: 'Harbor\'s and Tide\'s models',
              );
              told = toldOf(stream, [harbor, tide, atlas]);
              // As its messages came: its map comes once every model did.
              tideSaid = [
                for (final item in (await stream.modelSentOf(tide)).turn.items)
                  item.text,
              ];
            });

            test(
              'then Harbor\'s model comes, and its member Tide\'s next, waiting for nothing of Atlas\'s (S840).',
              () {
                expect(told, [harbor, tide]);
              },
            );

            test('then Tide\'s holds its line (S840).', () {
              expect(tideSaid, ['The tables are in.']);
            });
          },
        );
      },
    );

    group('Given Atlas, Harbor and Tide, made-up chats,', () {
      late ModelWorld world;
      late List<int> ids;

      setUpAll(() async {
        world = await ModelWorld.start(sessionBuilder);
        ids = await chatsOf(world, 3);
      });

      group(
        'when a device opens its stream of the chats\' models, '
        'and drops it once it told each chat whole, and opens it again,',
        () {
          late ModelStream first;
          late ModelStream again;
          late List<ChatModel> held;
          late List<ChatModel> kept;

          setUpAll(() async {
            first = world.watch();
            for (final id in ids) {
              await first.modelOf(id);
            }
            await first.cancel();
            again = world.watch();
            held = [for (final id in ids) await again.modelOf(id)];
            kept = [for (final id in ids) await world.models.model(id)];
          });

          test(
            'then each stream told every model before any map, none holding a stretch of its own.',
            () {
              expect(
                [
                  for (final stream in [first, again])
                    [
                      stream.events.lastIndexWhere(
                            (event) => event.model != null,
                          ) <
                          stream.events.indexWhere(
                            (event) => event.kind == ChatModelEventKind.map,
                          ),
                      {
                        for (final (_, stretches) in modelsOf(stream))
                          stretches,
                      },
                    ],
                ],
                [
                  [
                    true,
                    {0},
                  ],
                  [
                    true,
                    {0},
                  ],
                ],
              );
            },
          );

          test('then each stream told the maps in the models\' order.', () {
            expect(
              [mapsOf(first), mapsOf(again)],
              [
                [for (final (id, _) in modelsOf(first)) id],
                [for (final (id, _) in modelsOf(again)) id],
              ],
            );
          });

          test('then the device holds each chat\'s map whole.', () {
            expect(
              [for (final model in held) model.map.toJson()],
              [for (final model in kept) model.map.toJson()],
            );
          });
        },
      );
    });

    group(
      'Given Brief and Triage, made-up chats, Triage the most recently active, '
      'and Brief\'s recorded lines unreadable since both rows were read,',
      () {
        late ModelWorld world;
        late int brief;
        late int triage;

        setUpAll(() async {
          final unreadable = <int>{};
          world = await ModelWorld.start(
            sessionBuilder,
            recordedLinesWait: (chatId) async {
              if (unreadable.contains(chatId)) throw StateError('unreadable');
            },
          );
          [brief, triage] = await chatsOf(world, 2);
          unreadable.add(brief);
        });

        group('when a device opens its stream of the chats\' models,', () {
          late ModelStream stream;
          late ChatModel held;
          late ChatModel kept;

          setUpAll(() async {
            stream = world.watch();
            held = await stream.modelOf(triage);
            kept = await world.models.model(triage);
          });

          test('then Brief goes from the stream, no model of it told.', () {
            expect(
              [
                for (final event in stream.events)
                  if (event.chatId == brief) event.kind,
              ],
              [ChatModelEventKind.gone],
            );
          });

          test('then Triage\'s map goes, waiting for Brief no more.', () {
            expect(
              [
                [
                  for (final id in mapsOf(stream))
                    if (id == brief || id == triage) id,
                ],
                held.map.toJson(),
              ],
              [
                [triage],
                kept.map.toJson(),
              ],
            );
          });
        });
      },
    );

    group(
      'Given Brief and Triage, made-up chats, Triage the most recently active, '
      'and the server started again on them, both at rest, Brief\'s tail held opening while Triage\'s follows, '
      'and a device\'s stream that told Triage\'s model and waits for Brief\'s,',
      () {
        late ModelWorld world;
        late int brief;
        late int triage;
        late Completer<void> briefTailOpens;
        late ModelStream stream;

        setUp(() async {
          briefTailOpens = Completer<void>();
          final started = await restartedHoldingBrief(
            buildsAtOnce: 2,
            briefTailOpens: briefTailOpens,
          );
          world = started.world;
          [brief, triage] = started.ids;
          for (final id in started.ids) {
            m.AgentRecord record() => world.chats.agents.recordOf(id)!;
            world.chats.terminals.status(
              record().liveTerminal!.address,
              'idle',
            );
            await until(
              () => record().liveTerminal?.status == AgentState.idle,
              what: 'chat $id at rest',
            );
          }
          stream = world.watch();
          await stream.modelSentOf(triage);
        });

        group('when Triage\'s agent writes a reply, '
            'and Brief\'s tail opens once the reply is told,', () {
          late int replyAt;
          late int briefAt;
          late ChatMap held;
          late ChatMap kept;

          setUp(() async {
            final path = (await world.chats.transcripts.transcriptsOf(
              triage,
            )).last.path;
            await appendLines(path, [
              claudeReply(
                'reply-1',
                'Triaged.',
                DateTime.now().toUtc(),
                tokens: 1000,
              ),
            ]);
            int toldAt(bool Function(ChatModelEvent event) told) =>
                stream.events.indexWhere(told);
            bool isReply(ChatModelEvent event) =>
                event.items?.any((item) => item.text == 'Triaged.') ?? false;
            await stream.until(
              (_) => toldAt(isReply) >= 0,
              what: "Triage's reply on the stream",
            );
            // Its map with the reply is read, behind the one it moved.
            kept = (await world.models.model(triage)).map;
            await pumpEventQueue();
            briefTailOpens.complete();
            held = (await stream.modelOf(triage)).map;
            await stream.modelOf(brief);
            replyAt = toldAt(isReply);
            briefAt = toldAt((event) => event.model?.chatId == brief);
          });

          test('then the reply went before Brief\'s model.', () {
            expect(replyAt, lessThan(briefAt));
          });

          test(
            'then Triage\'s map went after it, once, the reply counted.',
            () {
              expect(
                [
                  mapsOf(
                    stream,
                    from: briefAt,
                  ).where((id) => id == triage).length,
                  mapsOf(stream).where((id) => id == triage).length,
                  held.toJson(),
                ],
                [1, 1, kept.toJson()],
              );
            },
          );
        });

        group('when Triage is archived, '
            'and Brief\'s tail opens once Triage went,', () {
          late List<int> maps;

          setUp(() async {
            await world.chats.agents.ask(triage, const m.Archive());
            await stream.until(
              (events) => events.any(
                (event) =>
                    event.kind == ChatModelEventKind.gone &&
                    event.chatId == triage,
              ),
              what: 'Triage gone from the stream',
            );
            briefTailOpens.complete();
            await stream.modelOf(brief);
            maps = mapsOf(stream);
          });

          test('then Brief\'s map goes, and none of Triage\'s.', () {
            expect(
              maps,
              allOf(contains(brief), isNot(contains(triage))),
            );
          });
        });

        group('when Brief is archived before its model went,', () {
          late ChatModel held;
          late ChatModel kept;

          setUp(() async {
            await world.chats.agents.ask(brief, const m.Archive());
            held = await stream.modelOf(triage);
            kept = await world.models.model(triage);
          });

          test('then Triage\'s map goes, waiting for Brief no more.', () {
            expect(
              [
                toldOf(stream, [brief]),
                held.map.toJson(),
              ],
              [<int>[], kept.map.toJson()],
            );
          });
        });
      },
    );

    group(
      'Given six made-up chats, none shown, '
      'and a device\'s stream of their models, the four most recently active ones\' builds running, each held as it reads,',
      () {
        late List<int> ids;
        late ModelWorld world;
        late ModelStream device;
        late Completer<void> longReadsEnd;

        setUpAll(() async {
          final long = <int>{};
          final reading = <int>{};
          longReadsEnd = Completer<void>();
          world = await ModelWorld.start(
            sessionBuilder,
            recordedLinesWait: (chatId) async {
              if (!long.contains(chatId)) return;
              reading.add(chatId);
              await untilDone(longReadsEnd.future, 'the long reads to end');
            },
          );
          ids = await chatsOf(world, 6);
          long.addAll(ids.skip(2));
          device = ModelStream(world.models.watch());
          await until(
            () => reading.length == long.length,
            what: 'the four builds to read',
          );
        });

        tearDownAll(() => longReadsEnd.complete());

        group('when the device shows the least recently active chat,', () {
          late List<int> told;

          setUpAll(() async {
            await world.chats.list.seen(ids.first, shows: true);
            await device.until(
              (_) => toldOf(device, ids).isNotEmpty,
              what: 'a model',
            );
            told = toldOf(device, ids);
          });

          test(
            'then its model is told, the four still running (S715).',
            () {
              expect(told, [ids.first]);
            },
          );
        });
      },
    );

    group(
      'Given three made-up chats, the start\'s reads of them done, '
      'and a device\'s stream of their models, its builds held,',
      () {
        late List<int> ids;
        late ModelWorld world;
        late ModelStream device;
        late Completer<void> buildsGoOn;
        late Completer<int> toldAsWarmingBegan;

        setUpAll(() async {
          buildsGoOn = Completer<void>();
          toldAsWarmingBegan = Completer<int>();
          world = await ModelWorld.start(
            sessionBuilder,
            buildPace: () => buildsGoOn.future,
            warmingPace: () async {
              await pumpEventQueue();
              if (toldAsWarmingBegan.isCompleted) return;
              toldAsWarmingBegan.complete(toldOf(device, ids).length);
            },
          );
          ids = await chatsOf(world, 3);
          await world.chats.list.summarized;
          device = ModelStream(world.models.watch());
          await device.until(listed, what: 'the chats listed');
        });

        group('when the warming starts, and the builds go on,', () {
          late int told;

          setUpAll(() async {
            world.chats.warming.start();
            await pumpEventQueue();
            buildsGoOn.complete();
            told = await untilDone(
              toldAsWarmingBegan.future,
              'the warming to take its first chat',
            );
          });

          test(
            'then it takes its first chat once the stream told every chat\'s model (S715).',
            () {
              expect(told, ids.length);
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
