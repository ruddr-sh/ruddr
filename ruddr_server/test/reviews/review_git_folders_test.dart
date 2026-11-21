import 'dart:io';

import 'package:ruddr_server/src/reviews/review_git.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../team/support/team_support.dart';
import 'support/review_repos.dart';

/// What ReviewGit asks git of a working tree's folders at once (S148), as
/// Files' kept files ask it: which of them it ignores, and those that hold
/// no file it tracks and that it doesn't ignore.
void main() {
  group(
    'Given app, its .gitignore ignoring build/ and *_generated.dart, and its folders build, holding build/sled.log, '
    'lib, holding lib/model_generated.dart alone, and bin, holding nothing,',
    () {
      late String app;

      setUpAll(() async {
        app = await gitRepository();
        await commitChanges(
          app,
          'chore: Lay the sled out',
          branch: 'main',
          at: '2026-11-21T08:00:00Z',
          files: {
            'README.md': 'Sled\n',
            '.gitignore': 'build/\n*_generated.dart\n',
          },
        );
        await File('$app/build/sled.log').create(recursive: true);
        await File('$app/lib/model_generated.dart').create(recursive: true);
        await Directory('$app/bin').create();
      });

      test(
        'when git is asked which of build, lib and bin it ignores, '
        'then it\'s build alone.',
        () async {
          final ignored = await ReviewGit(
            environment: scratchGit,
          ).ignoredOf(app, ['build', 'lib', 'bin']);

          expect(ignored, {'build'});
        },
      );

      test(
        'when git is asked the folders that hold no file it tracks, '
        'then they\'re bin and lib, build left out as ignored.',
        () async {
          final folders = await ReviewGit(
            environment: scratchGit,
          ).untrackedFoldersOf(app);

          expect(folders..sort(), ['bin', 'lib']);
        },
      );
    },
  );
}
