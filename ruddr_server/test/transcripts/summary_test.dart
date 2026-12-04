import 'dart:io';

import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:ruddr_server/src/transcripts/summary.dart';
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
      });

      test(
        'when a tail starts on its newest transcript, '
        'then nothing is running: its turn finished.',
        () async {
          expect(await callsRunningAtStart(claude, files[1].path), isEmpty);
        },
      );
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
      'then its latest message is the one the call answers.',
      () async {
        final summary = await summarize(files, claude);

        expect(
          summary.latestMessage?.text,
          'Run `ls command_server/hooks` with the Bash tool, then reply '
          'with how many files it lists.',
        );
      },
    );

    test(
      'when a tail starts on it, '
      'then the call runs, since its start.',
      () async {
        final calls = await callsRunningAtStart(claude, files[0].path);

        expect(
          [for (final call in calls) (call.toolSummary, call.at)],
          [
            (
              'List files in command_server/hooks',
              DateTime.utc(2026, 11, 7, 6, 58, 38, 122),
            ),
          ],
        );
      },
    );
  });

  group(
    'Given L220\'s Codex probe transcript, its turn cut before its final answer, after its last progress note,',
    () {
      late List<TranscriptFile> files;

      setUpAll(() async {
        final folder = (await scratchFolder()).path;
        files = [TranscriptFile(key: 'c-1', path: '$folder/c-1.jsonl')];
        final lines = fixtureLines('codex/progress_notes.jsonl');
        final answer = lines.indexWhere(
          (line) => line.contains('"phase":"final_answer"'),
        );
        await writeLines(files[0].path, lines.take(answer));
      });

      test(
        'when its end is summarized, '
        'then its latest message is your prompt, never a progress note.',
        () async {
          final summary = await summarize(files, const CodexAdapter());

          expect(
            summary.latestMessage?.text,
            'Before each step, write one short sentence saying what you will '
            'do next. Step 1: call the probe server\'s echo tool with the text '
            'hello. Step 2: create a file named notes.txt holding the line one '
            'line, by applying a patch. Step 3: run ls. Then reply with how '
            'many files the folder holds.',
          );
        },
      );
    },
  );

  group(
    'Given L233\'s Claude probe transcript, cut before its reply, after its progress note and its call,',
    () {
      late List<TranscriptFile> files;

      setUpAll(() async {
        final folder = (await scratchFolder()).path;
        files = [TranscriptFile(key: 'c-1', path: '$folder/c-1.jsonl')];
        final lines = fixtureLines('claude/progress_notes.jsonl');
        final reply = lines.indexWhere(
          (line) => line.contains('"stop_reason":"end_turn"'),
        );
        await writeLines(files[0].path, lines.take(reply));
      });

      test(
        'when its end is summarized, '
        'then its latest message is your prompt, never its progress note.',
        () async {
          final summary = await summarize(files, const ClaudeAdapter());

          expect(
            summary.latestMessage?.text,
            'First write one short sentence saying you will count the lines '
            'of words.txt. Then run `wc -l words.txt` with your Bash tool. '
            'Then reply with the count in one short sentence.',
          );
        },
      );
    },
  );

  group('Given L233\'s whole Claude probe transcript,', () {
    late List<TranscriptFile> files;

    setUpAll(() async {
      final folder = (await scratchFolder()).path;
      files = [TranscriptFile(key: 'c-1', path: '$folder/c-1.jsonl')];
      await File(fixture('claude/progress_notes.jsonl')).copy(files[0].path);
    });

    test(
      'when its end is summarized, '
      'then its latest message is its reply.',
      () async {
        final summary = await summarize(files, const ClaudeAdapter());

        expect(summary.latestMessage?.text, 'words.txt has 3 lines.');
      },
    );
  });

  group('Given L220\'s whole Codex probe transcript,', () {
    late List<TranscriptFile> files;

    setUpAll(() async {
      final folder = (await scratchFolder()).path;
      files = [TranscriptFile(key: 'c-1', path: '$folder/c-1.jsonl')];
      await File(fixture('codex/progress_notes.jsonl')).copy(files[0].path);
    });

    test(
      'when its end is summarized, '
      'then its latest message is its final answer.',
      () async {
        final summary = await summarize(files, const CodexAdapter());

        expect(summary.latestMessage?.text, 'The folder holds **1 file**.');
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
      'then it has no title, since Codex gives none.',
      () async {
        final summary = await summarize(files, const CodexAdapter());

        expect(summary.title, isNull);
      },
    );

    test(
      'when a tail starts on it, '
      'then the call runs.',
      () async {
        final calls = await callsRunningAtStart(
          const CodexAdapter(),
          files[0].path,
        );

        expect(
          [for (final call in calls) call.id],
          ['call_828082383cd042b5911e45c067835a7f'],
        );
      },
    );
  });
}
