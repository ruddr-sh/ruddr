import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/live_terminal.dart';
import 'package:ruddr_flutter/src/shell/chat_menu.dart' show ArchivedFoot;
import 'package:ruddr_flutter/src/shell/chat_terminals.dart' show PrintedDot;
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show OnItsWayFace;
import 'package:ruddr_flutter/src/shell/project_terminals.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart'
    show ProjectPageView, TreeRowFrame;
import 'package:ruddr_flutter/src/shell/projects_rail.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/widgets/glyph.dart' show Glyph;

import 'app.dart';
import 'captures.dart' show setDesktopDrawingSize;
import 'fixtures.dart';
import 'motion.dart';
import 'phone.dart' show setPhoneDrawingSize;

// A project's Terminals (A258; terminal.md, *A chat's own terminals*, p8 A;
// design page 38 v10, section 8's A): field_notebook's terminals as the
// page draws them, and what the tests read of them.

/// field_notebook's terminals as section 8 draws them, the window at the
/// project state's 14:31: Observações's flutter run -d chrome and bash,
/// and Contagens's team's dart test.
abstract final class FieldNotebookTerminals {
  static DateTime _at(int hour, int minute) {
    final day = ProjectState.drawnAt;
    return DateTime(day.year, day.month, day.day, hour, minute);
  }

  /// Observações's flutter run -d chrome, running since 13:58, which printed
  /// at 14:06 while you weren't looking.
  static final flutterRun = ChatTerminal(
    address: 't-flutter',
    chat: ProjectState.observacoes.id,
    name: 'flutter run -d chrome',
    startedAt: _at(13, 58),
    printedAt: _at(14, 6),
    unseen: true,
  );

  /// Observações's bash, running since 14:02, quiet since then.
  static final bash = ChatTerminal(
    address: 't-bash',
    chat: ProjectState.observacoes.id,
    name: 'bash',
    startedAt: _at(14, 2),
    printedAt: _at(14, 2),
  );

  /// Contagens's team's dart test, from 13:55 to 14:01, when its
  /// shell ended.
  static final dartTest = ChatTerminal(
    address: 't-dart',
    chat: ProjectState.contagens.id,
    name: 'dart test',
    startedAt: _at(13, 55),
    running: false,
    endedAt: _at(14, 1),
    printedAt: _at(14, 1),
  );

  /// The project state's server, field_notebook's chats with their teams,
  /// or [chats], with [terminals] in hc, in their order.
  static FakeBackend backend(
    List<ChatTerminal> terminals, {
    List<Chat>? chats,
  }) {
    final backend = FakeBackend(
      chats: chats ?? ProjectState.chats,
      projects: ProjectState.projects,
    );
    for (final terminal in terminals) {
      backend.addChatTerminal(terminal);
    }
    return backend;
  }
}

/// Starts the app on [backend] in the page's desktop window, zoomed as a
/// window's is, at the project state's 14:31, with field_notebook open in
/// Projects on [page], and lets what it shows come. An agent at work never
/// lets the window rest, so it waits out a motion's length.
Future<void> startOnFieldNotebook(
  WidgetTester tester,
  FakeBackend backend, {
  ProjectPage page = ProjectPage.overview,
}) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(ProjectState.drawnAt),
  );
  await showProject(tester, Projects.fieldNotebook.id, page: page);
  await waitOutMotion(tester);
}

/// Starts the app on the phone on [backend], at the page's phone's size and
/// the project state's 14:31, on Home in Projects on field_notebook, its
/// views and chats.
Future<void> startPhoneOnFieldNotebook(
  WidgetTester tester,
  FakeBackend backend,
) async {
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    onPhone: true,
    clock: drawingClock(ProjectState.drawnAt),
  );
  await showProject(tester, Projects.fieldNotebook.id, page: null);
  await waitOutMotion(tester);
}

/// Pumps a frame, a motion's length, and a frame: what a tap moves ends,
/// though an agent at work keeps the window from resting.
Future<void> waitOutMotion(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// The project's views in the rail, or on the phone's Home.
Finder get projectViews => find.byType(ProjectViews);

/// The project's view named [label] among its views.
Finder projectViewNamed(String label) => find.descendant(
  of: projectViews,
  matching: find.byWidgetPredicate(
    (widget) => widget is ProjectViewRow && widget.label == label,
  ),
);

/// The icon of the project's view named [label], which its screen reader's
/// words stand round.
Finder projectViewIcon(String label) =>
    find.descendant(of: projectViewNamed(label), matching: find.byType(Glyph));

/// The names of the project's views, in their order.
List<String> viewsRead(WidgetTester tester) => [
  for (final row in tester.widgetList<ProjectViewRow>(
    find.byType(ProjectViewRow),
  ))
    row.label,
];

/// Whether the project's Terminals is dotted.
bool? terminalsViewDotted(WidgetTester tester) =>
    tester.widget<ProjectViewRow>(projectViewNamed('Terminals')).dot;

/// The project's Terminals' tree.
Finder get terminalsTree => find.byType(ProjectTerminals);

/// Each row of the Terminals' tree, in its order: a chat's its name, and a
/// terminal's each column it reads, joined by " | ".
List<String> treeRead(WidgetTester tester) => [
  for (final row in tester.widgetList<TreeRowFrame>(
    find.descendant(of: terminalsTree, matching: find.byType(TreeRowFrame)),
  ))
    [
      for (final text in tester.widgetList<Text>(
        find.descendant(of: find.byWidget(row), matching: find.byType(Text)),
      ))
        ?text.data,
    ].join(' | '),
];

/// The row of the terminal named [name] in the Terminals' tree.
Finder terminalRowOf(String name) => find.ancestor(
  of: find.descendant(of: terminalsTree, matching: find.text(name)),
  matching: find.byType(TerminalTreeRow),
);

/// The Terminals' Archived foot.
Finder get terminalsArchivedFoot =>
    find.descendant(of: terminalsTree, matching: find.byType(ArchivedFoot));

/// How many chats the Terminals' Archived foot counts, and whether it's
/// open.
({int count, bool open}) archivedFootRead(WidgetTester tester) {
  final foot = tester.widget<ArchivedFoot>(terminalsArchivedFoot);
  return (count: foot.count, open: foot.open);
}

/// Ruddr's face where the Terminals' tree will stand.
Finder get terminalsFace =>
    find.descendant(of: terminalsTree, matching: find.byType(OnItsWayFace));

/// The words [text] on Ruddr's face in the Terminals.
Finder onTerminalsFace(String text) =>
    find.descendant(of: terminalsFace, matching: find.text(text));

/// The row of the chat named [name] in the Terminals' tree.
Finder chatRowOf(String name) => find.ancestor(
  of: find.descendant(of: terminalsTree, matching: find.text(name)),
  matching: find.byType(TreeRowFrame),
);

/// Whether the row of the terminal named [name] shows its dot.
bool rowDotted(WidgetTester tester, String name) => tester
    .widget<PrintedDot>(
      find.descendant(
        of: terminalRowOf(name),
        matching: find.byType(PrintedDot),
      ),
    )
    .shown;

/// The project's Terminals' dot, in its views.
Finder get terminalsViewDot => find.descendant(
  of: projectViewNamed('Terminals'),
  matching: find.byType(PrintedDot),
);

/// The words [words] in the open project view, as its header reads them
/// after its title.
Finder viewReading(String words) => find.descendant(
  of: find.byType(ProjectPageView),
  matching: find.text(words),
);
