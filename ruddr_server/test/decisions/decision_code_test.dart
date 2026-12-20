import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';

/// A decision's code references (decisions.md, Embeds): the lines of each
/// `[[path:lines]]` on a line of its own, as the file had them when its
/// block was written in the folder of the chat that wrote it, carried by
/// `decisions.get`'s snapshot.
void main() {
  withServerpod('A decision\'s code references', (sessionBuilder, _) {
    /// Writes [lines] as the file [path] in [folder], each ending its line.
    Future<void> writeIn(String folder, String path, List<String> lines) async {
      final file = File('$folder/$path');
      await file.parent.create(recursive: true);
      await file.writeAsString('${lines.join('\n')}\n');
    }

    /// [code] as the test reads it: its block, its reference, its first
    /// line and its lines.
    List<Object> shapeOf(DecisionCode code) => [
      code.block,
      code.reference,
      code.firstLine,
      code.lines,
    ];

    /// The shapes of [version]'s code of [reference].
    List<List<Object>> codeOf(DecisionVersion version, String reference) => [
      for (final code in version.code!)
        if (code.reference == reference) shapeOf(code),
    ];

    group(
      'Given the folder "app" whose lib/window.dart has 12 lines, a secret beside the folder and a link in it to that secret,',
      () {
        late DecisionWorld world;
        late Teammate caller;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final folder = await scratchFolder('app');
          await writeIn(folder, 'lib/window.dart', [
            for (var line = 1; line <= 12; line++) 'final size$line = $line;',
          ]);
          final secret =
              '${Directory(folder).parent.path}/elsewhere/secret.txt';
          await writeIn(folder, '../elsewhere/secret.txt', ['the secret']);
          await Link('$folder/lib/out.txt').create(secret);
          caller = await coordinatorIn(world.chats, cwd: folder);
        });

        group(
          'when its coordinator opens shell/p1 with references in its context and option A, and the app gets it,',
          () {
            late DecisionVersion version;

            setUpAll(() async {
              await world.decisions.open(
                caller.token,
                topic: 'shell',
                kind: DecisionKind.one,
                waits: true,
                markdown:
                    "# Where does the live app's window go?\n"
                    'Its size comes from here:\n'
                    '[[lib/window.dart:10-11]]\n'
                    'Beside the folder, and through a link out:\n'
                    '[[../elsewhere/secret.txt:1]]\n'
                    '[[lib/out.txt:1]]\n'
                    'A file gone, no lines, and lines past the end:\n'
                    '[[lib/gone.dart:1-3]]\n'
                    '[[lib/window.dart]]\n'
                    '[[lib/window.dart:20-21]]\n'
                    'In a sentence, [[lib/window.dart:1]], and fenced:\n'
                    '```text\n'
                    '[[lib/window.dart:2]]\n'
                    '```\n'
                    '## A. Docked, with Pop out {rec}\n'
                    '[[lib/window.dart:11-14]]\n'
                    '## B. Always its own window\n'
                    'Real size every time.',
              );
              final decisionId = (await world.rowsOf(caller)).single.id!;
              version = (await world.viewing(decisionId)).first.version!;
            });

            test(
              'then a reference in the folder carries its lines, from its first.',
              () {
                expect(codeOf(version, 'lib/window.dart:10-11'), [
                  [
                    'ctx',
                    'lib/window.dart:10-11',
                    10,
                    ['final size10 = 10;', 'final size11 = 11;'],
                  ],
                ]);
              },
            );

            test('then lines past the file\'s end are cut there.', () {
              expect(codeOf(version, 'lib/window.dart:11-14'), [
                [
                  'A',
                  'lib/window.dart:11-14',
                  11,
                  ['final size11 = 11;', 'final size12 = 12;'],
                ],
              ]);
            });

            test(
              'then a reference that leaves the folder, by .. or by a link, carries none.',
              () {
                expect([
                  ...codeOf(version, '../elsewhere/secret.txt:1'),
                  ...codeOf(version, 'lib/out.txt:1'),
                ], isEmpty);
              },
            );

            test(
              'then a file gone, a reference with no lines and one past the file\'s end carry none.',
              () {
                expect([
                  ...codeOf(version, 'lib/gone.dart:1-3'),
                  ...codeOf(version, 'lib/window.dart'),
                  ...codeOf(version, 'lib/window.dart:20-21'),
                ], isEmpty);
              },
            );

            test(
              'then a reference in a sentence or in fenced code carries none.',
              () {
                expect([
                  ...codeOf(version, 'lib/window.dart:1'),
                  ...codeOf(version, 'lib/window.dart:2'),
                ], isEmpty);
              },
            );
          },
        );
      },
    );

    group(
      'Given shell/p1 opened in the folder "app" with [[lib/window.dart:1-2]] in its context, while the file read "final width = 1200;" and "final height = 800;",',
      () {
        late DecisionWorld world;
        late String folder;
        late int decisionId;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          folder = await scratchFolder('app');
          await writeIn(folder, 'lib/window.dart', [
            'final width = 1200;',
            'final height = 800;',
          ]);
          final caller = await coordinatorIn(world.chats, cwd: folder);
          await world.decisions.open(
            caller.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown:
                "# Where does the live app's window go?\n"
                '[[lib/window.dart:1-2]]\n'
                '## A. Docked, with Pop out',
          );
          decisionId = (await world.rowsOf(caller)).single.id!;
        });

        test(
          'when the file changes and then the app gets the decision, '
          'then it carries the lines as they were when it opened.',
          () async {
            await writeIn(folder, 'lib/window.dart', [
              'final width = 1600;',
              'final height = 900;',
            ]);

            final version = (await world.viewing(decisionId)).first.version!;

            expect(codeOf(version, 'lib/window.dart:1-2'), [
              [
                'ctx',
                'lib/window.dart:1-2',
                1,
                ['final width = 1200;', 'final height = 800;'],
              ],
            ]);
          },
        );
      },
    );

    group(
      'Given shell/p1 opened in the folder "app" with [[lib/window.dart:1]] in its context and [[lib/window.dart:2]] in A, the file then rewritten,',
      () {
        late DecisionWorld world;
        late Teammate caller;
        late int decisionId;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final folder = await scratchFolder('app');
          await writeIn(folder, 'lib/window.dart', [
            'final width = 1200;',
            'final height = 800;',
          ]);
          caller = await coordinatorIn(world.chats, cwd: folder);
          await world.decisions.open(
            caller.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown:
                "# Where does the live app's window go?\n"
                '[[lib/window.dart:1]]\n'
                '## A. Docked, with Pop out\n'
                '[[lib/window.dart:2]]',
          );
          decisionId = (await world.rowsOf(caller)).single.id!;
          await writeIn(folder, 'lib/window.dart', [
            'final width = 1600;',
            'final height = 900;',
          ]);
        });

        group('when its coordinator patches A, and the app gets v1 and v2,', () {
          late DecisionVersion first;
          late DecisionVersion second;

          setUpAll(() async {
            await world.decisions.patch(
              caller.token,
              'shell/p1',
              'A',
              '## A. Docked, scaled to fit\n[[lib/window.dart:2]]',
            );
            first = (await world.viewing(
              decisionId,
              version: 1,
            )).first.version!;
            second = (await world.viewing(
              decisionId,
              version: 2,
            )).first.version!;
          });

          test('then v2\'s A carries the line as the file reads now.', () {
            expect(codeOf(second, 'lib/window.dart:2'), [
              [
                'A',
                'lib/window.dart:2',
                2,
                ['final height = 900;'],
              ],
            ]);
          });

          test(
            'then v2\'s context keeps its line as the file read when it opened.',
            () {
              expect(codeOf(second, 'lib/window.dart:1'), [
                [
                  'ctx',
                  'lib/window.dart:1',
                  1,
                  ['final width = 1200;'],
                ],
              ]);
            },
          );

          test('then v1\'s A keeps its line as the file read then.', () {
            expect(codeOf(first, 'lib/window.dart:2'), [
              [
                'A',
                'lib/window.dart:2',
                2,
                ['final height = 800;'],
              ],
            ]);
          });
        });
      },
    );

    group(
      'Given the git repository "app" whose lib/window.dart reads "final width = 1200;", and its worktree "light" where it reads "final width = 1600;",',
      () {
        late DecisionWorld world;
        late Teammate inWorktree;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'app');
          final worktree = '${Directory(repository).parent.path}/light';
          final added = await Process.run('git', [
            '-C',
            repository,
            'worktree',
            'add',
            '-q',
            '-b',
            'light',
            worktree,
          ], environment: scratchGit);
          if (added.exitCode != 0) throw StateError('${added.stderr}');
          await writeIn(repository, 'lib/window.dart', [
            'final width = 1200;',
          ]);
          await writeIn(worktree, 'lib/window.dart', ['final width = 1600;']);
          inWorktree = await coordinatorIn(world.chats, cwd: worktree);
        });

        test(
          'when a chat in the worktree opens shell/p1 with [[lib/window.dart:1]], and the app gets it, '
          'then it carries the worktree\'s line.',
          () async {
            await world.decisions.open(
              inWorktree.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown:
                  "# Where does the live app's window go?\n"
                  '[[lib/window.dart:1]]\n'
                  '## A. Docked, with Pop out',
            );
            final decisionId = (await world.rowsOf(inWorktree)).single.id!;

            final version = (await world.viewing(decisionId)).first.version!;

            expect(codeOf(version, 'lib/window.dart:1'), [
              [
                'ctx',
                'lib/window.dart:1',
                1,
                ['final width = 1600;'],
              ],
            ]);
          },
        );
      },
    );

    group(
      'Given shell/p1 opened in the folder "app" with [[lib/window.dart:1]] in its context and [[lib/window.dart:2]] in A, its v1 kept without its lines, as an older server wrote it, '
      'and the server started again,',
      () {
        late DecisionWorld world;
        late Teammate caller;
        late int decisionId;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final folder = await scratchFolder('app');
          await writeIn(folder, 'lib/window.dart', [
            'final width = 1200;',
            'final height = 800;',
          ]);
          caller = await coordinatorIn(world.chats, cwd: folder);
          await world.decisions.open(
            caller.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown:
                "# Where does the live app's window go?\n"
                '[[lib/window.dart:1]]\n'
                '## A. Docked, with Pop out\n'
                '[[lib/window.dart:2]]',
          );
          decisionId = (await world.rowsOf(caller)).single.id!;
          await File(
            '${world.folderOf(caller, 'shell', 'p1')}/v1.code.json',
          ).delete();
          // A file changed by hand shows from the next start (S527).
          await world.restart();
        });

        test(
          'when the app gets v1, '
          'then it carries no code.',
          () async {
            final version = (await world.viewing(
              decisionId,
              version: 1,
            )).first.version!;

            expect(version.code, isNull);
          },
        );

        test(
          'when its coordinator patches A, and the app gets v2, '
          'then it carries A\'s line alone, none for the context.',
          () async {
            await world.decisions.patch(
              caller.token,
              'shell/p1',
              'A',
              '## A. Docked, scaled to fit\n[[lib/window.dart:2]]',
            );

            final version = (await world.viewing(
              decisionId,
              version: 2,
            )).first.version!;

            expect(
              [for (final code in version.code!) shapeOf(code)],
              [
                [
                  'A',
                  'lib/window.dart:2',
                  2,
                  ['final height = 800;'],
                ],
              ],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
