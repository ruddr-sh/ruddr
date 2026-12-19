// S522's probe: what a chat's records cost each device's stream, read by
// read (docs/probes/s522-stream-records.md). A chat shaped like the
// owner's coordinator's, 217 decisions and 109 pages, 3 of them reviews,
// their files sized as the server's own folders' sizes spread (sizes
// alone, read with stat), then the 41 chats a device connects to as the
// server's call-times counted their records on 2026-12-18 (counts alone).
// Every chat, transcript, decision, page and repository is made up here,
// in scratch folders deleted as it ends, of neutral filler, never the
// owner's (AGENTS.md, Transcripts). Run it through s522_run.sh beside it:
//
//   S522=1 ruddr_server/tool/probes/s522_run.sh .
//
// Each stream's records are timed read by read, without a change to the
// server: its reads of the records' files through IOOverrides, which
// time each read where the server makes it; the places of the server's
// one bound on files read at once (filesBound) through a pool that times
// each wait and hold, and names the record, so the chat, each place read
// first; git through a stand-in that times each run, then
// runs git; and each record's arrival on the stream. Beside them, what
// the server's isolate spent, from the VM's CPU samples, and what the
// process and the cgroup it runs in spent and waited for a CPU, from
// Linux's own counts (/proc/self/stat, the cgroup's cpu.stat and
// cpu.pressure). After each stream, the files it read are read again
// with no stream open: synchronously, for their bytes and parse alone,
// then as the server reads them, through dart:io's IO service, one after
// another and as many at once as the server's bound lets. Then a third
// stream, untimed, times only the records' arrival, each chat's build and
// what the process spent: what the timing itself costs.
//
// `S522_REPS` sets how many restarts each world is timed over, 3 unset;
// `S522_GAP` the seconds between a device's first stream and its next,
// 60 unset; `S522_MIB` each chat's transcript size, 1 MiB unset, and
// `S522_LONG_MIB` the coordinator's, 8 unset; `S522_LINKED` the share of
// decisions that link commits, 1 to 4 each, 0.7 unset; `S522_COMMITS` the
// made-up repository's commits, 2172 unset; `S522_ENTRY` the size of each
// entry that fills a thread, 600 bytes unset; `S522_CELLS` the cells
// timed, `alone`, `device` or both, both unset. Unset `S522`, it skips.
@Timeout.none
library;

import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:developer' show Service;
import 'dart:io';
import 'dart:isolate' as isolates;
import 'dart:math' as math;
import 'dart:mirrors';

import 'package:pool/pool.dart';
import 'package:ruddr_server/src/decisions/decision_markdown.dart'
    show decisionBlocks;
import 'package:ruddr_server/src/files_at_once.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/timing/call_times.dart';
import 'package:ruddr_server/src/timing/model_build.dart';
import 'package:ruddr_server/src/transcripts/chat_map.dart';
import 'package:test/test.dart';
// The VM's service, as package:test runs it: its CPU samples.
// ignore: depend_on_referenced_packages
import 'package:vm_service/vm_service.dart';
// ignore: depend_on_referenced_packages
import 'package:vm_service/vm_service_io.dart';

import '../../test/chats/support/model_world.dart';
import '../../test/integration/test_tools/serverpod_test_tools.dart';
import '../../test/reviews/support/review_repos.dart';
import '../../test/support/executables.dart';
import '../../test/team/support/team_support.dart';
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

/// The records of each chat the owner's desktop's stream built at 17:13Z
/// on 2026-12-18, as the server's call-times counted them: its decisions,
/// its pages, and the reviews among those pages. The coordinator's first;
/// the 24 chats with none after the 17 listed.
const _shapes = [
  (decisions: 217, pages: 109, reviews: 3),
  (decisions: 19, pages: 2, reviews: 0),
  (decisions: 15, pages: 13, reviews: 0),
  (decisions: 8, pages: 7, reviews: 0),
  (decisions: 8, pages: 5, reviews: 0),
  (decisions: 8, pages: 2, reviews: 0),
  (decisions: 2, pages: 6, reviews: 0),
  (decisions: 2, pages: 1, reviews: 0),
  (decisions: 1, pages: 1, reviews: 0),
  (decisions: 1, pages: 0, reviews: 0),
  (decisions: 0, pages: 5, reviews: 0),
  (decisions: 0, pages: 3, reviews: 0),
  (decisions: 0, pages: 2, reviews: 0),
  (decisions: 0, pages: 2, reviews: 0),
  (decisions: 0, pages: 1, reviews: 0),
  (decisions: 0, pages: 1, reviews: 0),
  (decisions: 0, pages: 1, reviews: 0),
];
const _chats = 41;

/// The sizes of the server's decisions' `thread.jsonl` in the
/// coordinator's project, in bytes, at each percentile from 0 to 100
/// (stat, 2026-12-18).
final _decisionThreads = _sizes(
  '78 154 160 160 160 168 175 175 175 175 175 175 175 180 184 198 215 '
  '230 233 233 233 233 235 235 243 244 247 247 247 257 259 259 259 '
  '259 259 266 266 271 287 303 303 304 309 314 316 316 319 325 328 '
  '335 340 364 386 397 409 431 460 472 491 512 544 557 607 615 646 '
  '671 691 724 776 807 878 916 940 1000 1061 1094 1129 1186 1283 1351 '
  '1385 1549 1623 1677 1731 1845 2086 2197 2362 2469 2552 2685 2930 '
  '3011 3188 3381 3591 4516 5140 7138 12797',
);

/// The sizes of their latest versions' `v<N>.md`, as [_decisionThreads].
final _decisionVersions = _sizes(
  '218 294 307 317 334 342 349 358 375 390 409 421 431 443 460 467 '
  '475 502 506 514 518 527 538 545 552 569 579 596 605 615 633 637 '
  '657 688 695 714 720 738 753 763 775 783 794 802 818 837 840 845 '
  '852 867 870 887 893 906 925 941 951 961 970 993 1003 1018 1048 '
  '1061 1072 1080 1111 1122 1131 1152 1188 1203 1215 1234 1253 1269 '
  '1298 1315 1345 1403 1430 1468 1508 1540 1560 1632 1709 1746 1770 '
  '1816 1866 1977 2060 2141 2258 2474 2648 3070 3646 5272 5970',
);

/// The captures of the 20 of its 507 decisions that hold any (stat).
const _captures = [1, 1, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 4, 6, 6, 8];

/// The sizes of the `thread.jsonl` of each of its pages but its reviews,
/// in order (stat).
final _pageThreads = _sizes(
  '66 116 116 116 116 120 120 120 120 120 120 120 120 120 120 120 125 '
  '125 135 135 135 232 232 236 236 236 236 236 240 246 356 361 506 '
  '762 874 1588 1625 1694 1701 1702 1779 1819 1855 1864 1981 2128 '
  '2246 2272 2285 2374 2517 2544 2852 2877 2963 2985 3043 3056 3113 '
  '3154 3158 3891 4201 5049 5133 5142 5448 5523 5535 5623 5782 6363 '
  '6799 6831 7038 7426 7567 7691 7908 7969 8049 8303 9169 9425 9557 '
  '9628 9688 10293 10293 10325 11200 11328 11654 12331 12534 13145 '
  '13148 13993 14893 15781 17497 18015 23878 25741 30316 38667',
);

/// The sizes of its 3 reviews' threads (stat).
const _reviewThreads = [60275, 257014, 2960473];

/// The numbers [text] holds, apart by spaces.
List<int> _sizes(String text) => [
  for (final size in text.split(' ')) int.parse(size),
];

int _env(String name, int unset) =>
    int.tryParse(Platform.environment[name] ?? '') ?? unset;

double _envShare(String name, double unset) =>
    double.tryParse(Platform.environment[name] ?? '') ?? unset;

/// The size at [place], 0 to 1, among [percentiles], between the two
/// percentiles around it.
int _sizeAt(List<int> percentiles, double place) {
  final at = place.clamp(0, 1) * (percentiles.length - 1);
  final below = at.floor();
  final above = math.min(below + 1, percentiles.length - 1);
  return (percentiles[below] +
          (percentiles[above] - percentiles[below]) * (at - below))
      .round();
}

/// Neutral words, [length] characters of them.
String _filler(int length) {
  const words = 'The tide chart of bay seven reads high water at dawn. ';
  final text = StringBuffer();
  while (text.length < length) {
    text.write(words);
  }
  return text.toString().substring(0, math.max(0, length));
}

void main() {
  final runs = Platform.environment['S522'] == '1';
  final reps = _env('S522_REPS', 3);
  final gap = Duration(seconds: _env('S522_GAP', 60));
  final mib = _env('S522_MIB', 1);
  final longMib = _env('S522_LONG_MIB', 8);
  final linked = _envShare('S522_LINKED', 0.7);
  final commits = _env('S522_COMMITS', 2172);
  final entrySize = _env('S522_ENTRY', 600);
  final cells = Platform.environment['S522_CELLS'] ?? 'alone,device';
  final clock = Stopwatch()..start();
  // ignore: avoid_print
  void say(String line) => print('S522 ${clock.elapsedMilliseconds} $line');

  withServerpod('S522 probe', (builder, _) {
    test(
      "times each device stream's records, read by read",
      () async {
        final data = await Directory.systemTemp.createTemp('s522.');
        addTearDown(() => data.delete(recursive: true));
        final maps = '${data.path}/maps';
        final times = '${data.path}/call-times';
        final pool = _TimedPool();
        final git = _TimingGit('${data.path}/git');
        final io = _TimedIO();
        final cpu = await _Cpu.connect();
        say(cpu.state);
        final machine = _Machine.find();
        say(machine.state);

        // Each server started in [io]'s zone, so that every read of a
        // record's file it makes is timed while a stream is, the stream's
        // own and what the server does beside it.
        Future<ModelWorld> start({ModelWorld? after}) =>
            IOOverrides.runWithIOOverrides(
              () => ModelWorld.start(
                builder,
                after: after,
                files: pool,
                git: git.path,
                maps: MapKeeper(directory: maps),
                times: CallTimes(folder: times),
                // Each read of a chat's recorded lines timed whole, with
                // who asked for it, while a stream is.
                recordedLinesRead: (chatId, read) {
                  final ledger = io.ledger;
                  if (ledger == null) return read();
                  final began = ledger.now;
                  final stack = StackTrace.current;
                  final index = ledger.asks.length;
                  ledger.asks.add((
                    chatId: chatId,
                    stack: stack,
                    began: began,
                    ended: null,
                  ));
                  return ledger.track(
                    read().whenComplete(() {
                      ledger.asks[index] = (
                        chatId: chatId,
                        stack: stack,
                        began: began,
                        ended: ledger.now,
                      );
                    }),
                  );
                },
              ),
              io,
            );

        // The project's repository, on the same disk as the server's
        // data, with as many commits as this one's.
        final repository = await gitRepository(
          name: 'atlas',
          within: data.path,
        );
        final shas = await _history(repository, commits);
        say('repository commits=${shas.length}');

        var last = await start();
        final ids = <int>[];
        final made = _Made();

        /// Makes chat [index] shaped as [_shapes] has it, or with no
        /// records past them.
        Future<void> makeChat(int index) async {
          final shape = index < _shapes.length
              ? _shapes[index]
              : (decisions: 0, pages: 0, reviews: 0);
          final world = last.world;
          final chat = await world.coordinatorInRepository(repository);
          ids.add(chat.chatId);
          final path = '${data.path}/chat-$index.jsonl';
          await writeLargeTranscript(
            path,
            mib: index == 0 ? longMib : mib,
            endedAgo: Duration(minutes: index + 2),
          );
          await world.chats.labelSession(
            chat.agent.id,
            sessionId: 's522-$index',
            path: path,
          );
          while (!(await world.chats.transcripts.transcriptsOf(
            chat.chatId,
          )).any((row) => row.path == path)) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
          }
          await _records(
            world: last,
            chat: chat,
            index: index,
            shape: shape,
            repository: repository,
            shas: shas,
            linked: linked,
            entrySize: entrySize,
            made: made,
          );
        }

        /// Restarts the server and waits for its warming to keep every
        /// chat's turn, as a server running before a device connects.
        Future<ModelWorld> restart() async {
          await last.close();
          last = await start(after: last);
          await last.chats.list.ready;
          // In [io]'s zone too, as the server it started is: what the
          // warming reads while a stream is open is timed with the rest,
          // a turn it serves that asks for recorded lines included.
          IOOverrides.runWithIOOverrides(last.chats.warming.start, io);
          await last.chats.warming.warmed.timeout(const Duration(minutes: 30));
          return last;
        }

        /// Opens a device's stream on [world] and times its records read
        /// by read till each of [chats] has its records, then till every
        /// read it times that began meanwhile has ended, then closes it.
        /// Not [timed], it times only the records' arrival, each chat's
        /// build and what the process spent: no read, place, ask or lag,
        /// as the server runs with no probe beside it.
        Future<_Run> stream(
          ModelWorld world,
          List<int> chats, {
          bool timed = true,
        }) async {
          final ledger = _Ledger(world.world.directory, made);
          final since = ledger.openedWall = DateTime.now();
          final cpuFrom = await cpu.now();
          final machineFrom = machine.now();
          if (timed) {
            pool.ledger = ledger;
            io.ledger = ledger;
          }
          final lag = _Lag();
          if (timed) lag.start(ledger);
          final arrived = Completer<void>();
          final wanted = {...chats};
          void heard(ChatModelEvent event) {
            final at = ledger.now;
            final chatId = event.chatId;
            if (chatId == null || !wanted.contains(chatId)) return;
            switch (event.kind) {
              case ChatModelEventKind.model:
                ledger.models[chatId] ??= at;
                if (!(event.model!.follows ?? const []).contains(
                  ChatModelPart.records,
                )) {
                  ledger.recordsIn[chatId] ??= at;
                }
              case ChatModelEventKind.decision:
                ledger.decisions[event.decision!.decision.id!] ??= at;
              case ChatModelEventKind.page:
                ledger.pages[event.page!.page.id!] ??= at;
              case ChatModelEventKind.follows
                  when event.before == null &&
                      event.fillKey == null &&
                      !(event.follows ?? const []).contains(
                        ChatModelPart.records,
                      ):
                ledger.recordsIn[chatId] ??= at;
              case ChatModelEventKind.gone:
                if (!arrived.isCompleted) {
                  arrived.completeError(StateError('chat $chatId went'));
                }
              default:
            }
            if (wanted.every(ledger.recordsIn.containsKey) &&
                !arrived.isCompleted) {
              arrived.complete();
            }
          }

          StreamSubscription<ChatModelEvent>? subscription;
          try {
            IOOverrides.runWithIOOverrides(() {
              subscription = world.models
                  .watch(view: desktop)
                  .listen(
                    heard,
                    onError: (Object error, StackTrace stack) {
                      if (!arrived.isCompleted) {
                        arrived.completeError(error, stack);
                      }
                    },
                    onDone: () {
                      if (!arrived.isCompleted) {
                        arrived.completeError(
                          StateError('the stream closed before its records'),
                        );
                      }
                    },
                  );
            }, io);
            await arrived.future.timeout(const Duration(minutes: 20));
            ledger.took = ledger.now;
            ledger.tookWall = DateTime.now();
            // What began before every record came, and what it began,
            // timed to its end: the recorded lines asked last included.
            await ledger.drained().timeout(const Duration(minutes: 5));
            ledger.drainedAt = ledger.now;
            ledger.drainedWall = DateTime.now();
          } finally {
            lag.stop();
            pool.ledger = null;
            io.ledger = null;
            await subscription?.cancel();
          }
          final machineTo = machine.now();
          final cpuTo = await cpu.now();
          await world.models.times?.flush();
          final builds = await CallTimes.readBuilds(times, since: since);
          return _Run(
            ledger,
            lag,
            builds: [
              for (final (at: _, :build) in builds)
                if (wanted.contains(build.chatId)) build,
            ],
            gitRuns: await git.runsSince(since),
            cpu: await cpu.between(cpuFrom, cpuTo),
            machine: _machineBetween(machineFrom, machineTo),
          );
        }

        /// Times [reps] restarts' streams, a device's first and its next
        /// [gap] after, each as [cell].
        Future<void> timeStreams(String cell) async {
          for (var rep = 0; rep < reps; rep++) {
            final world = await restart();
            final before = await _filesOf(world.world.directory);
            final first = await stream(world, ids);
            first.report(
              say,
              'cell=$cell rep=$rep stream=first',
              ids.first,
              chats: ids,
            );
            await world.chats.warming.caughtUp.timeout(
              const Duration(minutes: 5),
            );
            await _replay(
              say,
              'cell=$cell rep=$rep stream=first',
              first.ledger,
              machine,
            );
            await Future<void>.delayed(gap);
            final next = await stream(world, ids);
            next.report(
              say,
              'cell=$cell rep=$rep stream=next',
              ids.first,
              chats: ids,
            );
            await world.chats.warming.caughtUp.timeout(
              const Duration(minutes: 5),
            );
            await _replay(
              say,
              'cell=$cell rep=$rep stream=next',
              next.ledger,
              machine,
            );
            // The same again, untimed: what the timing itself costs.
            await Future<void>.delayed(gap);
            final bare = await stream(world, ids, timed: false);
            bare.report(
              say,
              'cell=$cell rep=$rep stream=bare',
              ids.first,
              chats: ids,
            );
            await world.chats.warming.caughtUp.timeout(
              const Duration(minutes: 5),
            );
            say(
              'cell=$cell rep=$rep stream=quiet '
              '${await _quiet(world, ids.first, made)}',
            );
            final after = await _filesOf(world.world.directory);
            say(
              'cell=$cell rep=$rep records changed between streams='
              '${_changed(before, after)} of ${before.length} files',
            );
          }
        }

        // The coordinator's chat alone.
        await makeChat(0);
        say('made cell=alone ${made.summary()}');
        if (cells.contains('alone')) await timeStreams('alone');

        if (!cells.contains('device')) return last.close();
        // The device's 41 chats.
        for (var index = 1; index < _chats; index++) {
          await makeChat(index);
        }
        say('made cell=device chats=${ids.length} ${made.summary()}');
        await timeStreams('device');
        await last.close();
      },
      skip: runs ? null : 'S522 is unset',
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// What the coordinator's records cost read one at a time with no
/// stream open: its recorded lines once, then each decision's standing,
/// each with its own commits' read, then each page's.
Future<String> _quiet(ModelWorld world, int coordinator, _Made made) async {
  final decisions = world.world.decisions;
  final watch = Stopwatch()..start();
  final lines = await decisions.chatLinesOf(coordinator);
  final linesMs = watch.elapsedMicroseconds / 1000;
  watch.reset();
  for (final id in made.decisionsOf[0] ?? const <int>[]) {
    await decisions.standing(id);
  }
  final decisionsMs = watch.elapsedMicroseconds / 1000;
  watch.reset();
  for (final id in made.pagesOf[0] ?? const <int>[]) {
    await decisions.pages.standing(id);
  }
  final pagesMs = watch.elapsedMicroseconds / 1000;
  return 'linesMs=${linesMs.toStringAsFixed(1)} lines=${lines.length} '
      'decisionsMs=${decisionsMs.toStringAsFixed(1)} '
      'decisions=${made.decisionsOf[0]?.length ?? 0} '
      'pagesMs=${pagesMs.toStringAsFixed(1)} '
      'pages=${made.pagesOf[0]?.length ?? 0}';
}

/// Commits [count] made-up commits on [repository]'s main, a file of
/// notes changed in each, in one run of git's fast-import, and returns
/// every commit's hash, the oldest first.
Future<List<String>> _history(String repository, int count) async {
  Future<String> gitOut(List<String> args, {String? input}) async {
    final process = await Process.start('git', ['-C', repository, ...args]);
    if (input != null) process.stdin.write(input);
    await process.stdin.close();
    final out = await process.stdout.transform(utf8.decoder).join();
    final err = await process.stderr.transform(utf8.decoder).join();
    if (await process.exitCode != 0) throw StateError('git $args: $err');
    return out;
  }

  final first = (await gitOut(['rev-parse', 'main'])).trim();
  final stream = StringBuffer();
  final at = DateTime.utc(2026, 10, 1).millisecondsSinceEpoch ~/ 1000;
  for (var n = 1; n <= count; n++) {
    final message = 'feat: Chart bay $n of the atlas\n';
    final notes = 'Bay $n\n\n${_filler(400 + n % 900)}\n';
    stream
      ..writeln('commit refs/heads/main')
      ..writeln('committer Atlas <atlas@example.com> ${at + n * 900} +0000')
      ..writeln('data ${utf8.encode(message).length}')
      ..write(message)
      ..writeln(n == 1 ? 'from $first' : '')
      ..writeln('M 644 inline notes/bay-${n % 400}.md')
      ..writeln('data ${utf8.encode(notes).length}')
      ..write(notes)
      ..writeln();
  }
  await gitOut(['fast-import', '--quiet'], input: stream.toString());
  await gitOut(['reset', '-q', '--hard', 'main']);
  return LineSplitter.split(
    await gitOut(['rev-list', '--reverse', 'main']),
  ).toList();
}

/// What the probe made, and where each record's files are, by the folder
/// that holds them under the server's data.
final class _Made {
  var decisions = 0;
  var pages = 0;
  var reviews = 0;
  var linkedDecisions = 0;
  var links = 0;
  var threadBytes = 0;

  /// Each record folder's chat, by its path from the data directory, as
  /// `decisions/3/atlas-0-12/p1`.
  final chatOf = <String, int>{};

  /// Each chat's decisions and pages, by its place among the chats made.
  final decisionsOf = <int, List<int>>{};
  final pagesOf = <int, List<int>>{};

  String summary() =>
      'decisions=$decisions pages=$pages reviews=$reviews '
      'linked=$linkedDecisions links=$links threadBytes=$threadBytes';
}

/// Makes [shape]'s records on [chat], chat [index]: its pages, its reviews
/// and its decisions, the decisions its pages' questions, each thread
/// filled to a size drawn from the server's.
Future<void> _records({
  required ModelWorld world,
  required Teammate chat,
  required int index,
  required ({int decisions, int pages, int reviews}) shape,
  required String repository,
  required List<String> shas,
  required double linked,
  required int entrySize,
  required _Made made,
}) async {
  final decisions = world.world.decisions;
  final pages = world.world.pages;
  final directory = world.world.directory;
  final topics = <String>[];

  // Its reviews, each of a local branch of its own.
  for (var review = 0; review < shape.reviews; review++) {
    await commitChanges(
      repository,
      'feat: Tide tables for harbor $review',
      branch: 'tide-$index-$review',
      at: '2026-12-0${review + 1}T09:00:00Z',
      files: {'tides/harbor-$review.md': '# Harbor $review\n\nHigh water.\n'},
    );
    await gitIn(repository, ['checkout', '-q', 'main']);
    await decisions.reviews.openFor(
      chat.token,
      null,
      cwd: repository,
      branch: 'tide-$index-$review',
    );
  }
  // Its pages.
  for (var page = 0; page < shape.pages - shape.reviews; page++) {
    final topic = 'atlas-$index-$page';
    final file = File('$repository/pages/$topic.html');
    await file.parent.create(recursive: true);
    await file.writeAsString(
      '<!doctype html><html><body><h1 id="t">Atlas $index $page</h1>'
      '<p>The chart of bay $page.</p></body></html>\n',
    );
    await pages.open(chat.token, file: file.path, topic: topic);
    topics.add(topic);
  }
  // Its decisions: its pages' questions, two or so to a page, or the
  // chat's own with no page.
  for (var decision = 0; decision < shape.decisions; decision++) {
    final place = shape.decisions == 1
        ? 0.5
        : (decision * 37 % shape.decisions) / (shape.decisions - 1);
    final size = _sizeAt(_decisionVersions, place);
    final topic = topics.isEmpty
        ? 'tide-$index'
        : topics[decision % topics.length];
    final head =
        '# Which tide table does harbor $decision read?\n'
        '## A. The morning one {rec}\n';
    const middle = '\n## B. The evening one\n';
    final room = math.max(20, size - head.length - middle.length);
    final line = await decisions.open(
      chat.token,
      topic: topic,
      kind: DecisionKind.one,
      waits: true,
      markdown: '$head${_filler(room ~/ 2)}$middle${_filler(room - room ~/ 2)}',
      pageOn: topics.isEmpty ? null : '#t',
    );
    final id = line.split(' ').first;
    if ((decision * 0.618033988749895) % 1 < linked) {
      await decisions.settle(chat.token, id, ['A']);
      final count = 1 + decision % 4;
      final linkedShas = [
        for (var commit = 0; commit < count; commit++)
          shas[(index * 997 + decision * 131 + commit * 17) % shas.length],
      ];
      await decisions.link(chat.token, id, {...linkedShas}.toList());
      made
        ..linkedDecisions += 1
        ..links += {...linkedShas}.length;
    }
  }
  made
    ..decisions += shape.decisions
    ..pages += shape.pages
    ..reviews += shape.reviews;

  // Each thread filled to its size with your notes' replies, as the
  // agent's long answers fill the server's: a note and its reply written
  // once, then that reply's entry again, its words neutral filler.
  // The project's rows, of every chat in it: this chat's alone.
  final rows = [
    for (final row in await world.world.rowsOf(chat))
      if (row.chatId == chat.chatId) row,
  ];
  made.decisionsOf[index] = [for (final row in rows) row.id!];
  for (final (number, row) in rows.indexed) {
    final folder = 'decisions/${row.projectId}/${row.topic}/${row.code}';
    made.chatOf[folder] = index;
    final target = _sizeAt(
      _decisionThreads,
      rows.length == 1 ? 0.5 : number / (rows.length - 1),
    );
    final thread = File('$directory/$folder/thread.jsonl');
    if ((thread.existsSync() ? thread.lengthSync() : 0) < target) {
      await decisions.note(row.id!, version: 1, pin: 'A', text: 'Why A?');
      await decisions.reply(
        chat.token,
        '${row.topic}/${row.code}',
        'n1',
        'S522 reply.',
      );
      await _fill(thread, target, entrySize);
    }
    made.threadBytes += thread.lengthSync();
    // Its captures, as the server's few that hold any.
    if (number % 25 == 7) {
      final captures = Directory('$directory/$folder/captures');
      await captures.create(recursive: true);
      for (var n = 0; n < _captures[(number ~/ 25) % _captures.length]; n++) {
        await File('${captures.path}/A-$n.png').writeAsBytes([137, 80, 78]);
      }
    }
  }
  final pageRows = [
    for (final row in await world.world.pageRowsOf(chat))
      if (row.chatId == chat.chatId) row,
  ];
  made.pagesOf[index] = [for (final row in pageRows) row.id!];
  final plain = [
    for (final row in pageRows)
      if (row.kind != PageKind.review) row,
  ];
  final reviewRows = [
    for (final row in pageRows)
      if (row.kind == PageKind.review) row,
  ];
  String? template;
  for (final (number, row) in [...plain, ...reviewRows].indexed) {
    final folder = 'pages/${row.projectId}/${row.topic}';
    made.chatOf[folder] = index;
    final review = row.kind == PageKind.review;
    final target = review
        ? _reviewThreads[reviewRows.indexOf(row) % _reviewThreads.length]
        : index == 0
        ? _pageThreads[(number * (_pageThreads.length - 1)) ~/
              math.max(1, plain.length - 1)]
        : _sizeAt(_pageThreads, (number + 0.5) / plain.length * 0.95);
    final thread = File('$directory/$folder/thread.jsonl');
    if ((thread.existsSync() ? thread.lengthSync() : 0) < target) {
      if (review) {
        // A review's thread holds its notes on lines and their replies:
        // the replies of a page's, which read as any reply.
        template ??= await _pageReply(world, chat, plain);
        if (template != null) {
          await thread.parent.create(recursive: true);
          await thread.writeAsString('$template\n', mode: FileMode.append);
        }
      } else {
        await pages.note(
          row.id!,
          version: 1,
          path: '#t',
          element: '<h1 id="t">Atlas</h1>',
          text: 'Is this the chart?',
        );
        await pages.sendNotes(row.id!);
        await pages.reply(chat.token, '${row.topic}/n1', 'S522 reply.');
        template ??= _lastLineOf(thread);
      }
      await _fill(thread, target, entrySize);
    }
    made.threadBytes += thread.existsSync() ? thread.lengthSync() : 0;
  }
}

/// A page reply's entry, as a line of its thread: the last line of the
/// thread of [plain]'s first page, or of one made for it on [chat] when
/// it has none.
Future<String?> _pageReply(
  ModelWorld world,
  Teammate chat,
  List<Page> plain,
) async {
  if (plain.isEmpty) return null;
  final row = plain.first;
  final thread = File(
    '${world.world.directory}/pages/${row.projectId}/${row.topic}/'
    'thread.jsonl',
  );
  return _lastLineOf(thread);
}

String? _lastLineOf(File thread) {
  if (!thread.existsSync()) return null;
  final lines = [
    for (final line in thread.readAsLinesSync())
      if (line.trim().isNotEmpty) line,
  ];
  return lines.isEmpty ? null : lines.last;
}

/// Fills [thread] to [target] bytes with its last entry again, a reply,
/// each with an id of its own and [entrySize] characters of filler in
/// place of its words.
Future<void> _fill(File thread, int target, int entrySize) async {
  final last = _lastLineOf(thread);
  if (last == null) return;
  final entry = jsonDecode(last) as Map<String, Object?>;
  final words = [
    for (final MapEntry(:key, :value) in entry.entries)
      if (value is String && value.contains('S522')) key,
  ];
  if (words.isEmpty) return;
  var size = thread.lengthSync();
  final text = StringBuffer();
  if (!thread.readAsStringSync().endsWith('\n')) text.write('\n');
  var next = 1000;
  while (size < target) {
    final bare =
        utf8
            .encode(jsonEncode({...entry, 'id': 'n$next', words.first: ''}))
            .length +
        1;
    final room = math.max(16, math.min(entrySize, target - size - bare));
    final line =
        '${jsonEncode({...entry, 'id': 'n${next++}', words.first: _filler(room)})}\n';
    text.write(line);
    size += utf8.encode(line).length;
  }
  await thread.writeAsString(text.toString(), mode: FileMode.append);
}

/// Each record file's size and time under [directory]'s decisions and
/// pages, by its path.
Future<Map<String, (int, DateTime)>> _filesOf(String directory) async {
  final files = <String, (int, DateTime)>{};
  for (final root in ['decisions', 'pages']) {
    final folder = Directory('$directory/$root');
    if (!folder.existsSync()) continue;
    await for (final entry in folder.list(recursive: true)) {
      if (entry is! File) continue;
      final stat = await entry.stat();
      files[entry.path] = (stat.size, stat.modified);
    }
  }
  return files;
}

int _changed(
  Map<String, (int, DateTime)> before,
  Map<String, (int, DateTime)> after,
) => [
  for (final path in {...before.keys, ...after.keys})
    if (before[path] != after[path]) path,
].length;

/// What a records file read reads, by its path.
enum _Kind {
  decisionThread('decision thread'),
  decisionVersion('decision version'),
  decisionCode('decision code'),
  decisionCaptures('decision captures'),
  decisionMark('decision addresses mark'),
  pageThread('page thread'),
  pageVersion('page version');

  const _Kind(this.label);

  final String label;
}

/// One read of a record's file, as a stream made it: when it was asked,
/// what it took till its bytes or lines were in hand, and for a thread,
/// what parsing its lines took after.
final class _Read {
  _Read(this.kind, this.op, this.path, this.stack, this.asked);

  final _Kind kind;
  final String op;
  final String path;
  final StackTrace stack;
  final Duration asked;
  Duration? done;
  Duration? parseBegan;
  Duration? parseEnded;

  Duration get io => (done ?? asked) - asked;
  Duration? get parse => parseEnded == null ? null : parseEnded! - parseBegan!;
}

/// One use of a place of the server's bound on files read at once, and
/// the record file it read first, which names its record and its chat.
final class _Place {
  _Place(this.stack, this.asked);

  final StackTrace stack;
  final Duration asked;
  Duration? began;
  Duration? ended;
  String? path;
}

/// The zone value that names the place a read is made in ([_TimedPool]).
const _placeKey = #s522Place;

/// What one stream's reads were, from its open.
final class _Ledger {
  _Ledger(this.directory, this.made);

  final String directory;
  final _Made made;
  final _clock = Stopwatch()..start();
  final reads = <_Read>[];

  /// Each read of a chat's recorded lines: its chat, who asked, when it
  /// began and when it ended.
  final asks =
      <({int chatId, StackTrace stack, Duration began, Duration? ended})>[];
  final places = <_Place>[];
  final models = <int, Duration>{};
  final recordsIn = <int, Duration>{};
  final decisions = <int, Duration>{};
  final pages = <int, Duration>{};
  Duration took = Duration.zero;

  /// When every read it times that began before [took] had ended, with
  /// those they began.
  Duration drainedAt = Duration.zero;

  /// The wall clock's times of the stream's opening, of [took] and of
  /// [drainedAt]: git's runs are timed on the wall clock, by `date` in its
  /// stand-in, so they're set against these, never against the stopwatch,
  /// which a step of the wall clock would set apart from them.
  DateTime openedWall = DateTime.now();
  DateTime? tookWall;
  DateTime? drainedWall;

  Duration get now => _clock.elapsed;

  static final _version = RegExp(r'/v[0-9]+\.md$');
  static final _code = RegExp(r'/v[0-9]+\.code\.json$');
  static final _pageVersion = RegExp(r'/v[0-9]+/version\.json$');

  /// The kind of record file at [path]; null for any other.
  _Kind? kindOf(String path) {
    if (path.startsWith('$directory/decisions/')) {
      if (path.endsWith('/thread.jsonl')) return _Kind.decisionThread;
      if (_version.hasMatch(path)) return _Kind.decisionVersion;
      if (_code.hasMatch(path)) return _Kind.decisionCode;
      if (path.endsWith('/captures')) return _Kind.decisionCaptures;
      if (path.endsWith('/addresses')) return _Kind.decisionMark;
    } else if (path.startsWith('$directory/pages/')) {
      if (path.endsWith('/thread.jsonl')) return _Kind.pageThread;
      if (_pageVersion.hasMatch(path)) return _Kind.pageVersion;
    }
    return null;
  }

  /// The chat whose record [path] is a file of; null for none made here.
  int? chatOf(String path) {
    final relative = path.substring(directory.length + 1);
    final parts = relative.split('/');
    final folder = parts.first == 'decisions'
        ? parts.take(4).join('/')
        : parts.take(3).join('/');
    return made.chatOf[folder];
  }

  _Read read(_Kind kind, String op, String path) {
    final read = _Read(kind, op, path, StackTrace.current, now);
    reads.add(read);
    // The first read made in a place names the place's record.
    if (Zone.current[_placeKey] case final _Place place) place.path ??= path;
    return read;
  }

  Future<T> timed<T>(
    _Kind kind,
    String op,
    String path,
    Future<T> Function() io,
  ) {
    final read = this.read(kind, op, path);
    return track(io().whenComplete(() => read.done = now));
  }

  /// What it times that's under way: reads, places and recorded lines.
  final _pending = <Future<void>>{};

  /// Counts [work] among what's under way till it ends, done or failed,
  /// and gives it back.
  Future<T> track<T>(Future<T> work) {
    late final Future<void> ended;
    ended = work
        .then<void>((_) {}, onError: (Object _) {})
        .whenComplete(() => _pending.remove(ended));
    _pending.add(ended);
    return work;
  }

  /// Done once all it times has ended: what was under way as it's asked,
  /// and what began meanwhile.
  Future<void> drained() async {
    while (_pending.isNotEmpty) {
      await Future.wait([..._pending]);
    }
  }
}

/// Who asked for a chat's recorded lines: the transcripts' function under
/// [stack]'s read of them.
String _askerOf(StackTrace stack) {
  final frames = [
    for (final match in RegExp(
      r'TranscriptService\.([A-Za-z_]+)',
    ).allMatches(stack.toString()))
      match.group(1)!,
  ].where((name) => name != '_recordedLinesOf').toList();
  return frames.isEmpty ? 'other' : frames.take(2).join('<');
}

/// What a read or a place was for, by who asked for it.
String _purposeOf(StackTrace stack) {
  final frames = stack.toString();
  if (frames.contains('_eachRead')) return 'recorded lines';
  if (frames.contains('standingsTogether') ||
      frames.contains('_standingRead')) {
    return 'standing';
  }
  if (frames.contains('PageService.standing')) return 'standing';
  if (frames.contains('StateService')) return 'state';
  return 'other';
}

/// Times the reads of the records' files a stream makes, where the server
/// makes them: those of any other file go as they would.
final class _TimedIO extends IOOverrides {
  /// The stream's whose reads are timed now; none between streams.
  _Ledger? ledger;

  @override
  File createFile(String path) {
    final file = super.createFile(path);
    final ledger = this.ledger;
    final kind = ledger?.kindOf(path);
    return kind == null ? file : _TimedFile(file, kind, ledger!);
  }

  @override
  Directory createDirectory(String path) {
    final directory = super.createDirectory(path);
    final ledger = this.ledger;
    final kind = ledger?.kindOf(path);
    return kind == null ? directory : _TimedDirectory(directory, kind, ledger!);
  }
}

/// A record's file, its reads timed; whatever else it does, as it would.
final class _TimedFile implements File {
  _TimedFile(this._file, this._kind, this._ledger);

  final File _file;
  final _Kind _kind;
  final _Ledger _ledger;

  @override
  String get path => _file.path;

  @override
  Future<bool> exists() => _ledger.timed(_kind, 'exists', path, _file.exists);

  @override
  Future<String> readAsString({Encoding encoding = utf8}) => _ledger.timed(
    _kind,
    'read',
    path,
    () => _file.readAsString(encoding: encoding),
  );

  @override
  Future<List<String>> readAsLines({Encoding encoding = utf8}) {
    final read = _ledger.read(_kind, 'read', path);
    return _ledger.track(
      _file.readAsLines(encoding: encoding).then((lines) {
        read.done = _ledger.now;
        return _TimedLines(lines, read, _ledger);
      }),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      reflect(_file).delegate(invocation);
}

/// A thread's lines, which time their parse: from the first line taken to
/// the last.
final class _TimedLines extends ListBase<String> {
  _TimedLines(this._lines, this._read, this._ledger);

  final List<String> _lines;
  final _Read _read;
  final _Ledger _ledger;

  @override
  int get length => _lines.length;

  @override
  set length(int length) => _lines.length = length;

  @override
  String operator [](int index) => _lines[index];

  @override
  void operator []=(int index, String value) => _lines[index] = value;

  @override
  Iterator<String> get iterator =>
      _TimedIterator(_lines.iterator, _read, _ledger);
}

final class _TimedIterator implements Iterator<String> {
  _TimedIterator(this._lines, this._read, this._ledger);

  final Iterator<String> _lines;
  final _Read _read;
  final _Ledger _ledger;

  @override
  String get current => _lines.current;

  @override
  bool moveNext() {
    _read.parseBegan ??= _ledger.now;
    final more = _lines.moveNext();
    if (!more) _read.parseEnded ??= _ledger.now;
    return more;
  }
}

/// A decision's captures' folder, its listing timed.
final class _TimedDirectory implements Directory {
  _TimedDirectory(this._directory, this._kind, this._ledger);

  final Directory _directory;
  final _Kind _kind;
  final _Ledger _ledger;

  @override
  String get path => _directory.path;

  @override
  Future<bool> exists() =>
      _ledger.timed(_kind, 'exists', path, _directory.exists);

  @override
  Stream<FileSystemEntity> list({
    bool recursive = false,
    bool followLinks = true,
  }) {
    final read = _ledger.read(_kind, 'list', path);
    final listed = Completer<void>();
    _ledger.track(listed.future);
    return _directory
        .list(recursive: recursive, followLinks: followLinks)
        .transform(
          StreamTransformer.fromHandlers(
            handleError: (error, stack, sink) {
              if (!listed.isCompleted) listed.complete();
              sink.addError(error, stack);
            },
            handleDone: (sink) {
              read.done = _ledger.now;
              if (!listed.isCompleted) listed.complete();
              sink.close();
            },
          ),
        );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      reflect(_directory).delegate(invocation);
}

/// The server's bound on files read at once, each use's wait for a place
/// and its hold timed while a stream is.
final class _TimedPool extends Pool {
  _TimedPool() : super(filesAtOnce);

  _Ledger? ledger;

  @override
  Future<T> withResource<T>(FutureOr<T> Function() callback) {
    final ledger = this.ledger;
    if (ledger == null) return super.withResource(callback);
    final place = _Place(StackTrace.current, ledger.now);
    ledger.places.add(place);
    return ledger.track(
      super.withResource(() async {
        place.began = ledger.now;
        try {
          // In a zone that names the place, so its first read names its
          // record.
          return await runZoned(callback, zoneValues: {_placeKey: place});
        } finally {
          place.ended = ledger.now;
        }
      }),
    );
  }
}

/// A git that times each of its runs, each in a file of its own, then
/// runs git.
final class _TimingGit {
  _TimingGit(this._folder) {
    Directory(_runs).createSync(recursive: true);
    writeExecutable(
      path,
      '#!/bin/sh\n'
      's=\$(date +%s%N)\n'
      'git "\$@"\n'
      'c=\$?\n'
      'e=\$(date +%s%N)\n'
      // What it ran and how many commits it was asked, in a file of its
      // own, named by its shell's pid and its start, so that no run's line
      // is written beside another's.
      'what=other\n'
      'shas=0\n'
      'for arg in "\$@"; do\n'
      '  case "\$arg" in\n'
      '    --no-walk=unsorted) what=linked ;;\n'
      '    merge-base) what=main ;;\n'
      '    *"^{commit}") shas=\$((shas + 1)) ;;\n'
      '  esac\n'
      'done\n'
      'printf \'%s %s %s %s %s\\n\' "\$s" "\$e" "\$c" "\$what" "\$shas" '
      '> \'$_runs\'/\$\$.\$s\n'
      'exit \$c\n',
    );
  }

  final String _folder;

  String get path => '$_folder/git';
  String get _runs => '$_folder/runs';

  /// The runs that ended from [since] on, those begun before it too: when
  /// each began and ended, from [since], negative for one begun before,
  /// what it ran, how many commits it was asked, and whether git failed;
  /// and how many runs' files didn't hold a whole line.
  Future<({List<_GitRun> runs, int unparsed})> runsSince(
    DateTime since,
  ) async {
    final from = since.microsecondsSinceEpoch * 1000;
    final runs = <_GitRun>[];
    var unparsed = 0;
    await for (final file in Directory(_runs).list()) {
      if (file is! File) continue;
      final line = (await file.readAsString()).trim();
      if (line.split(' ')
          case [
            final began,
            final ended,
            final code,
            final what,
            final shas,
          ]
          when [began, ended, code, shas].every(
            (field) => int.tryParse(field) != null,
          )) {
        if (int.parse(ended) < from) continue;
        runs.add((
          began: Duration(microseconds: (int.parse(began) - from) ~/ 1000),
          took: Duration(
            microseconds: (int.parse(ended) - int.parse(began)) ~/ 1000,
          ),
          what: switch (what) {
            'linked' => 'linked commits (log)',
            'main' => 'on main (merge-base)',
            _ => 'other',
          },
          shas: int.parse(shas),
          failed: code != '0',
        ));
      } else {
        unparsed++;
      }
    }
    return (runs: runs, unparsed: unparsed);
  }
}

/// One run of git, as [_TimingGit] timed it.
typedef _GitRun = ({
  Duration began,
  Duration took,
  String what,
  int shas,
  bool failed,
});

/// The server's loop's lag while a stream is: how late each tick of a
/// 5 ms timer ran.
final class _Lag {
  final lags = <Duration>[];
  Timer? _timer;

  void start(_Ledger ledger) {
    var last = ledger.now;
    _timer = Timer.periodic(const Duration(milliseconds: 5), (_) {
      final now = ledger.now;
      lags.add(now - last - const Duration(milliseconds: 5));
      last = now;
    });
  }

  void stop() => _timer?.cancel();
}

/// One stream's records, as timed.
final class _Run {
  _Run(
    this.ledger,
    this.lag, {
    required this.builds,
    required this.gitRuns,
    required this.cpu,
    required this.machine,
  });

  final _Ledger ledger;
  final _Lag lag;
  final List<ModelBuild> builds;
  final ({List<_GitRun> runs, int unparsed}) gitRuns;
  final _CpuSpent? cpu;

  /// What the process and its cgroup spent and waited for a CPU, from the
  /// stream's opening to its reads' end, as [_machineBetween] says it.
  final String machine;

  /// Says what each kind of read took, its count, median, 90th percentile,
  /// longest and total, in ms, as `S522` lines under [label]; the
  /// coordinator's chat [coordinator] apart. A read still under way when
  /// the stream's reads had drained counts as unfinished, never as one
  /// that took nothing.
  void report(
    void Function(String) say,
    String label,
    int coordinator, {
    List<int> chats = const [],
  }) {
    final ledger = this.ledger;
    say(
      '$label took=${_ms(ledger.took)} drained=${_ms(ledger.drainedAt)} '
      'chats=${ledger.recordsIn.length} '
      'decisionsCame=${ledger.decisions.length} pagesCame=${ledger.pages.length}',
    );
    // Each kind of read, by what it was for: a read whose caller its
    // stack lost, past an await, for what the look at its file before it
    // was.
    final looked = <String, List<String>>{};
    final byKind = <String, List<_Read>>{};
    final purposes = <_Read, String>{};
    for (final read in [
      ...ledger.reads,
    ]..sort((a, b) => a.asked.compareTo(b.asked))) {
      var purpose = _purposeOf(read.stack);
      final looks = looked.putIfAbsent(read.path, () => []);
      if (read.op == 'exists') {
        looks.add(purpose);
      } else if (looks.isNotEmpty) {
        final look = looks.removeAt(0);
        if (purpose == 'other') purpose = look;
      }
      purposes[read] = purpose;
      byKind
          .putIfAbsent('${read.kind.label} · ${read.op} · $purpose', () => [])
          .add(read);
    }
    for (final MapEntry(key: kind, value: reads) in byKind.entries) {
      final ended = [
        for (final read in reads)
          if (read.done != null) read,
      ];
      final parses = [for (final read in ended) ?read.parse];
      final coordinators = [
        for (final read in reads)
          if (ledger.chatOf(read.path) == 0) read,
      ];
      say(
        '$label read kind="$kind" ${_stats([for (final read in ended) read.io])}'
        '${parses.isEmpty ? '' : ' parse ${_stats(parses)}'}'
        ' unfinished=${reads.length - ended.length}'
        ' coordinator=${coordinators.length}'
        ' distinct=${{for (final read in reads) read.path}.length}',
      );
    }
    // The bound's places, by what each was for.
    final byPurpose = <String, List<_Place>>{};
    for (final place in ledger.places) {
      byPurpose.putIfAbsent(_purposeOf(place.stack), () => []).add(place);
    }
    for (final MapEntry(key: purpose, value: places) in byPurpose.entries) {
      final waits = [
        for (final place in places)
          if (place.began case final began?) began - place.asked,
      ];
      final holds = [
        for (final place in places)
          if ((place.began, place.ended) case (final began?, final ended?))
            ended - began,
      ];
      say(
        '$label place for="$purpose" wait ${_stats(waits)} '
        'hold ${_stats(holds)} unfinished=${places.length - holds.length}',
      );
    }
    var busy = 0;
    var most = 0;
    final edges = [
      for (final place in ledger.places)
        if ((place.began, place.ended) case (final began?, final ended?)) ...[
          (began, 1),
          (ended, -1),
        ],
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    for (final (_, step) in edges) {
      busy += step;
      most = math.max(most, busy);
    }
    say('$label places mostAtOnce=$most of $filesAtOnce');
    // How many of each were under way at once, on average over the stream
    // till its records came: the time each took, clipped to it, summed,
    // over the stream's.
    String atOnce(
      Iterable<(Duration, Duration?)> spans, {
      Duration? within,
    }) {
      final window = within ?? ledger.took;
      var sum = Duration.zero;
      for (final (from, to) in spans) {
        if (to == null) continue;
        final end = to < window ? to : window;
        final start = from.isNegative ? Duration.zero : from;
        if (end > start) sum += end - start;
      }
      return window == Duration.zero
          ? '?'
          : (sum.inMicroseconds / window.inMicroseconds).toStringAsFixed(1);
    }

    List<(Duration, Duration?)> placesFor(String purpose) => [
      for (final place in ledger.places)
        if (place.began case final began?
            when _purposeOf(place.stack) == purpose)
          (began, place.ended),
    ];
    List<(Duration, Duration?)> readsFor(bool Function(String) purpose) => [
      for (final MapEntry(key: read, value: of) in purposes.entries)
        if (purpose(of)) (read.asked, read.done),
    ];
    say(
      '$label atOnce '
      'placesStanding=${atOnce(placesFor('standing'))} '
      'placesLines=${atOnce(placesFor('recorded lines'))} '
      'readsStanding=${atOnce(readsFor((of) => of == 'standing'))} '
      'readsLines=${atOnce(readsFor((of) => of == 'recorded lines'))} '
      'readsOther=${atOnce(readsFor((of) => of != 'standing' && of != 'recorded lines'))} '
      // Git's on the wall clock, as its runs are timed.
      'git=${atOnce([for (final run in gitRuns.runs) (run.began, run.began + run.took)], within: ledger.tookWall?.difference(ledger.openedWall))}',
    );
    // Git's runs that ended while the stream's reads went, by what each
    // ran, those begun after its reads drained left out, on the wall clock
    // they're timed on; one begun before the stream opened counted apart,
    // as one git failed, beside the commits its decisions link; and the
    // runs' files that held no whole line.
    final byWhat = <String, List<_GitRun>>{};
    final drained = ledger.drainedWall?.difference(ledger.openedWall);
    for (final run in gitRuns.runs) {
      if (drained != null && run.began > drained) continue;
      byWhat.putIfAbsent(run.what, () => []).add(run);
    }
    if (byWhat.isEmpty) say('$label git none unparsed=${gitRuns.unparsed}');
    for (final MapEntry(key: what, value: runs) in byWhat.entries) {
      final shas = [for (final run in runs) run.shas];
      say(
        '$label git what="$what" ${_stats([for (final run in runs) run.took])} '
        'shas=${shas.fold(0, (a, b) => a + b)} linksMade=${ledger.made.links} '
        'mostShas=${shas.fold(0, math.max)} '
        'failed=${runs.where((run) => run.failed).length} '
        'unparsed=${gitRuns.unparsed} '
        'begunBefore=${runs.where((run) => run.began.isNegative).length} '
        'firstAt=${_ms(runs.map((run) => run.began).reduce((a, b) => a < b ? a : b))} '
        'lastEnd=${_ms(runs.map((run) => run.began + run.took).reduce((a, b) => a > b ? a : b))}',
      );
    }
    // Each of the coordinator's records' arrival, from its model.
    final model = ledger.models[coordinator];
    final decisionIds = {...?ledger.made.decisionsOf[0]};
    final pageIds = {...?ledger.made.pagesOf[0]};
    if (model != null) {
      final decisionBars = [
        for (final MapEntry(key: id, value: at) in ledger.decisions.entries)
          if (decisionIds.contains(id)) at - model,
      ];
      final pageBars = [
        for (final MapEntry(key: id, value: at) in ledger.pages.entries)
          if (pageIds.contains(id)) at - model,
      ];
      say(
        '$label coordinator modelAt=${_ms(model)} '
        'recordsIn=${_ms((ledger.recordsIn[coordinator] ?? ledger.took) - model)} '
        'decisionBars ${_stats(decisionBars)} pageBars ${_stats(pageBars)}',
      );
    }
    for (final build in builds) {
      if (build.chatId != coordinator) continue;
      say(
        '$label coordinator build ms=${_ms(build.took)} '
        'records=${_ms(build.of(BuildPart.records))} '
        'turn=${_ms(build.of(BuildPart.turn))} map=${_ms(build.of(BuildPart.map))} '
        'state=${_ms(build.of(BuildPart.state))} lock=${_ms(build.of(BuildPart.lock))} '
        'decisions=${build.decisions} pages=${build.pages} items=${build.items}',
      );
    }
    final withRecords = [
      for (final build in builds)
        if (build.decisions + build.pages > 0) build.of(BuildPart.records),
    ];
    final without = [
      for (final build in builds)
        if (build.decisions + build.pages == 0) build.of(BuildPart.records),
    ];
    say(
      '$label builds=${builds.length} records withRecords ${_stats(withRecords)} '
      'without ${_stats(without)}',
    );
    // Each chat with records, as made in [chats]' order: when its model and
    // its records came, its build's records part, and its places, by the
    // record each read first, beside the coordinator's: those it asked for
    // after the coordinator first asked for one wait behind the
    // coordinator's in the bound's queue, first asked first served.
    final placesOf = <int, List<_Place>>{};
    for (final place in ledger.places) {
      final path = place.path;
      final index = path == null ? null : ledger.chatOf(path);
      if (index != null) (placesOf[index] ??= []).add(place);
    }
    final coordinatorAsked = placesOf[0]
        ?.map((place) => place.asked)
        .reduce((a, b) => a < b ? a : b);
    for (final (index, chatId) in chats.indexed) {
      final records =
          (ledger.made.decisionsOf[index]?.length ?? 0) +
          (ledger.made.pagesOf[index]?.length ?? 0);
      if (records == 0) continue;
      final model = ledger.models[chatId];
      final came = ledger.recordsIn[chatId];
      final build = builds.where((build) => build.chatId == chatId).lastOrNull;
      final places = placesOf[index] ?? const <_Place>[];
      Duration? least(Iterable<Duration?> all) => all
          .whereType<Duration>()
          .fold<Duration?>(null, (a, b) => a == null || b < a ? b : a);
      Duration? most(Iterable<Duration?> all) => all
          .whereType<Duration>()
          .fold<Duration?>(null, (a, b) => a == null || b > a ? b : a);
      String at(Duration? duration) => duration == null ? '-' : _ms(duration);
      final behind = coordinatorAsked == null || index == 0
          ? 0
          : places.where((place) => place.asked > coordinatorAsked).length;
      say(
        '$label chat index=$index chatId=$chatId '
        'decisions=${ledger.made.decisionsOf[index]?.length ?? 0} '
        'pages=${ledger.made.pagesOf[index]?.length ?? 0} '
        'modelAt=${at(model)} recordsIn=${at(came)} '
        'buildRecords=${at(build?.of(BuildPart.records))} '
        'places=${places.length} '
        'askedFirst=${at(least(places.map((place) => place.asked)))} '
        'askedLast=${at(most(places.map((place) => place.asked)))} '
        'beganFirst=${at(least(places.map((place) => place.began)))} '
        'endedLast=${at(most(places.map((place) => place.ended)))} '
        'askedAfterCoordinator=$behind '
        'wait ${_stats([
          for (final place in places)
            if (place.began case final began?) began - place.asked,
        ])}',
      );
    }
    // Each read of a chat's recorded lines, timed whole, and who asked.
    final asks = ledger.asks;
    final askers = <String, int>{};
    for (final ask in asks) {
      if (ask.chatId == coordinator) {
        askers.update(
          _askerOf(ask.stack),
          (count) => count + 1,
          ifAbsent: () => 1,
        );
      }
    }
    Duration took(
      ({int chatId, StackTrace stack, Duration began, Duration? ended}) ask,
    ) => ask.ended! - ask.began;
    say(
      '$label recordedLines asks=${asks.length} '
      'chats=${{for (final ask in asks) ask.chatId}.length} '
      'unfinished=${asks.where((ask) => ask.ended == null).length} '
      'all ${_stats([
        for (final ask in asks)
          if (ask.ended != null) took(ask),
      ])}',
    );
    say(
      '$label recordedLines coordinator ${_stats([
        for (final ask in asks)
          if (ask.chatId == coordinator && ask.ended != null) took(ask),
      ])} '
      'by=${[for (final MapEntry(:key, :value) in askers.entries) '$key:$value'].join(',')}',
    );
    say('$label lag ${_stats(lag.lags)}');
    say('$label machine $machine');
    if (cpu case final cpu?) {
      for (final line in cpu.lines()) {
        say('$label cpu $line');
      }
    }
    // What the same files cost read alone, one after another, with nothing
    // else running: their bytes, and what each is parsed into.
    final paths = <_Kind, Set<String>>{};
    for (final read in ledger.reads) {
      (paths[read.kind] ??= {}).add(read.path);
    }
    for (final MapEntry(key: kind, value: of) in paths.entries) {
      var bytes = 0;
      final watch = Stopwatch()..start();
      final parse = Stopwatch();
      for (final path in of) {
        if (kind == _Kind.decisionCaptures) {
          final folder = Directory(path);
          if (folder.existsSync()) bytes += folder.listSync().length;
          continue;
        }
        final file = File(path);
        if (!file.existsSync()) continue;
        final text = file.readAsStringSync();
        bytes += text.length;
        watch.stop();
        parse.start();
        switch (kind) {
          case _Kind.decisionThread || _Kind.pageThread:
            for (final line in LineSplitter.split(text)) {
              if (line.trim().isNotEmpty) jsonDecode(line);
            }
          case _Kind.decisionVersion:
            decisionBlocks(text, DecisionKind.one, addresses: true);
          case _Kind.decisionCode || _Kind.pageVersion:
            jsonDecode(text);
          case _Kind.decisionCaptures || _Kind.decisionMark:
        }
        parse.stop();
        watch.start();
      }
      say(
        '$label alone kind="${kind.label}" files=${of.length} bytes=$bytes '
        'readMs=${_ms(watch.elapsed)} parseMs=${_ms(parse.elapsed)}',
      );
    }
  }
}

/// What the files [ledger]'s stream read cost read again as the server
/// reads them, through dart:io's IO service, once the server's warming
/// has caught up and no stream is open: each looked for, then read whole,
/// one after another, then as many at once as the server's bound lets
/// ([filesAtOnce]), each read timed from its place; with what the process
/// and its cgroup spent and waited meanwhile, as `S522` lines under
/// [label].
Future<void> _replay(
  void Function(String) say,
  String label,
  _Ledger ledger,
  _Machine machine,
) async {
  final paths = {
    for (final read in ledger.reads)
      if (read.kind != _Kind.decisionCaptures) read.path,
  }.toList();
  Future<Duration> readOne(String path) async {
    final watch = Stopwatch()..start();
    final file = File(path);
    if (await file.exists()) await file.readAsString();
    return watch.elapsed;
  }

  for (final (how, atOnce) in [
    ('one after another', 1),
    ('at once', filesAtOnce),
  ]) {
    final places = Pool(atOnce);
    final from = machine.now();
    final wall = Stopwatch()..start();
    final took = await Future.wait([
      for (final path in paths) places.withResource(() => readOne(path)),
    ]);
    wall.stop();
    final to = machine.now();
    await places.close();
    say(
      '$label replay how="$how" atOnce=$atOnce files=${paths.length} '
      'wall=${_ms(wall.elapsed)} read ${_stats(took)} '
      '${_machineBetween(from, to)}',
    );
  }
}

/// The CPU this test's isolate, the server's, spends, as the VM's own
/// profiler samples it every 1 ms: none unless the run has the VM's
/// service on (`dart test --debug`, as s522_run.sh runs it).
final class _Cpu {
  _Cpu._(this._service, this._isolate, this.state);

  final VmService? _service;
  final String? _isolate;

  /// Whether it samples, as a line says it.
  final String state;

  static Future<_Cpu> connect() async {
    final info = await Service.getInfo();
    final uri = info.serverWebSocketUri;
    final isolate = Service.getIsolateId(isolates.Isolate.current);
    if (uri == null || isolate == null) {
      return _Cpu._(null, null, 'cpu off: no VM service');
    }
    final service = await vmServiceConnectUri(uri.toString());
    addTearDown(service.dispose);
    await service.setFlag('profiler', 'true');
    await service.setFlag('profile_period', '1000');
    return _Cpu._(service, isolate, 'cpu on: the profiler every 1 ms');
  }

  /// The VM's clock now, as its samples are timed; null when it's off.
  Future<int?> now() async {
    final service = _service;
    if (service == null) return null;
    return (await service.getVMTimelineMicros()).timestamp;
  }

  /// What the isolate spent from [from] to [to], by its samples.
  Future<_CpuSpent?> between(int? from, int? to) async {
    final service = _service;
    if (service == null || from == null || to == null) return null;
    return _CpuSpent(await service.getCpuSamples(_isolate!, from, to - from));
  }
}

/// The isolate's samples of a stream, each put in the first kind of work
/// its stack holds, as [_kinds] orders them, and counted for each of
/// [_functions] it passes through.
final class _CpuSpent {
  _CpuSpent(this._samples);

  final CpuSamples _samples;

  static const _kinds = [
    ("the probe's timing", 's522_stream_records_probe'),
    ('threads read and parsed', 'ThreadFile.read'),
    ('versions and code parsed', 'decisionBlocks'),
    ('versions and code parsed', 'PageService._versionOf'),
    ('versions and code parsed', 'DecisionService._codeOf'),
    ('recorded lines made', 'chatLinesOf'),
    ('standings made', 'standingsTogether'),
    ('standings made', '_standingRead'),
    ('standings made', 'PageService.standing'),
    ('standings made', '_LinkedTogether'),
    ('turns, fills and maps', 'TranscriptService.'),
    ('turns, fills and maps', 'ChatMap'),
    ('state', 'StateService.'),
    ('models and their events', 'ChatModels'),
    ('models and their events', '_Told'),
    ('models and their events', '_ModelReads'),
    // What no server's frame holds: past an await, a sample's stack keeps
    // only what runs now.
    ('file calls sent to the IO service', '_SendPort._sendInternal'),
    ('file calls sent to the IO service', '_IOService'),
    ('git runs started', '_ProcessImpl'),
    ('IO events taken', '_EventHandler'),
    ('futures and streams', '_rootRun'),
    ('futures and streams', '_Future._'),
    ('futures and streams', '_StreamController'),
    ('futures and streams', '_BufferingStreamSubscription'),
  ];

  static const _functions = [
    'ThreadFile.read',
    'decisionBlocks',
    'chatLinesOf',
    'DecisionService._entryOf',
    'PageService._entryOf',
    'TranscriptService._servedTold',
    'TranscriptService._recordedLinesOf',
    'ChatModels',
    'jsonDecode',
    'StackTrace',
  ];

  List<String> lines() {
    final functions = _samples.functions ?? const <ProfileFunction>[];
    final labels = [for (final function in functions) _labelOf(function)];
    final servers = [
      for (final function in functions)
        (function.resolvedUrl ?? '').contains('ruddr_server/lib/'),
    ];
    final otherLeaves = <String, int>{};
    final otherServers = <String, int>{};
    final period = _samples.samplePeriod ?? 1000;
    final kinds = <String, int>{};
    final passes = <String, int>{};
    final tags = <String, int>{};
    var counted = 0;
    for (final sample in _samples.samples ?? const <CpuSample>[]) {
      final tag = sample.vmTag ?? '?';
      tags.update(tag, (count) => count + 1, ifAbsent: () => 1);
      if (tag == 'Idle') continue;
      counted++;
      final stack = [
        for (final index in sample.stack ?? const <int>[]) labels[index],
      ];
      final kind = _kinds
          .where((kind) => stack.any((frame) => frame.contains(kind.$2)))
          .firstOrNull
          ?.$1;
      kinds.update(kind ?? 'other', (count) => count + 1, ifAbsent: () => 1);
      if (kind == null && stack.isNotEmpty) {
        // What the work no kind holds is: the function it ran, and the
        // server's nearest to it.
        otherLeaves.update(
          stack.first,
          (count) => count + 1,
          ifAbsent: () => 1,
        );
        final indices = sample.stack ?? const <int>[];
        final server = [
          for (final index in indices)
            if (servers[index]) labels[index],
        ].firstOrNull;
        otherServers.update(
          server ?? 'none of the server',
          (count) => count + 1,
          ifAbsent: () => 1,
        );
      }
      for (final function in _functions) {
        if (stack.any((frame) => frame.contains(function))) {
          passes.update(function, (count) => count + 1, ifAbsent: () => 1);
        }
      }
    }
    String ms(int count) => (count * period / 1000).toStringAsFixed(0);
    return [
      'samples=$counted spentMs=${ms(counted)} periodUs=$period '
          'tags=${[for (final MapEntry(:key, :value) in tags.entries) '$key:$value'].join(',')}',
      for (final MapEntry(:key, :value) in kinds.entries)
        'kind="$key" ms=${ms(value)}',
      for (final MapEntry(:key, :value) in passes.entries)
        'through="$key" ms=${ms(value)}',
      'other ran ${_top(otherLeaves, ms)}',
      'other server ${_top(otherServers, ms)}',
    ];
  }

  /// The ten counted most in [counts], each with its time by [ms].
  static String _top(Map<String, int> counts, String Function(int) ms) => [
    for (final MapEntry(:key, :value) in ([
      ...counts.entries,
    ]..sort((a, b) => b.value.compareTo(a.value))).take(10))
      '$key=${ms(value)}',
  ].join(' | ');

  /// A function's name with what holds it: its class, or the function
  /// it's a closure of; with its script's path for one of the probe's.
  static String _labelOf(ProfileFunction function) {
    String nameOf(Object? ref) => switch (ref) {
      FuncRef(:final name, owner: ClassRef(name: final owner)) =>
        '$owner.$name',
      FuncRef(:final name, owner: FuncRef() && final owner) =>
        '${nameOf(owner)}.$name',
      FuncRef(:final name) => name ?? '?',
      NativeFunction(:final name) => 'native $name',
      _ => '$ref',
    };
    final url = function.resolvedUrl ?? '';
    return '${nameOf(function.function)}'
        '${url.contains('s522_stream_records_probe') ? ' s522_stream_records_probe' : ''}';
  }
}

String _ms(Duration duration) =>
    (duration.inMicroseconds / 1000).toStringAsFixed(1);

/// Count, median, 90th percentile, longest and total of [durations], in
/// ms.
String _stats(List<Duration> durations) {
  if (durations.isEmpty) return 'n=0';
  final sorted = [...durations]..sort();
  Duration at(double place) =>
      sorted[math.min(sorted.length - 1, (place * sorted.length).floor())];
  final total = sorted.fold(Duration.zero, (sum, one) => sum + one);
  return 'n=${sorted.length} med=${_ms(at(0.5))} p90=${_ms(at(0.9))} '
      'max=${_ms(sorted.last)} total=${_ms(total)}';
}

/// What the run's process and the cgroup it runs in spent and waited
/// for, from Linux's own counts: the process's CPU time, all its threads';
/// the cgroup's, its children's such as git's too; how long its quota
/// held it; and how long some of its threads, or all, waited for a CPU
/// (its pressure). Null for what can't be read.
final class _Machine {
  _Machine._(this._cgroup);

  /// The cgroup's folder, the guard's scope when it runs under one.
  final String? _cgroup;

  /// Whether it reads a cgroup's counts, as a line says it.
  String get state =>
      'machine cgroup=${_cgroup == null ? 'none' : 'found'} '
      'process=${File('/proc/self/stat').existsSync() ? 'found' : 'none'}';

  static _Machine find() {
    final lines = File('/proc/self/cgroup').existsSync()
        ? File('/proc/self/cgroup').readAsLinesSync()
        : const <String>[];
    final path = [
      for (final line in lines)
        if (line.startsWith('0::')) line.substring(3),
    ].firstOrNull;
    final folder = path == null ? null : '/sys/fs/cgroup$path';
    return _Machine._(
      folder != null && File('$folder/cpu.stat').existsSync() ? folder : null,
    );
  }

  /// The counts now.
  _MachineAt now() {
    final stat = _fields('$_cgroup/cpu.stat');
    final pressure = _pressure();
    final quota = _cgroup == null
        ? null
        : File('$_cgroup/cpu.max').readAsStringSync().trim().split(' ');
    return (
      atUs: DateTime.now().microsecondsSinceEpoch,
      processUs: _processUs(),
      usageUs: stat['usage_usec'],
      throttledUs: stat['throttled_usec'],
      throttled: stat['nr_throttled'],
      periods: stat['nr_periods'],
      someUs: pressure['some'],
      fullUs: pressure['full'],
      cpus: switch (quota) {
        [final max, final period] when max != 'max' =>
          int.parse(max) / int.parse(period),
        _ => null,
      },
    );
  }

  /// This process's CPU time, user and system, all its threads', in µs.
  static int? _processUs() {
    final file = File('/proc/self/stat');
    if (!file.existsSync()) return null;
    final text = file.readAsStringSync();
    // Past its name, which can hold spaces: its state, then its fields
    // from the 4th on; user time is the 14th, system the 15th, in ticks
    // of 10 ms.
    final fields = text.substring(text.lastIndexOf(')') + 2).split(' ');
    return (int.parse(fields[11]) + int.parse(fields[12])) * 10000;
  }

  Map<String, int> _fields(String path) {
    if (_cgroup == null) return const {};
    return {
      for (final line in File(path).readAsLinesSync())
        if (line.split(' ') case [final key, final value])
          key: int.parse(value),
    };
  }

  /// The cgroup's CPU pressure: how long, in µs, some of its threads
  /// waited for a CPU, and how long all did.
  Map<String, int> _pressure() {
    if (_cgroup == null) return const {};
    final file = File('$_cgroup/cpu.pressure');
    if (!file.existsSync()) return const {};
    return {
      for (final line in file.readAsLinesSync())
        if (line.split(' ') case [
          final kind,
          ...,
          final total,
        ] when total.startsWith('total='))
          kind: int.parse(total.substring('total='.length)),
    };
  }
}

typedef _MachineAt = ({
  int atUs,
  int? processUs,
  int? usageUs,
  int? throttledUs,
  int? throttled,
  int? periods,
  int? someUs,
  int? fullUs,
  double? cpus,
});

/// What [from] to [to] spent and waited, as an `S522` line's fields.
String _machineBetween(_MachineAt from, _MachineAt to) {
  String ms(int? a, int? b) =>
      a == null || b == null ? '?' : ((b - a) / 1000).toStringAsFixed(0);
  String count(int? a, int? b) => a == null || b == null ? '?' : '${b - a}';
  return 'wallMs=${ms(from.atUs, to.atUs)} '
      'processCpuMs=${ms(from.processUs, to.processUs)} '
      'cgroupCpuMs=${ms(from.usageUs, to.usageUs)} '
      'throttledMs=${ms(from.throttledUs, to.throttledUs)} '
      'throttled=${count(from.throttled, to.throttled)} '
      'periods=${count(from.periods, to.periods)} '
      'waitSomeMs=${ms(from.someUs, to.someUs)} '
      'waitAllMs=${ms(from.fullUs, to.fullUs)} '
      'quotaCpus=${from.cpus ?? '?'}-${to.cpus ?? '?'}';
}
