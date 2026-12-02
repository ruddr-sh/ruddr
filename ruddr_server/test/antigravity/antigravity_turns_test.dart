import 'dart:io';

import 'package:ruddr_server/src/antigravity/antigravity_adapter.dart';
import 'package:ruddr_server/src/calls/your_turn.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:ruddr_server/src/transcripts/summary.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../transcripts/support/fixtures.dart';

/// Antigravity's reply ends its turn as it draws it, by its own step (S259,
/// the turn-end ruling A): a step of its model's that calls no tool, with
/// no line of its own for the end. The readers of turns take its end where
/// every agent's is told (turnEndIn): the chat's tail, what last answered
/// you, and whose turn it was.
void main() {
  const adapter = AntigravityAdapter();

  group(
    'Given S259\'s probe conversation, whose six replies each end their turn, from 07:48:24 to 08:46:40, and whose turn at 08:43:29 a denied call left with no reply,',
    () {
      late String path;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/probe.jsonl';
        await writeLines(
          path,
          Kit.named('antigravity').lines('transcripts/probe.jsonl'),
        );
      });

      group('when a tail reads it,', () {
        late List<TailEvent> told;

        setUpAll(() async {
          told = await ChatTail.replay(
            adapter: adapter,
            key: 'probe',
            path: path,
            since: DateTime.utc(2026),
            to: await File(path).length(),
          );
        });

        test('then each reply ends its turn, answering you.', () {
          expect(
            [
              for (final event in told)
                if (event case TailTurnFinished(:final at, :final answered))
                  (at, answered),
            ],
            [
              (DateTime.utc(2026, 11, 30, 7, 48, 24), true),
              (DateTime.utc(2026, 11, 30, 7, 49, 2), true),
              (DateTime.utc(2026, 11, 30, 8, 42, 59), true),
              (DateTime.utc(2026, 11, 30, 8, 43, 20), true),
              (DateTime.utc(2026, 11, 30, 8, 46, 20), true),
              (DateTime.utc(2026, 11, 30, 8, 46, 40), true),
            ],
          );
        });

        test('then each reply is told before its turn\'s end.', () {
          final ends = [
            for (final (index, event) in told.indexed)
              if (event is TailTurnFinished) index,
          ];

          expect(
            [
              for (final end in ends)
                told
                    .take(end)
                    .whereType<TailItems>()
                    .expand((event) => event.items)
                    .lastOrNull
                    ?.at,
            ],
            [
              DateTime.utc(2026, 11, 30, 7, 48, 24),
              DateTime.utc(2026, 11, 30, 7, 49, 2),
              DateTime.utc(2026, 11, 30, 8, 42, 59),
              DateTime.utc(2026, 11, 30, 8, 43, 20),
              DateTime.utc(2026, 11, 30, 8, 46, 20),
              DateTime.utc(2026, 11, 30, 8, 46, 40),
            ],
          );
        });
      });

      group('when it is summarized,', () {
        late TranscriptSummary summary;

        setUpAll(() async {
          summary = await summarize(
            [TranscriptFile(key: 'probe', path: path)],
            adapter,
            session: 'probe',
          );
        });

        test(
          'then you were last answered at its last reply, 08:46:40, the end of its last turn.',
          () {
            expect(
              (summary.answeredAt, summary.lastTurnEndedAt),
              (
                DateTime.utc(2026, 11, 30, 8, 46, 40),
                DateTime.utc(2026, 11, 30, 8, 46, 40),
              ),
            );
          },
        );

        test('then its conversation ends at rest.', () {
          expect(summary.sessionAtRest, isTrue);
        });
      });

      test(
        'when the turn its reply ended at 08:46:40 is read back, '
        'then it is yours.',
        () async {
          expect(
            await yourTurnEndingAt(
              [TranscriptFile(key: 'probe', path: path)],
              adapter,
              DateTime.utc(2026, 11, 30, 8, 46, 40),
            ),
            isTrue,
          );
        },
      );
    },
  );
}
