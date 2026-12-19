// S521's probe: how long a device's first stream of the chats' models
// waits as the view a fill fills moves, the desktop and the phone
// connecting after a restart, on L451's made-up chats
// (docs/probes/l451-cold-open.md); and how long the cold turn of a chat
// with 200 decisions and 100 pages takes, and its reads of its recorded
// lines of it, as a model's build times them. Every transcript, decision
// and page is made up here, in scratch
// folders deleted as it ends, of neutral filler
// (test/transcripts/support/large_transcripts.dart), never the owner's
// (AGENTS.md, Transcripts). Run it through s521_run.sh beside it:
//
//   S521=1 ruddr_server/tool/probes/s521_run.sh .
//
// `S521_CHATS` sets how many chats the list holds, 200 unset; `S521_MIB`
// each chat's transcript size, 1 MiB unset; `S521_REPS` how many restarts
// each cell is timed over, 3 unset. Unset `S521`, it skips.
@Timeout.none
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/timing/model_build.dart' show BuildTiming;
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/chat_map.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../../test/chats/support/compaction_world.dart'
    show claudePrompt, claudeReply;
import '../../test/chats/support/model_world.dart';
import '../../test/hc/support/waits.dart';
import '../../test/integration/test_tools/serverpod_test_tools.dart';
import '../../test/team/support/team_support.dart' show gitRepository;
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

/// A made-up phone's view, narrower than the desktop's and taller, so
/// that it needs more than the desktop's alone.
final phone = ChatView(
  form: 'phone',
  height: 1400,
  textWidth: 330,
  lineHeight: 20.25,
  glyphWidth: 5.9990541880367365,
  bubbleExtra: 49.95,
  rowHeight: 30.125,
  cardHeight: 60.25,
);

int _env(String name, int unset) =>
    int.tryParse(Platform.environment[name] ?? '') ?? unset;

void main() {
  final runs = Platform.environment['S521'] == '1';
  final count = _env('S521_CHATS', 200);
  final mib = _env('S521_MIB', 1);
  final reps = _env('S521_REPS', 3);
  final clock = Stopwatch()..start();
  // ignore: avoid_print
  void say(String line) => print('S521 ${clock.elapsedMilliseconds} $line');

  withServerpod('S521 probe', (builder, _) {
    test(
      "times a device's first stream as the view moves, and a cold keep's recorded lines",
      () async {
        final data = await Directory.systemTemp.createTemp('s521.');
        addTearDown(() => data.delete(recursive: true));
        final maps = '${data.path}/maps';
        var pages = 0;

        Future<ModelWorld> start({ModelWorld? after}) => ModelWorld.start(
          builder,
          after: after,
          maps: MapKeeper(directory: maps),
          keepsViews: true,
          pager: (TranscriptAdapter adapter) {
            pages++;
            return TranscriptPager(adapter: adapter);
          },
        );

        // The chats' transcripts, the first the longest, each a few
        // minutes older than the one after it.
        final paths = <String>[];
        for (var n = 0; n < count; n++) {
          final path = '${data.path}/chat-$n.jsonl';
          paths.add(path);
          await writeLargeTranscript(
            path,
            mib: n == 0 ? 8 : mib,
            endedAgo: Duration(minutes: count - n + 1),
          );
        }

        // The first server: each chat labelled, its turn and map built and
        // kept.
        var last = await start();
        final ids = <int>[];
        for (final (n, path) in paths.indexed) {
          final agent = await last.chats.launch();
          ids.add(agent.chatId);
          await last.chats.labelSession(
            agent.id,
            sessionId: 's521-$n',
            path: path,
          );
          while (!(await last.chats.transcripts.transcriptsOf(
            agent.chatId,
          )).any((row) => row.path == path)) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
          }
          await last.chats.transcripts.turn(agent.chatId);
          await last.chats.transcripts.map(agent.chatId);
        }
        say('labelled chats=${ids.length} mib=$mib longMib=8');

        /// Restarts the server with the devices' views kept as [views],
        /// and waits for its warming to keep every chat's turn.
        Future<ModelWorld> restart(List<ChatView> views) async {
          final directory = last.world.directory;
          await last.close();
          await File('$directory/views.json').writeAsString(
            jsonEncode([for (final view in views) view.toJson()]),
          );
          last = await start(after: last);
          await last.chats.list.ready;
          last.chats.warming.start();
          await last.chats.warming.warmed.timeout(const Duration(minutes: 30));
          return last;
        }

        /// Opens a device's stream for [view] on [world] and times its
        /// first model of each chat: the first, the median, the last, and
        /// the longest chat's; with the pages read and the turns told
        /// again meanwhile. Left open.
        Future<String> firstStream(ModelWorld world, ChatView view) async {
          final watch = Stopwatch()..start();
          final came = <int, int>{};
          final all = Completer<void>();
          final pagesBefore = pages;
          final fillsBefore = world.chats.transcripts.fillReads.values.fold(
            0,
            (sum, reads) => sum + reads,
          );
          var told = 0;
          final kept = world.chats.transcripts.turnKept.listen((_) => told++);
          final stream = world.models.watch(view: view).listen((event) {
            final chatId = event.model?.chatId;
            if (chatId == null || !ids.contains(chatId)) return;
            came[chatId] ??= watch.elapsedMilliseconds;
            if (came.length == ids.length && !all.isCompleted) all.complete();
          });
          addTearDown(stream.cancel);
          await all.future.timeout(const Duration(minutes: 30));
          final took = watch.elapsedMilliseconds;
          await kept.cancel();
          final times = [...came.values]..sort();
          final fills =
              world.chats.transcripts.fillReads.values.fold(
                0,
                (sum, reads) => sum + reads,
              ) -
              fillsBefore;
          return 'firstMs=${times.first} medianMs=${times[times.length ~/ 2]} '
              'lastMs=$took longMs=${came[ids.first]} '
              'pages=${pages - pagesBefore} fillPages=$fills toldAgain=$told';
        }

        for (var rep = 0; rep < reps; rep++) {
          // The phone after the desktop: the views kept as the desktop's
          // alone, the desktop connecting first, as its view was kept.
          var world = await restart([desktop]);
          say(
            'cell=phoneAfterDesktop rep=$rep desktop ${await firstStream(world, desktop)}',
          );
          say(
            'cell=phoneAfterDesktop rep=$rep phone ${await firstStream(world, phone)}',
          );
          // An install: the views kept as both devices', the desktop
          // connecting alone, then the phone.
          world = await restart([desktop, phone]);
          say(
            'cell=install rep=$rep desktop ${await firstStream(world, desktop)}',
          );
          say('cell=install rep=$rep phone ${await firstStream(world, phone)}');
        }
        await last.close();

        // A chat with 200 decisions and 100 pages: its newest page's
        // recorded lines on a cold keep, after a restart.
        final repository = await gitRepository(name: 'atlas');
        last = await start();
        final chat = await last.world.coordinatorInRepository(repository);
        await last.world.recordFor(chat, [
          for (var turn = 1; turn <= 20; turn++) ...[
            claudePrompt(
              'p$turn',
              'Question $turn.',
              DateTime.utc(2026, 12, 18, 9, turn),
            ),
            claudeReply(
              'r$turn',
              'Answer $turn.',
              DateTime.utc(2026, 12, 18, 9, turn, 30),
              tokens: 1000,
            ),
          ],
        ], session: 's521-records');
        await until(
          () =>
              last.chats.list.rowOf(chat.chatId)?.latestMessage == 'Answer 20.',
          within: const Duration(minutes: 5),
          what: "the records chat's row",
        );
        for (var n = 1; n <= 200; n++) {
          await last.world.decisions.open(
            chat.token,
            topic: 'tide-${n % 20}',
            kind: DecisionKind.one,
            waits: true,
            markdown:
                '# Which tide table does harbor $n read?\n'
                '## A. The morning one {rec}\n'
                'It is posted first.\n'
                '## B. The evening one\n'
                'It is posted last.',
          );
        }
        for (var n = 1; n <= 100; n++) {
          final file = File('$repository/atlas-$n.md');
          await file.writeAsString('# Atlas $n\n\nThe chart of bay $n.\n');
          await last.world.pages.open(
            chat.token,
            file: file.path,
            topic: 'atlas-$n',
          );
        }
        final decisions = (await last.world.rowsOf(chat)).length;
        final pageRows = (await last.world.pageRowsOf(chat)).length;
        for (var rep = 0; rep < reps; rep++) {
          final directory = last.world.directory;
          await last.close();
          await File('$directory/views.json').writeAsString(
            jsonEncode([desktop.toJson()]),
          );
          last = await start(after: last);
          await last.chats.list.ready;
          // The cold turn, its reads of the recorded lines timed inside it,
          // as a model's build times them ([BuildTiming]).
          final timing = BuildTiming();
          final turn = Stopwatch()..start();
          await timing.run(() => last.chats.transcripts.turn(chat.chatId));
          final turnMs = turn.elapsedMilliseconds;
          final warm = Stopwatch()..start();
          final recorded = await last.world.decisions.chatLinesOf(chat.chatId);
          final warmMs = warm.elapsedMilliseconds;
          say(
            'cell=records rep=$rep decisions=$decisions pages=$pageRows '
            'lines=${recorded.length} coldTurnMs=$turnMs '
            'linesInTurnMs=${timing.lines.inMilliseconds} warmLinesMs=$warmMs',
          );
        }
        await last.close();
      },
      skip: runs ? null : 'S521 is unset',
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
