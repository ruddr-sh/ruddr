import 'dart:io';

import 'package:ruddr_server/src/chats/chat_finds.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/transcripts/chat_tokens.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:ruddr_server/src/transcripts/launch_reads.dart'
    show VersionNamed;
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:ruddr_server/src/transcripts/summary.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show codexPrompt, codexReply, codexTokenCount, codexTurnEnd;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/agent_moves.dart';
import 'support/fixtures.dart';
import 'support/packed.dart';

/// A chat whose transcript its agent packed away, as Codex does a session it
/// hasn't written in a week, reads as it did before (S780; SPEC §9.1): its
/// history, its map, its search and its live tail, at the same places.
void main() {
  final startedAt = DateTime.utc(2026, 12, 11, 15);

  /// Question [number] of a session about a harbor, and its answer.
  List<String> turn(int number) {
    final at = startedAt.add(Duration(minutes: number));
    return [
      codexPrompt('p$number', 'Is berth $number free?', at),
      codexReply('r$number', 'Berth $number is free until noon.', at),
      codexTurnEnd(at),
    ];
  }

  /// What a chat of [turns] such questions holds, the oldest first.
  List<String> saidOver(int turns) => [
    for (var number = 1; number <= turns; number++) ...[
      'Is berth $number free?',
      'Berth $number is free until noon.',
    ],
  ];

  group(
    'Given a Codex session whose one question was answered at 15:01, its context at 41,500 tokens then, packed away,',
    () {
      late String path;
      final at1501 = startedAt.add(const Duration(minutes: 1));

      setUp(() async {
        path = '${(await scratchFolder()).path}/harbor.jsonl';
        await writeLines(path, [
          ...turn(1),
          codexTokenCount(41500, at1501, output: 100, total: 41600),
        ]);
        await packsAway(path);
      });

      test(
        'when its chat\'s row is read, '
        'then it has its last words, when they ended, and its context.',
        () async {
          final summary = await summarize([
            TranscriptFile(key: 'harbor', path: path),
          ], const CodexAdapter());

          expect(
            [
              summary.latestWords?.text,
              summary.lastTurnEndedAt,
              summary.contextTokens,
            ],
            ['Berth 1 is free until noon.', at1501, 41500],
          );
        },
      );

      test(
        'when its requests\' tokens are read, '
        'then its one request counts, 41,600 tokens at 15:01.',
        () async {
          final requests = await ChatTokensReader().read(1, AgentKind.codex, [
            path,
          ]);

          expect(requests, [(at: at1501, tokens: 41600)]);
        },
      );
    },
  );

  withServerpod(
    'A chat whose transcript is packed away',
    (builder, _) {
      /// A Codex chat whose session "harbor" holds [turns] such questions,
      /// [packed] away before Ruddr reads it, or as it was written, read in
      /// windows of 4 KiB by [reading] when given (mechanics only).
      Future<AgentMoves> chatOf(
        int turns, {
        required bool packed,
        TranscriptAdapter Function(TranscriptAdapter adapter)? reading,
      }) async {
        final moves = await AgentMoves.start(
          builder,
          agent: AgentKind.codex,
          createdAt: startedAt,
          pager: (adapter) => TranscriptPager(
            adapter: reading?.call(adapter) ?? adapter,
            window: 4096,
            minItems: 20,
          ),
        );
        await moves.writes('harbor', [
          for (var number = 1; number <= turns; number++) ...turn(number),
        ]);
        if (packed) await packsAway(moves.pathOf('harbor'));
        await moves.labels(
          AgentKind.codex,
          'harbor',
          source: 'startup',
          at: startedAt,
        );
        return moves;
      }

      /// [moves]' chat scrolled back from its newest page to its start, or
      /// from the page above [before]: each item, the oldest first.
      Future<List<ChatItem>> history(AgentMoves moves, {String? before}) async {
        final items = <ChatItem>[];
        var cursor = before;
        do {
          final page = await moves.service.page(moves.chat.id!, before: cursor);
          items.insertAll(0, page.items);
          cursor = page.before;
        } while (cursor != null);
        return items;
      }

      /// Each stretch of [map], the oldest first: from when to when, and how
      /// many messages it holds.
      List<(DateTime?, DateTime?, int)> stretches(ChatMap map) => [
        for (final each in map.stretches) (each.from, each.to, each.messages),
      ];

      /// What each of [items] says.
      List<String?> said(List<ChatItem> items) => [
        for (final item in items) item.text,
      ];

      group(
        'Given a Codex chat of 120 questions and their answers, its session packed away while the chat was closed,',
        () {
          late AgentMoves moves;

          setUp(() async {
            moves = await chatOf(120, packed: true);
          });

          test(
            'when it\'s opened and scrolled back to its start, '
            'then all that was said in it shows, each once, in order.',
            () async {
              expect(said(await history(moves)), saidOver(120));
            },
          );

          test(
            'when it\'s opened and scrolled back to its start, '
            'then each message is at the place it has where nothing is packed.',
            () async {
              final written = await chatOf(120, packed: false);

              expect(
                [for (final item in await history(moves)) item.id],
                [for (final item in await history(written)) item.id],
              );
            },
          );

          test(
            'when its map is read, '
            'then it\'s the map it has where nothing is packed.',
            () async {
              final written = await chatOf(120, packed: false);
              final map = stretches(
                await moves.service.map(moves.chat.id!),
              );
              final writtenMap = stretches(
                await written.service.map(written.chat.id!),
              );

              expect([map.length, ...map], [greaterThan(1), ...writtenMap]);
            },
          );

          test(
            'when "117 until noon" is looked for in it, '
            'then the one answer that says it is found.',
            () async {
              final finds = ChatFinds(
                transcripts: moves.service,
                nameOf: (_) => null,
              );
              addTearDown(finds.close);
              final told = await untilDone(
                finds.find(moves.chat.id!, '117 until noon').toList(),
                'the search to end',
              );

              expect(
                [
                  for (final each in told)
                    for (final item in each.items) item.text,
                ],
                ['Berth 117 is free until noon.'],
              );
            },
          );

          test(
            'when Codex goes on with it, question 121 answered, and it\'s opened, '
            'then all that was said in it shows, the new after the old.',
            () async {
              writesAgain(moves.pathOf('harbor'));
              await moves.writes('harbor', turn(121));

              expect(said(await history(moves)), saidOver(121));
            },
          );
        },
      );

      group(
        'Given a Codex chat of 120 questions and their answers, the last asked as it\'s open, at its newest page,',
        () {
          late AgentMoves moves;
          late ChatPage newest;
          late ChatTail tail;
          late List<String?> came;

          setUp(() async {
            moves = await chatOf(119, packed: false);
            tail = (await moves.service.follow(moves.chat.id!))!;
            addTearDown(tail.close);
            came = [];
            tail.events.listen((event) {
              if (event is TailItems) came.addAll(said(event.items));
            });
            await moves.writes('harbor', turn(120));
            await until(
              () => came.contains('Berth 120 is free until noon.'),
              what: 'the last answer',
            );
            newest = await moves.service.page(moves.chat.id!);
          });

          test(
            'when Codex packs its session away, and it\'s scrolled back to its start, '
            'then all that was said in it shows, each once, in order.',
            () async {
              await packsAway(moves.pathOf('harbor'));
              final older = await history(moves, before: newest.before);

              expect(said([...older, ...newest.items]), saidOver(120));
            },
          );

          test(
            'when Codex packs its session away, then goes on with it, question 121 answered, '
            'then that question and its answer alone come to the open chat.',
            () async {
              came.clear();
              await packsAway(moves.pathOf('harbor'));
              // It stands on the packed one before that goes again.
              await tail.caughtUp();
              writesAgain(moves.pathOf('harbor'));
              await moves.writes('harbor', turn(121));
              await until(
                () => came.contains('Berth 121 is free until noon.'),
                what: 'the new answer',
              );

              expect(came, [
                'Is berth 121 free?',
                'Berth 121 is free until noon.',
              ]);
            },
          );
        },
      );

      test(
        'Given a Codex chat of 120 questions and their answers, its session packed away, '
        'when it\'s scrolled back to its start, and Codex goes on with it as its question 60 is read, '
        'then all that was said before shows, each once, in order.',
        () async {
          late AgentMoves moves;
          var resumed = false;
          moves = await chatOf(
            120,
            packed: true,
            reading: (adapter) => _AsRead(adapter, (said) {
              if (resumed || said != 'Is berth 60 free?') return;
              resumed = true;
              final path = moves.pathOf('harbor');
              writesAgain(path);
              File(path).writeAsStringSync(
                turn(121).map((line) => '$line\n').join(),
                mode: FileMode.append,
              );
            }),
          );
          final shown = said(await history(moves));

          expect([resumed, ...shown], [true, ...saidOver(120)]);
        },
      );

      test(
        'Given a Codex chat of 3,000 questions and their answers, its packed session cut off at half its length, '
        'when it\'s opened and scrolled back to its start, '
        'then what was said up to the break shows, each once, in order.',
        () async {
          final moves = await chatOf(3000, packed: true);
          final packed = File('${moves.pathOf('harbor')}.zst');
          final whole = await packed.readAsBytes();
          await packed.writeAsBytes(whole.sublist(0, whole.length ~/ 2));
          final shown = said(await history(moves));

          expect(
            [shown.length, shown],
            [
              allOf(greaterThan(500), lessThan(6000)),
              saidOver(3000).sublist(0, shown.length),
            ],
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// [_adapter], telling [_read] what each item says as it's read.
final class _AsRead implements TranscriptAdapter {
  _AsRead(this._adapter, this._read);

  final TranscriptAdapter _adapter;
  final void Function(String said) _read;

  @override
  TranscriptEntry parse(String line) {
    final entry = _adapter.parse(line);
    if (entry case ItemEntry(item: ChatItem(:final text?))) _read(text);
    return entry;
  }

  @override
  List<String> get queueHints => _adapter.queueHints;

  @override
  bool mayTellAnswer(String line) => _adapter.mayTellAnswer(line);

  @override
  bool maySay(String line) => _adapter.maySay(line);

  @override
  String lineMarkOf(String itemId) => _adapter.lineMarkOf(itemId);

  @override
  VersionNamed? versionOf(String line) => _adapter.versionOf(line);

  @override
  List<ChatItem> settle(List<ChatItem> items) => _adapter.settle(items);
}
