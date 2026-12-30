import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/model/files.dart' show FilesFile;
import 'package:ruddr_flutter/src/model/thread.dart' show ThreadItem;
import 'package:ruddr_flutter/src/shell/decision_view.dart'
    show BackButtonGhost;
import 'package:ruddr_flutter/src/shell/files_view.dart' show FilesPageView;

import 'files_fixtures.dart';
import 'pages.dart' show letPageSettle;
import 'read_page.dart';
import 'work_fixtures.dart';

// Links between kestrel's Markdown files in Files (A731), its docs made up.

/// docs/guide.md, which links docs/concepts/models.md's heading Sizes, a page
/// kestrel doesn't have, docs/ropes.md, and its own heading Steps, on line 7, over
/// forty steps, more than a window shows.
const guide = 'docs/guide.md';
final guideDoc = CodeFiles.markdown(
  guide,
  '# Guide\n'
  '\n'
  'Read [the models](./concepts/models.md#sizes) and [the plan](./plan.md).\n'
  '\n'
  'Then [the ropes](./ropes.md) and [the steps](#steps).\n'
  '\n'
  '## Steps\n'
  '\n'
  '${_forty('Step')}',
);
const toSizes = './concepts/models.md#sizes';
const toPlan = './plan.md';
const toRopes = './ropes.md';
const toSteps = '#steps';

/// Forty paragraphs, each [each] and its number.
String _forty(String each) =>
    [for (var n = 1; n <= 40; n++) '$each $n.\n'].join('\n');

/// docs/concepts/models.md, its heading Sizes under forty models and over forty
/// sizes, which links the guide just over that heading.
const models = 'docs/concepts/models.md';
final modelsDoc = CodeFiles.markdown(
  models,
  '# Models\n'
  '\n'
  '${_forty('Model')}\n'
  'Each has a size. See [the guide](../guide.md).\n'
  '\n'
  '## Sizes\n'
  '\n'
  '${_forty('Size')}',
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

/// The words of each link, and its paragraph's.
const _words = {
  toSizes: (link: 'the models', of: 'Read the models and the plan.'),
  toPlan: (link: 'the plan', of: 'Read the models and the plan.'),
  toRopes: (link: 'the ropes', of: 'Then the ropes and the steps.'),
  toSteps: (link: 'the steps', of: 'Then the ropes and the steps.'),
  toGuide: (link: 'the guide', of: 'Each has a size. See the guide.'),
};

/// Clicks the link to [address] on the page on screen, or taps it with a finger
/// where [tapped], and waits out what that moves.
Future<void> clickFileLink(
  WidgetTester tester,
  String address, {
  bool tapped = false,
}) async {
  await pressFileLink(tester, address, tapped: tapped);
  await letPageSettle(tester);
  await letPageSettle(tester);
}

/// Presses it, and waits for nothing.
Future<void> pressFileLink(
  WidgetTester tester,
  String address, {
  bool tapped = false,
}) {
  final (:link, :of) = _words[address]!;
  return tester.tapAt(
    middleOfRead(tester, of, link),
    kind: tapped ? PointerDeviceKind.touch : PointerDeviceKind.mouse,
  );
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
