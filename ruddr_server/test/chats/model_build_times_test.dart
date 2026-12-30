import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/chats/chat_models.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/timing/call_times.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart' as waits;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show Teammate;
import '../transcripts/support/fixtures.dart' show appendLines, scratchFolder;
import 'support/chat_world.dart';
import 'support/compaction_world.dart' show claudePrompt, claudeReply;
import 'support/model_world.dart';

/// Each chat's model a device's stream builds keeps its time where the
/// calls' are (S342): one line, with its chat, its device and stream, its
/// place in that stream, its whole time and each part's (its stream's wait
/// for the server, its wait for its live tail, its wait in the queue, its
/// turn, its records and their wait on the decisions' lock, its map and
/// its wait for the reads of it before, its state, its threads, its screen
/// and its history), how its map's read went, and what it holds, counted.
void main() {
  // Before every chat was made: each one's activity is when it was made.
  DateTime at(int minute) => DateTime.utc(2026, 12, 1, 9, minute);

  /// A device of [form]'s largest view of a chat, 100 high, its lines 40
  /// characters long.
  ChatView viewOf(String form) => ChatView(
    form: form,
    height: 100,
    textWidth: 400,
    lineHeight: 10,
    glyphWidth: 10,
    bubbleExtra: 10,
    rowHeight: 10,
    cardHeight: 50,
  );

  /// The lines [times] keeps in [folder] of chat [chatId]'s builds, written
  /// first, in the order they came.
  Future<List<Map<String, Object?>>> buildLinesOf(
    CallTimes times,
    String folder,
    int chatId,
  ) async {
    await times.flush();
    final files = Directory(folder).listSync().whereType<File>().toList()
      ..sort((a, b) => a.path.compareTo(b.path));
    return [
      for (final file in files)
        for (final line in file.readAsLinesSync())
          if (jsonDecode(line) case final Map<String, Object?> json
              when json['model'] == chatId)
            json,
    ];
  }

  /// [line]'s time for [part], in milliseconds.
  num partOf(Map<String, Object?> line, String part) =>
      (line['parts']! as Map<String, Object?>)[part]! as num;

  /// [line]'s build after its waits: its whole time but its stream's wait
  /// for the server, its tail's and its queue's, in milliseconds.
  num builtOf(Map<String, Object?> line) =>
      (line['ms']! as num) -
      partOf(line, 'ready') -
      partOf(line, 'tail') -
      partOf(line, 'queue');

  /// [line]'s time in whole microseconds, and its longest part's but its
  /// records', which take the recorded lines read beside them, and their
  /// lock: its parts are read at once (S352), each within its whole.
  (int, int) wholeAndLongestOf(Map<String, Object?> line) {
    int micros(num ms) => (ms * 1000).round();
    final parts = line['parts']! as Map<String, Object?>;
    return (
      micros(line['ms']! as num),
      [
        for (final MapEntry(:key, :value) in parts.entries)
          if (key != 'records' && key != 'lock') micros(value! as num),
      ].fold(0, (longest, part) => part > longest ? part : longest),
    );
  }

  /// A server whose chats' models keep their build times in [times], its
  /// pages stopping at [minItems] items when given, its decisions' clock
  /// [now] when given, each read of a chat's recorded lines waiting for
  /// [recordedLinesWait] first when given (mechanics only).
  Future<ModelWorld> worldKeeping(
    TestSessionBuilder builder,
    CallTimes times, {
    int? minItems,
    DateTime Function()? now,
    Future<void> Function(int chatId)? recordedLinesWait,
  }) => ModelWorld.start(
    builder,
    now: now,
    pager: minItems == null
        ? null
        : (adapter) => TranscriptPager(adapter: adapter, minItems: minItems),
    recordedLinesWait: recordedLinesWait,
    times: times,
  );

  /// Ada's first two turns, "Plan the parser." and "Planned.", then "Plan
  /// the docs." and "Drafted.", at 09:00 to 09:03.
  final twoTurns = [
    claudePrompt('p1', 'Plan the parser.', at(0)),
    claudeReply('r1', 'Planned.', at(1), tokens: 1000),
    claudePrompt('p2', 'Plan the docs.', at(2)),
    claudeReply('r2', 'Drafted.', at(3), tokens: 1000),
  ];

  /// Where the model a device's stream told of chat [chatId] is among the
  /// models it told, the first 1.
  int placeIn(ModelStream stream, int chatId) =>
      [
        for (final event in stream.events)
          if (event.model case final model?) model.chatId,
      ].indexOf(chatId) +
      1;

  withServerpod('A chat model\'s build time', (builder, _) {
    group(
      'Given the live chat "ada" of two turns, each a page, whose map no read has cut, '
      'and its decision shell/p1 "Where does Try it open?" opened after them, '
      'and a server keeping its models\' build times in a scratch folder,',
      () {
        late String folder;
        late CallTimes times;
        late ModelWorld world;
        late Teammate ada;

        setUpAll(() async {
          folder = (await scratchFolder()).path;
          times = CallTimes(folder: folder);
          world = await worldKeeping(
            builder,
            times,
            minItems: 2,
            now: () => DateTime.utc(2026, 12, 1, 9, 3, 30),
          );
          ada = await world.chatWith('ada', twoTurns, last: 'Drafted.');
          await world.world.decisions.open(
            ada.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown:
                '# Where does Try it open?\n'
                '## A. An overlay with its own instance {rec}\n'
                '## B. In the App tab',
          );
        });

        group(
          'when a desktop opens its stream of the models, and ada\'s comes,',
          () {
            late ModelStream desktop;
            late ChatModel model;
            late List<Map<String, Object?>> lines;

            setUpAll(() async {
              desktop = world.watch(view: viewOf('desktop'));
              model = await desktop.modelOf(ada.chatId);
              lines = await buildLinesOf(times, folder, ada.chatId);
            });

            test(
              'then one line keeps ada\'s build, from the desktop\'s stream, the first opened, at the place that stream told it.',
              () {
                expect(
                  [
                    for (final line in lines)
                      (
                        line['model'],
                        line['device'],
                        line['stream'],
                        line['place'],
                      ),
                  ],
                  [(ada.chatId, 'desktop', 1, placeIn(desktop, ada.chatId))],
                );
              },
            );

            test(
              'then the line holds its time, its whole build\'s and each part\'s by name.',
              () {
                expect(lines.single.keys, [
                  'at',
                  'model',
                  'device',
                  'stream',
                  'place',
                  'ms',
                  'map',
                  'parts',
                  'items',
                  'decisions',
                  'pages',
                  'stretches',
                ]);
                expect((lines.single['parts']! as Map).keys, [
                  'ready',
                  'tail',
                  'queue',
                  'turn',
                  'records',
                  'lock',
                  'map',
                  'mapWait',
                  'state',
                  'threads',
                  'screen',
                  'history',
                ]);
              },
            );

            test('then the line says its map was cut anew.', () {
              expect(lines.single['map'], 'cutAnew');
            });

            test(
              'then the line counts the items, the decision, the pages and the stretches of the model told.',
              () {
                expect(
                  [
                    lines.single['items'],
                    lines.single['decisions'],
                    lines.single['pages'],
                    lines.single['stretches'],
                  ],
                  [model.turn.items.length, 1, 0, model.map.stretches.length],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the live chat "ada" of two turns, each a page, whose map a desktop\'s stream cut as it told ada\'s model, '
      'and a server keeping its models\' build times in a scratch folder,',
      () {
        late String folder;
        late CallTimes times;
        late ModelWorld world;
        late Teammate ada;

        setUpAll(() async {
          folder = (await scratchFolder()).path;
          times = CallTimes(folder: folder);
          world = await worldKeeping(builder, times, minItems: 2);
          ada = await world.chatWith('ada', twoTurns, last: 'Drafted.');
          await world.watch(view: viewOf('desktop')).modelOf(ada.chatId);
        });

        group('when a phone opens its stream, and ada\'s comes,', () {
          late List<Map<String, Object?>> lines;

          setUpAll(() async {
            await world.watch(view: viewOf('phone')).modelOf(ada.chatId);
            lines = await buildLinesOf(times, folder, ada.chatId);
          });

          test(
            'then the phone\'s line, of the second stream, says its map was kept.',
            () {
              expect(
                [
                  for (final line in lines)
                    (line['device'], line['stream'], line['map']),
                ],
                [('desktop', 1, 'cutAnew'), ('phone', 2, 'kept')],
              );
            },
          );
        });
      },
    );

    group(
      'Given the live chat "ada" of two turns, each a page, whose map a desktop\'s stream cut as it told ada\'s model, '
      'and that stream then closed, '
      'and ada\'s agent then writing a third turn of a page, "Plan the tests." and "Tested.", '
      'and a server keeping its models\' build times in a scratch folder,',
      () {
        late String folder;
        late CallTimes times;
        late ModelWorld world;
        late Teammate ada;

        setUpAll(() async {
          folder = (await scratchFolder()).path;
          times = CallTimes(folder: folder);
          world = await worldKeeping(builder, times, minItems: 2);
          ada = await world.chatWith('ada', twoTurns, last: 'Drafted.');
          final first = world.watch(view: viewOf('desktop'));
          await first.modelOf(ada.chatId);
          await first.cancel();
          final transcript = (await world.chats.transcripts.transcriptsOf(
            ada.chatId,
          )).single.path;
          await appendLines(transcript, [
            claudePrompt('p3', 'Plan the tests.', at(4)),
            claudeReply('r3', 'Tested.', at(5), tokens: 1000),
          ]);
          await waits.until(
            () =>
                world.chats.list.rowOf(ada.chatId)?.latestMessage == 'Tested.',
            what: 'ada\'s row to read "Tested."',
          );
        });

        group('when the desktop opens its stream again, and ada\'s comes,', () {
          late List<Map<String, Object?>> lines;

          setUpAll(() async {
            await world.watch(view: viewOf('desktop')).modelOf(ada.chatId);
            lines = await buildLinesOf(times, folder, ada.chatId);
          });

          test(
            'then its line, of the second stream, says its map was extended.',
            () {
              expect(
                [
                  for (final line in lines)
                    (line['device'], line['stream'], line['map']),
                ],
                [('desktop', 1, 'cutAnew'), ('desktop', 2, 'extended')],
              );
            },
          );
        });
      },
    );

    group(
      'Given the live chat "ada", the most recently active, '
      'and a server whose reads of ada\'s recorded lines wait while a gate is shut, '
      'and keeping its models\' build times in a scratch folder,',
      () {
        late String folder;
        late CallTimes times;
        late ModelWorld world;
        late Teammate ada;
        Completer<void>? gate;
        late Completer<void> reached;

        setUpAll(() async {
          reached = Completer();
          folder = (await scratchFolder()).path;
          times = CallTimes(folder: folder);
          world = await worldKeeping(
            builder,
            times,
            recordedLinesWait: (chatId) {
              final shut = gate;
              if (shut == null || shut.isCompleted || chatId != ada.chatId) {
                return Future.value();
              }
              if (!reached.isCompleted) reached.complete();
              return shut.future;
            },
          );
          ada = await world.chatWith('ada', twoTurns, last: 'Drafted.');
        });

        group(
          'when a device opens its stream with the gate shut, '
          'and the gate opens once ada\'s recorded lines waited at it while the event queue emptied, '
          'and ada\'s model comes,',
          () {
            late Duration held;
            late List<Map<String, Object?>> lines;

            setUpAll(() async {
              gate = Completer();
              final stream = world.watch();
              await waits.untilDone(
                reached.future,
                'the read of ada\'s recorded lines',
              );
              final watch = Stopwatch()..start();
              await pumpEventQueue();
              held = watch.elapsed;
              gate!.complete();
              await stream.modelOf(ada.chatId);
              lines = await buildLinesOf(times, folder, ada.chatId);
            });

            test(
              'then ada\'s line counts at least the time they waited as its records.',
              () {
                expect(
                  partOf(lines.single, 'records'),
                  greaterThanOrEqualTo(held.inMicroseconds / 1000),
                );
              },
            );

            test(
              'then none of the line\'s parts but its records takes more than its whole time.',
              () {
                final (whole, longest) = wholeAndLongestOf(lines.single);

                expect(longest, lessThanOrEqualTo(whole));
              },
            );
          },
        );
      },
    );

    group(
      'Given the live chat "ada", '
      'and a server whose reads of a chat\'s recorded lines wait while a gate is shut,',
      () {
        late ModelWorld world;
        late Teammate ada;
        late Completer<void> gate;
        late Completer<void> reached;

        setUpAll(() async {
          gate = Completer()..complete();
          reached = Completer();
          world = await worldKeeping(
            builder,
            CallTimes(folder: (await scratchFolder()).path),
            recordedLinesWait: (_) {
              if (gate.isCompleted) return Future.value();
              if (!reached.isCompleted) reached.complete();
              return gate.future;
            },
          );
          ada = await world.chatWith('ada', twoTurns, last: 'Drafted.');
        });

        group(
          'when a first read of ada\'s map waits at the shut gate while the event queue empties, '
          'and a second read of it is asked meanwhile, '
          'and the gate opens, and both end,',
          () {
            late Duration held;
            late Duration second;
            late Duration secondsOwn;

            setUpAll(() async {
              gate = Completer();
              final first = world.chats.transcripts.mapRead(ada.chatId);
              await waits.untilDone(
                reached.future,
                'the read of ada\'s recorded lines',
              );
              final asked = Stopwatch()..start();
              final then = world.chats.transcripts.mapRead(ada.chatId);
              final watch = Stopwatch()..start();
              await pumpEventQueue();
              held = watch.elapsed;
              gate.complete();
              await first;
              secondsOwn = (await then).took;
              second = asked.elapsed;
            });

            test(
              'then the second gives as its own read\'s time no more than its wait but the first\'s hold.',
              () {
                expect(secondsOwn, lessThanOrEqualTo(second - held));
              },
            );
          },
        );
      },
    );

    group(
      'Given the live chats "ada", then "bea", on a server keeping its models\' build times in a scratch folder,',
      () {
        late String folder;
        late CallTimes times;
        late ModelWorld world;
        late Teammate ada;
        late Teammate bea;

        setUpAll(() async {
          folder = (await scratchFolder()).path;
          times = CallTimes(folder: folder);
          world = await worldKeeping(builder, times);
          ada = await world.chatWith('ada', [
            claudePrompt('p1', 'Plan the parser.', at(0)),
            claudeReply('r1', 'Planned.', at(1), tokens: 1000),
          ], last: 'Planned.');
          bea = await world.chatWith('bea', [
            claudePrompt('p2', 'Plan the docs.', at(2)),
            claudeReply('r2', 'Drafted.', at(3), tokens: 1000),
          ], last: 'Drafted.');
        });

        group(
          'when a device whose view names the form "Plan the parser." opens its stream, and both models come,',
          () {
            late List<Map<String, Object?>> adas;
            late List<Map<String, Object?>> beas;

            setUpAll(() async {
              final stream = world.watch(view: viewOf('Plan the parser.'));
              await stream.modelOf(ada.chatId);
              await stream.modelOf(bea.chatId);
              adas = await buildLinesOf(times, folder, ada.chatId);
              beas = await buildLinesOf(times, folder, bea.chatId);
            });

            test(
              'then ada\'s line counts a wait in the queue shorter than the build of bea\'s, the most recently active, after bea\'s own waits.',
              () {
                expect(
                  partOf(adas.single, 'queue'),
                  lessThan(builtOf(beas.single)),
                );
              },
            );

            test('then neither line names a device.', () {
              expect(
                [adas.single['device'], beas.single['device']],
                [null, null],
              );
            });
          },
        );
      },
    );

    group(
      'Given the live chat "ada", '
      'and the server started again while hc holds back its first snapshot, so its chats\' rows aren\'t read, '
      'and keeping its models\' build times in a scratch folder,',
      () {
        late Teammate ada;
        late FakeHcCore core;
        late String folder;
        late CallTimes times;
        late ChatModels models;

        setUpAll(() async {
          final before = await ModelWorld.start(builder);
          ada = await before.chatWith('ada', [
            claudePrompt('p1', 'Plan the parser.', at(0)),
            claudeReply('r1', 'Planned.', at(1), tokens: 1000),
          ], last: 'Planned.');
          await before.close();
          core = before.chats.core..holdSubscribeReply = true;
          final subscribing = core.nextSubscriber();
          final after = await ChatWorld.start(
            builder,
            core: core,
            terminals: before.chats.terminals,
            waitsForHc: false,
          );
          await subscribing;
          folder = (await scratchFolder()).path;
          times = CallTimes(folder: folder);
          models = ChatModels(
            agents: after.agents,
            list: after.list,
            transcripts: after.transcripts,
            times: times,
          )..start();
          addTearDown(models.close);
        });

        group(
          'when a desktop opens its stream of the models while the event queue empties, '
          'and hc then comes back and gives its snapshot, and ada\'s model comes,',
          () {
            late Duration waited;
            late List<Map<String, Object?>> lines;

            setUpAll(() async {
              final stream = ModelStream(models.watch(view: viewOf('desktop')));
              final watch = Stopwatch()..start();
              await pumpEventQueue();
              waited = watch.elapsed;
              await core.down();
              core.holdSubscribeReply = false;
              await core.listen();
              await stream.modelOf(ada.chatId);
              lines = await buildLinesOf(times, folder, ada.chatId);
            });

            test(
              'then ada\'s line counts at least that wait as its stream\'s wait for the server.',
              () {
                expect(
                  partOf(lines.single, 'ready'),
                  greaterThanOrEqualTo(waited.inMicroseconds / 1000),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the live chats "ada", then "bea", and the server started again keeping its models\' build times in a scratch folder, '
      'and ada\'s tail open and bea\'s held from opening,',
      () {
        late String folder;
        late CallTimes times;
        late ModelWorld after;
        late Teammate ada;
        late Teammate bea;
        late Completer<void> opens;

        setUpAll(() async {
          final before = await ModelWorld.start(builder);
          ada = await before.chatWith('ada', [
            claudePrompt('p1', 'Plan the parser.', at(0)),
            claudeReply('r1', 'Planned.', at(1), tokens: 1000),
          ], last: 'Planned.');
          bea = await before.chatWith('bea', [
            claudePrompt('p2', 'Plan the docs.', at(2)),
            claudeReply('r2', 'Drafted.', at(3), tokens: 1000),
          ], last: 'Drafted.');
          await before.close();
          folder = (await scratchFolder()).path;
          times = CallTimes(folder: folder);
          opens = Completer();
          after = await ModelWorld.start(
            builder,
            after: before,
            tailPace: (chatId) => chatId == bea.chatId ? opens.future : null,
            times: times,
          );
          await waits.until(
            () =>
                after.chats.list.follows(ada.chatId) &&
                after.chats.list.opening(bea.chatId),
            what: 'ada\'s tail open, and bea\'s opening',
          );
        });

        group(
          'when the app watches the models, and once ada\'s comes, bea\'s tail opens and bea\'s comes,',
          () {
            late List<Map<String, Object?>> adas;
            late List<Map<String, Object?>> beas;

            setUpAll(() async {
              final stream = after.watch();
              await stream.modelSentOf(ada.chatId);
              // Its build is timed once its parts are read, its map, which
              // waits for bea's model to go, among them (S617).
              await waits.until(() async {
                adas = await buildLinesOf(times, folder, ada.chatId);
                return adas.isNotEmpty;
              }, what: "ada's build timed");
              opens.complete();
              await stream.modelOf(bea.chatId);
              beas = await buildLinesOf(times, folder, bea.chatId);
            });

            test(
              'then bea\'s line counts a wait for its tail longer than ada\'s whole build after the stream\'s wait for the server.',
              () {
                expect(
                  partOf(beas.single, 'tail'),
                  greaterThan(
                    (adas.single['ms']! as num) - partOf(adas.single, 'ready'),
                  ),
                );
              },
            );

            test('then ada\'s line counts no wait for its tail.', () {
              expect(partOf(adas.single, 'tail'), 0);
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
