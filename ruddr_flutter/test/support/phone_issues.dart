import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/issues.dart' show IssueTab;
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/shell/composer.dart' show SendButton;
import 'package:ruddr_flutter/src/shell/issue_glance.dart';
import 'package:ruddr_flutter/src/shell/issue_phone.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show PageSheet, PagePhoneBar;
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/shell/read_selection.dart'
    show noteWordsOnPhoneLabel;

import 'issue_threads.dart';
import 'issues.dart';
import 'keys.dart' show findTip;
import 'phone.dart' show phoneDrawing;
import 'project_terminals.dart' show waitOutMotion;
import 'pull_requests.dart' show inIssue, startOnHarborPhone;
import 'selection.dart';

// A project's issues on the phone (A473; github.md, *Issues on the phone*;
// design page 120): harbor's, as HarborIssues has them, its list and an
// issue on its own screen.

/// The phone's screen between its bars, as page 120's captures are.
const phoneScreen = Size(412, 861);

/// Starts the app on [backend] on a phone, [size] large, on harbor's
/// Issues, or on its [page]; on its views in Projects for null; or, with
/// [onPhone] false, in a desktop's window of that size.
Future<void> startOnIssuesPhone(
  WidgetTester tester,
  FakeBackend backend, {
  ProjectPage? page = ProjectPage.issues,
  Size size = phoneDrawing,
  bool onPhone = true,
  List<Override> overrides = const [],
}) => startOnHarborPhone(
  tester,
  backend,
  page: page,
  size: size,
  onPhone: onPhone,
  overrides: overrides,
);

/// Starts on [backend] on a phone, [size] large, and taps #6150 in
/// Community, which opens it on its own screen.
Future<void> openLocalDatabaseOnPhone(
  WidgetTester tester,
  FakeBackend backend, {
  Size size = phoneDrawing,
  List<Override> overrides = const [],
}) async {
  await startOnIssuesPhone(tester, backend, size: size, overrides: overrides);
  await showIssueTab(tester, IssueTab.community);
  await tapIssueRow(tester, number);
}

/// Taps issue [number]'s row on the phone, brought into sight where it's
/// further down, and waits for its screen.
Future<void> tapIssueRow(WidgetTester tester, int number) async {
  await tester.scrollUntilVisible(
    issueRow(number),
    100,
    scrollable: find
        .descendant(of: issuesList, matching: find.byType(Scrollable))
        .first,
  );
  await tester.tap(issueRow(number));
  await waitOutMotion(tester);
}

/// Presses issue [number]'s row on the phone until its menu's sheet stands.
Future<void> pressIssueLong(WidgetTester tester, int number) async {
  await tester.longPress(issueRow(number));
  await waitOutMotion(tester);
}

/// Goes back, as Android's Back does, whose word reaches the screen a
/// moment after it's told.
Future<void> goBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pump();
  await waitOutMotion(tester);
}

/// The issue's foot, its box at rest, its box's sheet's box, and the
/// pages' sheet its threads come up in.
Finder get issueFoot => find.byType(IssueFoot);
Finder get boxAtRest => find.descendant(
  of: issueFoot,
  matching: find.bySemanticsLabel(RegExp('^Write a ')),
);
Finder get boxSheet => find.byType(IssueBox);
Finder get threadsSheet => inIssue(find.byType(PageSheet));

/// The button of the issue's app bar that says [label].
Finder inIssueBar(String label) =>
    find.descendant(of: find.byType(PagePhoneBar), matching: findTip(label));

/// Taps the box at rest, which opens it in its sheet.
Future<void> openBox(WidgetTester tester) async {
  await tester.tap(boxAtRest);
  await waitOutMotion(tester);
}

/// Taps [words] in the box's sheet.
Future<void> tapInBox(WidgetTester tester, String words) async {
  await tester.tap(find.descendant(of: boxSheet, matching: find.text(words)));
  await waitOutMotion(tester);
}

/// Holds [words] in quayside's comment, which selects them, and taps Note
/// in the toolbar, whose sheet comes up for the note.
Future<void> noteOnPhone(WidgetTester tester, String words) async {
  await holdWords(tester, words);
  await tester.tap(inMenu(noteWordsOnPhoneLabel));
  await waitOutMotion(tester);
}

/// Holds [words] in quayside's comment, from the middle of their first
/// letter to the middle of their last.
Future<void> holdWords(WidgetTester tester, String words) async {
  final lines = wordsLinesIn(tester, commentText, words);
  await longPressAcross(
    tester,
    from: lines.first.centerLeft + const Offset(2, 0),
    to: lines.last.centerRight - const Offset(2, 0),
  );
  await waitOutMotion(tester);
}

/// The words of what the pages' sheet writes in.
Finder get sheetWords =>
    find.descendant(of: threadsSheet, matching: find.byType(EditableText));

/// Writes [words] in the pages' sheet, and taps its send.
Future<void> sendInSheet(WidgetTester tester, String words) async {
  await tester.enterText(sheetWords, words);
  await tester.pump();
  await tester.tap(
    find.descendant(of: threadsSheet, matching: find.byType(SendButton)),
  );
  await waitOutMotion(tester);
}

/// #6150 as [HarborIssues.localDatabaseGlance] has it, with [count] more
/// comments by mbaker after quayside's, an hour apart, the n-th reading
/// "Berth n fails the same way here."
IssueGlance longLocalDatabase(int count) {
  final base = HarborIssues.localDatabaseGlance;
  return IssueGlance(
    number: base.number,
    title: base.title,
    url: base.url,
    labels: base.labels,
    post: base.post,
    comments: [
      ...base.comments,
      for (var at = 1; at <= count; at++)
        IssueComment(
          id: 62000 + at,
          login: 'mbaker',
          at: base.comments.last.at.add(Duration(hours: at)),
          body: 'Berth $at fails the same way here.',
        ),
    ],
    login: base.login,
  );
}

/// The words [within] draws, whatever way they're laid out: what each text
/// says between its ·s, a text within another apart from it, in the order
/// of the alphabet.
List<String> wordsOf(WidgetTester tester, Finder within) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: within, matching: find.byType(Text)),
  ))
    for (final words
        in (text.data ?? text.textSpan!.toPlainText(includePlaceholders: false))
            .split('·'))
      if (words.trim().isNotEmpty) words.trim(),
]..sort();
