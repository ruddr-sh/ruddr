import 'dart:io';

import 'package:ruddr_server/src/git_folder.dart';
import 'package:test/test.dart';

import 'projects/support/folders.dart';
import 'reviews/support/review_repos.dart' show gitIn;

/// A repository is one, whichever of its folders asks (S703): its common
/// git folder is read as git names it, with no git run.
void main() {
  group(
    'Given atlas, a git repository with a folder lib, a linked worktree map beside it, and a link to it named chart,',
    () {
      late String atlas;
      late String parent;

      setUpAll(() async {
        atlas = await scratchFolder('atlas');
        parent = Directory(atlas).parent.path;
        await gitIn(atlas, ['init', '-q', '-b', 'main']);
        await gitIn(atlas, ['commit', '-q', '--allow-empty', '-m', 'One']);
        await gitIn(atlas, ['worktree', 'add', '-q', '../map', '-b', 'map']);
        await Directory('$atlas/lib').create();
        await Directory('$parent/map/lib').create();
        await Link('$parent/chart').create(atlas);
      });

      test(
        'when its common git folder is read from atlas, its lib, map, map\'s lib, chart and the git folder itself, '
        'then each gives the one git names.',
        () async {
          final common = await gitIn('$parent/map', [
            'rev-parse',
            '--path-format=absolute',
            '--git-common-dir',
          ]);

          expect(
            [
              for (final folder in [
                atlas,
                '$atlas/lib',
                '$parent/map',
                '$parent/map/lib',
                '$parent/chart',
                '$atlas/.git',
              ])
                commonGitFolderOf(folder),
            ],
            List.filled(6, common),
          );
        },
      );

      test(
        'when it\'s read from the folder around atlas, in no repository, '
        'then there\'s none.',
        () {
          expect(commonGitFolderOf(parent), isNull);
        },
      );

      test(
        'when it\'s read from a folder of atlas that is gone, '
        'then there\'s none.',
        () {
          expect(commonGitFolderOf('$atlas/gone'), isNull);
        },
      );
    },
  );

  group(
    'Given tide, a bare git repository, and harbor, one whose git folder is kept beside it,',
    () {
      late String tide;
      late String harbor;

      setUpAll(() async {
        tide = await scratchFolder('tide.git');
        await gitIn(tide, ['init', '-q', '--bare']);
        harbor = await separateGitRepository('harbor');
      });

      test(
        'when tide\'s common git folder is read, '
        'then it\'s tide itself.',
        () {
          expect(commonGitFolderOf(tide), tide);
        },
      );

      test(
        'when harbor\'s common git folder is read, '
        'then it\'s the one beside it.',
        () {
          expect(
            commonGitFolderOf(harbor),
            '${Directory(harbor).parent.path}/git-data',
          );
        },
      );
    },
  );
}
