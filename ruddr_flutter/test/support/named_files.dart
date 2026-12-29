import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart' show Element, Text, Widget;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/named_file.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/code_path.dart' show FileMark;
import 'package:ruddr_flutter/src/shell/mentions.dart' show FileChip;
import 'package:ruddr_flutter/src/widgets/flash.dart' show FlashFade;

import 'files_fixtures.dart';
import 'app.dart' show drawingClock;
import 'fixtures.dart' show Projects;
import 'work_fixtures.dart';

/// An answer of Design pages' that names files (A529; design page 127's
/// `#desk-link`): why Ruddr doesn't start on a Mac, its words naming
/// socket_path.dart at its line, gateway.dart, a report its agent wrote in
/// `.ruddr`, and a log by a link's own words; and XDG_RUNTIME_DIR, which is
/// no file.
abstract final class NamedFilesPage {
  static final chat = CodeWork.designPages.id;

  static const report = '.ruddr/scratch/mac-start.md';
  static const log = '.ruddr/scratch/mac.log';

  static const answer =
      "A Mac has no `XDG_RUNTIME_DIR`, so the socket's path throws at "
      '`socket_path.dart:9`. `gateway.dart` keeps the error, and nothing '
      'shows it.\n\n'
      'What each start printed is in `$report`, and the [full log]($log) '
      'beside it.';

  /// An answer that names lines 9 to 12 of socket_path.dart, whole, and what
  /// the server tells of them.
  static final range = AgentMessage(
    id: 'mac-3',
    at: DateTime(2026, 11, 6, 15, 33),
    messageId: 'mac-range',
    text: 'It throws in `socket_path.dart:9-12`.',
  );
  static final rangeNamed = {
    'socket_path.dart:9-12': NamedFile(
      [file(CodeFiles.socketPath)],
      first: 9,
      last: 12,
    ),
  };

  static final asked = YourMessage(
    id: 'mac-1',
    at: DateTime(2026, 11, 6, 15, 30),
    text: "Why doesn't it start on a Mac?",
  );
  static final answered = AgentMessage(
    id: 'mac-2',
    at: DateTime(2026, 11, 6, 15, 32),
    messageId: 'mac-reply',
    text: answer,
  );

  /// The file at [path] of kestrel's own worktree, or of the one at
  /// [worktree].
  static FileIn file(String path, {String worktree = CodeFiles.kestrel}) =>
      (project: Projects.kestrel.id, worktree: worktree, path: path);

  /// What the answer's words name, as the server tells it.
  static final named = {
    'socket_path.dart:9': NamedFile(
      [file(CodeFiles.socketPath)],
      first: 9,
      last: 9,
    ),
    'gateway.dart': NamedFile([file(CodeFiles.gateway)]),
    report: NamedFile([file(report)]),
    log: NamedFile([file(log)]),
  };

  static final files = [
    ...CodeFiles.files,
    CodeFiles.markdown(
      report,
      '# What each start on the Mac printed\n\nStateError, three times.\n',
    ),
    CodeFiles.inLanguage('text', log, '08:31 start\n08:31 StateError\n'),
  ];

  /// kestrel's work and files, and Design pages' thread, [items], whose
  /// words name [named], with the threads [notes].
  static FakeBackend backend({
    List<ThreadItem>? items,
    Map<String, NamedFile>? named,
    List<Decision> decisions = const [],
    Map<DecisionId, DecisionView> views = const {},
    List<ChatThread> notes = const [],
  }) {
    final backend = FakeBackend(
      chats: CodeWork.chats,
      projects: Projects.all,
      threads: {
        chat: items ?? [asked, answered],
      },
      worktrees: {Projects.kestrel.id: CodeFiles.worktrees},
      files: files,
      decisions: decisions,
      decisionViews: views,
      chatThreads: {chat: notes},
      work: {Projects.kestrel.id: CodeWork.rows},
      clock: drawingClock(CodeWork.now),
    );
    backend.filesNamedIn[chat] = named ?? NamedFilesPage.named;
    return backend;
  }
}

/// An answer of Design pages' that names [names], each a file, in code marks
/// one after the other.
FakeBackend naming(List<String> names) => NamedFilesPage.backend(
  items: [
    AgentMessage(
      id: 'names',
      at: DateTime(2026, 11, 6, 15, 32),
      messageId: 'names',
      text: [for (final name in names) '`$name`'].join(' '),
    ),
  ],
  named: {
    for (final name in names)
      name: NamedFile([NamedFilesPage.file('lib/$name')]),
  },
);

/// Where [words] stand in what the app draws, on the screen, the first time
/// they do, whatever words stand around them on their line.
Rect wordsAt(WidgetTester tester, String words) {
  for (final paragraph
      in tester.allRenderObjects.whereType<RenderParagraph>()) {
    final text = paragraph.text.toPlainText();
    final at = text.indexOf(words);
    if (at < 0) continue;
    final boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: at, extentOffset: at + words.length),
    );
    if (boxes.isEmpty) continue;
    return MatrixUtils.transformRect(
      paragraph.getTransformTo(null),
      boxes.first.toRect(),
    );
  }
  throw TestFailure('nothing drawn reads "$words"');
}

/// The chip of the file [words] name, as they were written: what takes the
/// pointer over it, by what a screen reader reads.
Finder fileChip(String words) => find.bySemanticsLabel('Open $words');

/// Clicks, or taps on the phone, the file's chip that reads [words].
Future<void> clickFileChip(WidgetTester tester, String words) async {
  await tester.tapAt(wordsAt(tester, words).center);
  await tester.pump();
}

/// What each file's chip in sight draws, from the first: the file its icon
/// is of, and its words.
List<({String icon, String name})> chipsShown(WidgetTester tester) => [
  for (final chip in find.byType(FileChip).evaluate())
    (
      icon: _in<FileMark>(tester, chip).path,
      name: _in<Text>(tester, chip).data!,
    ),
];

T _in<T extends Widget>(WidgetTester tester, Element chip) => tester.widget<T>(
  find.descendant(
    of: find.byElementPredicate((element) => element == chip),
    matching: find.byType(T),
  ),
);

/// Selects from the start of the words [from] to the end of the words [to],
/// by a drag of the mouse.
Future<void> dragAcross(WidgetTester tester, String from, String to) async {
  final mouse = await tester.startGesture(
    wordsAt(tester, from).centerLeft + const Offset(1, 0),
    kind: PointerDeviceKind.mouse,
  );
  await tester.pump();
  await mouse.moveTo(wordsAt(tester, to).centerRight - const Offset(1, 0));
  await tester.pump();
  await mouse.up();
  await tester.pump();
}

/// How strong the flash over the code's line [line] finds stands, from 0
/// with none to 1.
double flashOver(WidgetTester tester, Finder line) {
  final flash = find.ancestor(of: line, matching: find.byType(FlashFade));
  tester.element(line);
  return flash.evaluate().isEmpty
      ? 0
      : 1 - tester.widget<FlashFade>(flash.first).settle.value;
}

/// Rests the mouse over [words], and waits out a tip's wait.
Future<TestGesture> restOnWords(WidgetTester tester, String words) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: wordsAt(tester, words).center);
  addTearDown(mouse.removePointer);
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
  return mouse;
}
