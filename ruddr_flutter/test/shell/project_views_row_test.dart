import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/count_pill.dart';

import '../support/app.dart' show mouseIn;
import '../support/captures.dart' show paintWindow;
import '../support/fixtures.dart';
import '../support/keys.dart' show shownTip;
import '../support/motion.dart';
import '../support/project_terminals.dart'
    show projectViewNamed, projectViews, waitOutMotion;
import '../support/project_views.dart';
import 'projects_rail_test.dart' show footRow;

// A project's views in the rail are icons side by side over its chats
// (github-issues/p2 A; navigation.md, *Doors, menus and keys*; L737).

/// Where the selection's ground stands among the views.
Rect groundRect(WidgetTester tester) {
  final palette = Palette.of(tester.element(projectViews));
  return tester.getRect(
    find.descendant(
      of: projectViews,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).color == palette.hoverRaised,
      ),
    ),
  );
}

void main() {
  testWidgets('Given harbor, on GitHub, and the rail as wide as drawn, '
      'when Projects opens on it, '
      'then its eight views stand in one row, each as wide as the others.', (
    tester,
  ) async {
    await startOnViews(
      tester,
      harborWaiting(decisions: 0),
      project: MadeUp.harbor.id,
    );

    expect(viewsInRows(tester), [
      [
        'Overview',
        'Decisions',
        'Pages',
        'Notes',
        'Issues',
        'PRs',
        'Code',
        'Terminals',
      ],
    ]);
    final widths = [
      for (final view in ProjectPage.values) viewRect(tester, view.label).width,
    ];
    expect(widths, everyElement(moreOrLessEquals(widths.first)));
  });

  testWidgets(
    'Given harbor, on GitHub, and the rail as narrow as a drag leaves it, '
    'when Projects opens on it, '
    'then its views stand four a row, the first four on top.',
    (tester) async {
      await startOnViews(
        tester,
        harborWaiting(decisions: 0),
        project: MadeUp.harbor.id,
        widths: narrowRail,
      );

      expect(viewsInRows(tester), [
        ['Overview', 'Decisions', 'Pages', 'Notes'],
        ['Issues', 'PRs', 'Code', 'Terminals'],
      ]);
    },
  );

  testWidgets(
    'Given atlas, in no repository on GitHub, and the rail as wide as drawn, '
    'when Projects opens on it, '
    'then its six views stand in one row.',
    (tester) async {
      await startOnViews(
        tester,
        harborWaiting(decisions: 0),
        project: MadeUp.atlas.id,
      );

      expect(viewsInRows(tester), [
        ['Overview', 'Decisions', 'Pages', 'Notes', 'Code', 'Terminals'],
      ]);
    },
  );

  testWidgets(
    'Given atlas, in no repository on GitHub, and the rail as narrow as a drag leaves it, '
    'when Projects opens on it, '
    'then its views stand three a row, the first three on top.',
    (tester) async {
      await startOnViews(
        tester,
        harborWaiting(decisions: 0),
        project: MadeUp.atlas.id,
        widths: narrowRail,
      );

      expect(viewsInRows(tester), [
        ['Overview', 'Decisions', 'Pages'],
        ['Notes', 'Code', 'Terminals'],
      ]);
    },
  );

  testWidgets("Given Projects open on harbor's Overview, "
      'when Code is clicked among its views, '
      'then midway the ground is on its way across from Overview to Code.', (
    tester,
  ) async {
    await startOnViews(
      tester,
      harborWaiting(decisions: 0),
      project: MadeUp.harbor.id,
    );

    await tester.tap(projectViewNamed('Code'));
    await tester.pump();
    await tester.pump(midMotion);
    final midway = groundRect(tester);
    await waitOutMotion(tester);

    expect(
      midway.left,
      inExclusiveRange(
        viewRect(tester, 'Overview').left,
        viewRect(tester, 'Code').left,
      ),
    );
    expect(groundRect(tester), rectMoreOrLessEquals(viewRect(tester, 'Code')));
  });

  testWidgets("Given Projects open on harbor's Overview, "
      'when atlas opens, which has no Issues and no PRs, '
      'then midway the views it has stand in one row still.', (tester) async {
    await startOnViews(
      tester,
      harborWaiting(decisions: 0),
      project: MadeUp.harbor.id,
    );
    final top = viewRect(tester, 'Overview').top;

    await tester.tap(footRow('harbor'));
    await waitOutMotion(tester);
    await tester.tap(footRow('atlas'));
    await tester.pump();
    await tester.pump(midMotion);

    expect([
      for (final view in ['Overview', 'Notes', 'Code', 'Terminals'])
        viewRect(tester, view).top,
    ], everyElement(moreOrLessEquals(top)));
  });

  testWidgets("Given Projects open on harbor's Overview, "
      'when the mouse rests on the icon after Issues, '
      'then its tip names PRs.', (tester) async {
    await startOnViews(
      tester,
      harborWaiting(decisions: 0),
      project: MadeUp.harbor.id,
    );
    final mouse = await mouseIn(tester);

    await mouse.moveTo(tester.getCenter(projectViewNamed('PRs')));
    await waitOutMotion(tester);

    expect(
      find.descendant(of: shownTip, matching: find.text('PRs')),
      findsOneWidget,
    );
  });

  testWidgets(
    "Given Projects open on harbor's Overview, two of its decisions waiting on you, "
    'when the mouse rests on Pages, beside Decisions, '
    "then Decisions' count stands whole over Pages' ground.",
    (tester) async {
      await startOnViews(
        tester,
        harborWaiting(decisions: 2),
        project: MadeUp.harbor.id,
      );
      final count = tester.getRect(
        find.descendant(
          of: projectViewNamed('Decisions'),
          matching: find.byType(CountPill),
        ),
      );
      // Across the badge's middle, where its round ends leave nothing bare.
      final across = Rect.fromCenter(
        center: count.center,
        width: count.width - 2,
        height: 2,
      );
      final stood = (await paintWindow(tester)).within(across);
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(projectViewNamed('Pages')));
      await waitOutMotion(tester);

      expect((await paintWindow(tester)).within(across), stood);
    },
  );

  testWidgets(
    "Given Projects open on harbor's Overview, two of its decisions waiting on you, "
    'when its views show, '
    "then Decisions' count stands whole, its top over the row's.",
    (tester) async {
      await startOnViews(
        tester,
        harborWaiting(decisions: 2),
        project: MadeUp.harbor.id,
      );

      final count = tester.getRect(
        find.descendant(
          of: projectViewNamed('Decisions'),
          matching: find.byType(CountPill),
        ),
      );
      final row = viewRect(tester, 'Decisions');
      // Between its ring and the row's top, where a cut row leaves the rail's
      // own ground.
      final over = Offset(
        count.center.dx,
        row.top - (row.top - count.top) * .25,
      );
      expect(count.top, lessThan(row.top));
      expect(
        (await paintWindow(tester)).at(over),
        Palette.of(tester.element(projectViews)).accent,
      );
    },
  );
}
