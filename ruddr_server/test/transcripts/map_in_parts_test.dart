import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/reads_aside.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart'
    show chatItem, typedNote;
import 'package:ruddr_server/src/transcripts/chat_map.dart' show MapRead;
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show
        claudeCommandCall,
        claudeCommandEnded,
        claudePrompt,
        claudeReply,
        claudeTurnEnd,
        codexCommandCall,
        codexCommandOutput,
        codexPrompt,
        codexReply;
import '../chats/support/link_lines.dart' show claudeOutput, claudeToolUse;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/agent_moves.dart';
import 'support/counted_reads.dart';
import 'support/fixtures.dart' show fixtureLines, scratchFolder;
import 'support/large_transcripts.dart' show writeLargeTranscript;

/// A long history's map is cut from a part of it at a time, off the server's
/// loop, each part kept as it's cut (S945): what's asked meanwhile is answered,
/// and a server stopped in the middle goes on from the last part.
void main() {
  withServerpod('A map cut a part at a time', (builder, _) {
    /// 09:00 on 20 December, [minutes] minutes on.
    DateTime at(int minutes) =>
        DateTime.utc(2026, 12, 20, 9).add(Duration(minutes: minutes));

    /// Your message and its reply in turn [n], some 500 bytes, each turn a
    /// minute.
    List<String> turnOf(int n) => [
      claudePrompt('p$n', 'Question $n.', at(n)),
      claudeReply('r$n', 'Answer $n.', at(n), tokens: 1000),
      claudeTurnEnd('e$n', at(n)),
    ];

    /// A chat of [agent]'s made at 09:00, its pages of four items, their calls'
    /// ends looked for [lookAhead] bytes ahead, its map cut from [mapPart] bytes
    /// at a time (mechanics only).
    Future<AgentMoves> chatOf(
      AgentKind agent, {
      required int mapPart,
      int lookAhead = 32 * 1024,
      String? maps,
      ReadAside? readPartsAside,
      List<ChatItem> recorded = const [],
    }) => AgentMoves.start(
      builder,
      agent: agent,
      createdAt: at(0),
      maps: maps,
      mapPart: mapPart,
      readPartsAside: readPartsAside,
      recordedLines: (_) => recorded,
      pager: (adapter) => TranscriptPager(
        adapter: adapter,
        window: 4096,
        minItems: 4,
        lookAhead: lookAhead,
      ),
    );

    /// Has [moves]' chat hold [lines] in [session], begun at [begun] (mechanics
    /// only).
    Future<void> holds(
      AgentMoves moves,
      String session,
      List<String> lines, {
      required DateTime begun,
      String source = 'startup',
    }) async {
      await moves.writes(session, lines);
      await moves.labels(
        moves.chat.agentKind,
        session,
        source: source,
        at: begun,
      );
    }

    /// What [map] counts in all: its messages, its runs and its lines alone,
    /// and its days, each with the item it starts at.
    List<Object?> countsOf(ChatMap map) => [
      map.stretches.fold<int>(0, (sum, stretch) => sum + stretch.messages),
      map.stretches.fold<int>(0, (sum, stretch) => sum + stretch.runs),
      map.stretches.fold<int>(0, (sum, stretch) => sum + stretch.lines),
      for (final day in map.days) '${day.day} at ${day.itemId}',
    ];

    /// What [page] shows: its items, each by its id, and whose turn it begins
    /// in.
    List<Object?> shownOf(ChatPage page) => [
      for (final item in page.items) item.id,
      page.lead?.yours,
    ];

    const inOneGo = 1024 * 1024;

    test(
      'Given a recorded Claude session of 497 lines in two chats, the map of one cut from 16 KiB of it at a time, the other\'s in one go, '
      'when each map is asked for, '
      'then they count the same messages, runs and lines, on the same days.',
      () async {
        final parts = await chatOf(AgentKind.claude, mapPart: 16 * 1024);
        final whole = await chatOf(AgentKind.claude, mapPart: inOneGo);
        final lines = fixtureLines('claude/loop.jsonl');
        await holds(parts, 'loop', lines, begun: at(0));
        await holds(whole, 'loop', lines, begun: at(0));

        final inParts = await parts.service.map(parts.chat.id!);
        final atOnce = await whole.service.map(whole.chat.id!);

        expect(countsOf(inParts), countsOf(atOnce));
      },
    );

    test(
      'Given a recorded Codex session of 202 lines in two chats, the map of one cut from 16 KiB of it at a time, the other\'s in one go, '
      'when each map is asked for, '
      'then they count the same messages, runs and lines, on the same days.',
      () async {
        final parts = await chatOf(AgentKind.codex, mapPart: 16 * 1024);
        final whole = await chatOf(AgentKind.codex, mapPart: inOneGo);
        final lines = fixtureLines('codex/goal.jsonl');
        await holds(parts, 'goal', lines, begun: at(0));
        await holds(whole, 'goal', lines, begun: at(0));

        final inParts = await parts.service.map(parts.chat.id!);
        final atOnce = await whole.service.map(whole.chat.id!);

        expect(countsOf(inParts), countsOf(atOnce));
      },
    );

    test(
      'Given two chats of the same two sessions, thirty turns and a reply of 20 KiB in each, paused after the 10th turn, the 40th and the last, the map of one cut from 4 KiB at a time, the other\'s in one go, '
      'when each map is asked for, '
      'then they count the same messages, runs and lines, on the same days.',
      () async {
        final recorded = [
          for (final (index, minute) in [10, 40, 60].indexed)
            chatItem(
              id: 'pause-$index',
              kind: ChatItemKind.paused,
              at: at(minute).add(const Duration(seconds: 30)),
            ),
        ];
        final parts = await chatOf(
          AgentKind.claude,
          mapPart: 4 * 1024,
          recorded: recorded,
        );
        final whole = await chatOf(
          AgentKind.claude,
          mapPart: inOneGo,
          recorded: recorded,
        );
        for (final moves in [parts, whole]) {
          await holds(moves, 's-1', [
            for (var n = 1; n <= 15; n++) ...turnOf(n),
            claudeReply('long-1', 'a' * 20 * 1024, at(15), tokens: 1000),
            for (var n = 16; n <= 30; n++) ...turnOf(n),
          ], begun: at(0));
          await holds(
            moves,
            's-2',
            [
              for (var n = 31; n <= 45; n++) ...turnOf(n),
              claudeReply('long-2', 'b' * 20 * 1024, at(45), tokens: 1000),
              for (var n = 46; n <= 60; n++) ...turnOf(n),
            ],
            begun: at(31),
            source: 'clear',
          );
        }

        final inParts = await parts.service.map(parts.chat.id!);
        final atOnce = await whole.service.map(whole.chat.id!);

        expect(countsOf(inParts), countsOf(atOnce));
      },
    );

    test(
      'Given two Codex chats that moved on to a second session, the first holding a command whose output comes 60 messages later, further than a page looks ahead, the map of one cut from 6 KiB at a time, the other\'s in one go, '
      'when each map is asked for, '
      'then each counts that command\'s run, as its page draws it (S475).',
      () async {
        Future<ChatMap> mapOf({required int mapPart}) async {
          final moves = await chatOf(
            AgentKind.codex,
            mapPart: mapPart,
            lookAhead: 1024,
          );
          await holds(moves, 's-1', [
            for (var n = 0; n < 20; n++)
              codexPrompt('b$n', 'Before $n.', at(1)),
            codexCommandCall('slow', 'make all', at(2)),
            for (var n = 0; n < 60; n++) codexReply('m$n', 'Still $n.', at(3)),
            codexCommandOutput('slow', 'Built.', at(4)),
            for (var n = 0; n < 40; n++) codexPrompt('a$n', 'After $n.', at(5)),
          ], begun: at(0));
          await holds(
            moves,
            's-2',
            [codexPrompt('next', 'Go on here.', at(9))],
            begun: at(8),
            source: 'clear',
          );
          return moves.service.map(moves.chat.id!);
        }

        final inParts = await mapOf(mapPart: 6 * 1024);
        final atOnce = await mapOf(mapPart: inOneGo);

        expect(countsOf(inParts).sublist(0, 3), [121, 1, 0]);
        expect(countsOf(atOnce).sublist(0, 3), [121, 1, 0]);
      },
    );

    test(
      'Given a chat whose one turn your note on a review began, forty commands long, its map cut from 4 KiB of it at a time, '
      'when it ends that turn with "The wording is fixed." and its map is asked for, '
      'then the map counts those words alone as a message to you (S941).',
      () async {
        final moves = await chatOf(AgentKind.claude, mapPart: 4 * 1024);
        await holds(moves, 's-1', [
          claudePrompt(
            'w1',
            typedNote([
              'harbor-review page note n3 on lib/mooring.dart:12 at 74271bd · “Can this be fixed?”',
            ]),
            at(1),
          ),
          for (var n = 0; n < 40; n++) ...[
            claudeCommandCall('c$n', 'git show HEAD~$n', at(2 + n)),
            claudeCommandEnded('c$n', '74271b$n', at(2 + n)),
          ],
        ], begun: at(0));

        await moves.writes('s-1', [
          claudeReply('r1', 'The wording is fixed.', at(50), tokens: 3000),
          claudeTurnEnd('e1', at(50)),
        ]);
        final map = await moves.service.map(moves.chat.id!);

        expect(countsOf(map).first, 1);
      },
    );

    group(
      'Given a turn whose first call\'s output comes some 60 KiB later, further than a page looks ahead, with ten replies after it, and its chat\'s map cut from 6 KiB at a time,',
      () {
        late AgentMoves moves;

        setUp(() async {
          moves = await chatOf(
            AgentKind.claude,
            mapPart: 6 * 1024,
            lookAhead: 1024,
            maps: (await scratchFolder()).path,
          );
          await holds(moves, 's-1', [
            claudePrompt('p1', 'Run the long job.', at(0)),
            claudeToolUse('job', 'Bash', {'command': 'make all'}, at(1)),
            for (var n = 0; n < 30; n++)
              claudeReply('r$n', 'Part $n. ${'a' * 2048}', at(2), tokens: 1000),
            claudeOutput('job-out', 'job', 'Built.', at(3)),
            for (var n = 30; n < 40; n++)
              claudeReply('r$n', 'Part $n. ${'a' * 2048}', at(4), tokens: 1000),
            claudeTurnEnd('e1', at(5)),
          ], begun: at(0));
        });

        test(
          'when its map is asked for, and again of a server started in its place, '
          'then that one has it kept, and cuts none of it anew.',
          () async {
            await moves.service.map(moves.chat.id!);
            await moves.service.close();
            final after = await moves.readStartedNow();

            expect(after.read, isNot(MapRead.cutAnew));
          },
        );
      },
    );

    test(
      'Given a chat whose map waits uncut under a call that still runs, some 60 KiB of replies after it, its map cut from 6 KiB at a time, '
      'when that call\'s output comes, its map is asked for, and another server starts in its place, '
      'then that one has all of it kept.',
      () async {
        final moves = await chatOf(
          AgentKind.claude,
          mapPart: 6 * 1024,
          lookAhead: 1024,
          maps: (await scratchFolder()).path,
        );
        await holds(moves, 's-1', [
          claudePrompt('p1', 'Run the long job.', at(0)),
          claudeToolUse('job', 'Bash', {'command': 'make all'}, at(1)),
          for (var n = 0; n < 30; n++)
            claudeReply('r$n', 'Part $n. ${'a' * 2048}', at(2), tokens: 1000),
        ], begun: at(0));
        await moves.service.map(moves.chat.id!);

        await moves.writes('s-1', [
          claudeOutput('job-out', 'job', 'Built.', at(3)),
        ]);
        await moves.service.map(moves.chat.id!);
        await moves.service.close();
        final after = await moves.readStartedNow();

        expect(after.read, MapRead.kept);
      },
    );

    test(
      'Given a chat of one turn, its map read, and its session\'s file then written anew with 100 turns, '
      'when its map is asked for, the server stops once a first part of it is kept, and another starts in its place, '
      'then that one goes on from what was kept.',
      () async {
        final maps = (await scratchFolder()).path;
        final parts = _PartsHeld(maps);
        final moves = await chatOf(
          AgentKind.claude,
          mapPart: 6 * 1024,
          maps: maps,
          readPartsAside: parts.read,
        );
        await holds(moves, 's-1', turnOf(1), begun: at(0));
        await moves.service.map(moves.chat.id!);
        await File(moves.pathOf('s-1')).writeAsString('');
        await moves.writes('s-1', [
          for (var n = 101; n <= 200; n++) ...turnOf(n),
        ]);

        final let = moves.service
            .map(moves.chat.id!)
            .then<Object?>((map) => map, onError: (Object error) => error);
        await untilDone(parts.reached, 'the first part to be kept');
        moves.service.stopReading();
        parts.goOn();
        await untilDone(let, 'the map to be let go');
        await moves.service.close();
        final after = await moves.readStartedNow();

        expect(after.read, MapRead.extended);
      },
    );

    group(
      'Given a chat of 100 turns, its map cut from some ten of them at a time, and held once the first of its parts is kept,',
      () {
        late AgentMoves moves;
        late _PartsHeld parts;
        late Future<ChatMap> mapped;

        setUp(() async {
          final maps = (await scratchFolder()).path;
          parts = _PartsHeld(maps);
          moves = await chatOf(
            AgentKind.claude,
            mapPart: 6 * 1024,
            maps: maps,
            readPartsAside: parts.read,
          );
          await holds(moves, 's-1', [
            for (var n = 1; n <= 100; n++) ...turnOf(n),
          ], begun: at(0));
          mapped = moves.service.map(moves.chat.id!);
          await untilDone(parts.reached, 'the first part to be kept');
        });

        group('when you open the chat, and the map then goes on,', () {
          late ChatPage beside;
          late ChatPage after;
          late ChatMap map;

          setUp(() async {
            beside = await untilDone(
              moves.service.page(moves.chat.id!),
              'the page beside the map',
            );
            parts.goOn();
            map = await untilDone(mapped, 'the map to be whole');
            after = await moves.service.page(moves.chat.id!);
          });

          test(
            'then its newest page came before the map did, as it is once the map is whole.',
            () {
              expect(shownOf(beside), shownOf(after));
            },
          );

          test('then the map counts all 200 messages.', () {
            expect(countsOf(map).first, 200);
          });
        });

        group(
          'when the server stops there, and another starts in its place and reads the map,',
          () {
            late Object? let;
            late ({ChatMap map, MapRead read}) after;

            setUp(() async {
              final answer = mapped.then<Object?>(
                (map) => map,
                onError: (Object error) => error,
              );
              moves.service.stopReading();
              parts.goOn();
              let = await untilDone(answer, 'the map to be let go');
              await moves.service.close();
              after = await moves.readStartedNow();
            });

            test('then who asked the first for it is let go.', () {
              expect(let, isA<ReadsOver>());
            });

            test('then it goes on from what was kept.', () {
              expect(after.read, MapRead.extended);
            });

            test('then it counts all 200 messages, each once.', () {
              expect(countsOf(after.map).first, 200);
            });
          },
        );
      },
    );

    /// A chat of some 3 MiB, the server's reads made aside, its map cut from
    /// [mapPart] bytes at a time (mechanics only).
    Future<AgentMoves> largeChat({required int mapPart}) async {
      final aside = ReadsAside();
      addTearDown(aside.close);
      final moves = await AgentMoves.start(
        builder,
        agent: AgentKind.claude,
        createdAt: at(0),
        readAside: aside.run,
        mapPart: mapPart,
      );
      await writeLargeTranscript(moves.pathOf('s-1'), mib: 3);
      await holds(moves, 's-1', const [], begun: at(0));
      return moves;
    }

    /// What the server's loop reads of the chats' transcripts as [moves]' map is
    /// asked for, each read's first byte and last (mechanics only).
    Future<List<({int start, int end})>> readOnLoopFor(AgentMoves moves) async {
      final reads = CountedReads(only: (path) => path.endsWith('.jsonl'));
      await reads.run(() => moves.service.map(moves.chat.id!));
      return [
        for (final (path: _, :start, :end) in reads.ranges)
          (start: start, end: end),
      ];
    }

    test(
      'Given a chat of some 3 MiB, its map cut from a megabyte at a time, and the server\'s reads made aside, '
      'when its map is asked for, '
      'then the server\'s loop reads none of the first half of it.',
      () async {
        final moves = await largeChat(mapPart: 1024 * 1024);

        final read = await readOnLoopFor(moves);

        final half = File(moves.pathOf('s-1')).lengthSync() ~/ 2;
        expect(read.where((range) => range.start < half), isEmpty);
      },
    );

    test(
      'Given a chat of some 3 MiB, its map read, and the server\'s reads made aside, '
      'when its agent writes a reply of 2 MiB and its map is asked for, '
      'then the server\'s loop reads none of that reply\'s first half.',
      () async {
        final moves = await largeChat(mapPart: 4 * 1024 * 1024);
        await moves.service.map(moves.chat.id!);
        final file = File(moves.pathOf('s-1'));
        final before = file.lengthSync();
        await moves.writes('s-1', [
          claudeReply(
            'long',
            'a' * 2 * 1024 * 1024,
            DateTime.now(),
            tokens: 40000,
          ),
        ]);

        final read = await readOnLoopFor(moves);

        final half = (before + file.lengthSync()) ~/ 2;
        expect(
          read.where((range) => range.end > before && range.start < half),
          isEmpty,
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// What reads the parts a map is cut from, each on the loop, held from the
/// moment one of them is kept in the folder [maps] until [goOn] (mechanics
/// only).
final class _PartsHeld {
  _PartsHeld(this.maps);

  final String maps;
  final _reached = Completer<void>();
  final _goesOn = Completer<void>();

  /// Done once a read is held.
  Future<void> get reached => _reached.future;

  void goOn() => _goesOn.complete();

  Future<R> read<R>(FutureOr<R> Function() read) async {
    final kept = Directory(
      maps,
    ).listSync().any((file) => file.path.endsWith('.json'));
    if (kept) {
      if (!_reached.isCompleted) _reached.complete();
      await untilDone(_goesOn.future, 'the map to go on');
    }
    return read();
  }
}
