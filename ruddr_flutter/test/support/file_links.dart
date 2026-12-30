import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/model/files.dart' show FilesFile;
import 'package:ruddr_flutter/src/model/thread.dart' show ThreadItem;
import 'package:ruddr_flutter/src/shell/decision_view.dart'
    show BackButtonGhost;
import 'package:ruddr_flutter/src/shell/files_view.dart' show FilesPageView;
import 'package:ruddr_flutter/src/shell/page_web.dart' show PageFileLink;

import 'files_fixtures.dart';
import 'pages.dart';
import 'work_fixtures.dart';

// Links between kestrel's Markdown files in Files (A731), its docs made up. The
// page itself is the stand-in's: its script's half is in
// page_links_script_test.dart, its view's in page_moves_test.dart.

/// docs/guide.md, which links docs/concepts/models.md's heading Sizes, a page
/// kestrel doesn't have, docs/ropes.md, and its own heading Steps, on line 7.
const guide = 'docs/guide.md';
final guideDoc = CodeFiles.markdown(
  guide,
  '# Guide\n'
  '\n'
  'Read [the models](./concepts/models.md#sizes) and [the plan](./plan.md).\n'
  '\n'
  'Then [the ropes](./ropes.md) and [the steps](#steps).\n'
  '\n'
  '## Steps\n',
);
const toSizes = './concepts/models.md#sizes';
const toPlan = './plan.md';
const toRopes = './ropes.md';
const toSteps = '#steps';

/// docs/concepts/models.md, its heading Sizes on line 5, which links the guide.
const models = 'docs/concepts/models.md';
final modelsDoc = CodeFiles.markdown(
  models,
  '# Models\n'
  '\n'
  'Each has a size. See [the guide](../guide.md).\n'
  '\n'
  '## Sizes\n'
  '\n'
  'Small, and large.\n',
);
const toGuide = '../guide.md';

/// docs/ropes.md, which links none.
const ropes = 'docs/ropes.md';
final ropesDoc = CodeFiles.markdown(ropes, '# Ropes\n');

/// kestrel's Files holding the three docs and [files], the server knowing where
/// each of their links leads but the plan's, which leads nowhere; and each
/// chat's [threads].
FakeBackend linkedDocs({
  List<FilesFile> files = const [],
  Map<ChatId, List<ThreadItem>> threads = const {},
}) =>
    CodeWork.backend(
        threads: threads,
        worktrees: CodeFiles.worktrees,
        files: [...CodeFiles.files, guideDoc, modelsDoc, ropesDoc, ...files],
      )
      ..filesLinksGiven.addAll({
        (guide, toSizes): (path: models, heading: 'sizes'),
        (guide, toRopes): (path: ropes, heading: null),
        (models, toGuide): (path: guide, heading: null),
      });

/// Clicks the link to [address] on the page [web] shows, and waits out what that
/// moves.
Future<void> clickFileLink(
  WidgetTester tester,
  FakePageWeb web,
  String address,
) async {
  web.shown.tell(PageFileLink(address));
  await letPageSettle(tester);
  await letPageSettle(tester);
}

/// Reads the page [web] shows on to [y] down it.
Future<void> readPageTo(WidgetTester tester, FakePageWeb web, double y) async {
  web.shown
    ..y = y
    ..tellPlaces();
  await letPageSettle(tester);
}

/// The name of the Markdown file on screen, read as its page.
String? docOnScreen(WidgetTester tester) => tester
    .widgetList<FilesPageView>(find.byType(FilesPageView).hitTestable())
    .singleOrNull
    ?.name;

/// The ‹ that goes back to [file], and where each ‹ on screen says it goes.
Finder backTo(String file) => find.byWidgetPredicate(
  (widget) => widget is BackButtonGhost && widget.label == 'Back to $file',
);
List<String> backsOnScreen(WidgetTester tester) => [
  for (final back in tester.widgetList<BackButtonGhost>(
    find.byType(BackButtonGhost).hitTestable(),
  ))
    back.label,
];
