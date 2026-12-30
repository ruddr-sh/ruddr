import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../backups/support/backup_world.dart' show writeFiles;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../reviews/support/review_repos.dart';
import '../support/refusals.dart';
import '../team/support/team_support.dart';
import 'support/files_world.dart';

/// Files that can't be read now, as git can't be asked or a folder can't be
/// listed, are refused as what a second try may read (A684): `unavailable`,
/// which the app offers Try again for, as their words say, and never
/// `invalid`, a request that's wrong however often it's asked.
void main() {
  withServerpod('Files that can\'t be read now', (sessionBuilder, _) {
    group(
      'Given the project app, a repository with a chat started there, its git the test\'s own,',
      () {
        late HeldGit git;
        late FilesWorld world;
        late String app;
        late int projectId;

        setUp(() async {
          git = await HeldGit.make();
          world = await FilesWorld.start(
            sessionBuilder,
            git: git.git,
            gitEnvironment: git.environment,
          );
          app = await gitRepository();
          projectId = world.projectOf(await world.chatIn(app));
        });

        test(
          'when git can\'t list its worktrees as Files asks for them, '
          'then it\'s refused as what a second try may read.',
          () async {
            // git worktree list --porcelain -z
            await git.fail('-z');

            final refused = await refusalOf(world.files.worktrees(projectId));

            expect(
              (refused?.kind, refused?.says),
              (
                AgentErrorKind.unavailable,
                'The project\'s worktrees couldn\'t be listed. Try again.',
              ),
            );
          },
        );

        test(
          'when git can\'t list its files as Files asks for its top, '
          'then it\'s refused as what a second try may read.',
          () async {
            // git ls-files … --exclude-standard
            await git.fail('--exclude-standard');

            final refused = await refusalOf(
              world.files.tree(projectId, app, ''),
            );

            expect(
              (refused?.kind, refused?.says),
              (
                AgentErrorKind.unavailable,
                'The files couldn\'t be listed. Try again.',
              ),
            );
          },
        );

        test(
          'when git can\'t search it as Find looks for "brake", '
          'then it\'s refused as what a second try may read.',
          () async {
            // git grep … -e brake --
            await git.fail('--');

            final refused = await refusalOf(
              world.files.findWords(projectId, app, 'brake'),
            );

            expect(
              (refused?.kind, refused?.says),
              (
                AgentErrorKind.unavailable,
                'The files couldn\'t be searched. Try again.',
              ),
            );
          },
        );
      },
    );

    test(
      'Given a project made of sled, a folder in no repository, holding notes.txt, which its owner can\'t list, '
      'when Files asks for its top, '
      'then it\'s refused as what a second try may read.',
      () async {
        final world = await FilesWorld.start(sessionBuilder);
        final sled = await scratchFolder('sled');
        await writeFiles(sled, {'notes.txt': 'Brake gently\n'});
        final projectId = world.projectOf(await world.chatIn(sled));
        await Process.run('chmod', ['a-r', sled]);
        addTearDown(() => Process.run('chmod', ['u+r', sled]));

        final refused = await refusalOf(world.files.tree(projectId, sled, ''));

        expect(
          (refused?.kind, refused?.says),
          (
            AgentErrorKind.unavailable,
            'The files couldn\'t be listed. Try again.',
          ),
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
