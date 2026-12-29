import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/named_file.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/files_fixtures.dart';
import '../support/named_files.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/state_strip.dart' show letMotionEnd;
import '../support/system.dart';
import '../support/work_fixtures.dart';
import 'named_files_test.dart' show runsFile;

// Captures of the files an agent names (A529; design page 127's `#desk` and
// `#phone`): the answer's chips, one with its tip; the menu of several of
// one name; and the file a click opens beside the chat, the cursor on its line.

/// Three files of one name, none of them touched by Design pages' agent.
final threeSockets = {
  ...NamedFilesPage.named,
  'socket_path.dart:9': NamedFile(
    [
      for (final path in [
        'ruddr_server/lib/src/hc/socket_path.dart',
        'ruddr_server/lib/src/machine/socket_path.dart',
        'ruddr_server/test/hc/socket_path.dart',
      ])
        NamedFilesPage.file(path),
    ],
    first: 9,
    last: 9,
  ),
};

/// Opens Design pages on its answer, in [theme].
Future<void> showAnswer(
  WidgetTester tester,
  Brightness theme, {
  Map<String, NamedFile>? named,
}) async {
  setSystemBrightness(tester, theme);
  await startOnKestrel(
    tester,
    NamedFilesPage.backend(named: named),
    frame: FakeFrame(),
  );
  await showChat(tester, NamedFilesPage.chat);
  await letPageSettle(tester);
}

/// Opens Design pages, which read gateway.dart in kestrel and notes.txt
/// outside your projects, with that run open, in [theme].
Future<void> showRun(WidgetTester tester, Brightness theme) async {
  const gateway = '${CodeFiles.kestrel}/${CodeFiles.gateway}';
  setSystemBrightness(tester, theme);
  await startOnKestrel(
    tester,
    NamedFilesPage.backend(
      items: [
        NamedFilesPage.asked,
        for (final path in [gateway, '/tmp/notes.txt'])
          ToolCall(
            id: path,
            at: DateTime(2026, 11, 6, 15, 31),
            name: 'Read',
            summary: path,
            files: [path],
          ),
        NamedFilesPage.answered,
      ],
      named: {
        ...NamedFilesPage.named,
        gateway: NamedFile([NamedFilesPage.file(CodeFiles.gateway)]),
      },
    ),
    frame: FakeFrame(),
  );
  await showChat(tester, NamedFilesPage.chat);
  await letPageSettle(tester);
  await tester.tap(runsFile('notes.txt'));
  await letPageSettle(tester);
}

/// Opens Design pages on its answer on the phone, in [theme].
Future<void> showAnswerOnPhone(WidgetTester tester, Brightness theme) async {
  setSystemBrightness(tester, theme);
  await startOnKestrelPhone(tester, NamedFilesPage.backend());
  await showChat(tester, NamedFilesPage.chat);
  await letPageSettle(tester);
}

void main() {
  testWidgets(
    'Given an answer that names files, the mouse on socket_path.dart, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showAnswer(tester, Brightness.light);
      await restOnWords(tester, 'socket_path.dart:9');

      final size = await captureWindow(tester, 'named-file-chip.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given an answer that names files, the mouse on socket_path.dart, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showAnswer(tester, Brightness.dark);
      await restOnWords(tester, 'socket_path.dart:9');

      final size = await captureWindow(tester, 'named-file-chip.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given an answer that names three files of one name, their menu open, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showAnswer(tester, Brightness.light, named: threeSockets);
      await clickFileChip(tester, 'socket_path.dart:9');
      await letMotionEnd(tester);

      final size = await captureWindow(tester, 'named-file-several.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given an answer that names three files of one name, their menu open, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showAnswer(tester, Brightness.dark, named: threeSockets);
      await clickFileChip(tester, 'socket_path.dart:9');
      await letMotionEnd(tester);

      final size = await captureWindow(tester, 'named-file-several.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given socket_path.dart opened from an answer that names it, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showAnswer(tester, Brightness.light);
      await clickFileChip(tester, 'socket_path.dart:9');
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'named-file-open.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given socket_path.dart opened from an answer that names it, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showAnswer(tester, Brightness.dark);
      await clickFileChip(tester, 'socket_path.dart:9');
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'named-file-open.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given a run that read gateway.dart, open, the mouse on its line, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showRun(tester, Brightness.light);
      await restOnWords(tester, '${CodeFiles.kestrel}/ruddr_server');

      final size = await captureWindow(tester, 'named-file-run.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given a run that read gateway.dart, open, the mouse on its line, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showRun(tester, Brightness.dark);
      await restOnWords(tester, '${CodeFiles.kestrel}/ruddr_server');

      final size = await captureWindow(tester, 'named-file-run.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given an answer that names files on the phone, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await showAnswerOnPhone(tester, Brightness.light);

      final size = await captureWindow(tester, 'named-file-phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given an answer that names files on the phone, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await showAnswerOnPhone(tester, Brightness.dark);

      final size = await captureWindow(tester, 'named-file-phone.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given socket_path.dart opened from an answer on the phone, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await showAnswerOnPhone(tester, Brightness.light);
      await clickFileChip(tester, 'socket_path.dart:9');
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'named-file-phone-open.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given socket_path.dart opened from an answer on the phone, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await showAnswerOnPhone(tester, Brightness.dark);
      await clickFileChip(tester, 'socket_path.dart:9');
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'named-file-phone-open.dark');

      expect(size, phoneDrawing);
    },
  );
}
