import 'dart:convert';

import 'package:ruddr_server/src/antigravity/antigravity_adapter.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../transcripts/support/fixtures.dart';

/// Antigravity's calls run until their result (S259, round 1): a call is
/// drawn running, and the step of its result, which names no call, reads
/// as its result, which ends it as every agent's does, so what the chat
/// runs now names it, on its row as on a page, until it comes; its row's
/// as its tail starts on it (S279). A step of
/// its model's may hold its words and its calls together, each call after
/// the words, and is read the same. A call you denied, which no step ends,
/// ends with a later turn; and a call's id is its conversation's alone, as
/// each counts its steps from the first (round 2).
void main() {
  /// What [file]'s chat runs, as its tail starts on it, as a chat
  /// reopened reads it, named `turn` as [pagedCalls] names it.
  Future<List<ChatItem>> running(String file) =>
      callsRunningAtStart(const AntigravityAdapter(), file, key: 'turn');

  /// [file]'s newest page's calls: each one's command, and whether it runs.
  Future<List<(String?, bool)>> pagedCalls(String file) async {
    final page = await const TranscriptPager(
      adapter: AntigravityAdapter(),
    ).page([TranscriptFile(key: 'turn', path: file)]);
    return [
      for (final item in page.items)
        if (item.kind == ChatItemKind.toolCall)
          (item.toolSummary, item.running),
    ];
  }

  /// S259's live turn's steps: your message to run `ls`, its call of `ls`,
  /// its result, and its reply.
  List<String> turn() => Kit.named(
    'antigravity',
  ).lines('transcripts/turn.jsonl').toList();

  /// [files]' newest page, read together, the newest last.
  Future<List<ChatItem>> pagedTogether(List<TranscriptFile> files) async =>
      (await const TranscriptPager(adapter: AntigravityAdapter()).page(
        files,
      )).items;

  /// Step [line], of its model's, with [words] beside its calls.
  String withWords(String line, String words) => jsonEncode({
    ...jsonDecode(line) as Map<String, Object?>,
    'content': words,
  });

  group(
    'Given S259\'s live turn as far as its call of `ls`, whose result hasn\'t come,',
    () {
      late String file;

      setUpAll(() async {
        file = '${(await scratchFolder()).path}/turn.jsonl';
        await writeLines(file, turn().take(2));
      });

      test(
        'when a tail starts on it, '
        'then `ls` is the call it runs.',
        () async {
          final calls = await running(file);

          expect([for (final call in calls) call.toolSummary], ['ls']);
        },
      );

      test(
        'when a page reads it, '
        'then its call of `ls` reads as running.',
        () async {
          expect(await pagedCalls(file), [('ls', true)]);
        },
      );

      test(
        'when a tail starts on it, and a page reads it, '
        'then the call it runs is the page\'s call of `ls`, by its id.',
        () async {
          final calls = await running(file);
          final page = await pagedTogether([
            TranscriptFile(key: 'turn', path: file),
          ]);

          expect(
            [for (final call in calls) call.toolCallId],
            [
              for (final item in page)
                if (item.kind == ChatItemKind.toolCall) item.toolCallId,
            ],
          );
        },
      );
    },
  );

  group(
    'Given S259\'s live turn as far as its call of `ls`, the step of that call holding the words "I\'ll list them." too, its result not come,',
    () {
      late String file;

      setUpAll(() async {
        file = '${(await scratchFolder()).path}/turn.jsonl';
        final steps = turn();
        await writeLines(file, [
          steps[0],
          withWords(steps[1], 'I\'ll list them.'),
        ]);
      });

      test(
        'when a tail starts on it, '
        'then `ls` is the call it runs.',
        () async {
          final calls = await running(file);

          expect([for (final call in calls) call.toolSummary], ['ls']);
        },
      );
    },
  );

  group(
    'Given S259\'s live turn whole, the step of its call of `ls` holding the words "I\'ll list them." too, then its result and its reply,',
    () {
      late String file;

      setUpAll(() async {
        file = '${(await scratchFolder()).path}/turn.jsonl';
        final steps = turn();
        await writeLines(file, [
          steps[0],
          withWords(steps[1], 'I\'ll list them.'),
          ...steps.skip(2),
        ]);
      });

      test(
        'when a page reads it, '
        'then its call of `ls` reads as ended.',
        () async {
          expect(await pagedCalls(file), [('ls', false)]);
        },
      );

      test(
        'when a tail starts on it, '
        'then it runs no call.',
        () async {
          expect(await running(file), isEmpty);
        },
      );
    },
  );

  group(
    'Given S259\'s probe conversation, its call of `touch denied.txt` you denied on its dialog, which no step ends, and the turns after it,',
    () {
      late String file;

      setUpAll(() async {
        file = '${(await scratchFolder()).path}/probe.jsonl';
        await writeLines(
          file,
          Kit.named('antigravity').lines('transcripts/probe.jsonl'),
        );
      });

      test(
        'when a page reads it, '
        'then its call of `touch denied.txt` reads as ended.',
        () async {
          expect(
            [
              for (final (command, running) in await pagedCalls(file))
                if (command == 'touch denied.txt') running,
            ],
            [false],
          );
        },
      );
    },
  );

  group(
    'Given a chat\'s two conversations, the first S259\'s live turn whole, its call of `ls` ended by its result, the second a fresh one an hour on, as far as its call of `ls` at the same step, its result not come,',
    () {
      late String folder;

      setUpAll(() async {
        folder = (await scratchFolder()).path;
        final steps = turn();
        await writeLines('$folder/first.jsonl', steps);
        await writeLines('$folder/second.jsonl', [
          for (final step in steps.take(2))
            jsonEncode({
              ...jsonDecode(step) as Map<String, Object?>,
              'created_at': '2026-11-30T11:48:17Z',
            }),
        ]);
      });

      test(
        'when a page reads both, '
        'then the first\'s result answers the first\'s call alone, and the second\'s call runs.',
        () async {
          final items = await pagedTogether([
            TranscriptFile(key: 'first', path: '$folder/first.jsonl'),
            TranscriptFile(key: 'second', path: '$folder/second.jsonl'),
          ]);

          final result = items.singleWhere(
            (item) => item.kind == ChatItemKind.toolResult,
          );

          expect(
            [
              for (final item in items)
                if (item.kind == ChatItemKind.toolCall)
                  (item.toolCallId == result.toolCallId, item.running),
            ],
            [(true, false), (false, true)],
          );
        },
      );
    },
  );
}
