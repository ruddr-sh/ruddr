import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/named_file.dart';
import 'package:ruddr_flutter/src/model/project.dart';

// What tells several files of one name apart in their menu (A529; design
// page 127's `#desk-several`), and what a file's chip says (small-r6/p1 B).

/// The file at [path] of the worktree at [worktree].
FileIn file(String path, {String worktree = '/home/you/code/harbor'}) =>
    (project: const ProjectId(1), worktree: worktree, path: path);

void main() {
  test(
    'Given harbor.dart in lib/sea, in lib/land and in test/sea, '
    'when their labels are read, '
    'then each has one folder, and two where one before it has the same.',
    () {
      final named = NamedFile([
        file('lib/sea/harbor.dart'),
        file('lib/land/harbor.dart'),
        file('test/sea/harbor.dart'),
      ]);

      expect(named.labels, [
        'sea/harbor.dart',
        'land/harbor.dart',
        'test/sea/harbor.dart',
      ]);
    },
  );

  test("Given README.md at a worktree's top and in docs, "
      'when their labels are read, '
      'then the first is its name alone.', () {
    final named = NamedFile([file('README.md'), file('docs/README.md')]);

    expect(named.labels, ['README.md', 'docs/README.md']);
  });

  test('Given lib/tide.dart in two worktrees, '
      'when their labels are read, '
      "then the second leads with its worktree's folder.", () {
    final named = NamedFile([
      file('lib/tide.dart'),
      file('lib/tide.dart', worktree: '/home/you/code/harbor-tides'),
    ]);

    expect(named.labels, ['lib/tide.dart', 'harbor-tides/lib/tide.dart']);
  });

  test('Given words that name lib/sea/tide.dart at its lines 9 to 12, '
      'when its chip reads them, '
      "then it says the file's name and the lines.", () {
    final named = NamedFile([file('lib/sea/tide.dart')], first: 9, last: 12);

    expect(named.name, 'tide.dart:9-12');
  });
}
