import 'dart:io';

import 'package:ruddr_server/src/reviews/review_git.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../projects/support/folders.dart' show scratchFolder;

/// When a file of a working tree was last touched, as the disk tells
/// (S1001): what tells whether one that isn't committed changed since a chat
/// began.
void main() {
  final git = ReviewGit(environment: scratchGit);

  /// When the disk last changed the folder at [path].
  DateTime changedAt(String path) => FileStat.statSync(path).modified;

  test(
    'Given notes.md, written in 2020 outside the folder "app", '
    'when it\'s moved into it, '
    'then it was touched as it came, not in 2020.',
    () async {
      final outside = File('${await scratchFolder('outside')}/notes.md');
      await outside.writeAsString('High at nine.\n');
      await outside.setLastModified(DateTime.utc(2020));
      final app = await scratchFolder('app');
      await outside.rename('$app/notes.md');
      final touched = await git.touchedAt(app, {'notes.md'});

      expect(touched['notes.md']!.isBefore(changedAt(app)), isFalse);
    },
  );

  test(
    'Given lib/old/tide.md in the folder "app", '
    'when lib/old is removed, '
    'then tide.md was touched as lib last lost anything.',
    () async {
      final app = await scratchFolder('app');
      await File('$app/lib/old/tide.md').create(recursive: true);
      await Directory('$app/lib/old').delete(recursive: true);
      final touched = await git.touchedAt(app, {'lib/old/tide.md'});

      expect(touched, {'lib/old/tide.md': changedAt('$app/lib')});
    },
  );

  test(
    'Given the link lib/tide.md in the folder "app", to a file written in 2020, '
    'when it\'s asked when that was touched, '
    'then it was as lib last gained anything.',
    () async {
      final outside = File('${await scratchFolder('outside')}/tide.md');
      await outside.writeAsString('High at nine.\n');
      await outside.setLastModified(DateTime.utc(2020));
      final app = await scratchFolder('app');
      await Link('$app/lib/tide.md').create(outside.path, recursive: true);
      final touched = await git.touchedAt(app, {'lib/tide.md'});

      expect(touched, {'lib/tide.md': changedAt('$app/lib')});
    },
  );

  test(
    'Given the folder vendor/sled in the folder "app", as a submodule stands there, '
    'when it\'s asked when that was touched, '
    'then nothing tells.',
    () async {
      final app = await scratchFolder('app');
      await Directory('$app/vendor/sled').create(recursive: true);
      final touched = await git.touchedAt(app, {'vendor/sled'});

      expect(touched, {'vendor/sled': null});
    },
  );
}
