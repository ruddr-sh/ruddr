import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/shell/projects_rail.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;

import '../support/app.dart';
import '../support/builds.dart';
import '../support/heavy_project.dart';
import '../support/motion.dart';
import '../support/phone.dart' show setWindowSize;
import 'projects_rail_test.dart' show showView;

// A421: going between Chats and Projects costs as much on a project worked
// in for months as on a small one: its rows are built as far as they show,
// in the rail and in its Overview. What it reads of the project is A440's
// (project_numbers_test.dart).

/// A window that the smaller project fills, its rail and its Overview both.
const _window = Size(1280, 480);

/// How many widgets each frame builds, from the click [act] to half a second
/// past motion.md's limit.
Future<List<int>> _builtPerFrame(
  WidgetTester tester,
  Future<void> Function() act,
) async {
  const step = Duration(milliseconds: 16);
  final frames = <int>[];
  await act();
  for (
    var passed = Duration.zero;
    passed <= motionLimit + const Duration(milliseconds: 500);
    passed += step
  ) {
    frames.add(await buildsOf<Widget>(() => tester.pump(step)));
  }
  return frames;
}

/// Opens atlas, of [chats], [decisions] and [pages], in a [_window], on its
/// first chat.
Future<FakeBackend> _openAtlas(
  WidgetTester tester, {
  required int chats,
  required int decisions,
  required int pages,
}) async {
  setWindowSize(tester, _window);
  final backend = HeavyProject.backend(
    chats: chats,
    decisions: decisions,
    open: 5,
    pages: pages,
  );
  await pumpApp(tester, backend: backend);
  await showChat(tester, HeavyProject.idsOf(1).single);
  return backend;
}

/// The rows of [T] that stand further past their list's view than a list
/// builds ahead of a scroll.
int _pastSight<T extends Widget>(WidgetTester tester) =>
    find.byType(T, skipOffstage: false).evaluate().where((row) {
      final view = tester.getRect(
        find.byElementPredicate((each) => each == Scrollable.of(row).context),
      );
      final at = tester.getRect(
        find.byElementPredicate((each) => each == row, skipOffstage: false),
      );
      const ahead = RenderAbstractViewport.defaultCacheExtent;
      return at.top > view.bottom + ahead || at.bottom < view.top - ahead;
    }).length;

void main() {
  testWidgets(
    'Given atlas with twenty chats, ten decisions and five pages, and with forty chats, three hundred decisions and a hundred and ten pages, each in a window its rows fill, '
    'when you click Projects for the first time in each, '
    'then each frame, until half a second past the glide, builds as many widgets in one as in the other.',
    (tester) async {
      await _openAtlas(tester, chats: 20, decisions: 10, pages: 5);
      final small = await _builtPerFrame(
        tester,
        () => tester.tap(find.text('Projects')),
      );
      await tester.pumpWidget(const SizedBox());
      await _openAtlas(tester, chats: 40, decisions: 300, pages: 110);

      final heavy = await _builtPerFrame(
        tester,
        () => tester.tap(find.text('Projects')),
      );

      expect(heavy, small);
    },
  );

  testWidgets(
    'Given atlas with twenty chats, ten decisions and five pages, and with forty chats, three hundred decisions and a hundred and ten pages, each in a window its rows fill, Projects shown once in each, '
    'when you click Chats in each, '
    'then each frame, until half a second past the glide, builds as many widgets in one as in the other.',
    (tester) async {
      await _openAtlas(tester, chats: 20, decisions: 10, pages: 5);
      await showView(tester, 'Projects');
      final small = await _builtPerFrame(
        tester,
        () => tester.tap(find.text('Chats')),
      );
      await tester.pumpWidget(const SizedBox());
      await _openAtlas(tester, chats: 40, decisions: 300, pages: 110);
      await showView(tester, 'Projects');

      final heavy = await _builtPerFrame(
        tester,
        () => tester.tap(find.text('Chats')),
      );

      expect(heavy, small);
    },
  );

  testWidgets(
    'Given atlas with forty chats, three hundred decisions and a hundred and ten pages, in a window its rows fill, '
    'when you click Projects, '
    "then its Overview and the rail hold no chat's row out of sight.",
    (tester) async {
      await _openAtlas(tester, chats: 40, decisions: 300, pages: 110);

      await showView(tester, 'Projects');

      expect(find.byType(TreeRow), findsWidgets);
      expect(find.byType(ChatRow), findsWidgets);
      expect(
        (
          overview: _pastSight<TreeRow>(tester),
          rail: _pastSight<ChatRow>(tester),
        ),
        (overview: 0, rail: 0),
      );
    },
  );

  testWidgets(
    'Given atlas with twenty chats and five pages that wait on you, Projects shown and left for Chats, '
    'when a sixth page comes to wait on you and you click Projects, '
    "then its Pages' count says 6 from the first frame.",
    (tester) async {
      final backend = await _openAtlas(
        tester,
        chats: 20,
        decisions: 10,
        pages: 5,
      );
      await showView(tester, 'Projects');
      await showView(tester, 'Chats');

      final sixth = HeavyProject.pages(6, chats: HeavyProject.idsOf(20)).last;
      backend
        ..agentPages = [...backend.agentPages, sixth]
        ..tellPage(
          sixth.id,
          HeavyProject.pageViews([sixth], notes: 4)[sixth.id]!,
        );
      await settle(tester);
      await tester.tap(find.text('Projects'));
      await tester.pump();

      expect(
        tester
            .widgetList<ProjectViewRow>(find.byType(ProjectViewRow))
            .singleWhere((row) => row.label == ProjectPage.pages.label)
            .count,
        6,
      );
    },
  );
}
