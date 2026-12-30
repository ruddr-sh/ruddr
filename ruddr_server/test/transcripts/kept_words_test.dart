import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/chats/chat_finds.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/kept_words.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart' show claudePrompt, claudeReply;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/agent_moves.dart';
import 'support/fixtures.dart' show scratchFolder;

// What was said in a chat, kept apart as it's said (S836), by what a Find in
// it finds: each thing once, whatever its file went through.

DateTime at(int minute) => DateTime.utc(2026, 12, 23, 15, minute);

/// A Claude chat whose session s-1 holds [lines] (mechanics only).
Future<AgentMoves> chatOf(
  TestSessionBuilder builder,
  List<String> lines,
) async {
  final moves = await AgentMoves.start(
    builder,
    agent: AgentKind.claude,
    createdAt: at(0),
  );
  await moves.writes('s-1', lines);
  await moves.labels(
    AgentKind.claude,
    's-1',
    source: 'startup',
    at: at(0),
  );
  return moves;
}

/// A server's kept words of [moves]' chat in [folder], started, with all that
/// was said by now kept, or tried (mechanics only).
Future<KeptWords> keptIn(String folder, AgentMoves moves) async {
  final kept = KeptWords(
    folder: folder,
    transcripts: moves.service,
    rest: (_) async {},
  );
  addTearDown(kept.close);
  await kept.start([moves.chat.id!], moves: const Stream.empty());
  await untilDone(kept.settled, 'what was said to be kept');
  return kept;
}

/// The ids of what a Find for [words] in [moves]' chat finds over [kept], in
/// the order it tells them (mechanics only).
Future<List<String>> found(
  String words,
  AgentMoves moves,
  KeptWords kept,
) async {
  final finds = ChatFinds(
    transcripts: moves.service,
    nameOf: (_) => null,
    kept: kept,
  );
  addTearDown(finds.close);
  final told = await untilDone(
    finds.find(moves.chat.id!, words).toList(),
    'the search to end',
  );
  return [
    for (final each in told)
      for (final item in each.items) item.itemId,
  ];
}

void main() {
  withServerpod('What was said, kept apart', (builder, _) {
    group(
      'Given a chat that said "The first tide." and "The second tide.", kept by a server that stopped since,',
      () {
        late AgentMoves moves;
        late String folder;
        late KeptWords before;

        setUp(() async {
          folder = '${(await scratchFolder()).path}/words';
          moves = await chatOf(builder, [
            claudePrompt('p1', 'The first tide.', at(1)),
            claudeReply('r2', 'The second tide.', at(2), tokens: 9),
          ]);
          before = await keptIn(folder, moves);
          await before.close();
        });

        test(
          'when "The third tide." is said while it is down, it starts again and "tide" is looked for, '
          'then each of the three is found once, the newest first.',
          () async {
            await moves.writes('s-1', [
              claudeReply('r3', 'The third tide.', at(3), tokens: 9),
            ]);
            final kept = await keptIn(folder, moves);

            final items = await found('tide', moves, kept);

            expect(items, ['r3', 'r2', 'p1']);
          },
        );

        test(
          'when it was cut off halfway through keeping more, it starts again and "tide" is looked for, '
          'then each is found once, and nothing of what was cut.',
          () async {
            await File(before.pathOf(moves.chat.id!)).writeAsString(
              'A tide cut off halfw',
              mode: FileMode.append,
            );
            await moves.writes('s-1', [
              claudeReply('r3', 'The third tide.', at(3), tokens: 9),
            ]);
            final kept = await keptIn(folder, moves);

            final items = await found('tide', moves, kept);

            expect(items, ['r3', 'r2', 'p1']);
          },
        );

        test(
          'when its words\' file is gone, it starts again and "tide" is looked for, '
          'then both are found, as they are kept again.',
          () async {
            await File(before.pathOf(moves.chat.id!)).delete();
            final kept = await keptIn(folder, moves);

            final items = await found('tide', moves, kept);

            expect(items, ['r2', 'p1']);
          },
        );

        test(
          'when another transcript took its place, saying "The harbor\'s tide, a longer line than those before it, told anew.", it starts again and "tide" is looked for, '
          'then that alone is found.',
          () async {
            await File(moves.pathOf('s-1')).delete();
            await moves.writes('s-1', [
              for (var n = 1; n <= 9; n++)
                claudePrompt('q$n', 'Harbor $n', at(n)),
              claudeReply(
                'r9',
                "The harbor's tide, a longer line than those before it, told anew.",
                at(10),
                tokens: 9,
              ),
            ]);
            final kept = await keptIn(folder, moves);

            final items = await found('tide', moves, kept);

            expect(items, ['r9']);
          },
        );

        test(
          'when another user of the PC looks at its folder, '
          'then they can read neither it nor the words in it.',
          () {
            final modes = [
              for (final path in [folder, before.pathOf(moves.chat.id!)])
                FileStat.statSync(path).mode & 0x3f,
            ];

            expect(modes, [0, 0]);
          },
        );
      },
    );

    test(
      'Given a chat that said "The first tide.", whose words the disk takes none of, '
      'when "tide" is looked for, '
      'then it is found all the same, read from its transcript.',
      () async {
        final folder = '${(await scratchFolder()).path}/words';
        // A file where the folder goes: nothing is written there.
        await File(folder).writeAsString('');
        final moves = await chatOf(builder, [
          claudePrompt('p1', 'The first tide.', at(1)),
        ]);
        final kept = await keptIn(folder, moves);

        final items = await found('tide', moves, kept);

        expect(items, ['p1']);
      },
    );

    test(
      'Given a chat of twenty messages that say "tide", kept a few of them at a time, '
      'when "tide" is looked for, '
      'then each is found once, the newest first.',
      () async {
        final moves = await chatOf(builder, [
          for (var n = 1; n <= 20; n++) claudePrompt('p$n', 'Tide $n', at(n)),
        ]);
        final kept = KeptWords(
          folder: '${(await scratchFolder()).path}/words',
          transcripts: moves.service,
          // Some three of its lines.
          part: 400,
          rest: (_) async {},
        );
        addTearDown(kept.close);
        await kept.start([moves.chat.id!], moves: const Stream.empty());
        await untilDone(kept.settled, 'what was said to be kept');

        final items = await found('tide', moves, kept);

        expect(items, [for (var n = 20; n >= 1; n--) 'p$n']);
      },
    );

    group(
      'Given a server that keeps what is said a few messages at a time, resting after each few, and has started with no chat,',
      () {
        late KeptWords kept;
        late StreamController<int> moves;
        late Completer<void> rested;
        late Completer<void> rests;
        late AgentMoves chat;

        setUpAll(() async {
          chat = await chatOf(builder, [
            for (var n = 1; n <= 20; n++) claudePrompt('p$n', 'Tide $n', at(n)),
          ]);
          moves = StreamController<int>();
          rested = Completer<void>();
          rests = Completer<void>();
          kept = KeptWords(
            folder: '${(await scratchFolder()).path}/words',
            transcripts: chat.service,
            settles: Duration.zero,
            // Some three of its lines.
            part: 400,
            rest: (_) {
              if (!rests.isCompleted) rests.complete();
              return rested.future;
            },
          );
          addTearDown(moves.close);
          addTearDown(kept.close);
          await kept.start(const [], moves: moves.stream);
        });

        group('when a chat of twenty messages comes in,', () {
          late int whole;
          late int atRest;
          late int atLast;

          setUpAll(() async {
            final chatId = chat.chat.id!;
            whole = File(chat.pathOf('s-1')).lengthSync();
            moves.add(chatId);
            await untilDone(rests.future, 'its first few to be kept');
            atRest = kept.stateOf(chatId)!.sources.single.to;
            rested.complete();
            await untilDone(kept.settled, 'all of it to be kept');
            atLast = kept.stateOf(chatId)!.sources.single.to;
          });

          test('then it rests with only the first of them kept (S945).', () {
            expect(atRest, inExclusiveRange(0, whole));
          });

          test('then it goes on to the last of them.', () {
            expect(atLast, whole);
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
