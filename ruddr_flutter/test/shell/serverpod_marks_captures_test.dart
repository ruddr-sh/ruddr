import 'dart:io';
import 'dart:ui' show Brightness;

import 'package:flutter/widgets.dart' show AssetImage, precacheImage;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/files.dart';
import 'package:ruddr_flutter/src/shell/code_path.dart' show FileMark;

import '../support/captures.dart';
import '../support/files_fixtures.dart';
import '../support/system.dart';
import '../support/work_fixtures.dart';
import 'files_test.dart' show showKestrelFiles;

// Captures of a folder of Serverpod's model files in Files (L394), each
// with Serverpod's mark and the one opened in its grammar's colours, in
// both themes, beside the owner's capture of the same folder with Seti's
// YAML marks: this repository's own model files of Files.

/// This repository's model file of Files named [name], as kestrel's Files
/// holds it. Read by its path from the root, written out, so the app's
/// part takes the server's folder (S466).
FilesFile modelFile(String name) {
  final path = 'ruddr_server/lib/src/files/$name';
  final text = File('../ruddr_server/lib/src/files/$name').readAsStringSync();
  return FilesFile(
    worktree: CodeFiles.kestrel,
    path: path,
    full: '${CodeFiles.kestrel}/$path',
    size: text.length,
    text: text,
    hash: CodeFiles.hashOf(text),
  );
}

/// Decodes Serverpod's mark, which a test's clock doesn't, and draws it.
Future<void> letMarksDraw(WidgetTester tester) async {
  await tester.runAsync(
    () => precacheImage(
      const AssetImage('assets/marks/serverpod/serverpod.png'),
      tester.element(find.byType(FileMark).first),
    ),
  );
  await tester.pump();
}

void main() {
  group(
    "Given kestrel's Files on the desktop holding this repository's model files of Files, files_code.spy.yaml to files_names.spy.yaml, and files_entry.spy.yaml open,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: [
            modelFile('files_code.spy.yaml'),
            modelFile('files_entry.spy.yaml'),
            modelFile('files_file.spy.yaml'),
            modelFile('files_match.spy.yaml'),
            modelFile('files_matches.spy.yaml'),
            modelFile('files_names.spy.yaml'),
          ],
        ),
      );

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await showKestrelFiles(tester, backend);
        await openFileInFiles(
          tester,
          'ruddr_server/lib/src/files/files_entry.spy.yaml',
        );
        await letMarksDraw(tester);

        expect(await captureWindow(tester, 'l394/models.dark'), desktopDrawing);
      });

      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await showKestrelFiles(tester, backend);
        await openFileInFiles(
          tester,
          'ruddr_server/lib/src/files/files_entry.spy.yaml',
        );
        await letMarksDraw(tester);

        expect(
          await captureWindow(tester, 'l394/models.light'),
          desktopDrawing,
        );
      });
    },
  );
}
