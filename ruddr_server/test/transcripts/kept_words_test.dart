import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' show min;

import 'package:ruddr_server/src/chats/chat_finds.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/reads_aside.dart' show ReadAside, readOnLoop;
import 'package:ruddr_server/src/transcripts/file_tail.dart';
import 'package:ruddr_server/src/transcripts/kept_words.dart';
import 'package:ruddr_server/src/transcripts/said_words.dart' show KeptSaid;
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, codexPrompt;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/agent_moves.dart';
import 'support/counted_reads.dart';
import 'support/fixtures.dart' show scratchFolder;
import 'support/packed.dart';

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

/// A Codex chat whose sessions said [said], each by its name, one after
/// another, a message a minute, each of [packed] packed away since (mechanics
/// only).
Future<AgentMoves> codexChatOf(
  TestSessionBuilder builder,
  Map<String, List<String>> said, {
  required List<String> packed,
}) async {
  final moves = await AgentMoves.start(
    builder,
    agent: AgentKind.codex,
    createdAt: at(0),
  );
  var minute = 0;
  for (final MapEntry(key: session, value: messages) in said.entries) {
    final startedAt = at(minute + 1);
    await moves.writes(session, [
      for (final message in messages)
        codexPrompt(message, message, at(++minute)),
    ]);
    if (packed.contains(session)) await packsAway(moves.pathOf(session));
    await moves.labels(
      AgentKind.codex,
      session,
      source: 'startup',
      at: startedAt,
    );
  }
  return moves;
}

/// A server's kept words of [moves]' chat in [folder], started, with all that
/// was said by now kept, or tried; what comes in it since told by [told], its
/// transcripts read by [readAside] when given (mechanics only).
Future<KeptWords> keptIn(
  String folder,
  AgentMoves moves, {
  Stream<int> told = const Stream.empty(),
  ReadAside? readAside,
}) async {
  final kept = KeptWords(
    folder: folder,
    transcripts: moves.service,
    readAside: readAside,
    rest: (_) async {},
  );
  addTearDown(kept.close);
  await kept.start([moves.chat.id!], moves: told);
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

/// Each thing said that [kept] holds of [moves]' chat, in the order it kept
/// them, whatever its transcripts hold (mechanics only).
Future<List<String>> wordsIn(KeptWords kept, AgentMoves moves) async {
  final chatId = moves.chat.id!;
  final bytes = await File(kept.pathOf(chatId)).readAsBytes();
  final whole = utf8.decode(bytes.sublist(0, kept.stateOf(chatId)!.size));
  return [
    for (final line in const LineSplitter().convert(whole))
      KeptSaid.parse(line)!.words,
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
          'when a shorter one took its place, saying "The ebb tide.", it starts again and "tide" is looked for, '
          'then that alone is found.',
          () async {
            await File(moves.pathOf('s-1')).delete();
            await moves.writes('s-1', [
              claudePrompt('q1', 'The ebb tide.', at(3)),
            ]);
            final kept = await keptIn(folder, moves);

            final items = await found('tide', moves, kept);

            expect(items, ['q1']);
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
      'Given a Codex chat of five sessions, "harbor", "mole" and "ferry" packed away by Codex, "slip" as it was written and "quay" the one it writes in, all that was said in them kept,',
      () {
        late AgentMoves moves;
        late StreamController<int> told;
        late KeptWords kept;
        late CountedReads reads;
        late List<String> before;
        late List<String> after;

        /// Tells the server that something came in the chat, and has it keep
        /// that, what it reads counted (mechanics only).
        Future<void> keepsWhatCame() async {
          told.add(moves.chat.id!);
          await untilDone(
            reads.run(() => kept.settled),
            'what came to be kept',
          );
          after = await wordsIn(kept, moves);
        }

        setUp(() async {
          moves = await codexChatOf(
            builder,
            {
              'harbor': [for (var n = 1; n <= 20; n++) 'Harbor tide $n'],
              'mole': ['Mole tide'],
              'ferry': ['Ferry tide'],
              'slip': ['Slip tide'],
              'quay': ['Quay tide'],
            },
            packed: ['harbor', 'mole', 'ferry'],
          );
          told = StreamController(sync: true);
          addTearDown(told.close);
          kept = await keptIn(
            '${(await scratchFolder()).path}/words',
            moves,
            told: told.stream,
            readAside: readOnLoop,
          );
          before = await wordsIn(kept, moves);
          reads = CountedReads(
            only: (path) => path.startsWith(moves.folder),
          );
        });

        group('when "Quay ebb" is said in "quay",', () {
          setUp(() async {
            await moves.writes('quay', [
              codexPrompt('Quay ebb', 'Quay ebb', at(30)),
            ]);
            await keepsWhatCame();
          });

          test(
            'then no other session is opened, packed away or not (S1018).',
            () {
              expect(reads.opened.toSet(), {moves.pathOf('quay')});
            },
          );

          test('then it is kept, once, after what was said before.', () {
            expect(after, [...before, 'Quay ebb']);
          });
        });

        group(
          'when Codex unpacks "harbor" to go on with it, and "Harbor ebb" is said there,',
          () {
            late int size;

            setUp(() async {
              writesAgain(moves.pathOf('harbor'));
              size = File(moves.pathOf('harbor')).lengthSync();
              await moves.writes('harbor', [
                codexPrompt('Harbor ebb', 'Harbor ebb', at(30)),
              ]);
              await moves.labels(
                AgentKind.codex,
                'harbor',
                source: 'resume',
                at: at(30),
              );
              await keepsWhatCame();
            });

            test(
              'then only what it gained is read, with the few bytes before that tell it from another (S1018).',
              () {
                final starts = [for (final read in reads.ranges) read.start];

                expect(
                  [reads.opened.toSet(), starts.reduce(min)],
                  [
                    {moves.pathOf('harbor')},
                    greaterThanOrEqualTo(size - FileTail.checked),
                  ],
                );
              },
            );

            test('then it is kept, once, after what was said before.', () {
              expect(after, [...before, 'Harbor ebb']);
            });
          },
        );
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
