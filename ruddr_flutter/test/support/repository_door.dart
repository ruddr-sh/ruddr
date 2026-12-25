import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart' show PhoneBarTitle;
import 'package:ruddr_flutter/src/shell/repository_door.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart' show Glyph;
import 'package:ruddr_flutter/src/widgets/popover.dart'
    show MenuItem, SheetGrab;

import 'fixtures.dart';
import 'motion.dart' show opacityOf;
import 'project_terminals.dart' show waitOutMotion;

// The repository a project reads, named in its PRs' head as a door to your
// fork and its source (S673, A471; design page 115), in made-up names:
// harbor-dev/harbor, the source, and harbor-owner/harbor, your fork.

/// harbor as a project whose folder holds your fork [fork] and its
/// [source] among its remotes, gh reading [ghDefault] there, the project
/// reading [reads] of the two (S673), and named [name] when given.
Project harborForked({
  required String source,
  required String fork,
  required String ghDefault,
  required String reads,
  String? name,
}) => Project(
  id: MadeUp.harbor.id,
  name: name ?? MadeUp.harbor.name,
  folder: MadeUp.harbor.folder,
  palette: MadeUp.harbor.palette,
  gitHub: reads,
  gitHubFork: GitHubFork(source: source, fork: fork, ghDefault: ghDefault),
);

/// The made-up projects' chats at rest, [harbor] among the projects, its
/// open pull requests [rows], those of the repository it doesn't read
/// [others], and an empty Collaborators list.
FakeBackend forkedBackend(
  Project harbor, {
  required List<PullRequest> rows,
  required Map<String, List<PullRequest>> others,
}) => FakeBackend(
  chats: MadeUp.chats,
  projects: [MadeUp.atlas, harbor, MadeUp.tide],
  pullRequests: {harbor.id: rows},
  repositoryPulls: others,
);

/// Tells the projects with [harbor] as it is now, its pull requests' watch
/// told nothing: the two are told apart, in either order (S673).
void tellHarbor(FakeBackend backend, Project harbor) =>
    backend.projects = [MadeUp.atlas, harbor, MadeUp.tide];

/// Whether the door's ⌄ stands whole inside [head], and how many a click
/// or a tap on it reaches.
({bool inside, int reached}) doorEndIn(WidgetTester tester, Finder head) {
  final chevron = find.descendant(
    of: repositoryDoor,
    matching: find.byType(Glyph),
  );
  final within = tester.getRect(head);
  final its = tester.getRect(chevron);
  return (
    inside: its.left >= within.left && its.right <= within.right,
    reached: chevron.hitTestable().evaluate().length,
  );
}

/// The door to the project's two repositories in its head.
Finder get repositoryDoor => find.byType(RepositoryDoor);

/// The door's menu, while it's open.
Finder get repositoryMenu => find.byType(RepositoryMenu);

/// What the phone's app bar says under its title [title], as one line:
/// "harbor · harbor-dev/harbor".
String underPhoneTitle(WidgetTester tester, String title) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(
      of: find.byType(PhoneBarTitle),
      matching: find.byType(Text),
    ),
  ))
    if (text.data case final words? when words != title) words,
].join();

/// How many sheets stand over the phone's screen, each by its grab.
int sheetsShown() => find.byType(SheetGrab).evaluate().length;

/// Opens the door's menu with a click, its motion waited out.
Future<void> openRepositories(WidgetTester tester) async {
  await tester.tap(repositoryDoor);
  await waitOutMotion(tester);
}

/// The door's menu's row for [repository].
Finder repositoryRow(String repository) => find.descendant(
  of: repositoryMenu,
  matching: find.byWidgetPredicate(
    (widget) => widget is MenuItem && widget.label == repository,
  ),
);

/// The door's menu's rows, in their order, each as its name, what it is,
/// whether it's checked, and the words of its count of open pull requests,
/// "75 open", or none while it shows none.
List<({String repository, String? what, bool checked, String? open})>
repositoriesRead(WidgetTester tester) => [
  for (final element
      in repositoryMenu.evaluate().isEmpty
          ? const <Element>[]
          : find
                .descendant(of: repositoryMenu, matching: find.byType(MenuItem))
                .evaluate())
    (
      repository: (element.widget as MenuItem).label,
      what: (element.widget as MenuItem).detail,
      checked: (element.widget as MenuItem).chosen,
      open: _openOf(tester, element),
    ),
];

/// The words of the count in [row], where it shows at all.
String? _openOf(WidgetTester tester, Element row) {
  final count = find.descendant(
    of: find.byElementPredicate((each) => each == row),
    matching: find.byWidgetPredicate(
      (widget) => widget is Text && (widget.data?.endsWith(' open') ?? false),
    ),
  );
  if (count.evaluate().isEmpty) return null;
  return opacityOf(tester, count) == 0 ? null : tester.widget<Text>(count).data;
}
