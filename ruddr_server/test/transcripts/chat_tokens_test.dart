import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/grok/grok_mirror.dart';
import 'package:ruddr_server/src/transcripts/chat_tokens.dart';
import 'package:ruddr_server/src/transcripts/transcript_mirror.dart';
import 'package:test/test.dart';

import '../grok/support/grok_lines.dart' show grokReply, grokUser;
import '../chats/support/compaction_world.dart'
    show claudeReply, codexTokenCount;
import 'support/fixtures.dart';
import 'support/mirror_lists.dart';

/// A chat's requests as its agent's record tells them (S357; SPEC §20,
/// `ruddr team report`): each request's tokens, input, cache and output
/// together, and when it was made, counted once however many of its lines
/// repeat it. What a record told is kept as numbers and times alone, so a
/// reader started again reads on from there. The records are made up.
void main() {
  DateTime at(int minute) => DateTime.utc(2026, 12, 6, 9, minute);

  group(
    'Given a Claude record whose reply r1 at 09:01 read 10,000 tokens and wrote 500, each of its two blocks\' lines repeating that usage, '
    'and whose reply r2 at 09:03 read 12,000 and wrote 300,',
    () {
      late String path;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/claude.jsonl';
        await writeLines(path, [
          claudeReply('r1', 'Reading.', at(1), tokens: 10000, output: 500),
          claudeReply(
            'r1',
            'Read.',
            at(1).add(const Duration(seconds: 2)),
            tokens: 10000,
            output: 500,
          ),
          claudeReply('r2', 'Done.', at(3), tokens: 12000, output: 300),
        ]);
      });

      test(
        'when its requests are read, '
        'then r1 counts once, 10,500 at 09:01, then r2, 12,300 at 09:03.',
        () async {
          final requests = await ChatTokensReader().read(1, AgentKind.claude, [
            path,
          ]);

          expect(requests, [
            (at: at(1), tokens: 10500),
            (at: at(3), tokens: 12300),
          ]);
        },
      );
    },
  );

  group(
    'Given a Codex record whose request at 09:01 read 20,000 tokens and wrote 400, its token_count told twice with the session\'s total of 20,400, '
    'and whose request at 09:02 read 21,000 and wrote 100, its total 41,500,',
    () {
      late String path;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/codex.jsonl';
        await writeLines(path, [
          codexTokenCount(20000, at(1), output: 400, total: 20400),
          codexTokenCount(
            20000,
            at(1).add(const Duration(seconds: 1)),
            output: 400,
            total: 20400,
          ),
          codexTokenCount(21000, at(2), output: 100, total: 41500),
        ]);
      });

      test(
        'when its requests are read, '
        'then the first counts once, 20,400 at 09:01, then the second, 21,100 at 09:02.',
        () async {
          final requests = await ChatTokensReader().read(1, AgentKind.codex, [
            path,
          ]);

          expect(requests, [
            (at: at(1), tokens: 20400),
            (at: at(2), tokens: 21100),
          ]);
        },
      );
    },
  );

  group(
    'Given a Grok record, as the server writes it, whose turn 1 began with your message at 09:00 and ended at 09:01, its line written at that rest, having read 29,257 tokens over its model\'s calls, '
    'and whose turn 2 began at 09:03 and ended at 09:04 having read 31,000,',
    () {
      late String path;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/grok.jsonl';
        final usage = jsonEncode({
          'turns': [
            {
              'turnNumber': 1,
              'endedAt': at(1).toIso8601String(),
              'primaryModelId': 'gpt-6-luna',
              'modelCalls': 2,
              'inputTokens': 29257,
            },
            {
              'turnNumber': 2,
              'endedAt': at(4).toIso8601String(),
              'primaryModelId': 'gpt-6-luna',
              'modelCalls': 2,
              'inputTokens': 31000,
            },
          ],
        });
        final first = const GrokMirror().linesFor(
          'session-1',
          written: const [],
          rest: MirrorRest(
            state: 'done',
            at: at(1),
            sent: [at(0)],
            files: {'usage.json': usage},
          ),
        );
        final second = const GrokMirror().linesFor(
          'session-1',
          written: first,
          rest: MirrorRest(
            state: 'done',
            at: at(4),
            sent: [at(0), at(3)],
            files: {'usage.json': usage},
          ),
        );
        await writeLines(path, [
          grokUser('session-1', 1, 'Plan the parser.', at(0)),
          ...first,
          grokUser('session-1', 3, 'Now the tests.', at(3)),
          ...second,
        ]);
      });

      test(
        'when its requests are read, '
        'then turn 1 gives 29,257 at 09:00, then turn 2 31,000 at 09:03, each dated by when it began.',
        () async {
          final requests = await ChatTokensReader().read(1, AgentKind.grok, [
            path,
          ]);

          expect(requests, [
            (at: at(0), tokens: 29257),
            (at: at(3), tokens: 31000),
          ]);
        },
      );
    },
  );

  test(
    'Given a Grok record whose reader wrote your message at 09:00, its reply, your next message at 09:03 and its reply before its rests wrote the line of turn 1, ended at 09:02 having read 1,000 tokens, then turn 2\'s, ended at 09:05 having read 3,000, as the server writes them, '
    'when its requests are read, '
    'then turn 1 gives 1,000 at 09:00, then turn 2 3,000 at 09:03, each dated by its own message.',
    () async {
      final path = '${(await scratchFolder()).path}/grok.jsonl';
      final usage = jsonEncode({
        'turns': [
          {
            'turnNumber': 1,
            'endedAt': at(2).toIso8601String(),
            'modelCalls': 1,
            'inputTokens': 1000,
          },
          {
            'turnNumber': 2,
            'endedAt': at(5).toIso8601String(),
            'modelCalls': 1,
            'inputTokens': 3000,
          },
        ],
      });
      final rests = <String>[];
      for (final end in [at(2), at(5)]) {
        rests.addAll(
          const GrokMirror().linesFor(
            'session-1',
            written: rests,
            rest: MirrorRest(
              state: 'done',
              at: end,
              sent: [at(0), at(3)],
              files: {'usage.json': usage},
            ),
          ),
        );
      }
      await writeLines(path, [
        grokUser('session-1', 1, 'Plan the parser.', at(0)),
        grokReply('session-1', 2, 'Planned.', at(1)),
        grokUser('session-1', 3, 'Now the tests.', at(3)),
        grokReply('session-1', 4, 'Tested.', at(4)),
        ...rests,
      ]);

      final requests = await ChatTokensReader().read(1, AgentKind.grok, [
        path,
      ]);

      expect(requests, [
        (at: at(0), tokens: 1000),
        (at: at(3), tokens: 3000),
      ]);
    },
  );

  test(
    'Given the Grok kit\'s permission.jsonl, as the server wrote it: its turn 1 began with your message at 06:08:02.262 and its line, at 06:08:05.680, read 33,786 tokens; its turn 2 began at 06:08:06.918 and read 34,077, '
    'when its requests are read, '
    'then turn 1 gives 33,786 at 06:08:02.262, then turn 2 34,077 at 06:08:06.918, each dated by when it began.',
    () async {
      final path = '${(await scratchFolder()).path}/grok.jsonl';
      await writeLines(path, fixtureLines('grok/permission.jsonl'));

      final requests = await ChatTokensReader().read(1, AgentKind.grok, [
        path,
      ]);

      expect(requests, [
        (at: DateTime.utc(2026, 12, 17, 6, 8, 2, 262), tokens: 33786),
        (at: DateTime.utc(2026, 12, 17, 6, 8, 6, 918), tokens: 34077),
      ]);
    },
  );

  group(
    'Given an Antigravity record whose step 1 at 09:01 sent 15,769 tokens, its cache none, and wrote 100, '
    'and whose step 3 at 09:02 sent 2,183, its cache gave 13,720, and wrote 33,',
    () {
      late String path;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/antigravity.jsonl';
        await writeLines(path, [
          _agyStep(1, at(1), input: 15769, cached: 0, output: 100),
          _agyStep(3, at(2), input: 2183, cached: 13720, output: 33),
        ]);
      });

      test(
        'when its requests are read, '
        'then step 1 gives 15,869 at 09:01, then step 3 15,936 at 09:02.',
        () async {
          final requests = await ChatTokensReader().read(
            1,
            AgentKind.antigravity,
            [path],
          );

          expect(requests, [
            (at: at(1), tokens: 15869),
            (at: at(2), tokens: 15936),
          ]);
        },
      );
    },
  );

  group(
    'Given chat 7\'s Claude record, whose reply r1 "A made-up plan." at 09:01 read 10,000 tokens and wrote 500, read once with what it told kept in a folder, '
    'then the line it read blanked, and its reply r2 at 09:03, which read 12,000 and wrote 300, added to it,',
    () {
      late String folder;
      late String path;

      setUpAll(() async {
        final scratch = (await scratchFolder()).path;
        folder = '$scratch/tokens';
        path = '$scratch/claude.jsonl';
        await writeLines(path, [
          claudeReply(
            'r1',
            'A made-up plan.',
            at(1),
            tokens: 10000,
            output: 500,
          ),
        ]);
        await ChatTokensReader(
          directory: folder,
        ).read(7, AgentKind.claude, [path]);
        final read = await File(path).readAsString();
        await File(path).writeAsString('${' ' * (read.length - 1)}\n');
        await appendLines(path, [
          claudeReply('r2', 'Done.', at(3), tokens: 12000, output: 300),
        ]);
      });

      group('when a reader started again on that folder reads it,', () {
        late List<RequestTokens> requests;
        late String kept;

        setUpAll(() async {
          requests = await ChatTokensReader(
            directory: folder,
          ).read(7, AgentKind.claude, [path]);
          kept = await File('$folder/7.json').readAsString();
        });

        test(
          'then it gives r1 as kept, 10,500 at 09:01, then r2, 12,300 at 09:03: what was read isn\'t read again.',
          () {
            expect(requests, [
              (at: at(1), tokens: 10500),
              (at: at(3), tokens: 12300),
            ]);
          },
        );

        test(
          'then what it keeps holds no word of the record, neither a reply\'s text nor its message\'s id.',
          () {
            expect(
              kept,
              allOf(
                isNot(contains('A made-up plan.')),
                isNot(contains('Done.')),
                isNot(contains('msg_r1')),
                isNot(contains('msg_r2')),
              ),
            );
          },
        );
      });
    },
  );
}

/// Antigravity's step [step] of its model's, made [at], whose request
/// sent [input] tokens, its cache gave [cached] and it wrote [output], as
/// agy 1.5.15 writes it (mechanics only).
String _agyStep(
  int step,
  DateTime at, {
  required int input,
  required int cached,
  required int output,
}) => jsonEncode({
  'step_index': step,
  'source': 'MODEL',
  'type': 'PLANNER_RESPONSE',
  'status': 'DONE',
  'created_at': at.toUtc().toIso8601String(),
  'model': 'gemini-4-hydrogen-low',
  'content': 'Done.',
  'input_tokens': input,
  'cache_read_tokens': cached,
  'output_tokens': output,
});
