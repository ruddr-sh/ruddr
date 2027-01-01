import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/chats/chat_streams.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart' show TailWrote;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;

/// What a chat's row shows of its agent's latest words: them, its context and
/// when it wrote them.
typedef Shown = (String? words, int? tokens, DateTime? wroteAt);

/// What the app is sent of a chat's row as its agent writes: the row once a
/// read, as that read leaves it, whatever of it the lines change. What another
/// read of the chat tells, as when its session began, sends its row too, so each
/// count here is of one read of its tail's alone.
void main() {
  DateTime at(int minute) => DateTime.utc(2026, 12, 28, 9, minute);

  withServerpod(
    'A chat\'s row as its agent writes',
    (builder, _) {
      group(
        'Given an app on your chats, and a Claude chat whose agent said "Ready." at 40,000 tokens,',
        () {
          late ChatWorld world;
          late int chatId;
          late String path;
          final sent = <ChatListRow>[];

          setUp(() async {
            sent.clear();
            final recorded = Completer<void>();
            world = await ChatWorld.start(
              builder,
              keepsReads: true,
              tailPace: (_) => recorded.future,
            );
            final agent = await world.launch();
            chatId = agent.chatId;
            path = await world.recordFor(agent, [
              claudePrompt('p1', 'Plan the parser.', at(0)),
              claudeReply('r1', 'Ready.', at(1), tokens: 40000),
            ], session: 'row-sent-once');
            // Its tail opens once its record is there, and the read of the
            // record's end that this asks for is over before its agent writes
            // more: from there on, its tail alone tells its row of a line.
            recorded.complete();
            await until(
              () => world.list.follows(chatId),
              what: 'its tail following its agent',
            );
            await untilDone(
              world.list.startReads.idle,
              'the reads its tail\'s opening asked for',
            );
            final watching = world.list.watchList().listen(
              (event) => sent.addAll([...?event.rows, ?event.row]),
            );
            addTearDown(watching.cancel);
            final wroteAt = toTheSecond(File(path).lastModifiedSync().toUtc());
            await until(
              () => sent.any(
                (row) =>
                    row.chatId == chatId &&
                    row.latestMessage == 'Ready.' &&
                    row.contextTokens == 40000 &&
                    row.latestLineAt == wroteAt,
              ),
              what: 'its row with "Ready."',
            );
          });

          /// The chat's among [rows].
          Iterable<ChatListRow> itsRows(Iterable<ChatListRow> rows) =>
              rows.where((row) => row.chatId == chatId);

          /// What each row the app is sent of its tail's one read of [lines]
          /// shows, its agent writing them in one go.
          Future<List<Shown>> sentAsItWrites(List<String> lines) async {
            final rows = Completer<List<Shown>>();
            // A read tells all it has at once, when its lines were written last,
            // and what it changed goes in a turn of the event loop it asks for as
            // it tells. So the rows are taken in the turn after that one, asked
            // for as the read is over: a change its record keeps meanwhile sends
            // a row of its own after them.
            final reading = world.list.tailEvents.listen((told) {
              if (told.chatId != chatId || told.event is! TailWrote) return;
              final from = sent.length;
              scheduleMicrotask(
                () => Timer.run(() {
                  if (rows.isCompleted) return;
                  rows.complete([
                    for (final row in itsRows(sent.skip(from)))
                      (row.latestMessage, row.contextTokens, row.latestLineAt),
                  ]);
                }),
              );
            });
            await appendLines(path, lines);
            final taken = await untilDone(rows.future, 'the read of its lines');
            await reading.cancel();
            return taken;
          }

          test(
            'when its agent says "Done with the parser." at 52,000 tokens, '
            'then its row is sent once, with its words, its context and when it wrote them.',
            () async {
              final rows = await sentAsItWrites([
                claudeReply(
                  'r2',
                  'Done with the parser.',
                  at(2),
                  tokens: 52000,
                ),
              ]);

              expect(rows, [
                (
                  'Done with the parser.',
                  52000,
                  toTheSecond(File(path).lastModifiedSync().toUtc()),
                ),
              ]);
            },
          );

          test(
            'when its agent says "Done with the parser.", ends its turn and says "And its tests." at 53,000 tokens, all in one go, '
            'then its row is sent once, as the last leaves it.',
            () async {
              final rows = await sentAsItWrites([
                claudeReply(
                  'r2',
                  'Done with the parser.',
                  at(2),
                  tokens: 52000,
                ),
                claudeTurnEnd('e2', at(2)),
                claudeReply('r3', 'And its tests.', at(3), tokens: 53000),
              ]);

              expect(rows, [
                (
                  'And its tests.',
                  53000,
                  toTheSecond(File(path).lastModifiedSync().toUtc()),
                ),
              ]);
            },
          );

          test(
            'when you have it open, and its agent says "Done with the parser." at 52,000 tokens, '
            'then the open chat hears those words, and its context once.',
            () async {
              final told = <ChatEvent>[];
              final open = ChatStreams(
                agents: world.agents,
                transcripts: world.transcripts,
                list: world.list,
              ).watch(chatId).listen(told.add);
              addTearDown(open.cancel);
              await until(() => told.isNotEmpty, what: 'the open chat');
              await appendLines(path, [
                claudeReply(
                  'r2',
                  'Done with the parser.',
                  at(2),
                  tokens: 52000,
                ),
              ]);
              await world.list.readToEnd(chatId);
              Iterable<int?> contexts() => told
                  .where((event) => event.kind == ChatEventKind.context)
                  .map((event) => event.contextTokens);
              Iterable<String?> words() => told
                  .expand((event) => event.items ?? const <ChatItem>[])
                  .map((item) => item.text);
              await until(
                () =>
                    contexts().isNotEmpty &&
                    words().contains('Done with the parser.'),
                what: 'its words and its context',
              );

              expect(contexts(), [52000]);
              expect(words(), contains('Done with the parser.'));
            },
          );

          test(
            'when you turn its auto-compact off, and nothing else changes, '
            'then its row is sent with it off.',
            () async {
              await world.agents.setAutoCompact(chatId, false);
              await until(
                () => sent.last.autoCompact == false,
                what: 'its row, auto-compact off',
              );

              expect(
                (sent.last.chatId, sent.last.latestMessage),
                (chatId, 'Ready.'),
              );
            },
          );

          test(
            'when it\'s told that no compaction is under way, as its row says already, and after it that one is since 09:05, '
            'then its row changes for the second alone.',
            () async {
              final changes = <DateTime?>[];
              // Each change is told as it's made, so none of another read's
              // comes between the two.
              final listening = world.list.changes.listen(
                (event) => changes.add(event.row?.compactingSince),
              );
              world.list.compactingFrom(chatId, null);
              world.list.compactingFrom(chatId, at(5));
              await listening.cancel();

              expect(changes, [at(5)]);
            },
          );

          test(
            'when its agent says "Done with the parser." at 52,000 tokens as the server is down, and the server starts again, '
            'then the app, back on your chats, hears its words, its context and when it wrote them.',
            () async {
              await world.close();
              await appendLines(path, [
                claudeReply(
                  'r2',
                  'Done with the parser.',
                  at(2),
                  tokens: 52000,
                ),
              ]);
              final after = await ChatWorld.start(
                builder,
                core: world.core,
                terminals: world.terminals,
                keepsReads: true,
              );
              final heard = <ChatListRow>[];
              final following = after.list.watchList().listen(
                (event) => heard.addAll([...?event.rows, ?event.row]),
              );
              addTearDown(following.cancel);
              await until(
                () => itsRows(heard).any((row) => row.contextTokens == 52000),
                what: 'its row with its context',
              );
              final row = itsRows(heard).last;

              expect(
                (row.latestMessage, row.contextTokens, row.latestLineAt),
                (
                  'Done with the parser.',
                  52000,
                  toTheSecond(File(path).lastModifiedSync().toUtc()),
                ),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
