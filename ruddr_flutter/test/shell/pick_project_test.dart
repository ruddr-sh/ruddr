import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';

import '../support/app.dart';
import '../support/chat_filter.dart';
import '../support/fixtures.dart';
import '../support/keys.dart' show pressKey;
import '../support/motion.dart';
import '../support/pull_requests.dart';
import '../support/rail_find.dart';
import '../support/semantics.dart';
import 'projects_rail_test.dart'
    show footNames, footRow, footRowShown, footValue, projectView, showView;

// Another project picked in the list at the rail's foot opens on the page
// you're on, and the list folds to it (L713; shell.md, *The project list
// folds*).

/// atlas with its repository on GitHub, as harbor has its own.
final _atlasOnGitHub = Project(
  id: MadeUp.atlas.id,
  name: MadeUp.atlas.name,
  folder: MadeUp.atlas.folder,
  palette: MadeUp.atlas.palette,
  gitHub: 'atlas-dev/atlas',
);

/// harbor and atlas on GitHub, each with open PRs, and tide in no repository
/// there.
FakeBackend _twoOnGitHub() => FakeBackend(
  chats: MadeUp.chats,
  projects: [_atlasOnGitHub, MadeUp.harborOnGitHub, MadeUp.tide],
  pullRequests: {
    MadeUp.harbor.id: HarborPulls.all,
    MadeUp.atlas.id: HarborPulls.all,
  },
);

/// Opens the list at the rail's foot by a click on [open], the one open, and
/// clicks [other] in it.
Future<void> pickFrom(
  WidgetTester tester, {
  required String open,
  required String other,
}) async {
  await tester.tap(footRow(open));
  await settle(tester);
  await tester.tap(footRow(other));
  await settle(tester);
}

/// The project's view the chat area shows, by its project and its page; none
/// while it shows a chat.
(ProjectId, ProjectPage)? viewShown(WidgetTester tester) => switch (tester
    .widgetList<ProjectPageView>(find.byType(ProjectPageView))
    .singleOrNull) {
  final view? => (view.project.id, view.page),
  null => null,
};

void main() {
  readsSemantics();

  group("Given harbor and atlas on GitHub, harbor's PRs open,", () {
    late FakeBackend backend;

    setUp(() => backend = _twoOnGitHub());

    testWidgets('when atlas is picked in the list at the foot, '
        "then atlas's PRs show.", (tester) async {
      await startOnHarbor(tester, backend);

      await pickFrom(tester, open: 'harbor', other: 'atlas');

      expect(viewShown(tester), (MadeUp.atlas.id, ProjectPage.pullRequests));
    });

    testWidgets('when atlas is picked in the list at the foot, '
        'then no frame on the way shows an Overview.', (tester) async {
      await startOnHarbor(tester, backend);
      await tester.tap(footRow('harbor'));
      await settle(tester);

      await tester.tap(footRow('atlas'));
      final overviews = await eachFrame(
        tester,
        const Duration(seconds: 1),
        () =>
            find.byType(ProjectOverview, skipOffstage: false).evaluate().length,
      );

      expect(overviews.toSet(), {0});
    });

    testWidgets('when atlas is picked in the list at the foot, '
        'then the list folds to atlas.', (tester) async {
      await startOnHarbor(tester, backend);

      await pickFrom(tester, open: 'harbor', other: 'atlas');

      expect(footNames(tester), ['atlas']);
    });

    testWidgets(
      'when tide, in no repository on GitHub, is picked in the list at the foot, '
      "then tide's Overview shows.",
      (tester) async {
        await startOnHarbor(tester, backend);

        await pickFrom(tester, open: 'harbor', other: 'tide');

        expect(viewShown(tester), (MadeUp.tide.id, ProjectPage.overview));
      },
    );

    testWidgets(
      'when Community is chosen, atlas picked and harbor picked again, '
      "then harbor's PRs stand on Community, as you left them.",
      (tester) async {
        await startOnHarbor(tester, backend);

        await showLane(tester, PullRequestLane.community);
        await settle(tester);
        await pickFrom(tester, open: 'harbor', other: 'atlas');
        await pickFrom(tester, open: 'atlas', other: 'harbor');

        expect(laneRead(tester).first, '#5330');
      },
    );

    testWidgets(
      'when its lane is scrolled down, atlas picked and harbor picked again, '
      'then its rows stand where you left them.',
      (tester) async {
        await startOnHarbor(tester, backend);

        await turnWheel(tester, tester.getCenter(prsLane), 300);
        await settle(tester);
        final left = tester.getTopLeft(prRow(4882)).dy;
        await pickFrom(tester, open: 'harbor', other: 'atlas');
        await pickFrom(tester, open: 'atlas', other: 'harbor');

        expect(tester.getTopLeft(prRow(4882)).dy, moreOrLessEquals(left));
      },
    );
  });

  testWidgets("Given harbor and atlas on GitHub, harbor's Issues open, "
      'when atlas is picked in the list at the foot, '
      "then atlas's Issues show.", (tester) async {
    await startOnHarbor(tester, _twoOnGitHub(), page: ProjectPage.issues);

    await pickFrom(tester, open: 'harbor', other: 'atlas');

    expect(viewShown(tester), (MadeUp.atlas.id, ProjectPage.issues));
  });

  group(
    "Given five projects, pebble_sync's Retry fix asking an Allow?, Larch's Overview open,",
    () {
      late FakeBackend backend;

      setUp(() => backend = shellChats());

      testWidgets('when Decisions is opened and kestrel picked at the foot, '
          "then kestrel's Decisions show.", (tester) async {
        await showDesktopKept(tester, backend, KeptRailChoices());
        await showView(tester, 'Projects');

        await tester.tap(projectView('Decisions'));
        await settle(tester);
        await pickFrom(tester, open: 'Larch', other: 'kestrel');

        expect(viewShown(tester), (Projects.kestrel.id, ProjectPage.decisions));
      });

      testWidgets('when Pages is opened and kestrel picked at the foot, '
          "then kestrel's Pages show.", (tester) async {
        await showDesktopKept(tester, backend, KeptRailChoices());
        await showView(tester, 'Projects');

        await tester.tap(projectView('Pages'));
        await settle(tester);
        await pickFrom(tester, open: 'Larch', other: 'kestrel');

        expect(viewShown(tester), (Projects.kestrel.id, ProjectPage.pages));
      });

      testWidgets('when Notes is opened and kestrel picked at the foot, '
          "then kestrel's Notes show.", (tester) async {
        await showDesktopKept(tester, backend, KeptRailChoices());
        await showView(tester, 'Projects');

        await tester.tap(projectView('Notes'));
        await settle(tester);
        await pickFrom(tester, open: 'Larch', other: 'kestrel');

        expect(viewShown(tester), (Projects.kestrel.id, ProjectPage.notes));
      });

      testWidgets('when Code is opened and field_notebook picked at the foot, '
          "then field_notebook's Code shows.", (tester) async {
        await showDesktopKept(tester, backend, KeptRailChoices());
        await showView(tester, 'Projects');

        await tester.tap(projectView('Code'));
        await settle(tester);
        await pickFrom(tester, open: 'Larch', other: 'field_notebook');

        expect(viewShown(tester), (
          Projects.fieldNotebook.id,
          ProjectPage.code,
        ));
      });

      testWidgets('when Terminals is opened and kestrel picked at the foot, '
          "then kestrel's Terminals show.", (tester) async {
        await showDesktopKept(tester, backend, KeptRailChoices());
        await showView(tester, 'Projects');

        await tester.tap(projectView('Terminals'));
        await settle(tester);
        await pickFrom(tester, open: 'Larch', other: 'kestrel');

        expect(viewShown(tester), (Projects.kestrel.id, ProjectPage.terminals));
      });

      testWidgets('when Notes is opened, then Search, and kestrel picked, '
          "then kestrel's Overview shows, a chat having been open.", (
        tester,
      ) async {
        await showDesktopKept(tester, backend, KeptRailChoices());
        await showView(tester, 'Projects');

        await tester.tap(projectView('Notes'));
        await settle(tester);
        await showChat(tester, ChatState.search.id);
        await settle(tester);
        await pickFrom(tester, open: 'Larch', other: 'kestrel');

        expect(viewShown(tester), (Projects.kestrel.id, ProjectPage.overview));
      });

      testWidgets(
        "when Notes is opened, 'kest' typed in the rail's Find and Enter pressed, "
        "then kestrel's Notes show.",
        (tester) async {
          await showDesktopKept(tester, backend, KeptRailChoices());
          await showView(tester, 'Projects');

          await tester.tap(projectView('Notes'));
          await settle(tester);
          await clickRailGlass(tester);
          await typeInRailFind(tester, 'kest');
          await pressKey(tester, LogicalKeyboardKey.enter);
          await settle(tester);

          expect(viewShown(tester), (Projects.kestrel.id, ProjectPage.notes));
        },
      );

      testWidgets('when kestrel is picked at the foot, '
          "then the list folds to it, its row counting pebble_sync's need.", (
        tester,
      ) async {
        await showDesktopKept(tester, backend, KeptRailChoices());
        await showView(tester, 'Projects');

        await pickFrom(tester, open: 'Larch', other: 'kestrel');

        expect(
          (
            names: footNames(tester).join(', '),
            said: footValue(tester, 'kestrel'),
          ),
          (names: 'kestrel', said: '1 folded project needs you'),
        );
      });

      testWidgets('when kestrel is picked at the foot and Ruddr starts again, '
          'then the list is still folded.', (tester) async {
        final kept = KeptRailChoices();
        await showDesktopKept(tester, backend, kept);
        await showView(tester, 'Projects');

        await pickFrom(tester, open: 'Larch', other: 'kestrel');
        await tester.pumpWidget(const SizedBox.shrink());
        await showDesktopKept(tester, shellChats(), kept);
        await showView(tester, 'Projects');

        expect(footNames(tester), hasLength(1));
      });

      testWidgets('when kestrel is picked at the foot, '
          'then midway the projects that leave are folding away.', (
        tester,
      ) async {
        await showDesktopKept(tester, backend, KeptRailChoices());
        await showView(tester, 'Projects');
        await tester.tap(footRow('Larch'));
        await settle(tester);
        final whole = footRowShown(tester, 'pebble_sync');

        await tester.tap(footRow('kestrel'));
        await tester.pump();
        await tester.pump(midMotion);

        expect(footRowShown(tester, 'pebble_sync'), inExclusiveRange(0, whole));
      });
    },
  );
}
