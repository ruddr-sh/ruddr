import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/files/files_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/reviews/review_git.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/rename_world.dart';
import '../reviews/support/review_repos.dart';
import '../team/support/team_support.dart';
import 'support/files_world.dart';

/// Files' last listing of a project's worktrees (S185; SPEC §12.5): only
/// the newest listing begun is kept, so one that read the worktrees before
/// one went, and ends after a newer one, never brings it back; and one is
/// kept for the folder it listed, so a project renamed as it listed is
/// listed anew.
void main() {
  withServerpod('Files\' worktree listings', (sessionBuilder, _) {
    group(
      'Given app, a repository on main, with its worktree app-old beside it on old, and Files\' git holding its next listing of worktrees once it read them,',
      () {
        late HeldGit git;
        late FilesWorld world;
        late String app;
        late String old;
        late int projectId;

        setUpAll(() async {
          git = await HeldGit.make();
          world = await FilesWorld.start(
            sessionBuilder,
            git: git.git,
            gitEnvironment: git.environment,
          );
          app = await gitRepository();
          old = '${Directory(app).parent.path}/app-old';
          await gitIn(app, ['worktree', 'add', '-q', '-b', 'old', old]);
          projectId = world.projectOf(await world.chatIn(app));
          // git worktree list --porcelain -z
          await git.holdAnswer('-z');
        });

        group(
          'when Files lists the worktrees, its listing held, app-old is removed, Files lists them again, the held listing then ends last, and the app opens a file of app-old,',
          () {
            late String? refused;

            setUpAll(() async {
              final older = world.files.worktrees(projectId);
              await until(() => git.held, what: 'the listing held');
              await gitIn(app, ['worktree', 'remove', old]);
              await world.files.worktrees(projectId);
              await git.release();
              await older;
              try {
                await world.files.file(projectId, old, 'README.md');
                refused = null;
              } on AgentException catch (error) {
                refused = error.message;
              }
            });

            test(
              'then the file is refused, app-old no worktree of the repository: the older listing kept none.',
              () {
                expect(refused, contains('$old is no worktree of'));
              },
            );
          },
        );
      },
    );

    group(
      'Given project app, its note.txt committed, Files hearing its renames, and Files\' git holding its next listing of worktrees once it read them,',
      () {
        late RenameWorld world;
        late HeldGit git;
        late FilesService files;
        late String renamed;

        setUpAll(() async {
          world = await RenameWorld.start(sessionBuilder, name: 'app');
          await commitChanges(
            world.folder,
            'docs: Add a note',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {'note.txt': 'hello\n'},
          );
          git = await HeldGit.make();
          files = FilesService(
            withSession: <T>(action) => action(sessionBuilder.build()),
            agents: world.chats.agents,
            threads: world.threads,
            git: ReviewGit(git: git.git, environment: git.environment),
          );
          addTearDown(files.close);
          // The rename drops Files' reads of app as it moves its folder.
          world.renames.folderMoved = files.moved;
          renamed = '${Directory(world.folder).parent.path}/renamed';
          // git worktree list --porcelain -z
          await git.holdAnswer('-z');
        });

        group(
          'when Files lists app\'s worktrees, its listing held, you rename app to renamed, the held listing then ends, and a device opens note.txt by app\'s old folder,',
          () {
            late String opened;

            setUpAll(() async {
              final listing = files.worktrees(world.projectId);
              await until(() => git.held, what: 'the listing held');
              await world.renames.rename(world.projectId, 'renamed');
              await git.release();
              await listing;
              opened = (await files.file(
                world.projectId,
                world.folder,
                'note.txt',
              )).full;
            });

            test(
              'then the note opens in renamed: the listing of the old folder, dropped by the rename, kept none.',
              () {
                expect(opened, '$renamed/note.txt');
              },
            );
          },
        );
      },
    );

    group(
      'Given project app, its main worktree alone, Files hearing its renames, and Files\' git holding its next listing of worktrees once it read them,',
      () {
        late RenameWorld world;
        late HeldGit git;
        late FilesService files;
        late String renamed;

        setUpAll(() async {
          world = await RenameWorld.start(sessionBuilder, name: 'app');
          git = await HeldGit.make();
          files = FilesService(
            withSession: <T>(action) => action(sessionBuilder.build()),
            agents: world.chats.agents,
            threads: world.threads,
            git: ReviewGit(git: git.git, environment: git.environment),
          );
          addTearDown(files.close);
          // The rename drops Files' reads of app as it moves its folder.
          world.renames.folderMoved = files.moved;
          renamed = '${Directory(world.folder).parent.path}/renamed';
          // git worktree list --porcelain -z
          await git.holdAnswer('-z');
        });

        group(
          'when a device lists app\'s worktrees, its listing held, you rename app to renamed on another, and the held listing then ends,',
          () {
            late List<String> paths;

            setUpAll(() async {
              final listing = files.worktrees(world.projectId);
              await until(() => git.held, what: 'the listing held');
              await world.renames.rename(world.projectId, 'renamed');
              await git.release();
              paths = [for (final tree in await listing) tree.path];
            });

            test(
              'then the device is answered renamed\'s worktree, never app\'s old folder: the rename dropped the read, read again where the project is now.',
              () {
                expect(paths, [renamed]);
              },
            );
          },
        );
      },
    );

    group(
      'Given project app with a chat working in it, Files hearing its renames, and its read of the chats\' work history held,',
      () {
        late RenameWorld world;
        late FilesService files;
        late Completer<void> reading;
        late Completer<void> read;

        setUpAll(() async {
          world = await RenameWorld.start(sessionBuilder, name: 'app');
          await world.claude(session: 'review', model: 'sonnet', effort: 'low');
          reading = Completer<void>();
          read = Completer<void>();
          files = FilesService(
            withSession: <T>(action) => action(sessionBuilder.build()),
            agents: world.chats.agents,
            threads: world.threads,
            chatWork: (chatId) async {
              if (!reading.isCompleted) reading.complete();
              await read.future;
              return world.chats.transcripts.work(chatId);
            },
          );
          addTearDown(files.close);
          addTearDown(() {
            if (!read.isCompleted) read.complete();
          });
          world.renames.folderMoved = files.moved;
        });

        group(
          'when a device lists app\'s worktrees, you rename app to renamed on another once Files reads its chats\' work history, and the history is then read,',
          () {
            late List<String> paths;

            setUpAll(() async {
              final listing = files.worktrees(world.projectId);
              await untilDone(reading.future, 'the work history read');
              await world.renames.rename(world.projectId, 'renamed');
              read.complete();
              paths = [for (final tree in await listing) tree.path];
            });

            test(
              'then the device is answered renamed\'s worktree: the read the rename dropped was read again, whole, where the project is now.',
              () {
                expect(paths, ['${world.parent}/renamed']);
              },
            );
          },
        );
      },
    );

    group(
      'Given project app, its main worktree alone, and Files\' git noting each call,',
      () {
        late RenameWorld world;
        late HeldGit git;
        late FilesService files;

        setUpAll(() async {
          world = await RenameWorld.start(sessionBuilder, name: 'app');
          git = await HeldGit.make();
          files = FilesService(
            withSession: <T>(action) => action(sessionBuilder.build()),
            agents: world.chats.agents,
            threads: world.threads,
            git: ReviewGit(git: git.git, environment: git.environment),
          );
          addTearDown(files.close);
          world.renames.folderMoved = files.moved;
        });

        group('when a device lists app\'s worktrees, no rename coming,', () {
          late List<String> paths;
          late List<String> listings;

          setUpAll(() async {
            paths = [
              for (final tree in await files.worktrees(world.projectId))
                tree.path,
            ];
            listings = [
              for (final call in await git.calls())
                if (call.contains('worktree list')) call,
            ];
          });

          test(
            'then git lists them once, and the device is answered app\'s worktree.',
            () {
              expect(
                [listings.length, paths],
                [
                  1,
                  [world.folder],
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given project app, its note.txt committed, and Files hearing its renames,',
      () {
        late RenameWorld world;
        late FilesService files;
        late String renamed;

        setUpAll(() async {
          world = await RenameWorld.start(sessionBuilder, name: 'app');
          await commitChanges(
            world.folder,
            'docs: Add a note',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {'note.txt': 'hello\n'},
          );
          files = FilesService(
            withSession: <T>(action) => action(sessionBuilder.build()),
            agents: world.chats.agents,
            threads: world.threads,
          );
          addTearDown(files.close);
          world.renames.folderMoved = files.moved;
          renamed = '${Directory(world.folder).parent.path}/renamed';
        });

        group(
          'when a device lists app\'s worktrees, you rename app to renamed, and a device opens note.txt by app\'s old folder,',
          () {
            late String opened;

            setUpAll(() async {
              await files.worktrees(world.projectId);
              await world.renames.rename(world.projectId, 'renamed');
              opened = (await files.file(
                world.projectId,
                world.folder,
                'note.txt',
              )).full;
            });

            test(
              'then the note opens in renamed: the listing kept before the rename went with it.',
              () {
                expect(opened, '$renamed/note.txt');
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
