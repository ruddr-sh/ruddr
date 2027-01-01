import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/project_routines.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart' show ProjectTree;
import 'package:ruddr_flutter/src/shell/routines.dart';
import 'package:ruddr_flutter/src/shell/side_panel.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/toggle_switch.dart';
import 'package:ruddr_flutter/src/widgets/whole_pixels.dart' show PixelLine;

import 'app.dart';
import 'captures.dart' show desktopDrawing;
import 'motion.dart';
import 'pages.dart' show doorTo;
import 'phone.dart' show setPhoneDrawingSize;

// A chat's routines (A477; routines.md, *In its chat*): their door, their
// list, one opened and their lines, as the tests find them.

/// Starts the app on [backend] in a desktop window the page's size, zoomed
/// as a window's is, with [chat] open, and lets its routines come; at [at],
/// or as the page's rows were drawn.
Future<void> startOnRoutines(
  WidgetTester tester,
  FakeBackend backend, {
  required ChatId chat,
  DateTime? at,
  List<String> args = const [],
}) async {
  tester.view
    ..physicalSize = desktopDrawing
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(at),
    overrides: args.isEmpty ? const [] : startedWith(args),
  );
  if (args.isEmpty) await showChat(tester, chat);
  await deliver(tester);
}

/// Starts the app on the phone on [backend], at the page's phone's size,
/// with [chat] open, and lets its routines come; at [at], or as the page's
/// rows were drawn.
Future<void> startPhoneOnRoutines(
  WidgetTester tester,
  FakeBackend backend, {
  required ChatId chat,
  DateTime? at,
}) async {
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    onPhone: true,
    clock: drawingClock(at),
  );
  await showChat(tester, chat);
  await deliver(tester);
  await settle(tester);
}

/// The chat's door to its routines, in its head or the phone's doors row.
Finder get routinesDoor => doorTo(PanelKind.routines);

/// The chat's routines, in the side panel or the phone's sheet.
Finder get routinesList => find.byType(RoutineList);

/// The routine opened, in the side panel or the phone's sheet.
Finder get routineOpened => find.byType(RoutineOpened);

/// The phone's sheet of the chat's routines.
Finder get routinesSheet => find.byType(RoutinesSheet);

/// Clicks the chat's clock, and waits out the panel or the sheet opening.
Future<void> openRoutines(WidgetTester tester) async {
  await tester.tap(routinesDoor);
  await letRoutines(tester);
}

/// Clicks [finder], and waits out what it moves.
Future<void> clickRoutines(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await letRoutines(tester);
}

/// Lets what the backend just told reach the routines, and what it moves
/// end.
Future<void> letRoutines(WidgetTester tester) async {
  await deliver(tester);
  await settle(tester);
}

/// What the texts in [finder] read, in their order.
List<String> textsIn(WidgetTester tester, Finder finder) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: finder, matching: find.byType(Text)),
  ))
    ?(text.data ?? text.textSpan?.toPlainText()),
];

/// The routine named [name] in the list.
Finder routineNamed(String name) =>
    find.descendant(of: routinesList, matching: find.text(name));

/// The switch of the routine named [name], in the list or opened.
Finder switchOf(String name) => find.byWidgetPredicate(
  (widget) => widget is ToggleSwitch && widget.label == '$name, active',
);

/// Whether the switch of the routine named [name] is on.
bool isOn(WidgetTester tester, String name) =>
    tester.widget<ToggleSwitch>(switchOf(name)).on;

/// What the side panel's head names.
Finder headNamed(String name) =>
    find.descendant(of: find.byType(SidePanelView), matching: find.text(name));

/// The side panel's button labelled [label]: Expand, Collapse, or Close the
/// panel.
Finder panelButton(String label) => find.descendant(
  of: find.byType(SidePanelView),
  matching: find.byWidgetPredicate(
    (widget) => widget is IconButtonGhost && widget.label == label,
  ),
);

/// ‹ over a routine opened, back to the list.
Finder get backToRoutines => find.byWidgetPredicate(
  (widget) => widget is IconButtonGhost && widget.label == 'Back to Routines',
);

/// [name] at the foot of the routine opened: Delete or Edit.
Finder routineButton(String name) =>
    find.descendant(of: routineOpened, matching: find.text(name));

/// The routines' lines in the open chat's thread.
Finder get routineLines => find.descendant(
  of: find.byType(ThreadView),
  matching: find.byType(RoutineLineView),
);

/// What the routines' lines in the open chat's thread read, from the top
/// down: the thread lays out its last line first.
List<String> routineLinesDown(WidgetTester tester) {
  final lines = [
    for (final line in routineLines.evaluate())
      find.byElementPredicate((element) => element == line),
  ]..sort((a, b) => tester.getTopLeft(a).dy.compareTo(tester.getTopLeft(b).dy));
  return [for (final line in lines) ...textsIn(tester, line)];
}

/// The routines' line in the open chat's thread that reads [says].
Finder routineLine(String says) => find.descendant(
  of: routineLines,
  matching: find.text(says, findRichText: true),
);

/// The open chat's box: its words, and where the cursor stands in them.
TextEditingValue boxValue(WidgetTester tester) => tester
    .widget<EditableText>(
      find.descendant(
        of: find.byType(Composer),
        matching: find.byType(EditableText),
      ),
    )
    .controller
    .value;

/// Starts the app on [backend] in a desktop window the page's size, on the
/// Overview of [project], and lets its routines come; at [at], or as the
/// page's rows were drawn.
Future<void> startOnOverview(
  WidgetTester tester,
  FakeBackend backend, {
  required ProjectId project,
  DateTime? at,
}) async {
  tester.view
    ..physicalSize = desktopDrawing
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(at),
  );
  await showProject(tester, project);
  await letRoutines(tester);
}

/// Starts the app on the phone on [backend], at the page's phone's size, on
/// the Overview of [project], and lets its routines come; at [at], or as
/// the page's rows were drawn.
Future<void> startPhoneOnOverview(
  WidgetTester tester,
  FakeBackend backend, {
  required ProjectId project,
  DateTime? at,
}) async {
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    onPhone: true,
    clock: drawingClock(at),
  );
  await showProject(tester, project);
  await letRoutines(tester);
}

/// The names of the routines in the Overview, top to bottom.
List<String> overviewRoutineNames(WidgetTester tester) => [
  for (final row in tester.widgetList<RoutineTreeRow>(
    find.byType(RoutineTreeRow),
  ))
    row.routine.name,
];

/// The Overview's row of the routine named [name].
Finder overviewRoutine(String name) => find.byWidgetPredicate(
  (widget) => widget is RoutineTreeRow && widget.routine.name == name,
);

/// "2 more" under the Overview's first routines.
Finder get moreRoutines => find.byType(MoreRoutinesRow);

/// How many of the Overview's lines stand over [row].
int linesOver(WidgetTester tester, Finder row) {
  final top = tester.getRect(row).top;
  final lines = find.descendant(
    of: find.byType(ProjectTree),
    matching: find.byType(PixelLine),
  );
  return [
    for (var i = 0; i < lines.evaluate().length; i++)
      if (tester.getRect(lines.at(i)).bottom <= top) i,
  ].length;
}
