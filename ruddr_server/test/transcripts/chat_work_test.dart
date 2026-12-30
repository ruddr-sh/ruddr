import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_work.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart' show claudePrompt;
import '../chats/support/link_lines.dart' show claudeToolUse;
import '../contract/support/kit.dart';
import '../grok/support/grok_lines.dart' show grokCall;
import '../hc/support/waits.dart' show until, untilDone;
import 'support/fixtures.dart';

/// A chat's work as its agent's record tells it (S130; review.md, Round
/// 3), which its review reads its folders from: each file its own tools
/// wrote, and each folder it worked in, its starting folder, a folder its
/// commands ran in. Claude's lines carry the folder each was written in;
/// Codex's patches name their files in full, and its `exec` gives each
/// command its `workdir` (0.169's probe). Grok's and Antigravity's calls
/// name the files their write tools wrote by their full paths, and Grok's
/// shell its folder (S387), else it ran in its chat's (S507), as their
/// kits' probes recorded them. What a record told is kept, so a reader
/// started again reads on from there. A reading's rule is its agent's:
/// one kept under its agent's earlier rule is read anew whole where its
/// record is, and keeps what it told where its record went (S507).
/// Claude's and Codex's records are made up, and Grok's that write files.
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

        test(
          'then its calls had named README.md, which it only read, once they read it (S741).',
          () {
            expect(
              [
                work.touchedBy(at(2), 'README.md'),
                work.touchedBy(at(3), 'README.md'),
              ],
              [
                isEmpty,
                ['/work/app/README.md'],
              ],
            );
          },
        );

        test(
          'then it was in /work/app at its read and in /work/app-sled after its command (S741).',
          () {
            expect(
              [work.folderAt(at(3)), work.folderAt(at(5))],
              ['/work/app', '/work/app-sled'],
            );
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

        test(
          'then its calls had named lib/new.dart, where the file it moved stands since, and not lib/old.dart (S741).',
          () {
            expect(
              [
                work.touchedBy(at(1), 'new.dart'),
                work.touchedBy(at(1), 'old.dart'),
              ],
              [
                ['/work/app/lib/new.dart'],
                isEmpty,
              ],
            );
          },
        );

        test('then it worked in /work/app and in /work/app-sled.', () {
          expect(work.worked, {'/work/app': at(0), '/work/app-sled': at(3)});
        });
      });
    },
  );

  group(
    'Given Grok\'s recorded turn that wrote notes.txt with its edit call, '
    'and edited it with another and deleted it with its delete call, '
    'and never ran its shell,',
    () {
      /// The probe's notes.txt, as its recording names it.
      const notes =
          '/tmp/claude-1000/-home-someone-code-ruddr-server2/'
          '9fc9cf90-e942-4f30-bc66-1ca7db8d7eba/scratchpad/s387probe/work/'
          'notes.txt';
      late String path;

      setUpAll(() {
        path = Kit.named('grok').path('transcripts/files.jsonl');
      });

      group('when its work is read,', () {
        late ChatWork work;

        setUpAll(() async {
          work = await ChatWorkReader().read(4, AgentKind.grok, [path]);
        });

        test('then it wrote notes.txt, at its delete call\'s time.', () {
          expect(work.wrote, {
            notes: DateTime.utc(2026, 12, 8, 8, 31, 47, 75),
          });
        });

        test('then it worked in no folder a call named.', () {
          expect(work.worked, isEmpty);
        });
      });
    },
  );

  group(
    'Given Grok\'s recorded turn as far as its two edit calls of notes.txt, before its delete call,',
    () {
      late String path;

      setUpAll(() async {
        path = await linesBefore(
          Kit.named('grok').path('transcripts/files.jsonl'),
          '"deleteToolCall"',
        );
      });

      test(
        'when its work is read, '
        'then it wrote notes.txt, at its second edit call\'s time.',
        () async {
          final work = await ChatWorkReader().read(10, AgentKind.grok, [path]);

          expect(
            work.wrote.map((file, at) => MapEntry(file.split('/').last, at)),
            {
              'notes.txt': DateTime.utc(2026, 12, 8, 8, 31, 44, 760),
            },
          );
        },
      );
    },
  );

  group(
    'Given Grok\'s recorded first turn on Grok 4.7, whose shell call ran `ls` at 06:06:42.985 on Dec 17 and named no folder (S505\'s recording), in a chat whose folder is /work/app,',
    () {
      late String path;

      setUpAll(() {
        path = Kit.named('grok').path('transcripts/turn.jsonl');
      });

      test(
        'when its work is read, '
        'then it worked in its chat\'s folder, at its call\'s time, and wrote nothing (S507).',
        () async {
          final work = await ChatWorkReader().read(
            12,
            AgentKind.grok,
            [path],
            folder: '/work/app',
          );

          expect(
            [work.worked, work.wrote],
            [
              {'/work/app': DateTime.utc(2026, 12, 17, 6, 6, 42, 985)},
              isEmpty,
            ],
          );
        },
      );
    },
  );

  group(
    'Given a Grok shell call that names the folder it ran `ls` in, /work/app, as GPT-6 Luna\'s did on Grok 2.0.9 (S387; Grok 4.7\'s names none), at 04:22:23.586 on Dec 5, in a chat whose folder is /work/chat,',
    () {
      late String path;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/grok.jsonl';
        await writeLines(path, [
          jsonEncode({
            'type': 'toolCall',
            'id': 'dec7c0ed-d378-41a7-ac56-972c546ad8d2:0',
            'at': '2026-12-05T04:22:23.586Z',
            'tool': 'shellToolCall',
            'args': {
              'command': 'ls',
              'workingDirectory': '/work/app',
              'simpleCommands': ['ls'],
            },
          }),
        ]);
      });

      test(
        'when its work is read, '
        'then it worked in that folder alone, not its chat\'s, at its call\'s time, and wrote nothing (S507).',
        () async {
          final work = await ChatWorkReader().read(
            5,
            AgentKind.grok,
            [path],
            folder: '/work/chat',
          );

          expect(
            [work.worked, work.wrote],
            [
              {'/work/app': DateTime.utc(2026, 12, 5, 4, 22, 23, 586)},
              isEmpty,
            ],
          );
        },
      );
    },
  );

  group(
    'Given Grok\'s recorded turn that read an image with its read call alone,',
    () {
      late String path;

      setUpAll(() {
        path = Kit.named('grok').path('transcripts/image.jsonl');
      });

      group('when its work is read,', () {
        late ChatWork work;

        setUpAll(() async {
          work = await ChatWorkReader().read(6, AgentKind.grok, [path]);
        });

        test('then it wrote nothing.', () {
          expect(work.wrote, isEmpty);
        });

        test('then its calls had named one file, the image (S741).', () {
          expect(
            [for (final stay in work.touches) stay.path.split('.').last],
            ['png'],
          );
        });
      });
    },
  );

  group(
    'Given Antigravity\'s recorded turn that wrote notes.txt with write_file, '
    'and edited it with edit_file,',
    () {
      late String path;

      setUpAll(() {
        path = Kit.named('antigravity').path('transcripts/files.jsonl');
      });

      test(
        'when its work is read, '
        'then it wrote notes.txt, at its edit\'s step\'s time, and worked in no folder a call named.',
        () async {
          const notes =
              '/tmp/claude-1000/-home-someone-code-command-light/'
              '1f89bc73-0a86-4ad7-89cb-a9cdf10a0a99/scratchpad/l274probe/'
              'files-agy/notes.txt';

          final work = await ChatWorkReader().read(7, AgentKind.antigravity, [
            path,
          ]);

          expect(
            [work.wrote, work.worked],
            [
              {notes: DateTime.utc(2026, 12, 2, 21, 37, 51)},
              isEmpty,
            ],
          );
        },
      );
    },
  );

  group(
    'Given Antigravity\'s recorded turn as far as its write_file call of notes.txt, before it edited it,',
    () {
      late String path;

      setUpAll(() async {
        path = await linesBefore(
          Kit.named('antigravity').path('transcripts/files.jsonl'),
          '"edit_file"',
        );
      });

      test(
        'when its work is read, '
        'then it wrote notes.txt, at its write_file step\'s time.',
        () async {
          final work = await ChatWorkReader().read(11, AgentKind.antigravity, [
            path,
          ]);

          expect(
            work.wrote.map((file, at) => MapEntry(file.split('/').last, at)),
            {
              'notes.txt': DateTime.utc(2026, 12, 2, 21, 37, 46),
            },
          );
        },
      );
    },
  );

  group(
    'Given Antigravity\'s recorded turn that read an image with read_file alone,',
    () {
      late String path;

      setUpAll(() {
        path = Kit.named('antigravity').path('transcripts/image.jsonl');
      });

      group('when its work is read,', () {
        late ChatWork work;

        setUpAll(() async {
          work = await ChatWorkReader().read(8, AgentKind.antigravity, [path]);
        });

        test('then it wrote nothing.', () {
          expect(work.wrote, isEmpty);
        });

        test('then its calls had named one file, the image (S741).', () {
          expect(
            [for (final stay in work.touches) stay.path.split('.').last],
            ['png'],
          );
        });
      });
    },
  );

  group(
    'Given a Claude record whose agent edited lib/harbor.dart at 09:01 and at 09:05, and packages/tide/lib/harbor.dart at 09:03, read by a reader that keeps its readings in a folder,',
    () {
      late String folder;
      late String path;

      setUpAll(() async {
        final scratch = (await scratchFolder()).path;
        folder = '$scratch/work';
        path = '$scratch/claude.jsonl';
        await writeLines(path, [
          _edit('/work/app/lib/harbor.dart', at(1)),
          _edit('/work/app/packages/tide/lib/harbor.dart', at(3)),
          _edit('/work/app/lib/harbor.dart', at(5)),
        ]);
        await ChatWorkReader(
          directory: folder,
        ).read(17, AgentKind.claude, [path]);
      });

      group(
        'when the lines it read are blanked, and a reader started again on that folder reads it,',
        () {
          late ChatWork work;

          setUpAll(() async {
            final read = await File(path).readAsString();
            await File(path).writeAsString('${' ' * (read.length - 1)}\n');
            work = await ChatWorkReader(
              directory: folder,
            ).read(17, AgentKind.claude, [path]);
          });

          test(
            'then the harbor.dart its calls had named by 09:02 is lib\'s (S741).',
            () {
              expect(work.touchedBy(at(2), 'harbor.dart'), [
                '/work/app/lib/harbor.dart',
              ]);
            },
          );

          test(
            'then those by 09:04 are packages/tide\'s, the last, then lib\'s (S741).',
            () {
              expect(work.touchedBy(at(4), 'harbor.dart'), [
                '/work/app/packages/tide/lib/harbor.dart',
                '/work/app/lib/harbor.dart',
              ]);
            },
          );

          test(
            'then those by 09:06 are lib\'s, the last again, then packages/tide\'s (S741).',
            () {
              expect(work.touchedBy(at(6), 'harbor.dart'), [
                '/work/app/lib/harbor.dart',
                '/work/app/packages/tide/lib/harbor.dart',
              ]);
            },
          );
        },
      );
    },
  );

  group(
    'Given a Claude record whose agent edited lib/harbor.dart, read by a reader that keeps what it read an hour later,',
    () {
      late String folder;
      late String path;
      late ChatWorkReader reader;

      setUp(() async {
        final scratch = (await scratchFolder()).path;
        folder = '$scratch/work';
        path = '$scratch/claude.jsonl';
        await writeLines(path, [_edit('/work/app/lib/harbor.dart', at(1))]);
        reader = ChatWorkReader(
          directory: folder,
          keepAfter: const Duration(hours: 1),
        );
        addTearDown(reader.close);
        await reader.read(17, AgentKind.claude, [path]);
      });

      test('when its read has answered, '
          'then nothing of it is kept yet (S828).', () {
        expect(File('$folder/17.json').existsSync(), isFalse);
      });

      test(
        'when the server stops, and a reader started again on that folder reads it with its lines blank since, '
        'then its work still has lib/harbor.dart (S828).',
        () async {
          await reader.close();
          final read = await File(path).readAsString();
          await File(path).writeAsString('${' ' * (read.length - 1)}\n');
          final work = await ChatWorkReader(
            directory: folder,
          ).read(17, AgentKind.claude, [path]);

          expect(work.wrote.keys, ['/work/app/lib/harbor.dart']);
        },
      );

      test('when its chat is deleted, and the server stops, '
          'then nothing of it is kept (S828).', () async {
        await reader.forget(17);
        await reader.close();

        expect(File('$folder/17.json').existsSync(), isFalse);
      });
    },
  );

  test(
    'Given a Claude record whose agent edited 2,000 files, read once, and a disk still at taking what it told, '
    'when it is read again with an edit of lib/tide.dart since, '
    'then its work has that too, the disk still at it (S828).',
    () async {
      final scratch = (await scratchFolder()).path;
      final path = '$scratch/claude.jsonl';
      await writeLines(path, [
        for (var n = 0; n < 2000; n++)
          _edit('/work/app/lib/harbor_$n.dart', at(1)),
      ]);
      // A pipe holds who writes more than 64 KB to it until it's read.
      final pipe = '$scratch/work/17.json.new';
      await Directory('$scratch/work').create();
      final made = await Process.run('mkfifo', [pipe]);
      if (made.exitCode != 0) throw StateError('mkfifo: ${made.stderr}');
      final reader = ChatWorkReader(
        directory: '$scratch/work',
        keepAfter: Duration.zero,
      );
      addTearDown(reader.close);
      addTearDown(() async {
        final held = await File(pipe).open();
        await File(pipe).delete();
        while ((await held.read(1 << 16)).isNotEmpty) {}
        await held.close();
      });
      await reader.read(17, AgentKind.claude, [path]);
      await pumpEventQueue();

      await appendLines(path, [_edit('/work/app/lib/tide.dart', at(2))]);
      final work = await untilDone(
        reader.read(17, AgentKind.claude, [path]),
        'its second read',
      );

      expect(work.wrote.keys, contains('/work/app/lib/tide.dart'));
    },
  );

  test(
    'Given a Claude record whose agent edited lib/harbor.dart, and a reader that keeps what it read once it answered, '
    'when it reads the record, '
    'then it is kept with nothing more asked (S828).',
    () async {
      final scratch = (await scratchFolder()).path;
      final path = '$scratch/claude.jsonl';
      await writeLines(path, [_edit('/work/app/lib/harbor.dart', at(1))]);
      final reader = ChatWorkReader(
        directory: '$scratch/work',
        keepAfter: Duration.zero,
      );
      addTearDown(reader.close);

      await reader.read(17, AgentKind.claude, [path]);
      final kept = File('$scratch/work/17.json');
      await until(kept.existsSync, what: 'its reading kept');

      expect(kept.readAsStringSync(), contains('/work/app/lib/harbor.dart'));
    },
  );

  group(
    'Given a Claude record whose reading a server before S741 kept in a folder, read to its end, with lib/harbor.dart written last at 09:01 and packages/tide/lib/harbor.dart at 09:03, its lines blank since,',
    () {
      late String folder;
      late String path;

      setUp(() async {
        folder = (await scratchFolder()).path;
        path = '$folder/claude.jsonl';
        await writeLines(path, [' ' * 200]);
        await File('$folder/18.json').writeAsString(
          jsonEncode({
            'transcripts': {
              path: {
                'rule': 2,
                'readTo': await File(path).length(),
                'wrote': {
                  '/work/app/packages/tide/lib/harbor.dart': at(
                    3,
                  ).toIso8601String(),
                  '/work/app/lib/harbor.dart': at(1).toIso8601String(),
                },
                'worked': {'/work/app': at(3).toIso8601String()},
              },
            },
          }),
        );
      });

      test(
        'when it edits lib/harbor.dart again at 09:05, and a reader on that folder reads its work, '
        'then those its calls had named by 09:04 are packages/tide\'s, then lib\'s, by the times that were kept, and by 09:06 lib\'s is the last (S741).',
        () async {
          await appendLines(path, [_edit('/work/app/lib/harbor.dart', at(5))]);

          final work = await ChatWorkReader(
            directory: folder,
          ).read(18, AgentKind.claude, [path]);

          expect(
            [
              work.touchedBy(at(4), 'harbor.dart'),
              work.touchedBy(at(6), 'harbor.dart'),
            ],
            [
              [
                '/work/app/packages/tide/lib/harbor.dart',
                '/work/app/lib/harbor.dart',
              ],
              [
                '/work/app/lib/harbor.dart',
                '/work/app/packages/tide/lib/harbor.dart',
              ],
            ],
          );
        },
      );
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

  group(
    'Given Grok\'s recorded turn that wrote notes.txt, '
    'and whose reading a server before S387 kept in a folder, by its rule 1 and read to its end with no work,',
    () {
      late String folder;
      late String path;

      setUp(() async {
        folder = (await scratchFolder()).path;
        path = Kit.named('grok').path('transcripts/files.jsonl');
        await File('$folder/9.json').writeAsString(
          jsonEncode({
            'transcripts': {
              path: {
                'rule': 1,
                'readTo': await File(path).length(),
                'wrote': <String, Object?>{},
                'worked': <String, Object?>{},
              },
            },
          }),
        );
      });

      test(
        'when a reader on that folder reads its work, '
        'then it reads the record anew: it wrote notes.txt.',
        () async {
          final work = await ChatWorkReader(
            directory: folder,
          ).read(9, AgentKind.grok, [path]);

          expect(work.wrote.keys, [endsWith('/s387probe/work/notes.txt')]);
        },
      );
    },
  );

  group(
    'Given a copy of Grok\'s recorded first turn on Grok 4.7, whose shell call named no folder, read by a reader that keeps its readings in a folder, in a chat whose folder is /work/app,',
    () {
      late String folder;
      late String path;

      setUp(() async {
        final scratch = (await scratchFolder()).path;
        folder = '$scratch/work';
        path = '$scratch/turn.jsonl';
        await writeLines(
          path,
          Kit.named('grok').lines('transcripts/turn.jsonl'),
        );
        await ChatWorkReader(
          directory: folder,
        ).read(13, AgentKind.grok, [path], folder: '/work/app');
      });

      test(
        'when the lines it read are blanked, and a reader started again on that folder reads it, '
        'then it still worked in /work/app, at its call\'s time: what was read isn\'t read again (S507).',
        () async {
          final read = await File(path).readAsString();
          await File(path).writeAsString('${' ' * (read.length - 1)}\n');

          final work = await ChatWorkReader(
            directory: folder,
          ).read(13, AgentKind.grok, [path], folder: '/work/app');

          expect(work.worked, {
            '/work/app': DateTime.utc(2026, 12, 17, 6, 6, 42, 985),
          });
        },
      );
    },
  );

  group(
    'Given a Grok record whose agent wrote /work/app/notes.txt and worked in /work/app at 09:01, whose reading a server before S507 kept in a folder, by its rule 2 and read to its end, '
    'and the record then gone,',
    () {
      late String folder;

      setUp(() async {
        folder = (await scratchFolder()).path;
        await File('$folder/15.json').writeAsString(
          jsonEncode({
            'transcripts': {
              '$folder/gone.jsonl': {
                'rule': 2,
                'readTo': 512,
                'wrote': {'/work/app/notes.txt': at(1).toIso8601String()},
                'worked': {'/work/app': at(1).toIso8601String()},
              },
            },
          }),
        );
      });

      test(
        'when a reader on that folder reads its work, '
        'then it still wrote notes.txt and worked in /work/app, at 09:01 (S507).',
        () async {
          final work = await ChatWorkReader(directory: folder).read(
            15,
            AgentKind.grok,
            ['$folder/gone.jsonl'],
          );

          expect(
            [work.wrote, work.worked],
            [
              {'/work/app/notes.txt': at(1)},
              {'/work/app': at(1)},
            ],
          );
        },
      );
    },
  );

  group(
    'Given a Grok record whose agent wrote /work/app/notes.txt at 09:01 and /work/app/plan.md at 09:02, whose reading a server before S507 kept in a folder, by its rule 2 and read to its end, '
    'and the record then written anew without its write of notes.txt,',
    () {
      late String folder;
      late String path;

      setUp(() async {
        folder = (await scratchFolder()).path;
        path = '$folder/grok.jsonl';
        final plan = grokCall('s1', 2, 'editToolCall', {
          'path': '/work/app/plan.md',
          'streamContent': 'Plan the parser.\n',
        }, at(2));
        await writeLines(path, [
          grokCall('s1', 1, 'editToolCall', {
            'path': '/work/app/notes.txt',
            'streamContent': 'one\n',
          }, at(1)),
          plan,
        ]);
        await File('$folder/16.json').writeAsString(
          jsonEncode({
            'transcripts': {
              path: {
                'rule': 2,
                'readTo': await File(path).length(),
                'wrote': {
                  '/work/app/notes.txt': at(1).toIso8601String(),
                  '/work/app/plan.md': at(2).toIso8601String(),
                },
                'worked': <String, Object?>{},
              },
            },
          }),
        );
        await writeLines(path, [plan]);
      });

      test(
        'when a reader on that folder reads its work, '
        'then it wrote plan.md alone, at 09:02: its reading is read anew whole (S507).',
        () async {
          final work = await ChatWorkReader(
            directory: folder,
          ).read(16, AgentKind.grok, [path]);

          expect(work.wrote, {'/work/app/plan.md': at(2)});
        },
      );
    },
  );

  group(
    'Given a Grok record whose agent wrote /work/app/notes.txt at 09:01 and /work/app/plan.md at 09:02, whose reading a server before S507 kept in a folder, by its rule 2 and read to its end, '
    'and the record then written anew without its write of notes.txt and grown past where it was read to by a long write of /work/app/todo.md at 09:03,',
    () {
      late String folder;
      late String path;

      setUp(() async {
        folder = (await scratchFolder()).path;
        path = '$folder/grok.jsonl';
        final plan = grokCall('s1', 2, 'editToolCall', {
          'path': '/work/app/plan.md',
          'streamContent': 'Plan the parser.\n',
        }, at(2));
        await writeLines(path, [
          grokCall('s1', 1, 'editToolCall', {
            'path': '/work/app/notes.txt',
            'streamContent': 'one\n',
          }, at(1)),
          plan,
        ]);
        await File('$folder/17.json').writeAsString(
          jsonEncode({
            'transcripts': {
              path: {
                'rule': 2,
                'readTo': await File(path).length(),
                'wrote': {
                  '/work/app/notes.txt': at(1).toIso8601String(),
                  '/work/app/plan.md': at(2).toIso8601String(),
                },
                'worked': <String, Object?>{},
              },
            },
          }),
        );
        await writeLines(path, [
          plan,
          grokCall('s1', 3, 'editToolCall', {
            'path': '/work/app/todo.md',
            'streamContent': 'Write the tests.\n' * 20,
          }, at(3)),
        ]);
      });

      test(
        'when a reader on that folder reads its work, '
        'then it wrote plan.md at 09:02 and todo.md at 09:03 alone: its reading is read anew whole (S507).',
        () async {
          final work = await ChatWorkReader(
            directory: folder,
          ).read(17, AgentKind.grok, [path]);

          expect(work.wrote, {
            '/work/app/plan.md': at(2),
            '/work/app/todo.md': at(3),
          });
        },
      );
    },
  );

  group(
    'Given a Claude record whose agent wrote /work/app/lib/picker.dart at 09:01, whose reading a server before S507 kept in a folder, by its rule 2, read to its end, with no write,',
    () {
      late String folder;
      late String path;
      late int readTo;

      setUp(() async {
        folder = (await scratchFolder()).path;
        path = '$folder/claude.jsonl';
        await writeLines(path, [
          claudeToolUse('toolu_1', 'Write', {
            'file_path': '/work/app/lib/picker.dart',
          }, at(1)),
        ]);
        readTo = await File(path).length();
        await File('$folder/18.json').writeAsString(
          jsonEncode({
            'transcripts': {
              path: {
                'rule': 2,
                'readTo': readTo,
                'wrote': <String, Object?>{},
                'worked': <String, Object?>{},
              },
            },
          }),
        );
      });

      group('when a reader on that folder reads its work,', () {
        late ChatWork work;

        setUp(() async {
          work = await ChatWorkReader(
            directory: folder,
          ).read(18, AgentKind.claude, [path]);
        });

        test(
          'then it tells no write: Claude\'s reading is still its agent\'s, not read again (S507).',
          () {
            expect(work.wrote, isEmpty);
          },
        );

        test(
          'then its kept reading stays by rule 2 at the record\'s end (S507).',
          () async {
            final kept = jsonDecode(
              await File('$folder/18.json').readAsString(),
            );

            expect((kept as Map)['transcripts'][path], {
              'rule': 2,
              'readTo': readTo,
              'wrote': <String, Object?>{},
              'worked': <String, Object?>{},
            });
          },
        );
      });
    },
  );

  group(
    'Given Grok\'s recorded first turn on Grok 4.7, whose shell call named no folder, '
    'and whose reading a server before S507 kept in a folder, by its rule 2 and read to its end with no work,',
    () {
      late String folder;
      late String path;

      setUp(() async {
        folder = (await scratchFolder()).path;
        path = Kit.named('grok').path('transcripts/turn.jsonl');
        await File('$folder/14.json').writeAsString(
          jsonEncode({
            'transcripts': {
              path: {
                'rule': 2,
                'readTo': await File(path).length(),
                'wrote': <String, Object?>{},
                'worked': <String, Object?>{},
              },
            },
          }),
        );
      });

      test(
        'when a reader on that folder reads its work in a chat whose folder is /work/app, '
        'then it reads the record anew: it worked in /work/app (S507).',
        () async {
          final work = await ChatWorkReader(
            directory: folder,
          ).read(14, AgentKind.grok, [path], folder: '/work/app');

          expect(work.worked.keys, ['/work/app']);
        },
      );
    },
  );
}

/// Claude's Edit of the file at [path], at [at].
String _edit(String path, DateTime at) => claudeToolUse(
  'toolu_${at.minute}',
  'Edit',
  {'file_path': path, 'old_string': 'a', 'new_string': 'b'},
  at,
);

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

/// [path]'s lines before the first that holds [mark], in a scratch file of
/// their own: a recording cut short (mechanics only).
Future<String> linesBefore(String path, String mark) async {
  final lines = await File(path).readAsLines();
  final cut = lines.takeWhile((line) => !line.contains(mark));
  final file = File('${(await scratchFolder()).path}/cut.jsonl');
  await file.writeAsString('${cut.join('\n')}\n');
  return file.path;
}
