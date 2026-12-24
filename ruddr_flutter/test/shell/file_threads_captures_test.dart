import 'dart:ui' show Brightness;

import 'package:flutter_test/flutter_test.dart';

import '../phone/files_test.dart' show inFileScreen, showFilesOnPhone;
import '../support/app.dart' show showChat;
import '../support/captures.dart';
import '../support/files_fixtures.dart';
import '../support/keys.dart' show findTip;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/same_threads.dart';
import '../support/system.dart';
import 'files_test.dart' show showKestrelFiles, socketPathRows;

// Captures of a file's threads beside a page's (A498), for the coordinator
// to hold one to the other: the phone's sheet over each, with the same
// fourteen threads and with none, and Files' margin beside a page's.

/// Fourteen threads, in each standing.
const fourteen = <Same>[
  (words: 'Which chats wait on you?', stands: Stands.waiting),
  (words: 'Keep the dates short.', stands: Stands.answered),
  (words: 'Say who is typing.', stands: Stands.notSent),
  (words: 'Round the corners.', stands: Stands.resolved),
  (words: 'The bar jumps as it opens.', stands: Stands.answered),
  (words: 'Name the last sender.', stands: Stands.waiting),
  (words: 'Two rows say the same thing.', stands: Stands.answered),
  (words: 'Where does Back go from here?', stands: Stands.waiting),
  (words: 'Shorten the title.', stands: Stands.resolved),
  (words: 'The count is one behind.', stands: Stands.answered),
  (words: 'Does it hold on a narrow phone?', stands: Stands.answered),
  (words: 'Align the times.', stands: Stands.answered),
  (words: 'What happens with no network?', stands: Stands.waiting),
  (words: 'Say what the button does.', stands: Stands.answered),
];

/// The first three and the fourth of [fourteen], for a margin.
final four = fourteen.take(4).toList();

/// Opens Threads over socket_path.dart on the phone, [threads] on it.
Future<void> showFileSheet(
  WidgetTester tester,
  Brightness brightness,
  List<Same> threads,
) async {
  setSystemBrightness(tester, brightness);
  await showFilesOnPhone(tester, fileWith(threads));
  await openInTree(tester, socketPathRows);
  await tester.tap(inFileScreen(findTip('Threads')));
  await letPageSettle(tester);
}

/// Opens Threads over the decisions page on the phone, [threads] on it.
Future<void> showPageSheet(
  WidgetTester tester,
  Brightness brightness,
  List<Same> threads,
) async {
  setSystemBrightness(tester, brightness);
  await startPhoneWithPage(tester, pageWith(threads), pageWebWith(threads));
  await showChat(tester, PagesPage.chat.id);
  await tester.tap(find.text('Open page'));
  await letPageSettle(tester);
  await openThreads(tester);
}

/// Opens socket_path.dart on the desktop, [threads] on it, its margin in.
Future<void> showFileMargin(
  WidgetTester tester,
  Brightness brightness,
  List<Same> threads,
) async {
  setSystemBrightness(tester, brightness);
  await showKestrelFiles(tester, fileWith(threads));
  await openInTree(tester, socketPathRows);
}

/// Opens the decisions page on the desktop, [threads] on it, its margin in.
Future<void> showPageMargin(
  WidgetTester tester,
  Brightness brightness,
  List<Same> threads,
) async {
  setSystemBrightness(tester, brightness);
  await startWithPage(tester, pageWith(threads), pageWebWith(threads));
  await openPageExpanded(tester);
  await openThreads(tester);
}

void main() {
  testWidgets(
    'Given fourteen threads on a file on the phone, its Threads open, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await showFileSheet(tester, Brightness.light, fourteen);

      final size = await captureWindow(tester, 'a498/phone-file-14.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given fourteen threads on a file on the phone, its Threads open, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await showFileSheet(tester, Brightness.dark, fourteen);

      final size = await captureWindow(tester, 'a498/phone-file-14.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given the same fourteen on a page on the phone, its Threads open, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await showPageSheet(tester, Brightness.light, fourteen);

      final size = await captureWindow(tester, 'a498/phone-page-14.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given the same fourteen on a page on the phone, its Threads open, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await showPageSheet(tester, Brightness.dark, fourteen);

      final size = await captureWindow(tester, 'a498/phone-page-14.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given no thread on a file on the phone, its Threads open, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await showFileSheet(tester, Brightness.light, const []);

      final size = await captureWindow(tester, 'a498/phone-file-none.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given no thread on a file on the phone, its Threads open, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await showFileSheet(tester, Brightness.dark, const []);

      final size = await captureWindow(tester, 'a498/phone-file-none.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given no thread on a page on the phone, its Threads open, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await showPageSheet(tester, Brightness.light, const []);

      final size = await captureWindow(tester, 'a498/phone-page-none.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given no thread on a page on the phone, its Threads open, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await showPageSheet(tester, Brightness.dark, const []);

      final size = await captureWindow(tester, 'a498/phone-page-none.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given four threads beside a file on the desktop, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showFileMargin(tester, Brightness.light, four);

      final size = await captureWindow(tester, 'a498/margin-file.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given four threads beside a file on the desktop, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showFileMargin(tester, Brightness.dark, four);

      final size = await captureWindow(tester, 'a498/margin-file.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the same four beside a page on the desktop, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showPageMargin(tester, Brightness.light, four);

      final size = await captureWindow(tester, 'a498/margin-page.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the same four beside a page on the desktop, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showPageMargin(tester, Brightness.dark, four);

      final size = await captureWindow(tester, 'a498/margin-page.dark');

      expect(size, desktopDrawing);
    },
  );
}
