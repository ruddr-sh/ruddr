import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/reads_aside.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import '../chats/support/link_lines.dart' show claudeOutput, claudeToolUse;
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/agent_moves.dart';

/// A page of a chat's history as you scroll up (S808): its lines come in one
/// go off the server's loop, where its map says they are, and Ruddr's own
/// lines are asked for once.
void main() {
  withServerpod('A page of a chat\'s history read aside', (builder, _) {
    /// A chat of Claude's whose record is your messages "Step 1." to
    /// "Step 30.", each with 40 calls and its reply, its map read: its pages'
    /// lines read by [readAside], and Ruddr's own asked of [ruddrs].
    Future<AgentMoves> chatOfSteps({
      ReadAside readAside = readOnLoop,
      List<ChatItem> Function(int chatId)? ruddrs,
    }) async {
      final moves = await AgentMoves.start(
        builder,
        agent: AgentKind.claude,
        createdAt: DateTime.utc(2026, 10),
        readAside: readAside,
        recordedLines: ruddrs,
        pager: (adapter) => TranscriptPager(
          adapter: adapter,
          window: 4096,
          minItems: 4,
          lookAhead: 2048,
        ),
      );
      await moves.writes('s-1', [for (var n = 1; n <= 30; n++) ..._step(n)]);
      await moves.labels(
        AgentKind.claude,
        's-1',
        source: 'startup',
        at: DateTime.utc(2026, 10, 2),
      );
      await moves.service.map(moves.chat.id!);
      return moves;
    }

    group(
      'Given a chat of 30 steps, each your message, 40 calls and a reply, its map read, and the server\'s reads made aside, '
      'and one of the same steps whose reads are made on the loop,',
      () {
        late AgentMoves moves;
        late AgentMoves onLoop;
        late String above;
        late String aboveOnLoop;
        late int goes;
        late int asks;

        /// Where the page above the first one by pieces, above the newest of
        /// [moves]' chat, is read back from.
        Future<String> secondAbove(AgentMoves moves) async {
          final chatId = moves.chat.id!;
          final newest = await moves.service.page(chatId);
          final first = await moves.service.page(
            chatId,
            before: newest.before,
            pieces: true,
          );
          return first.before!;
        }

        setUpAll(() async {
          goes = 0;
          asks = 0;
          final reads = ReadsAside();
          addTearDown(reads.close);
          moves = await chatOfSteps(
            readAside: <R>(read) {
              goes++;
              return reads.run(read);
            },
            ruddrs: (_) {
              asks++;
              return const [];
            },
          );
          onLoop = await chatOfSteps();
          above = await secondAbove(moves);
          aboveOnLoop = await secondAbove(onLoop);
        });

        group('when you scroll up a page more in each,', () {
          late ChatPage page;
          late ChatPage pageOnLoop;

          setUpAll(() async {
            goes = 0;
            asks = 0;
            page = await moves.service.page(
              moves.chat.id!,
              before: above,
              pieces: true,
            );
            pageOnLoop = await onLoop.service.page(
              onLoop.chat.id!,
              before: aboveOnLoop,
              pieces: true,
            );
          });

          test('then its lines came in one go.', () {
            expect(goes, 1);
          });

          test('then Ruddr\'s own lines were asked for once.', () {
            expect(asks, 1);
          });

          test('then it shows what the page read on the loop shows.', () {
            expect(_shown(page), _shown(pageOnLoop));
          });
        });
      },
    );
  });
}

/// 09:00 on 2 October, [seconds] seconds on.
DateTime _at(int seconds) => DateTime.utc(2026, 10, 2, 9, 0, seconds);

/// Your message "Step [n].", 40 calls of Bash with their outputs, and the
/// reply "Done [n].", which ends the turn.
List<String> _step(int n) => [
  claudePrompt('p$n', 'Step $n.', _at(200 * n)),
  for (var call = 1; call <= 40; call++) ...[
    claudeToolUse(
      's$n-b$call',
      'Bash',
      {'command': 'echo $call'},
      _at(200 * n + 2 * call),
    ),
    claudeOutput(
      's$n-b$call-out',
      's$n-b$call',
      '$call',
      _at(200 * n + 2 * call + 1),
    ),
  ],
  claudeReply('r$n', 'Done $n.', _at(200 * n + 190), tokens: 1000),
  claudeTurnEnd('e$n', _at(200 * n + 191)),
];

/// What [page] shows: each line's kind, id, words and place in its run.
List<Object?> _shown(ChatPage page) => [
  for (final item in page.items)
    (item.kind, item.id, item.text, item.running, item.runId, item.runAt),
];
