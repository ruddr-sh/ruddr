// S520's probe: right after a start, how long the open of a chat with a
// long turn still running waits, against when its tail follows and when
// the start's other reads end (L451's section 3, docs/probes/l451-cold-open.md):
// its turn read alone (`turn`, S519's measure), and the app's path (`seen`):
// a device's models' stream opened as the server's rows are ready, the
// chat told as shown once the stream lists the chats, as the app tells it
// again when its connection comes back, until its model comes on that
// stream.
// Every transcript is made up here, in a scratch folder deleted as it ends,
// of neutral filler in Claude Code's shapes
// (test/transcripts/support/large_transcripts.dart), never the owner's
// (AGENTS.md, Transcripts). Run it through s520_run.sh beside it:
//
//   S520=1 ruddr_server/tool/probes/s520_run.sh .
//
// `S520_CHATS` sets how many chats the list holds, 200 unset; `S520_MIB`
// each filler chat's transcript size, 1 MiB unset; `S520_CALLS` the calls
// of the long turn, 1500 unset; `S520_REPS` how many restarts each open is
// timed over, 3 unset. Unset `S520`, it skips.
@Timeout.none
library;

import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/chats/row_reads.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_map.dart';
import 'package:ruddr_server/src/transcripts/turn_fill.dart';
import 'package:test/test.dart';

import '../../test/chats/support/chat_world.dart';
import '../../test/chats/support/model_world.dart';
import '../../test/hc/support/waits.dart';
import '../../test/integration/test_tools/serverpod_test_tools.dart';
import '../../test/transcripts/support/large_transcripts.dart';

/// The desktop view S341 measured the owner's server keeping: sizes only.
final desktop = ChatView(
  form: 'desktop',
  height: 1080,
  textWidth: 688,
  lineHeight: 20.25,
  glyphWidth: 5.9990541880367365,
  bubbleExtra: 49.95,
  rowHeight: 30.125,
  cardHeight: 60.25,
);

int _env(String name, int unset) =>
    int.tryParse(Platform.environment[name] ?? '') ?? unset;

void main() {
  final runs = Platform.environment['S520'] == '1';
  final count = _env('S520_CHATS', 200);
  final mib = _env('S520_MIB', 1);
  final calls = _env('S520_CALLS', 1500);
  final reps = _env('S520_REPS', 3);
  final clock = Stopwatch()..start();
  // ignore: avoid_print
  void say(String line) => print('S520 ${clock.elapsedMilliseconds} $line');

  withServerpod('S520 probe', (builder, _) {
    test(
      'times an open right after a start',
      () async {
        final data = await Directory.systemTemp.createTemp('s520.');
        addTearDown(() => data.delete(recursive: true));
        final maps = '${data.path}/maps';

        // The chats' transcripts, as L451's: the long turn's and the short
        // turn's the least recently active, the long one's turn appended
        // once its chat's map was kept without it.
        final paths = <String>[];
        for (var n = 0; n < count; n++) {
          final path = '${data.path}/chat-$n.jsonl';
          paths.add(path);
          if (n == 0) {
            await writeLargeTranscript(
              path,
              mib: 2,
              endedAgo: const Duration(days: 3),
            );
          } else if (n == 1) {
            await writeLargeTranscript(
              path,
              mib: 8,
              endedAgo: const Duration(days: 4),
            );
          } else {
            await writeLargeTranscript(
              path,
              mib: mib,
              endedAgo: Duration(minutes: n + 1),
            );
          }
        }
        const long = 0;

        final firstModels = await _start(builder, maps: maps);
        final first = firstModels.chats;
        first.transcripts.fillView = () => FillView.of(desktop);
        final ids = <int>[];
        for (final (n, path) in paths.indexed) {
          final agent = await first.launch();
          ids.add(agent.chatId);
          await first.labelSession(agent.id, sessionId: 's520-$n', path: path);
          while (!(await first.transcripts.transcriptsOf(
            agent.chatId,
          )).any((row) => row.path == path)) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
          }
          await first.transcripts.turn(agent.chatId);
          await first.transcripts.map(agent.chatId);
        }
        await appendRunningTurn(
          paths[long],
          calls: calls,
          startedAt: DateTime.now().subtract(const Duration(days: 2)),
        );
        await until(
          () => first.list.follows(ids[long]),
          within: const Duration(minutes: 5),
          what: 'the long chat\'s tail',
        );
        await first.list.readToEnd(ids[long]);
        await first.transcripts.turn(ids[long]);
        await first.transcripts.map(ids[long]);
        await first.list.summarized;
        say(
          'labelled chats=${ids.length} fillerMib=$mib calls=$calls '
          'longMb=${(File(paths[long]).lengthSync() / 1e6).toStringAsFixed(1)}',
        );
        var last = firstModels;

        // Each restart: the warming started with the rows, as `run` starts
        // it; the long chat opened once the rows are ready, its turn read
        // at once (`turn`, S519's measure), or as the app opens it
        // (`seen`): a device's models' stream opened, the chat told as
        // shown once the stream lists, until its model comes on it.
        for (var rep = 0; rep < reps; rep++) {
          for (final variant in ['turn', 'seen']) {
            await last.close();
            final began = clock.elapsedMilliseconds;
            int since() => clock.elapsedMilliseconds - began;
            final models = await _start(builder, maps: maps, after: last);
            last = models;
            final world = models.chats;
            if (variant == 'turn') {
              world.transcripts.fillView = () => FillView.of(desktop);
            }
            final followed = <int, int>{};
            final longFollows = Completer<void>();
            void heard(int chatId) {
              if (!world.list.follows(chatId)) return;
              followed[chatId] ??= since();
              if (chatId == ids[long] && !longFollows.isCompleted) {
                longFollows.complete();
              }
            }

            final moves = world.list.tailMoves.listen(heard);
            ids.forEach(heard);
            world.warming.start();
            await world.list.ready;
            final ready = since();
            final watch = Stopwatch()..start();
            StreamSubscription<ChatModelEvent>? device;
            int? modelPlace;
            if (variant == 'seen') {
              final told = <int>[];
              final listed = Completer<void>();
              final came = Completer<void>();
              device = models.models.watch(view: desktop).listen((event) {
                if (event.kind == ChatModelEventKind.listed &&
                    !listed.isCompleted) {
                  listed.complete();
                }
                if (event.kind != ChatModelEventKind.model) return;
                told.add(event.chatId!);
                if (event.chatId == ids[long] && !came.isCompleted) {
                  modelPlace = told.length - 1;
                  came.complete();
                }
              });
              await listed.future;
              await _seen(world, ids[long]);
              await came.future;
            } else {
              await world.transcripts.turn(ids[long]);
            }
            final open = watch.elapsedMilliseconds;
            final answered = since();
            await world.list.summarized;
            final summarized = since();
            await until(
              () => ids.every(world.list.follows),
              within: const Duration(minutes: 30),
              what: 'every tail',
            );
            final tails = since();
            await world.warming.warmed.timeout(const Duration(minutes: 30));
            final warmed = since();
            await device?.cancel();
            await moves.cancel();
            final order = [...followed.entries]
              ..sort((a, b) => a.value.compareTo(b.value));
            say(
              'open rep=$rep variant=$variant chats=${ids.length} '
              'readyMs=$ready openMs=$open answeredMs=$answered '
              'tailMs=${followed[ids[long]]} '
              'tailPlace=${order.indexWhere((e) => e.key == ids[long])} '
              'modelPlace=$modelPlace '
              'firstTailMs=${order.first.value} '
              'lastTailMs=${order.last.value} tailsMs=$tails '
              'summarizedMs=$summarized warmedMs=$warmed',
            );
          }
        }
        await last.close();
      },
      skip: runs ? null : 'S520 is unset',
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// The chats' models as `run` wires them, their transcripts as L451's: the
/// chats' maps kept in [maps], their rows' reads and their transcripts'
/// scans kept in the database.
Future<ModelWorld> _start(
  TestSessionBuilder builder, {
  required String maps,
  ModelWorld? after,
}) => ModelWorld.start(
  builder,
  after: after,
  maps: MapKeeper(directory: maps),
  reads: DatabaseRowReads(<T>(action) => action(builder.build())),
  keepsScans: true,
);

/// The app's `chats.seen` of chat [chatId] as it shows (S520).
Future<void> _seen(ChatWorld world, int chatId) =>
    world.list.seen(chatId, shows: true);
