import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/files.dart';
import 'package:ruddr_flutter/src/model/highlight.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/model/work.dart' show WorkRow;
import 'package:ruddr_flutter/src/shell/chat_threads.dart';
import 'package:ruddr_flutter/src/shell/file_threads.dart';
import 'package:ruddr_flutter/src/shell/files_state.dart';
import 'package:ruddr_flutter/src/shell/files_view.dart';
import 'package:ruddr_flutter/src/shell/find_field.dart';
import 'package:ruddr_flutter/src/shell/thread_row.dart' show ThreadRow;
import 'package:ruddr_flutter/src/shell/project_work.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/shell/review_code.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:ruddr_flutter/src/shell/window_frame.dart' show WindowFrame;

import 'app.dart' show drawingClock, showProject;
import 'calls.dart' show containerOf;
import 'descendant.dart';
import 'fixtures.dart';
import 'pages.dart';
import 'path_trees.dart' show linesDrawnIn;
import 'reviews.dart' show lineTextReading;
import 'work_fixtures.dart';

// Code's Files as round 3 of design page 4 draws it (`#d-files`, `#p-file`;
// A118): kestrel's own repository and its worktrees, a file of its server
// that reaches hc's socket, and your note on its lines, which Design pages
// answers.

/// The mechanics of Files' tests: what Code shows switched to Files, and
/// the backend's files built from their paths and texts.
abstract final class CodeFiles {
  /// kestrel's worktrees: kestrel itself, on projects, where Design pages
  /// works; the Optimizer's own; and Ruddr's review of A117 and a member's
  /// check, folded under kestrel.
  static const kestrel = '/home/you/code/kestrel';
  static const optimizer = '/home/you/code/kestrel-optimizer';
  static const review = '/home/you/code/kestrel/.ruddr/review-a117';
  static const check = '/home/you/code/kestrel/.ruddr/scratch/a117-check';

  static final worktrees = [
    FilesWorktree(
      path: kestrel,
      name: 'kestrel',
      branch: 'projects',
      main: true,
      chats: [CodeWork.designPages.id, CodeWork.brief.id],
      answers: CodeWork.designPages.id,
    ),
    FilesWorktree(
      path: optimizer,
      name: 'kestrel-optimizer',
      branch: 'measure-tokens',
      chats: [CodeWork.optimizer.id],
      answers: CodeWork.optimizer.id,
    ),
    const FilesWorktree(
      path: review,
      name: 'review-a117',
      kind: FilesWorktreeKind.ruddr,
      within: kestrel,
    ),
    const FilesWorktree(
      path: check,
      name: 'a117-check',
      kind: FilesWorktreeKind.check,
      within: kestrel,
    ),
  ];

  /// The file the drawing reads, as this repository has it.
  static const socketPath = 'ruddr_server/lib/src/hc/socket_path.dart';
  static const socketPathText =
      "/// The socket of the core the `hc` CLI would reach from [environment]:\n"
      "/// `HC_SOCKET` when set, else `\$XDG_RUNTIME_DIR/herdr-core/<HC_SESSION>.sock`\n"
      "/// with the session `default` (SPEC §7.1).\n"
      "String hcSocketPath(Map<String, String> environment) {\n"
      "  final socket = environment['HC_SOCKET'];\n"
      "  if (socket != null && socket.isNotEmpty) return socket;\n"
      "  final runtime = environment['XDG_RUNTIME_DIR'];\n"
      "  if (runtime == null || runtime.isEmpty) {\n"
      "    throw StateError(\n"
      "      'XDG_RUNTIME_DIR is not set, so the hc socket is unknown: '\n"
      "      'set HC_SOCKET',\n"
      "    );\n"
      "  }\n"
      "  final session = environment['HC_SESSION'];\n"
      "  return '\$runtime/herdr-core/'\n"
      "      '\${session == null || session.isEmpty ? 'default' : session}.sock';\n"
      "}\n";

  /// A file beside it that calls it.
  static const gateway = 'ruddr_server/lib/src/hc/gateway.dart';
  static const gatewayText =
      "import 'socket_path.dart';\n"
      '\n'
      'final socket = hcSocketPath(environment);\n';

  /// [path] of [worktree] holding [text], in Dart, its text's hash made up
  /// from it.
  static FilesFile dart(
    String path,
    String text, {
    String worktree = kestrel,
    String? wslDistro,
  }) =>
      inLanguage('dart', path, text, worktree: worktree, wslDistro: wslDistro);

  /// [path] of [worktree] holding [text], in [language], its text's hash
  /// made up from it.
  static FilesFile inLanguage(
    String language,
    String path,
    String text, {
    String worktree = kestrel,
    String? wslDistro,
  }) => FilesFile(
    worktree: worktree,
    path: path,
    full: '$worktree/$path',
    size: text.length,
    text: text,
    hash: hashOf(text),
    language: language,
    wslDistro: wslDistro,
  );

  /// A text's hash as the fixtures make it up.
  static String hashOf(String text) =>
      '${text.length}-${text.hashCode.toRadixString(16)}';

  /// socket_path.dart's names, as Dart's server reads them: its function,
  /// its keywords and StateError.
  static const socketPathTokens = <int, List<CodeToken>>{
    4: [CodeToken(0, 6, CodeKind.type), CodeToken(7, 12, CodeKind.method)],
    5: [CodeToken(2, 5, CodeKind.keyword)],
    7: [CodeToken(2, 5, CodeKind.keyword)],
    9: [CodeToken(4, 5, CodeKind.keyword), CodeToken(10, 10, CodeKind.type)],
  };

  /// gateway.dart's names: its call of hcSocketPath.
  static const gatewayTokens = <int, List<CodeToken>>{
    3: [CodeToken(0, 5, CodeKind.keyword), CodeToken(15, 12, CodeKind.method)],
  };

  /// A doc of kestrel's, as design page 73's #files-b reads one (A269),
  /// its words made up: its title, a paragraph and a list of two items.
  static const threadsDoc = 'docs/features/threads.md';
  static const threadsDocText =
      "# A chat's threads\n"
      '\n'
      'A thread starts from a message, or from nothing.\n'
      '\n'
      '- The chat shows its line alone.\n'
      "- The agent's answer lands in the thread.\n";

  /// [path] of [worktree] holding [text], a Markdown file no language
  /// server reads, its text's hash made up from it.
  static FilesFile markdown(
    String path,
    String text, {
    String worktree = kestrel,
  }) => FilesFile(
    worktree: worktree,
    path: path,
    full: '$worktree/$path',
    size: text.length,
    text: text,
    hash: hashOf(text),
  );

  /// Where hc's files sit in kestrel, each folder of the drawing's tree
  /// holding a file so that it lists, made up past socket_path.dart and
  /// gateway.dart.
  static final files = [
    dart(socketPath, socketPathText),
    dart(gateway, gatewayText),
    dart('ruddr_server/lib/src/hc/connection.dart', 'class Connection {}\n'),
    dart('ruddr_server/lib/src/hc/terminal.dart', 'class Terminal {}\n'),
    dart('ruddr_server/lib/src/agents/agents.dart', 'class Agents {}\n'),
    dart('ruddr_server/lib/src/chats/chats.dart', 'class Chats {}\n'),
    dart('ruddr_server/lib/src/machine/machine.dart', 'class Machine {}\n'),
    dart('ruddr_server/lib/src/units/units.dart', 'class Units {}\n'),
    dart('ruddr_server/hooks/hook.dart', 'void hook() {}\n'),
    dart('ruddr_server/test/hc_test.dart', 'void main() {}\n'),
    dart('ruddr_flutter/lib/main.dart', 'void main() {}\n'),
    dart('ruddr_client/lib/client.dart', 'class Client {}\n'),
    dart('docs/SPEC.md', '# Ruddr\n'),
    dart('design/index.html', '<!doctype html>\n'),
    dart(
      'ruddr_server/lib/src/hc/socket_path.dart',
      'String hcSocketPath() => "/tmp/hc.sock";\n',
      worktree: optimizer,
    ),
  ];

  /// What Dart's server reads of kestrel's socket_path.dart and gateway.dart.
  static const tokens = {
    (kestrel, socketPath): socketPathTokens,
    (kestrel, gateway): gatewayTokens,
  };

  /// Your note on socket_path.dart 7–13, a thread of Design pages', which
  /// works in kestrel, with your words as its first message.
  static final macNote = ChatThread(
    id: const ChatThreadId(51),
    chat: CodeWork.designPages.id,
    number: 3,
    topic: 'No XDG_RUNTIME_DIR on a Mac',
    openedAt: DateTime(2026, 11, 19, 15, 41),
    lastAt: DateTime(2026, 11, 19, 15, 41),
    yoursIn: true,
    lines: (folder: kestrel, path: socketPath, first: 7, last: 13),
  );
  static final macNoteWords = YourMessage(
    id: 'thread:51:y1',
    at: DateTime(2026, 11, 19, 15, 41),
    text:
        'On a Mac this throws: there’s no XDG_RUNTIME_DIR. Can hc tell us '
        'where its socket is?',
  );

  /// kestrel's Code on [chats], its [worktrees] and their [files], with what
  /// Dart's server reads of them, [tokens], [notes] on their lines and each
  /// note's messages, [said], what Dart's server says of names, [hovers],
  /// where they're defined, [definitions], the files' [symbols] and the
  /// places of their symbols, [places]; the [projects], as the server
  /// tells them; and kestrel's [work], which its chats' Code doors show.
  static FakeBackend backend({
    required List<Chat> chats,
    List<Project> projects = Projects.all,
    required List<FilesWorktree> worktrees,
    required List<FilesFile> files,
    Map<(String, String), CodeTokens> tokens = tokens,
    List<ChatThread> notes = const [],
    Map<ChatThreadId, List<ThreadItem>> said = const {},
    Map<FilesPosition, String> hovers = const {},
    Map<FilesPosition, List<ReviewDefinition>> definitions = const {},
    Map<(CodeUses, FilesPosition), List<CodeUse>> uses = const {},
    Map<(String, String), List<CodeSymbol>> symbols = const {},
    Map<FilesPosition, List<CodePlace>> places = const {},
    Map<(String, String), CodeBlame> blames = const {},
    List<AgentPage> pages = const [],
    Map<PageId, AgentPageView> pageViews = const {},
    Map<PageId, Review> reviews = const {},
    Map<ChatId, AgentPage> reviewOpens = const {},
    List<WorkRow> work = const [],
  }) {
    return FakeBackend(
      chats: chats,
      projects: projects,
      pages: pages,
      pageViews: pageViews,
      reviews: reviews,
      reviewOpens: reviewOpens,
      work: {Projects.kestrel.id: work},
      worktrees: {Projects.kestrel.id: worktrees},
      files: files,
      filesTokens: tokens,
      filesHovers: hovers,
      filesDefinitions: definitions,
      filesUses: uses,
      filesSymbols: symbols,
      filesPlaces: places,
      filesBlames: blames,
      // Each chat's notes, all of them, two in one chat included.
      chatThreads: {
        for (final chat in {for (final thread in notes) thread.chat})
          chat: [
            for (final thread in notes)
              if (thread.chat == chat) thread,
          ],
      },
      threadItems: said,
      clock: drawingClock(CodeWork.now),
    );
  }
}

/// Switches kestrel's Code to its Files, as a click on Files in its switch
/// does, and lets it settle.
Future<void> showFiles(WidgetTester tester) async {
  containerOf(
    tester,
  ).read(codeShowsProvider(Projects.kestrel.id).notifier).show(CodeShows.files);
  await letPageSettle(tester);
}

/// Starts the app on kestrel's Files on the desktop, on [backend], its pages
/// on [web], as Code's switch shows them; in a window with its [frame],
/// the app at its zoom, when given one.
Future<void> showFilesOn(
  WidgetTester tester,
  FakeBackend backend,
  FakePageWeb web, {
  WindowFrame? frame,
  List<Override> overrides = const [],
}) async {
  await startOnKestrel(
    tester,
    backend,
    web: web,
    frame: frame,
    overrides: overrides,
  );
  await showProject(tester, Projects.kestrel.id, page: ProjectPage.code);
  await showFiles(tester);
}

/// Files' tree's rows, while they show.
Finder get filesTree => find.byType(FilesTreeList);

/// Files' code, and what [finder] finds in it.
Finder get filesCode => find.byType(FilesCode);
Finder inFilesCode(Finder finder) =>
    descendant(of: filesCode, matching: finder);

/// Files' margin beside its code.
Finder get filesMargin => find.bySemanticsLabel("The file's margin");

/// The text of Files' code's line reading [text]: its first row's, as it
/// wraps ([lineTextReading]); none of the page of a Markdown file, which stands
/// under its lines and can read the same.
Finder filesLineText(String text) => descendant(
  of: inFilesCode(find.byType(ReviewCode)),
  matching: lineTextReading(text),
);

/// Each row of Files' column, in its order: its line's number, if a found
/// line's, its name and its folder, as they read.
List<String> filesRows(WidgetTester tester) => [
  for (final row in tester.widgetList<FilesRow>(find.byType(FilesRow)))
    [?row.lead, row.label, ?row.detail].join(' '),
];

/// Each row of Files' tree, in its order, as its name and the lines of the
/// folders over it it draws, the outermost first ([linesDrawnIn]): `units
/// runs closes`.
List<String> filesLines(WidgetTester tester) {
  final rows = find.byType(FilesRow);
  return [
    for (final row in rows.evaluate())
      [
        (row.widget as FilesRow).label,
        ...linesDrawnIn(tester, itself(row)),
      ].join(' '),
  ];
}

/// The worktree's picker's chip, and the items its menu lists, each its
/// name and its branch.
Finder get worktreeChip => descendant(
  of: find.byType(WorktreePicker),
  matching: find.byType(HeaderChip),
);
List<String> menuItems(WidgetTester tester) => [
  for (final item in tester.widgetList<MenuItem>(find.byType(MenuItem)))
    [item.label, ?item.detail].join(' '),
];

/// Types [words] into Files' Find, and waits out its pause and what it
/// moves.
Future<void> findInFiles(WidgetTester tester, String words) async {
  await tester.enterText(
    descendant(of: find.byType(FindField), matching: find.byType(EditableText)),
    words,
  );
  await tester.pump(filesFindPause);
  await letPageSettle(tester);
}

/// Clicks each of [rows] of Files' tree in turn, the folders on a file's
/// way, then the file, and waits out what each moves: a folder's rows come
/// from the server, and those of a folder it holds alone after them, then
/// open in under it.
Future<void> openInTree(WidgetTester tester, List<String> rows) async {
  for (final row in rows) {
    await tester.tap(find.widgetWithText(FilesRow, row));
    await letPageSettle(tester);
    await letPageSettle(tester);
  }
}

/// The definition's peek under its line in Files' code, and its lines,
/// each its number and its text, the definition's own marked `@`.
List<String> filesDefinitionLines(WidgetTester tester) => [
  for (final line in tester.widgetList<ReviewPeekLine>(
    inFilesCode(find.byType(ReviewPeekLine)),
  ))
    '${line.defined ? '@' : ''}${line.number} ${line.text.trim()}',
];

/// Opens the file at [path] in kestrel's Files, as its row in the tree does,
/// and waits out what that moves.
Future<void> openFileInFiles(WidgetTester tester, String path) async {
  containerOf(tester)
      .read(filesPlaceProvider(FilesOf(Projects.kestrel.id)).notifier)
      .openFile(path);
  await letPageSettle(tester);
}

/// Opens [path] in kestrel's Files at its [line], as a found line or a
/// thread's lines take it there, and lets it settle.
Future<void> openFileInFilesAt(
  WidgetTester tester,
  String path,
  int line,
) async {
  containerOf(tester)
      .read(filesPlaceProvider(FilesOf(Projects.kestrel.id)).notifier)
      .openFile(path, line: line);
  await letPageSettle(tester);
}

/// Clicks [mode] in the switch of Files' Markdown file, and lets it settle.
Future<void> chooseMode(WidgetTester tester, String mode) async {
  await tester.tap(inFilesCode(find.text(mode)));
  await letPageSettle(tester);
}

/// The row of a file's thread that reads [title] in the phone's sheet.
Finder fileThreadRow(String title) => find.widgetWithText(ThreadRow, title);

/// The card of the thread on lines of Files' file, and the new note's.
Finder get noteCard => find.byType(ThreadCard);
Finder get newNoteCard => find.byType(NewFileNote);

/// The new note's box.
Finder get newNoteBox =>
    descendant(of: newNoteCard, matching: find.byType(EditableText)).last;
