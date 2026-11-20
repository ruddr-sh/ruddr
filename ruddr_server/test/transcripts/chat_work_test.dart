import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_work.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart' show claudePrompt;
import '../chats/support/link_lines.dart' show claudeToolUse;
import 'support/fixtures.dart';

/// A chat's work as its agent's record tells it (S130; review.md, Round
/// 3), which its review reads its folders from: each file its own tools
/// wrote, and each folder it worked in, its starting folder, a folder its
/// commands ran in. Claude's lines carry the folder each was written in;
/// Codex's patches name their files in full, and its `exec` gives each
/// command its `workdir` (0.169's probe). What a record told is kept, so
/// a reader started again reads on from there. The records are made up.
void main() {
  DateTime at(int minute) => DateTime.utc(2026, 11, 20, 9, minute);

  group(
    'Given a Claude record whose agent, in /work/app, wrote lib/picker.dart with Write, '
    'edited lib/sled.dart with Edit and read README.md, '
    'then ran a command in /work/app-sled,',
    () {
      late String path;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/claude.jsonl';
        await writeLines(path, [
          _inFolder(claudePrompt('ask', 'Draw the picker', at(0)), '/work/app'),
          _inFolder(
            claudeToolUse('toolu_1', 'Write', {
              'file_path': '/work/app/lib/picker.dart',
              'content': 'class Picker {}\n',
            }, at(1)),
            '/work/app',
          ),
          _inFolder(
            claudeToolUse('toolu_2', 'Edit', {
              'file_path': '/work/app/lib/sled.dart',
              'old_string': 'a',
              'new_string': 'b',
            }, at(2)),
            '/work/app',
          ),
          _inFolder(
            claudeToolUse('toolu_3', 'Read', {
              'file_path': '/work/app/README.md',
            }, at(3)),
            '/work/app',
          ),
          _inFolder(
            claudeToolUse('toolu_4', 'Bash', {
              'command': 'dart format lib',
            }, at(4)),
            '/work/app-sled',
          ),
        ]);
      });

      group('when its work is read,', () {
        late ChatWork work;

        setUpAll(() async {
          work = await ChatWorkReader().read(1, AgentKind.claude, [path]);
        });

        test(
          'then it wrote lib/picker.dart and lib/sled.dart, at their calls\' times, and not README.md.',
          () {
            expect(work.wrote, {
              '/work/app/lib/picker.dart': at(1),
              '/work/app/lib/sled.dart': at(2),
            });
          },
        );

        test(
          'then it worked in /work/app until its read and in /work/app-sled at its command.',
          () {
            expect(work.worked, {'/work/app': at(3), '/work/app-sled': at(4)});
          },
        );
      });
    },
  );

  group(
    'Given a Codex record whose turn ran in /work/app, '
    'whose patch updated lib/picker.dart and moved lib/old.dart to lib/new.dart, '
    'whose failed patch named lib/never.dart, '
    'and whose exec ran a command in /work/app-sled,',
    () {
      late String path;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/codex.jsonl';
        await writeLines(path, [
          _codexTurnContext('/work/app', at(0)),
          _codexPatch(
            {
              '/work/app/lib/picker.dart': {'type': 'update'},
              '/work/app/lib/old.dart': {
                'type': 'update',
                'move_path': '/work/app/lib/new.dart',
              },
            },
            status: 'completed',
            at: at(1),
          ),
          _codexPatch(
            {
              '/work/app/lib/never.dart': {'type': 'add'},
            },
            status: 'failed',
            at: at(2),
          ),
          _codexExec(
            'const r = await tools.exec_command({cmd: "dart format lib", '
            'workdir: "/work/app-sled"}); text(JSON.stringify(r));',
            at(3),
          ),
        ]);
      });

      group('when its work is read,', () {
        late ChatWork work;

        setUpAll(() async {
          work = await ChatWorkReader().read(2, AgentKind.codex, [path]);
        });

        test(
          'then it wrote lib/picker.dart, lib/old.dart and lib/new.dart, and not lib/never.dart.',
          () {
            expect(work.wrote, {
              '/work/app/lib/picker.dart': at(1),
              '/work/app/lib/old.dart': at(1),
              '/work/app/lib/new.dart': at(1),
            });
          },
        );

        test('then it worked in /work/app and in /work/app-sled.', () {
          expect(work.worked, {'/work/app': at(0), '/work/app-sled': at(3)});
        });
      });
    },
  );

  group(
    'Given a Claude record whose agent wrote lib/picker.dart, read by a reader that keeps its readings in a folder,',
    () {
      late String folder;
      late String path;

      setUp(() async {
        final scratch = (await scratchFolder()).path;
        folder = '$scratch/work';
        path = '$scratch/claude.jsonl';
        await writeLines(path, [
          claudeToolUse('toolu_1', 'Write', {
            'file_path': '/work/app/lib/picker.dart',
          }, at(1)),
        ]);
        await ChatWorkReader(
          directory: folder,
        ).read(3, AgentKind.claude, [path]);
      });

      test(
        'when the line it read is blanked, the record grows by a Write of lib/sled.dart, '
        'and a reader started again on that folder reads it, '
        'then it holds both writes: what was read isn\'t read again.',
        () async {
          final read = await File(path).readAsString();
          await File(path).writeAsString('${' ' * (read.length - 1)}\n');
          await appendLines(path, [
            claudeToolUse('toolu_2', 'Write', {
              'file_path': '/work/app/lib/sled.dart',
            }, at(2)),
          ]);

          final work = await ChatWorkReader(
            directory: folder,
          ).read(3, AgentKind.claude, [path]);

          expect(work.wrote, {
            '/work/app/lib/picker.dart': at(1),
            '/work/app/lib/sled.dart': at(2),
          });
        },
      );
    },
  );
}

/// [line], a Claude record's line, written in [cwd], as each of its lines
/// names its folder.
String _inFolder(String line, String cwd) => jsonEncode({
  ...jsonDecode(line) as Map<String, Object?>,
  'cwd': cwd,
});

/// Codex's turn in [cwd], as its `turn_context` line tells it.
String _codexTurnContext(String cwd, DateTime at) => jsonEncode({
  'timestamp': at.toUtc().toIso8601String(),
  'type': 'turn_context',
  'payload': {'cwd': cwd, 'model': 'gpt-6-luna'},
});

/// Codex's patch of [changes], each by its full path, ended with
/// [status], as its FileChange item tells it (0.169's probe).
String _codexPatch(
  Map<String, Map<String, Object?>> changes, {
  required String status,
  required DateTime at,
}) => jsonEncode({
  'timestamp': at.toUtc().toIso8601String(),
  'type': 'event_msg',
  'payload': {
    'type': 'item_completed',
    'item': {
      'type': 'FileChange',
      'id': 'exec-1',
      'changes': changes,
      'status': status,
    },
  },
});

/// Codex's `exec` call running [script], as 0.169 records it.
String _codexExec(String script, DateTime at) => jsonEncode({
  'timestamp': at.toUtc().toIso8601String(),
  'type': 'response_item',
  'payload': {
    'type': 'custom_tool_call',
    'status': 'completed',
    'call_id': 'call_1',
    'name': 'exec',
    'input': script,
  },
});
