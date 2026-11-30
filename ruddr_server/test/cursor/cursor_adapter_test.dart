import 'dart:convert';

import 'package:ruddr_server/src/cursor/cursor_adapter.dart';
import 'package:ruddr_server/src/cursor/cursor_reader.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

import 'support/cursor_kit.dart';

/// The probe's chat in Cursor's kit (docs/probes/s186-probe.txt).
const _chat = '68a35624-2617-4e47-a035-4206b7f87302';

/// A Cursor chat's transcript, the lines its reader follows its store into,
/// reads as its turns (S187): your words, the commands it ran, its replies
/// and each turn's end.
void main() {
  group(
    'Given Cursor\'s kit chat after its resume, three turns of a shell command and a reply each, read through its reader,',
    () {
      late List<Map<String, Object?>> lines;

      setUpAll(() async {
        final reader = CursorReader(
          node: cursorNode(),
          chats: await chatsAt('resume', _chat),
        );
        lines = await reader.read(_chat);
      });

      group('when its lines are parsed,', () {
        late List<TranscriptEntry> entries;

        setUpAll(() {
          entries = [
            for (final line in lines)
              const CursorAdapter().parse(jsonEncode(line)),
          ];
        });

        List<ChatItem> itemsOf(ChatItemKind kind) => [
          for (final entry in entries)
            if (entry case ItemEntry(:final item) when item.kind == kind) item,
        ];

        test('then each message you sent reads as your words, in order.', () {
          expect(
            [for (final item in itemsOf(ChatItemKind.userText)) item.text],
            [
              'Run the shell command ls in this folder, then tell me in one '
                  'short sentence how many files it lists.',
              'Now run the shell command wc -l notes.txt, then tell me in one '
                  'short sentence how many lines it has.',
              'Run the shell command echo resumed, then tell me in one short '
                  'sentence what it printed.',
            ],
          );
        });

        test('then each call reads as the command it ran.', () {
          expect(
            [
              for (final item in itemsOf(ChatItemKind.toolCall))
                (item.toolName, item.toolSummary),
            ],
            [
              ('command', 'ls'),
              ('command', 'wc -l notes.txt'),
              ('command', 'echo resumed'),
            ],
          );
        });

        test('then each reply reads as its words.', () {
          expect(
            [for (final item in itemsOf(ChatItemKind.assistantText)) item.text],
            [
              'The command lists 2 files.',
              '`notes.txt` has 2 lines.',
              'It printed `resumed`.',
            ],
          );
        });

        test('then each call runs until its result, by its call\'s id.', () {
          expect(
            [
              for (final item in itemsOf(ChatItemKind.toolCall))
                (item.running, item.toolCallId),
            ],
            [
              for (final item in itemsOf(ChatItemKind.toolResult))
                (true, item.toolCallId),
            ],
          );
        });

        test('then the two turns a later one follows end.', () {
          expect(entries.whereType<TurnFinished>(), hasLength(2));
        });

        test('then its title reads as the one Cursor gave it.', () {
          expect(
            [
              for (final entry in entries)
                if (entry is TitleEntry) entry.title,
            ],
            ['List Files Count'],
          );
        });

        test(
          'then its model, which its store names with no effort, tells nothing it runs on.',
          () {
            expect(entries.whereType<RunsOnEntry>(), isEmpty);
          },
        );
      });
    },
  );

  test(
    'Given the turn\'s end a launch that found Cursor logged out wrote, at 10:00, '
    'when it is parsed, '
    'then its turn ends on the login, at 10:00.',
    () {
      final entry = const CursorAdapter().parse(
        jsonEncode({
          'type': 'turnEnded',
          'id': 'login:2026-11-27T10:00:00.000Z',
          'at': '2026-11-27T10:00:00.000Z',
          'failure': 'login',
        }),
      );

      expect(
        entry,
        isA<TurnFinished>().having(
          (entry) => (entry.failure?.cause, entry.failure?.at),
          'failure',
          (InterruptionCause.login, DateTime.utc(2026, 11, 27, 10)),
        ),
      );
    },
  );

  test(
    'Given the summary\'s line its hook wrote at 10:00, '
    'when it is parsed, '
    'then it reads as the compaction\'s line, at 10:00.',
    () {
      final entry = const CursorAdapter().parse(
        jsonEncode({
          'type': 'compacted',
          'id': 'compacted:2026-11-27T10:00:00.000Z',
          'at': '2026-11-27T10:00:00.000Z',
        }),
      );

      expect(
        entry,
        isA<ItemEntry>().having(
          (entry) => (entry.item.kind, entry.item.at),
          'item',
          (ChatItemKind.compaction, DateTime.utc(2026, 11, 27, 10)),
        ),
      );
    },
  );

  test(
    'Given a model line whose slug names Luna at its low effort, '
    'when it is parsed, '
    'then it runs on Luna at low.',
    () {
      final entry = const CursorAdapter().parse(
        jsonEncode({
          'type': 'runsOn',
          'id': 'runsOn',
          'model': 'gpt-5.6-luna-low',
        }),
      );

      expect(
        entry,
        isA<RunsOnEntry>()
            .having((entry) => entry.model, 'model', 'gpt-5.6-luna')
            .having((entry) => entry.effort, 'effort', 'low'),
      );
    },
  );

  test(
    'Given a shell call of Ruddr\'s own ruddr state item, '
    'when it is parsed, '
    'then it reads as the state\'s update of its block, never as a command.',
    () {
      final entry = const CursorAdapter().parse(
        jsonEncode({
          'type': 'toolCall',
          'id': 'turn:0',
          'callId': 'call-1',
          'at': '2026-11-27T10:00:00.000Z',
          'tool': 'shellToolCall',
          'args': {
            'command':
                "ruddr state item build --feature 'Build' <<'MD'\nChecking\nMD",
          },
        }),
      );

      expect(
        entry,
        isA<ItemEntry>()
            .having(
              (entry) => entry.item.kind,
              'kind',
              ChatItemKind.stateUpdated,
            )
            .having((entry) => entry.item.stateBlock, 'block', 'build'),
      );
    },
  );
}
