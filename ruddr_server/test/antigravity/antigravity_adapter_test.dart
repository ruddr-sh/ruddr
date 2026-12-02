import 'package:ruddr_server/src/antigravity/antigravity_adapter.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';

/// Antigravity's steps read as a chat (S259): your words, its words and
/// calls, each call running until the step of its result, which names
/// none, reads as its result, and its compaction.
void main() {
  group(
    'Given S259\'s probe conversation, of four turns, a call you denied on its dialog, a /compact and an image\'s path,',
    () {
      group('when its steps are read,', () {
        late List<TranscriptEntry> entries;

        setUpAll(() {
          entries = [
            for (final line in Kit.named(
              'antigravity',
            ).lines('transcripts/probe.jsonl'))
              const AntigravityAdapter().parse(line),
          ];
        });

        /// Every item [entries] draw, each line's in order.
        List<ChatItem> drawn() => [
          for (final entry in entries)
            if (entry case ItemEntry(:final item, :final after)) ...[
              item,
              ...after,
            ],
        ];

        test(
          'then each message you sent reads as your words alone, agy\'s metadata after them left out.',
          () {
            expect(
              [
                for (final item in drawn())
                  if (item.kind == ChatItemKind.userText) item.text,
              ].take(2),
              [
                'Run the shell command ls in this folder, then tell me in one '
                    'short sentence how many files it lists.',
                'Now run the shell command wc -l notes.txt, then tell me in one '
                    'short sentence how many lines it has.',
              ],
            );
          },
        );

        test(
          'then each command its shell tool ran reads as that command.',
          () {
            expect(
              [
                for (final item in drawn())
                  if (item.kind == ChatItemKind.toolCall &&
                      item.toolName == 'command')
                    item.toolSummary,
              ],
              [
                'ls',
                'ls',
                'wc -l notes.txt',
                'echo resumed',
                'touch made.txt',
                'touch denied.txt',
              ],
            );
          },
        );

        test(
          'then each call it made reads as running, until its result.',
          () {
            expect(
              {
                for (final item in drawn())
                  if (item.kind == ChatItemKind.toolCall) item.running,
              },
              {true},
            );
          },
        );

        test(
          'then each result ends the call before it, and the call you denied stays unended.',
          () {
            final ended = {
              for (final item in drawn())
                if (item.kind == ChatItemKind.toolResult) item.toolCallId,
            };
            final calls = [
              for (final item in drawn())
                if (item.kind == ChatItemKind.toolCall) item.toolCallId,
            ];

            expect(
              [
                ended.difference(calls.toSet()).toList(),
                calls.where((call) => !ended.contains(call)).toList(),
              ],
              [
                <String>[],
                ['agy-call:27'],
              ],
            );
          },
        );

        test(
          'then its compaction reads as one, at 08:46:13.',
          () {
            expect(
              [
                for (final item in drawn())
                  if (item.kind == ChatItemKind.compaction) item.at,
              ],
              [DateTime.utc(2026, 11, 30, 8, 46, 13)],
            );
          },
        );

        test(
          'then each reply ends its turn as it draws it, and no other step does.',
          () {
            expect(
              [
                for (final entry in entries)
                  if (turnEndIn(entry) case final end?)
                    (
                      end.at,
                      entry is ItemEntry ? entry.item.kind : null,
                    ),
              ],
              [
                (
                  DateTime.utc(2026, 11, 30, 7, 48, 24),
                  ChatItemKind.assistantText,
                ),
                (
                  DateTime.utc(2026, 11, 30, 7, 49, 2),
                  ChatItemKind.assistantText,
                ),
                (
                  DateTime.utc(2026, 11, 30, 8, 42, 59),
                  ChatItemKind.assistantText,
                ),
                (
                  DateTime.utc(2026, 11, 30, 8, 43, 20),
                  ChatItemKind.assistantText,
                ),
                (
                  DateTime.utc(2026, 11, 30, 8, 46, 20),
                  ChatItemKind.assistantText,
                ),
                (
                  DateTime.utc(2026, 11, 30, 8, 46, 40),
                  ChatItemKind.assistantText,
                ),
              ],
            );
          },
        );
      });
    },
  );
}
