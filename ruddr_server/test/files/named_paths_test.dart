import 'package:ruddr_server/src/files/named_files.dart';
import 'package:test/test.dart';

/// The path and the lines that words of a message write (S741), as each
/// agent writes them: Claude and Grok in code marks, Codex and Antigravity
/// in a link's address.
void main() {
  test(
    'Given a code mark of a path and a line, '
    'when its words are read, '
    'then they write the path and that line.',
    () {
      expect(pathsWrittenIn('lib/harbor.dart:42'), [
        (path: 'lib/harbor.dart', first: 42, last: null),
      ]);
    },
  );

  test(
    'Given a code mark of a path and a range of lines, '
    'when its words are read, '
    'then they write the path and the range\'s first and last lines.',
    () {
      expect(pathsWrittenIn('lib/harbor.dart:42-50'), [
        (path: 'lib/harbor.dart', first: 42, last: 50),
      ]);
    },
  );

  test(
    'Given a code mark of a path, a line and a column, '
    'when its words are read, '
    'then they write the path and the line alone.',
    () {
      expect(pathsWrittenIn('lib/harbor.dart:42:7'), [
        (path: 'lib/harbor.dart', first: 42, last: null),
      ]);
    },
  );

  test(
    'Given a code mark of a path with ./ before it, '
    'when its words are read, '
    'then they write the path without it.',
    () {
      expect(pathsWrittenIn('./lib/harbor.dart'), [
        (path: 'lib/harbor.dart', first: null, last: null),
      ]);
    },
  );

  test(
    'Given a code mark of a path from ~/, on a machine whose home is /home/ana, '
    'when its words are read, '
    'then they write the full path.',
    () {
      expect(pathsWrittenIn('~/atlas/README.md', home: '/home/ana'), [
        (path: '/home/ana/atlas/README.md', first: null, last: null),
      ]);
    },
  );

  test(
    'Given a code mark of several lines, '
    'when its words are read, '
    'then they write no path.',
    () {
      expect(pathsWrittenIn('lib/harbor.dart\nlib/tide.dart'), isEmpty);
    },
  );

  test(
    'Given a link of Antigravity\'s, to a file:// address with lines after its #, '
    'when its address is read, '
    'then it writes the full path and those lines.',
    () {
      expect(pathsWrittenIn('file:///work/atlas/notes.txt#L10-L20'), [
        (path: '/work/atlas/notes.txt', first: 10, last: 20),
      ]);
    },
  );

  test(
    'Given a link whose address writes a space as %20, '
    'when its address is read, '
    'then it writes the path as it stands, then the one with the space.',
    () {
      expect(pathsWrittenIn('/work/atlas/low%20tide.md'), [
        (path: '/work/atlas/low%20tide.md', first: null, last: null),
        (path: '/work/atlas/low tide.md', first: null, last: null),
      ]);
    },
  );

  test(
    'Given a link to a web page, '
    'when its address is read, '
    'then it writes no path.',
    () {
      expect(pathsWrittenIn('https://atlas.example/lib/harbor.dart'), isEmpty);
    },
  );
}
