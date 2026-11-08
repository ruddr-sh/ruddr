import 'dart:io';

import 'package:command_server/src/transcripts/claude_adapter.dart';
import 'package:command_server/src/transcripts/codex_adapter.dart';
import 'package:command_server/src/transcripts/pager.dart';
import 'package:command_server/src/transcripts/summary.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

void main() {
  const claude = ClaudeAdapter();

  group(
    'Given a chat whose agent wrote the main probe transcript and cleared into a second,',
    () {
      late List<TranscriptFile> files;

      setUpAll(() async {
        final folder = (await scratchFolder()).path;
        files = [
          TranscriptFile(key: 's-1', path: '$folder/s-1.jsonl'),
          TranscriptFile(key: 's-2', path: '$folder/s-2.jsonl'),
        ];
        await File(fixture('claude/main.jsonl')).copy(files[0].path);
        await File(fixture('claude/cleared.jsonl')).copy(files[1].path);
      });

      group('when its end is summarized,', () {
        late TranscriptSummary summary;

        setUpAll(() async {
          summary = await summarize(files, claude);
        });

        test('then its title is the newest transcript\'s.', () {
          expect(summary.title, 'Cleared');
        });

        test('then its latest message is the agent\'s last reply.', () {
          expect(
            (summary.latestMessage?.text, summary.latestMessage?.at),
            ('cleared.', DateTime.utc(2026, 11, 7, 6, 59, 28, 530)),
          );
        });

        test('then its latest-line time is the newest file\'s write time.', () {
          expect(
            summary.latestLineAt,
            File(files[1].path).lastModifiedSync().toUtc(),
          );
        });

        test('then nothing is running: its turn finished.', () {
          expect(summary.runningCall, isNull);
        });
      });
    },
  );

  group('Given a Claude transcript that ends at a running tool call,', () {
    late List<TranscriptFile> files;

    setUpAll(() async {
      final folder = (await scratchFolder()).path;
      files = [TranscriptFile(key: 's-1', path: '$folder/s-1.jsonl')];
      final lines = fixtureLines('claude/main.jsonl');
      final call = lines.indexWhere((line) => line.contains('"tool_use"'));
      await writeLines(files[0].path, lines.take(call + 1));
    });

    test(
      'when its end is summarized, '
      'then the call runs, since its start.',
      () async {
        final summary = await summarize(files, claude);

        expect(
          (
            summary.runningCall?.toolSummary,
            summary.runningCall?.at,
            summary.latestMessage?.text,
          ),
          (
            'List files in command_server/hooks',
            DateTime.utc(2026, 11, 7, 6, 58, 38, 122),
            'Run `ls command_server/hooks` with the Bash tool, then reply '
                'with how many files it lists.',
          ),
        );
      },
    );
  });

  group('Given a Codex transcript that ends at a call with no output yet,', () {
    late List<TranscriptFile> files;

    setUpAll(() async {
      final folder = (await scratchFolder()).path;
      files = [TranscriptFile(key: 'c-1', path: '$folder/c-1.jsonl')];
      final lines = fixtureLines('codex/main.jsonl');
      final call = lines.indexWhere(
        (line) => line.contains('"custom_tool_call"'),
      );
      await writeLines(files[0].path, lines.take(call + 1));
    });

    test(
      'when its end is summarized, '
      'then the call runs, with no title, since Codex gives none.',
      () async {
        final summary = await summarize(files, const CodexAdapter());

        expect(
          (summary.runningCall?.id, summary.title),
          ('call_828082383cd042b5911e45c067835a7f', null),
        );
      },
    );
  });
}
