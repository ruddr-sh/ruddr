import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/reads_aside.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart' show claudePrompt, claudeReply;
import '../chats/support/link_lines.dart' show claudeOutput, claudeToolUse;
import '../hc/support/waits.dart' show untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/agent_moves.dart';

/// What a start reads of every chat, its row's last lines and its tail's open
/// turn, is read and parsed off the server's loop, on readers of its own
/// (S840): no page you open waits behind it, nor it behind a page.
void main() {
  withServerpod('What a start reads of every chat', (builder, _) {
    /// A chat of Claude's whose one turn, your message "Count the boats.",
    /// runs still: 30 calls that ended, and one that runs, "wc -l boats.txt",
    /// its file written last as that one began; its pages' lines read by
    /// [pages], its row's and its tail's by [rows].
    Future<AgentMoves> chatAtWork({
      ReadAside pages = readOnLoop,
      ReadAside? rows,
    }) async {
      final moves = await AgentMoves.start(
        builder,
        agent: AgentKind.claude,
        createdAt: DateTime.utc(2026, 10),
        readAside: pages,
        readRowsAside: rows,
      );
      await moves.writes('s-1', [
        claudePrompt('p1', 'Count the boats.', _at(0)),
        claudeReply('r1', 'Counting them.', _at(1), tokens: 1000),
        for (var call = 1; call <= 30; call++) ...[
          claudeToolUse('b$call', 'Bash', {
            'command': 'echo $call',
          }, _at(2 * call)),
          claudeOutput('b$call-out', 'b$call', '$call', _at(2 * call + 1)),
        ],
        claudeToolUse('last', 'Bash', {'command': 'wc -l boats.txt'}, _at(90)),
      ]);
      await File(moves.pathOf('s-1')).setLastModified(_at(90));
      await moves.labels(
        AgentKind.claude,
        's-1',
        source: 'startup',
        at: DateTime.utc(2026, 10, 2),
      );
      return moves;
    }

    group(
      'Given a chat whose turn runs still, its row\'s and its tail\'s reads made aside while every read of a page is held, '
      'and one of the same turn whose reads are made on the loop,',
      () {
        late AgentMoves moves;
        late AgentMoves onLoop;
        late Completer<void> pagesHeld;
        late int asides;

        setUpAll(() async {
          pagesHeld = Completer<void>();
          addTearDown(pagesHeld.complete);
          asides = 0;
          final reads = ReadsAside();
          addTearDown(reads.close);
          moves = await chatAtWork(
            pages: <R>(read) async {
              await untilDone(pagesHeld.future, 'the pages\' reads let go');
              return read();
            },
            rows: <R>(read) {
              asides++;
              return reads.run(read);
            },
          );
          onLoop = await chatAtWork();
        });

        group('when each chat\'s tail starts,', () {
          late List<Object?> aside;
          late List<Object?> there;
          late int read;

          /// What the live line of [moves]' chat reads, and the calls that run.
          Future<List<Object?>> lineOf(AgentMoves moves) async {
            final ChatTail tail = (await moves.service.follow(moves.chat.id!))!;
            addTearDown(tail.close);
            return [tail.step?.toString(), tail.words, tail.runningThread];
          }

          setUpAll(() async {
            asides = 0;
            aside = await lineOf(moves);
            read = asides;
            there = await lineOf(onLoop);
          });

          test('then its open turn is read aside, no page\'s waited for.', () {
            expect(read, greaterThan(0));
          });

          test('then its live line reads as the one read on the loop.', () {
            expect(aside, there);
          });

          test('then that line names what the turn runs.', () {
            expect(aside.first, isNotNull);
          });
        });

        group('when each chat\'s row is read,', () {
          late List<Object?> aside;
          late List<Object?> there;
          late int read;

          /// What the row of [moves]' chat shows of its transcript.
          Future<List<Object?>> rowOf(AgentMoves moves) async {
            final chatId = moves.chat.id!;
            final (:summary, :title) = await moves.service.summaryOf(
              AgentKind.claude,
              moves.service.partFiles(
                chatId,
                await moves.service.transcriptsOf(chatId),
              ),
            );
            return [
              summary.latestMessage?.text,
              summary.latestLineAt,
              summary.contextTokens,
              title,
            ];
          }

          setUpAll(() async {
            asides = 0;
            aside = await rowOf(moves);
            read = asides;
            there = await rowOf(onLoop);
          });

          test('then it is read aside in one go, no page\'s waited for.', () {
            expect(read, 1);
          });

          test('then it shows what the one read on the loop shows.', () {
            expect(aside, there);
          });
        });
      },
    );
  });
}

/// 09:00 on 2 October, [seconds] seconds on.
DateTime _at(int seconds) => DateTime.utc(2026, 10, 2, 9, 0, seconds);
