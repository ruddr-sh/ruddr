import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/files_state.dart' show FilesTree;

// A tree of a review's files built over the one it was, as a new head brings
// files and takes some (A475): the tree built of them whole, each folder that
// holds the same being the list it was.

/// What [tree] holds, each folder's entries by their paths, a folder's ending
/// with a slash.
Map<String, List<String>> heldBy(FilesTree tree) {
  final held = <String, List<String>>{};
  void walk(String folder) {
    held[folder] = [
      for (final entry in tree.under(folder))
        '${entry.name} ${entry.path}${entry.folder ? '/' : ''}',
    ];
    for (final entry in tree.under(folder)) {
      if (entry.folder) walk(entry.path);
    }
  }

  walk('');
  return held;
}

void main() {
  group('Given the tree of the app, its bar, its list and its test,', () {
    const paths = [
      'lib/app.dart',
      'lib/ui/bar.dart',
      'lib/ui/list.dart',
      'test/app_test.dart',
    ];
    late FilesTree tree;

    setUp(() => tree = FilesTree.ofPaths(paths));

    test('when it is built over it of the same files in another order, '
        'then it is that tree.', () {
      final now = FilesTree.ofPaths([...paths.reversed], before: tree);

      expect(now, same(tree));
    });

    test('when lib/ui/head.dart comes, '
        'then it stands between the two there.', () {
      final now = FilesTree.ofPaths([
        ...paths,
        'lib/ui/head.dart',
      ], before: tree);

      expect(
        [for (final entry in now.under('lib/ui')) entry.name],
        ['bar.dart', 'head.dart', 'list.dart'],
      );
    });

    test('when lib/ui/head.dart comes, '
        "then lib's and test's lists are the ones they were.", () {
      final now = FilesTree.ofPaths([
        ...paths,
        'lib/ui/head.dart',
      ], before: tree);

      expect(
        [
          for (final folder in ['lib', 'test'])
            identical(now.under(folder), tree.under(folder)),
        ],
        [true, true],
      );
    });

    test('when lib/ui/bar.dart and lib/ui/list.dart go, '
        'then their folder goes with them.', () {
      final now = FilesTree.ofPaths([
        'lib/app.dart',
        'test/app_test.dart',
      ], before: tree);

      expect(heldBy(now), {
        '': ['lib lib/', 'test test/'],
        'lib': ['app.dart lib/app.dart'],
        'test': ['app_test.dart test/app_test.dart'],
      });
    });

    test('when the folder lib/ui gives its place to a file of its name, '
        'then lib holds the file and no folder.', () {
      final now = FilesTree.ofPaths(['lib/app.dart', 'lib/ui'], before: tree);

      expect(heldBy(now), {
        '': ['lib lib/'],
        'lib': ['app.dart lib/app.dart', 'ui lib/ui'],
      });
    });
  });

  test('Given a tree of 200 files in folders up to four deep, '
      'when files come and go 300 times by chance, each tree built over the last, '
      'then each holds what the tree built of its files whole holds.', () {
    final chance = Random(475);
    String pathOf() => [
      for (var depth = chance.nextInt(4); depth > 0; depth--)
        'f${chance.nextInt(4)}',
      // A file can take a folder's name, and the other way round.
      chance.nextInt(8) == 0
          ? 'f${chance.nextInt(4)}'
          : 'File${chance.nextInt(90)}.dart',
    ].join('/');
    var paths = {for (var n = 0; n < 200; n++) pathOf()};
    var tree = FilesTree.ofPaths(paths);

    final apart = <int>[];
    for (var n = 0; n < 300; n++) {
      final leave = chance.nextInt(4) == 0 ? 2 : 20;
      paths = {
        for (final path in paths)
          if (chance.nextInt(leave) > 0) path,
        for (var come = chance.nextInt(12); come > 0; come--) pathOf(),
      };
      tree = FilesTree.ofPaths(paths, before: tree);
      final whole = heldBy(FilesTree.ofPaths(paths));
      if (heldBy(tree).toString() != whole.toString()) apart.add(n);
    }

    expect(apart, isEmpty);
  });
}
