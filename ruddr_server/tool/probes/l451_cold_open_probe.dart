// L451's probe: how long the server takes to answer the opening of a chat
// it hasn't warmed yet, after a restart, against the same chat once warmed,
// and how long the start's warming takes to reach its last chat
// (docs/probes/l451-cold-open.md). Every transcript is made up here, in
// a scratch folder deleted as it ends, of neutral filler in Claude Code's
// shapes (test/transcripts/support/large_transcripts.dart), never the
// owner's (AGENTS.md, Transcripts). Run it through l451_run.sh beside it:
//
//   L451=1 ruddr_server/tool/probes/l451_run.sh .
//
// `L451_CHATS` sets how many chats the list holds, 200 unset; `L451_MIB`
// each filler chat's transcript size, 1 MiB unset; `L451_CALLS` the calls
// of the long turn, 1500 unset; `L451_REPS` how many restarts each cold
// open is timed over, 3 unset; `L451_SETTLE=1` times each cold open only
// once the start has read every row's transcripts (ChatList.summarized).
// Unset `L451`, it skips.
@Timeout.none
library;

import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_map.dart';
import 'package:ruddr_server/src/transcripts/turn_fill.dart';
import 'package:test/test.dart';

import '../../test/chats/support/chat_world.dart';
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
  final runs = Platform.environment['L451'] == '1';
  final count = _env('L451_CHATS', 200);
  final mib = _env('L451_MIB', 1);
  final calls = _env('L451_CALLS', 1500);
  final reps = _env('L451_REPS', 3);
  final settles = _env('L451_SETTLE', 0) == 1;
  final clock = Stopwatch()..start();
  // ignore: avoid_print
  void say(String line) => print('L451 ${clock.elapsedMilliseconds} $line');

  withServerpod('L451 probe', (builder, _) {
    test(
      'times a cold open after a restart, a warm one, and the warming',
      () async {
        final data = await Directory.systemTemp.createTemp('l451.');
        addTearDown(() => data.delete(recursive: true));
        final maps = '${data.path}/maps';

        // The chats' transcripts: the long turn's and the short turn's
        // made first, so the warming reaches them last. The long turn is
        // appended once its chat's map was kept without it.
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
        const short = 1;

        // The first server: each chat labelled, its turn and map built, its
        // map kept in [maps] as a server keeps it across a restart.
        final first = await _start(builder, maps: maps);
        final ids = <int>[];
        for (final (n, path) in paths.indexed) {
          final agent = await first.launch();
          ids.add(agent.chatId);
          await first.labelSession(agent.id, sessionId: 'l451-$n', path: path);
          while (!(await first.transcripts.transcriptsOf(
            agent.chatId,
          )).any((row) => row.path == path)) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
          }
          await first.transcripts.turn(agent.chatId);
          await first.transcripts.map(agent.chatId);
        }
        // The long chat's map as it was kept before its turn began, then
        // its turn, read by the first server's tail and mapped anew: what
        // a server stopped mid-turn left kept, and what one that read the
        // turn keeps.
        final staleMap = '${data.path}/stale-${ids[long]}.json';
        await File('$maps/${ids[long]}.json').copy(staleMap);
        await _appendLongTurn(paths[long], calls: calls);
        await until(
          () => first.list.follows(ids[long]),
          within: const Duration(minutes: 5),
          what: 'the long chat\'s tail',
        );
        await first.list.readToEnd(ids[long]);
        await first.transcripts.turn(ids[long]);
        await first.transcripts.map(ids[long]);
        say(
          'labelled chats=${ids.length} fillerMib=$mib calls=$calls '
          'longMb=${(File(paths[long]).lengthSync() / 1e6).toStringAsFixed(1)} '
          'shortMb=${(File(paths[short]).lengthSync() / 1e6).toStringAsFixed(1)}',
        );
        var last = first;
        var restartedAt = 0;

        Future<ChatWorld> restart({
          int turnPages = 20,
          bool fills = true,
          int? mapGone,
          bool mapStale = false,
        }) async {
          await last.close();
          if (mapGone != null) {
            final kept = File('$maps/${ids[mapGone]}.json');
            if (kept.existsSync()) kept.deleteSync();
          }
          if (mapStale) await File(staleMap).copy('$maps/${ids[long]}.json');
          restartedAt = clock.elapsedMilliseconds;
          final world = await _start(
            builder,
            maps: maps,
            after: last,
            turnPages: turnPages,
            fills: fills,
          );
          last = world;
          await world.list.ready;
          return world;
        }

        Future<int> timed(Future<Object?> Function() call) async {
          final watch = Stopwatch()..start();
          await call();
          return watch.elapsedMicroseconds;
        }

        // Each chat's cold turn after a restart, before any warming, whole
        // and without its parts, its map kept, kept from before the long
        // turn began (the short turn's never is), or gone (cut anew at the
        // next map read, as after a change of the map's rules); then the
        // same turn again, kept.
        const variants = [
          (name: 'whole', turnPages: 20, fills: true),
          (name: 'noFill', turnPages: 20, fills: false),
          (name: 'noTurnBefore', turnPages: 0, fills: true),
          (name: 'newestOnly', turnPages: 0, fills: false),
        ];
        for (var rep = 0; rep < reps; rep++) {
          for (final mapState in ['kept', 'stale', 'gone']) {
            for (final variant in variants) {
              for (final (shape, index) in [('long', long), ('short', short)]) {
                if (mapState == 'stale' && index != long) continue;
                final world = await restart(
                  turnPages: variant.turnPages,
                  fills: variant.fills,
                  mapGone: mapState == 'gone' ? index : null,
                  mapStale: mapState == 'stale',
                );
                final chatId = ids[index];
                // Its live tail open and caught up first, which a turn
                // built right after a start waits for: timed apart.
                await until(
                  () => world.list.follows(chatId),
                  within: const Duration(minutes: 5),
                  what: 'chat $chatId\'s tail',
                );
                await world.list.readToEnd(chatId);
                final tail = clock.elapsedMilliseconds - restartedAt;
                // Set, the start's reading of every row's transcripts done
                // first too, so nothing else runs beside the open.
                if (settles) await world.list.summarized;
                final settled = clock.elapsedMilliseconds - restartedAt;
                final cold = await timed(() => world.transcripts.turn(chatId));
                final warm = await timed(() => world.transcripts.turn(chatId));
                final kept = world.transcripts.keptTurns[chatId];
                final filled = world.transcripts.fillReads[chatId];
                final map = await timed(() => world.transcripts.map(chatId));
                say(
                  'open rep=$rep map=$mapState '
                  'variant=${variant.name} shape=$shape '
                  'tailMs=$tail settledMs=$settled coldUs=$cold warmUs=$warm mapUs=$map '
                  'keptPages=${kept?.pages} keptItems=${kept?.items} '
                  'fillReads=$filled',
                );
              }
            }
          }
        }

        // A cold open as the start's warming begins, the chat among the
        // last it reaches.
        for (final (shape, index) in [('long', long), ('short', short)]) {
          final world = await restart();
          world.warming.start();
          final cold = await timed(() => world.transcripts.turn(ids[index]));
          say('openWhileWarming shape=$shape coldUs=$cold');
          await world.warming.warmed.timeout(const Duration(minutes: 30));
        }

        // The start's warming, whole: when it keeps each chat's turn, and
        // when it's done.
        await last.close();
        final restarted = clock.elapsedMilliseconds;
        final world = await _start(builder, maps: maps, after: last);
        last = world;
        final kept = <int, int>{};
        world.transcripts.turnKept.listen(
          (event) =>
              kept[event.chatId] ??= clock.elapsedMilliseconds - restarted,
        );
        world.warming.start();
        await world.list.ready;
        final ready = clock.elapsedMilliseconds - restarted;
        await world.warming.warmed.timeout(const Duration(minutes: 30));
        final warmed = clock.elapsedMilliseconds - restarted;
        final order = [...kept.entries]
          ..sort((a, b) => a.value.compareTo(b.value));
        say(
          'warming ready=${ready}ms warmed=${warmed}ms keptChats=${kept.length} '
          'first=${order.first.value}ms '
          'tenth=${order.length > 9 ? order[9].value : null}ms '
          'half=${order[order.length ~/ 2].value}ms '
          'lastKept=${order.last.value}ms '
          'long=${kept[ids[long]]}ms short=${kept[ids[short]]}ms '
          'longPlace=${order.indexWhere((e) => e.key == ids[long])} '
          'shortPlace=${order.indexWhere((e) => e.key == ids[short])}',
        );
        await last.close();
      },
      skip: runs ? null : 'L451 is unset',
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// A chat world as `run` wires its transcripts: its maps kept in [maps],
/// its rows' reads and its transcripts' scans kept in the database, the
/// desktop's view filling each kept turn unless [fills] is false, and
/// [turnPages] older pages at most.
Future<ChatWorld> _start(
  TestSessionBuilder builder, {
  required String maps,
  ChatWorld? after,
  int turnPages = 20,
  bool fills = true,
}) async {
  final world = await ChatWorld.start(
    builder,
    core: after?.core,
    terminals: after?.terminals,
    maps: MapKeeper(directory: maps),
    keepsReads: true,
    keepsScans: true,
    turnPages: turnPages,
  );
  if (fills) world.transcripts.fillView = () => FillView.of(desktop);
  return world;
}

/// Appends to the transcript at [path] a turn still running: its prompt,
/// the agent's words and [calls] Bash calls, each with its output, in the
/// shapes of large_transcripts.dart, timed after the turns before it.
Future<void> _appendLongTurn(String path, {required int calls}) async {
  final words = List.filled(
    40,
    'the tide rises over a quiet shore and falls back',
  ).join(' ');
  final output = List.filled(4, words).join(r'\n');
  var at = DateTime.now().toUtc().subtract(const Duration(days: 2));
  String stamp() {
    final stamped = at.toIso8601String();
    at = at.add(const Duration(seconds: 2));
    return stamped;
  }

  String assistant(String id, String block) =>
      '{"isSidechain":false,"message":{"id":"msg_$id","role":"assistant",'
      '"model":"claude-opus-5-5","content":[$block],"usage":{"input_tokens":4,'
      '"cache_creation_input_tokens":900,"cache_read_input_tokens":120000,'
      '"output_tokens":400}},"type":"assistant","uuid":"$id",'
      '"timestamp":"${stamp()}"}';

  final sink = File(path).openWrite(mode: FileMode.append)
    ..writeln(
      '{"isSidechain":false,"type":"user","message":{"role":"user",'
      '"content":"Work through every part of the plan."},"uuid":"u-long",'
      '"timestamp":"${stamp()}"}',
    )
    ..writeln(assistant('a-long', '{"type":"text","text":"$words"}'));
  for (var call = 0; call < calls; call++) {
    final id = 'toolu_long_$call';
    sink
      ..writeln(
        assistant(
          'c-long_$call',
          '{"type":"tool_use","id":"$id","name":"Bash",'
              '"input":{"command":"ls step$call","description":"List it"}}',
        ),
      )
      ..writeln(
        '{"isSidechain":false,"type":"user","message":{"role":"user",'
        '"content":[{"tool_use_id":"$id","type":"tool_result",'
        '"content":"$output"}]},"uuid":"r-long_$call",'
        '"timestamp":"${stamp()}","toolUseResult":{"stdout":"$words",'
        '"stderr":"","interrupted":false}}',
      );
  }
  await sink.close();
}
