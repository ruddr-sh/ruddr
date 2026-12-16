import 'dart:io';
import 'dart:ui' show Brightness;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/files.dart';

import '../support/captures.dart';
import '../support/files_fixtures.dart';
import '../support/system.dart';
import '../support/work_fixtures.dart';
import 'files_test.dart' show showKestrelFiles;

// Captures of Code as an editor shows it (A129), beside the first design's
// colours of the same files: this repository's own theme/highlight.dart and
// pubspec.yaml, read whole in Files, in both themes.

/// This package's own file at [path], as kestrel's Files holds it.
FilesFile ownFile(String path) {
  final text = File(path).readAsStringSync();
  return FilesFile(
    worktree: CodeFiles.kestrel,
    path: 'ruddr_flutter/$path',
    full: '${CodeFiles.kestrel}/ruddr_flutter/$path',
    size: text.length,
    text: text,
    hash: CodeFiles.hashOf(text),
  );
}

void main() {
  group(
    "Given kestrel's Files on the desktop holding this repository's own theme/highlight.dart and pubspec.yaml,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: [
            ownFile('lib/src/theme/highlight.dart'),
            ownFile('pubspec.yaml'),
          ],
        ),
      );

      testWidgets('when highlight.dart is captured in the dark theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await showKestrelFiles(tester, backend);
        await openFileInFiles(
          tester,
          'ruddr_flutter/lib/src/theme/highlight.dart',
        );

        expect(await captureWindow(tester, 'a129/dart.dark'), desktopDrawing);
      });

      testWidgets('when highlight.dart is captured in the light theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await showKestrelFiles(tester, backend);
        await openFileInFiles(
          tester,
          'ruddr_flutter/lib/src/theme/highlight.dart',
        );

        expect(await captureWindow(tester, 'a129/dart.light'), desktopDrawing);
      });

      testWidgets('when pubspec.yaml is captured in the dark theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await showKestrelFiles(tester, backend);
        await openFileInFiles(tester, 'ruddr_flutter/pubspec.yaml');

        expect(await captureWindow(tester, 'a129/yaml.dark'), desktopDrawing);
      });

      testWidgets('when pubspec.yaml is captured in the light theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await showKestrelFiles(tester, backend);
        await openFileInFiles(tester, 'ruddr_flutter/pubspec.yaml');

        expect(await captureWindow(tester, 'a129/yaml.light'), desktopDrawing);
      });
    },
  );
}
