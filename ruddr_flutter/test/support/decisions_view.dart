import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/shell/project_decisions.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';

import 'app.dart';
import 'captures.dart';
import 'decisions_view_fixtures.dart';
import 'motion.dart';

// A project's Decisions view, as its tests open it, find its rows and look
// in it.

/// Starts the app as a desktop drawing on [backend], telling the time by
/// [clock], the view state's unless given, and opens [project]'s Decisions
/// view in the rail's Projects.
Future<void> showDecisionsView(
  WidgetTester tester,
  FakeBackend backend,
  ProjectId project, {
  Clock? clock,
}) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    clock: clock ?? drawingClock(DecisionsView.drawnAt),
  );
  await readDecisions(tester);
  await showProject(tester, project, page: ProjectPage.decisions);
}

/// What [finder] finds in the Decisions view's list, under its header.
Finder inView(Finder finder) =>
    find.descendant(of: find.byType(ProjectDecisions), matching: finder);

/// Where you type what Find looks for, in the view's header.
Finder get findField => find.descendant(
  of: find.byType(DecisionsFind),
  matching: find.byType(EditableText),
);

/// What [finder] finds in Find, in the view's header.
Finder inFind(Finder finder) =>
    find.descendant(of: find.byType(DecisionsFind), matching: finder);

/// Types [text] in Find, as you would, lets what it finds come back, and
/// waits out what it moves.
Future<void> typeInFind(WidgetTester tester, String text) async {
  await tester.enterText(findField, text);
  await deliver(tester);
  await settle(tester);
}

/// The words Find marks in what [finder] finds, in reading order.
List<String> marksIn(WidgetTester tester, Finder finder) {
  final marks = <String>[];
  for (final text in tester.widgetList<RichText>(
    find.descendant(of: finder, matching: find.byType(RichText)),
  )) {
    text.text.visitChildren((span) {
      if (span case TextSpan(
        :final text?,
        :final style?,
      ) when style.backgroundColor != null) {
        marks.add(text);
      }
      return true;
    });
  }
  return marks;
}

/// Clicks what reads [words] in the view's list, as a row's question, a
/// tab or a topic, and waits out what it moves.
Future<void> clickInView(WidgetTester tester, String words) async {
  await tester.tap(inView(find.text(words)));
  await tester.pump();
  await settle(tester);
}

/// The view's row of the decision that reads [label], its code and its
/// question, as `P1. Does the review screen edit code?`, or of a topic in
/// Settled, as `Review page`.
Finder rowOf(String label) => inView(find.bySemanticsLabel(label)).first;

/// Clicks the view's row that reads [label], as [rowOf] finds it, and
/// waits out what it moves.
Future<void> clickRow(WidgetTester tester, String label) async {
  await tester.tap(rowOf(label));
  await tester.pump();
  await settle(tester);
}

/// Clicks the topic's chip that reads [label] in the view, and waits out
/// what it moves.
Future<void> clickChip(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(of: topicChips, matching: find.text(label)));
  await tester.pump();
  await settle(tester);
}

/// What [finder] finds in the view's row [label].
Finder inRow(String label, Finder finder) =>
    find.descendant(of: rowOf(label), matching: finder);

/// The words of the view's topics' chips, in reading order: each name, and
/// the count after it.
Finder get topicChips => inView(find.bySemanticsLabel('Topics'));

/// The questions of the view's rows that show, top to bottom, among
/// [questions].
List<String> rowsShown(WidgetTester tester, List<String> questions) {
  final shown = [
    for (final question in questions)
      if (inView(find.text(question)).evaluate().isNotEmpty) question,
  ];
  double top(String question) =>
      tester.getTopLeft(inView(find.text(question)).first).dy;
  return shown..sort((a, b) => top(a).compareTo(top(b)));
}
