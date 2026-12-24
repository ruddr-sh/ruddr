import 'dart:convert';

import 'package:ruddr_server/src/units/tests_patch.dart';
import 'package:test/test.dart';

/// A unit's patch without its blocks of some files (S719), as a pass with
/// its reviewer's tests keeps it, the rest as its member handed it in.
void main() {
  group(
    'Given a patch that adds lib/dock.dart, one of its lines ended by a carriage return and one with a byte that isn\'t UTF-8, then an image, then test/dock_test.dart, then renames lib/moor.dart to test/moor.dart,',
    () {
      const dock =
          'diff --git a/lib/dock.dart b/lib/dock.dart\n'
          'new file mode 100644\n'
          'index 0000000..1111111\n'
          '--- /dev/null\n'
          '+++ b/lib/dock.dart\n'
          '@@ -0,0 +1,2 @@\n'
          '+// Moor by the stern.\r\n'
          '+// Caf\xE9 on the pier.\n';
      const image =
          'diff --git a/lib/dock.png b/lib/dock.png\n'
          'new file mode 100644\n'
          'index 0000000..2222222\n'
          'GIT binary patch\n'
          'literal 3\n'
          'KcmZQzU|?VX00aO4\n'
          '\n'
          'literal 0\n'
          'HcmV?d00001\n'
          '\n';
      const dockTest =
          'diff --git a/test/dock_test.dart b/test/dock_test.dart\n'
          'new file mode 100644\n'
          'index 0000000..3333333\n'
          '--- /dev/null\n'
          '+++ b/test/dock_test.dart\n'
          '@@ -0,0 +1 @@\n'
          '+void main() {}\n';
      const moor =
          'diff --git a/lib/moor.dart b/test/moor.dart\n'
          'similarity index 100%\n'
          'rename from lib/moor.dart\n'
          'rename to test/moor.dart\n';

      test(
        'when it\'s read without test/dock_test.dart, '
        'then the rest is as it was, to the byte.',
        () {
          final (:kept, :out) = patchWithout(
            latin1.encode('$dock$image$dockTest$moor'),
            ['test/dock_test.dart'],
          );

          expect(
            (latin1.decode(kept), out.join(' ')),
            ('$dock$image$moor', 'test/dock_test.dart'),
          );
        },
      );

      test(
        'when it\'s read without test/moor.dart, '
        'then lib/moor.dart, which it was renamed from, is left out with it.',
        () {
          final (:kept, :out) = patchWithout(
            latin1.encode('$dock$image$dockTest$moor'),
            ['test/moor.dart'],
          );

          expect(
            (latin1.decode(kept), (out.toList()..sort()).join(' ')),
            ('$dock$image$dockTest', 'lib/moor.dart test/moor.dart'),
          );
        },
      );

      test(
        'when it\'s read without test/new_test.dart, which it doesn\'t have, '
        'then it\'s whole.',
        () {
          final (:kept, out: _) = patchWithout(
            latin1.encode('$dock$image$dockTest$moor'),
            ['test/new_test.dart'],
          );

          expect(latin1.decode(kept), '$dock$image$dockTest$moor');
        },
      );
    },
  );
}
