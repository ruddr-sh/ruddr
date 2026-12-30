import 'package:ruddr_server/src/reviews/linked_files.dart';
import 'package:ruddr_server/src/reviews/review_git.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../team/support/team_support.dart' show gitRepository;
import 'support/review_repos.dart';

/// The files that the paths in a check's log name (S970; design page 149),
/// which a program wrote as it ran in a folder of the repository that nothing
/// says: the one file each can be, at the check's commit.
void main() {
  group(
    'Given a repository "harbor" of the packages harbor_tides, in the folder tides, and harbor_app, in the folder app, '
    'and a lib/src/chart.dart in each, and test/tide_test.dart in tides alone,',
    () {
      late LinkedFiles files;

      setUpAll(() async {
        final repository = await gitRepository(name: 'harbor');
        final commit = await commitChanges(
          repository,
          'chore: Lay the harbor out',
          branch: 'main',
          at: '2026-12-01T08:00:00Z',
          files: {
            'README.md': '# Harbor\n',
            'tides/pubspec.yaml': 'name: harbor_tides\n',
            'tides/README.md': '# Tides\n',
            'tides/lib/src/chart.dart': 'tides\n',
            'tides/test/tide_test.dart': 'test\n',
            'app/pubspec.yaml': 'name: "harbor_app" # the app\n',
            'app/lib/src/chart.dart': 'app\n',
          },
        );
        final git = ReviewGit(environment: scratchGit);
        files = LinkedFiles(
          await git.filesAt(repository, commit),
          GitCommitReads(git, repository, commit),
        );
      });

      Future<String?> named(String path) =>
          files.writtenBy(path, repository: 'harbor');

      test(
        'when a path from a package\'s own folder is read, test/tide_test.dart, '
        'then it\'s the one file that ends so.',
        () async {
          expect(
            await named('test/tide_test.dart'),
            'tides/test/tide_test.dart',
          );
        },
      );

      test(
        'when it\'s written with a ./ before it, '
        'then it\'s the same file.',
        () async {
          expect(
            await named('./test/tide_test.dart'),
            'tides/test/tide_test.dart',
          );
        },
      );

      test(
        'when a path that both packages have is read, lib/src/chart.dart, '
        'then it\'s neither.',
        () async {
          expect(await named('lib/src/chart.dart'), isNull);
        },
      );

      test(
        'when a path at the top that\'s in a package too is read, README.md, '
        'then it\'s neither.',
        () async {
          expect(await named('README.md'), isNull);
        },
      );

      test(
        'when the end of a file\'s name alone is read, de_test.dart, '
        'then it\'s none.',
        () async {
          expect(await named('de_test.dart'), isNull);
        },
      );

      test(
        'when package:harbor_app/src/chart.dart is read, '
        'then it\'s that package\'s own, by its pubspec\'s name.',
        () async {
          expect(
            await named('package:harbor_app/src/chart.dart'),
            'app/lib/src/chart.dart',
          );
        },
      );

      test(
        'when a file of a package from elsewhere is read, package:matcher/src/chart.dart, '
        'then it\'s none.',
        () async {
          expect(await named('package:matcher/src/chart.dart'), isNull);
        },
      );

      test(
        'when a path below the runner\'s checkout on Linux is read, README.md\'s, '
        'then it\'s the file at that path.',
        () async {
          expect(
            await named('/home/runner/work/harbor/harbor/README.md'),
            'README.md',
          );
        },
      );

      test(
        'when a path below the runner\'s checkout on Windows is read, '
        'then it\'s the file at that path.',
        () async {
          expect(
            await named(r'D:\a\harbor\harbor\app\lib\src\chart.dart'),
            'app/lib/src/chart.dart',
          );
        },
      );

      test(
        'when a path elsewhere on the runner\'s disk is read, '
        'then it\'s none.',
        () async {
          expect(await named('/opt/tools/test/tide_test.dart'), isNull);
        },
      );
    },
  );
}
