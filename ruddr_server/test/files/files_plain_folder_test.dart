import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../backups/support/backup_world.dart' show writeFiles;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../reviews/support/review_repos.dart' show gitIn;
import '../team/support/team_support.dart';
import 'support/files_world.dart';

/// Files lists a project's folder that isn't a repository (S212): the
/// folder alone, as its main worktree with no branch; every file in it but
/// those under a dot-folder, found by name and by words, and opened with
/// its text; and once the folder is a repository's top, read as a
/// repository from Files' next read (S106), as heron's was after its
/// `git init`.
void main() {
  withServerpod(
    'A folder in no repository',
    rollbackDatabase: RollbackDatabase.disabled,
    (sessionBuilder, _) {
      group(
        'Given a project made of sled, a folder in no repository, holding notes.txt "Brake gently", lib/sled.sled, build/out.txt "brake in build", a .gitignore ignoring build/, a dot-file .env, and .cache/old.txt "brake hard" in a dot-folder, with a chat started there,',
        () {
          late FilesWorld world;
          late String sled;
          late int projectId;

          setUpAll(() async {
            world = await FilesWorld.start(sessionBuilder);
            sled = await scratchFolder('sled');
            await writeFiles(sled, {
              'notes.txt': 'Brake gently\n',
              'lib/sled.sled': 'fn slow() {}\n',
              'build/out.txt': 'brake in build\n',
              '.gitignore': 'build/\n',
              '.env': 'SPEED=1\n',
              '.cache/old.txt': 'brake hard\n',
            });
            projectId = world.projectOf(await world.chatIn(sled));
          });

          test(
            'when the app lists its worktrees, '
            'then it lists sled alone, as its main one, of no branch (S212).',
            () async {
              final listed = await world.files.worktrees(projectId);

              expect(
                [
                  for (final each in listed)
                    (
                      each.path,
                      each.name,
                      each.branch,
                      each.main,
                      each.kind,
                      each.within,
                    ),
                ],
                [(sled, 'sled', null, true, FilesWorktreeKind.worktree, null)],
              );
            },
          );

          test(
            'when the app reads its top, '
            'then it lists build and lib, then .env, .gitignore and notes.txt, .cache left out (S212).',
            () async {
              final entries = await world.files.tree(projectId, sled, '');

              expect(
                [for (final entry in entries) (entry.path, entry.folder)],
                [
                  ('build', true),
                  ('lib', true),
                  ('.env', false),
                  ('.gitignore', false),
                  ('notes.txt', false),
                ],
              );
            },
          );

          test(
            'when Find looks for a file named "sled", '
            'then it finds lib/sled.sled (S212).',
            () async {
              final found = await world.files.findByName(
                projectId,
                sled,
                'sled',
              );

              expect([...found.paths, found.more], ['lib/sled.sled', false]);
            },
          );

          test(
            'when Find looks for the words "brake", '
            'then it finds build/out.txt\'s line and notes.txt\'s, .cache/old.txt\'s left out (S212).',
            () async {
              final found = await world.files.findWords(
                projectId,
                sled,
                'brake',
              );

              expect(
                [
                  for (final match in found.matches)
                    (match.path, match.line, match.text),
                ],
                [
                  ('build/out.txt', 1, 'brake in build'),
                  ('notes.txt', 1, 'Brake gently'),
                ],
              );
            },
          );

          test(
            'when the app opens notes.txt, '
            'then it has its text (S212).',
            () async {
              final file = await world.files.file(projectId, sled, 'notes.txt');

              expect(
                (file.full, file.text),
                (
                  '$sled/notes.txt',
                  'Brake gently\n',
                ),
              );
            },
          );

          test(
            'when the app opens .cache/old.txt, '
            'then it is refused, as under a dot-folder (S212).',
            () async {
              await expectLater(
                world.files.file(projectId, sled, '.cache/old.txt'),
                throwsA(
                  agentError(
                    AgentErrorKind.invalid,
                    '.cache/old.txt is under a dot-folder of $sled, which is in no repository: '
                    'Files reads the files outside those',
                  ),
                ),
              );
            },
          );

          test(
            'when the app blames notes.txt, '
            'then it has no lines, as no git holds it (S212).',
            () async {
              final file = await world.files.file(projectId, sled, 'notes.txt');
              final blame = await world.files.blame(
                projectId,
                sled,
                'notes.txt',
                file.hash!,
              );

              expect(blame?.lines, isEmpty);
            },
          );
        },
      );

      group(
        'Given a project made of sled, a folder in no repository, holding notes.txt, build/out.txt and a .gitignore ignoring build/, read by Files, then made a repository by git init on main, with no commit yet,',
        () {
          late FilesWorld world;
          late String sled;
          late int projectId;

          setUpAll(() async {
            world = await FilesWorld.start(sessionBuilder);
            sled = await scratchFolder('sled');
            await writeFiles(sled, {
              'notes.txt': 'Brake gently\n',
              'build/out.txt': 'brake in build\n',
              '.gitignore': 'build/\n',
            });
            projectId = world.projectOf(await world.chatIn(sled));
            await world.files.worktrees(projectId);
            await world.files.tree(projectId, sled, '');
            await gitIn(sled, ['init', '-q', '-b', 'main']);
          });

          group('when the app lists its worktrees and reads its top,', () {
            late List<FilesWorktree> listed;
            late List<FilesEntry> entries;

            setUpAll(() async {
              listed = await world.files.worktrees(projectId);
              entries = await world.files.tree(projectId, sled, '');
            });

            test(
              'then it lists sled as the repository\'s main worktree, on main (S212).',
              () {
                expect(
                  [
                    for (final each in listed)
                      (each.path, each.branch, each.main, each.kind),
                  ],
                  [(sled, 'main', true, FilesWorktreeKind.worktree)],
                );
              },
            );

            test(
              'then its top lists the files git doesn\'t ignore, none committed, .gitignore and notes.txt, build left out (S212).',
              () {
                expect(
                  [for (final entry in entries) (entry.path, entry.folder)],
                  [('.gitignore', false), ('notes.txt', false)],
                );
              },
            );
          });
        },
      );
    },
  );
}
