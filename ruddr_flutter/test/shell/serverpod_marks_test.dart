import 'package:flutter/widgets.dart' show AssetImage, Image, Rect;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/seti.dart';
import 'package:ruddr_flutter/src/shell/code_path.dart';

import '../support/code_cursor.dart' show thePathBar;
import '../support/files_fixtures.dart';
import 'file_marks_test.dart' show kestrelHolding, markIn, treeRow;
import 'files_test.dart' show showKestrelFiles;

// Serverpod's model files take Serverpod's mark wherever Seti's show (L394;
// review.md, *File icons*: the owner, 2026-12-11, ".spy.yaml must use the
// Serverpod icon"), as VS Code draws a language's own mark for a file Seti
// gives its plain one alone; every other file keeps Seti's.

/// The picture the file's mark in [finder] draws, by its asset; none when
/// it draws Seti's glyph.
String? pictureIn(WidgetTester tester, Finder finder) {
  final images = find.descendant(
    of: find.descendant(of: finder, matching: find.byType(FileMark)),
    matching: find.byType(Image),
  );
  for (final image in tester.widgetList<Image>(images)) {
    if (image.image case AssetImage(:final assetName)) return assetName;
  }
  return null;
}

/// Where the file's mark in [finder] stands.
Rect markRectIn(WidgetTester tester, Finder finder) => tester.getRect(
  find.descendant(of: finder, matching: find.byType(FileMark)),
);

void main() {
  group(
    "Given kestrel's Files on the desktop, its worktree holding deleted.spy.yaml, a.spy.yml, b.spy and pubspec.yaml at its root,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = kestrelHolding([
          'deleted.spy.yaml',
          'a.spy.yml',
          'b.spy',
          'pubspec.yaml',
        ]),
      );

      testWidgets(
        'when it shows, '
        "then its tree leads deleted.spy.yaml, a.spy.yml and b.spy with Serverpod's mark, and pubspec.yaml with Seti's YAML mark.",
        (tester) async {
          await showKestrelFiles(tester, backend);

          expect(
            (
              pictures: [
                for (final name in [
                  'deleted.spy.yaml',
                  'a.spy.yml',
                  'b.spy',
                  'pubspec.yaml',
                ])
                  pictureIn(tester, treeRow(name)),
              ].join(', '),
              pubspec: markIn(tester, treeRow('pubspec.yaml'))?.icon,
            ),
            (
              pictures:
                  'assets/marks/serverpod/serverpod.png, '
                  'assets/marks/serverpod/serverpod.png, '
                  'assets/marks/serverpod/serverpod.png, '
                  'null',
              pubspec: setiIcons['_yml'],
            ),
          );
        },
      );

      testWidgets(
        'when it shows, '
        "then deleted.spy.yaml's mark takes the square pubspec.yaml's takes, at the same place in its row.",
        (tester) async {
          await showKestrelFiles(tester, backend);

          final serverpod = markRectIn(tester, treeRow('deleted.spy.yaml'));
          final seti = markRectIn(tester, treeRow('pubspec.yaml'));
          final serverpodRow = tester.getRect(treeRow('deleted.spy.yaml'));
          final setiRow = tester.getRect(treeRow('pubspec.yaml'));
          expect(
            (
              size: serverpod.size,
              left: serverpod.left,
              fromTop: serverpod.top - serverpodRow.top,
            ),
            (size: seti.size, left: seti.left, fromTop: seti.top - setiRow.top),
          );
        },
      );

      testWidgets('when deleted.spy.yaml is opened, '
          "then the path bar leads its file with Serverpod's mark.", (
        tester,
      ) async {
        await showKestrelFiles(tester, backend);

        await openFileInFiles(tester, 'deleted.spy.yaml');

        expect(
          pictureIn(tester, thePathBar),
          'assets/marks/serverpod/serverpod.png',
        );
      });
    },
  );
}
