import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/shell/projects_rail.dart';
import 'package:ruddr_flutter/src/shell/rail.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/system.dart';

/// The rail's header link to the view named [label].
Finder viewLink(String label) =>
    find.descendant(of: find.byType(RailViewLink), matching: find.text(label));

/// Clicks the rail's link to the view named [label], and lets the views
/// come to rest.
Future<void> showView(WidgetTester tester, String label) async {
  await tester.tap(viewLink(label));
  await settle(tester);
}

/// The project's views in the rail: Overview, or Notes.
Finder projectView(String label) => find.ancestor(
  of: find.descendant(
    of: find.byType(ProjectViews),
    matching: find.text(label),
  ),
  matching: find.byType(ProjectViewRow),
);

/// The row of the project named [name] at the rail's foot.
Finder footRow(String name) => find.ancestor(
  of: find.descendant(of: find.byType(ProjectList), matching: find.text(name)),
  matching: find.byType(ProjectRow),
);

/// The names of the projects at the rail's foot, top to bottom.
List<String> footNames(WidgetTester tester) => [
  for (final row in tester.widgetList<ProjectRow>(find.byType(ProjectRow)))
    row.project.name,
];

/// The names of the chats the rail lists, top to bottom.
List<String> railChats(WidgetTester tester) => [
  for (final row in tester.widgetList<ChatRow>(
    find.descendant(of: find.byType(Rail), matching: find.byType(ChatRow)),
  ))
    row.chat.name,
];

/// The rail's row of the chat named [name].
Finder railRow(String name) => find.descendant(
  of: find.byType(Rail),
  matching: find.byWidgetPredicate(
    (widget) => widget is ChatRow && widget.chat.name == name,
  ),
);

/// How much of the rail's row of the chat named [name] shows as it opens in
/// or folds away.
double railRowShown(WidgetTester tester, String name) => tester
    .getSize(
      find
          .ancestor(
            of: railRow(name),
            matching: find.bySubtype<SizeTransition>(),
          )
          .first,
    )
    .height;

/// How opaque the project's name after the chat's name is drawn in the
/// rail's row of the chat named [name]: 0 when the row names none.
double projectNameAlpha(WidgetTester tester, String name) {
  final text = tester.widget<RichText>(
    find.descendant(of: railRow(name), matching: find.byType(RichText)).first,
  );
  var alpha = 0.0;
  text.text.visitChildren((span) {
    if (span is TextSpan && (span.text?.startsWith('· ') ?? false)) {
      alpha = span.style!.color!.a;
    }
    return true;
  });
  return alpha;
}

/// The heading of the project's view the chat area shows that reads [text].
Finder pageHeading(String text) => find.descendant(
  of: find.byType(ProjectPageView),
  matching: find.text(text),
);

/// What a screen reader says of the row of the project named [name] at the
/// rail's foot, beyond its name: null when nothing.
String? footValue(WidgetTester tester, String name) {
  final value = tester
      .getSemantics(
        find.descendant(
          of: find.byType(ProjectList),
          matching: find.text(name),
        ),
      )
      .value;
  return value.isEmpty ? null : value;
}

/// What shows of the projects' list at the rail's foot, which scrolls.
Finder get footList => find
    .ancestor(of: find.byType(ProjectList), matching: find.byType(Scrollable))
    .first;

/// Sizes the window as a phone turned sideways, its keyboard up, leaving
/// the rail room for its views and two rows.
void setSidewaysWithKeyboard(WidgetTester tester) {
  setWindowSize(tester, const Size(900, 450));
  tester.view.viewInsets = const FakeViewPadding(bottom: 200);
}

/// How much of the row of the project named [name] at the rail's foot shows
/// as it opens in or folds away.
double footRowShown(WidgetTester tester, String name) => tester
    .getSize(
      find
          .ancestor(
            of: footRow(name),
            matching: find.bySubtype<SizeTransition>(),
          )
          .first,
    )
    .height;

void main() {
  group('Given the chats of five projects, Search open,', () {
    testWidgets('when you click Projects, '
        "then the chat area shows Larch's Overview.", (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await showView(tester, 'Projects');

      expect(find.byType(ProjectOverview), findsOneWidget);
      expect(pageHeading('Larch'), findsOneWidget);
    });

    testWidgets('when you click Projects, '
        "then the rail lists Larch's chats alone, by activity.", (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await showView(tester, 'Projects');

      expect(railChats(tester), ['Search', 'Home']);
    });

    testWidgets('when you click Projects, '
        "then Search's row reads its name alone, without its project's.", (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await showView(tester, 'Projects');

      expect(
        find.descendant(of: find.byType(Rail), matching: find.text('Search')),
        findsOneWidget,
      );
      expect(find.text('Search · Larch'), findsNothing);
    });

    testWidgets('when you click Projects, '
        "then no chat's row is selected while the Overview shows.", (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await showView(tester, 'Projects');

      expect(find.byType(RowSelection), findsNothing);
    });

    testWidgets('when you click Projects, '
        'then Overview is the view selected.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await showView(tester, 'Projects');

      expect(
        tester.getSemantics(
          find.descendant(
            of: find.byType(ProjectViews),
            matching: find.text('Overview'),
          ),
        ),
        isSemantics(label: 'Overview', isSelected: true),
      );
    });

    testWidgets('when you click Projects, '
        "then Overview's row is drawn on the selection's ground.", (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await showView(tester, 'Projects');

      final palette = Palette.of(tester.element(find.byType(ProjectViews)));
      final ground = find.descendant(
        of: find.byType(ProjectViews),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is DecoratedBox &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).color == palette.hoverRaised,
        ),
      );
      expect(tester.getRect(ground), tester.getRect(projectView('Overview')));
    });

    testWidgets('when you click Projects, '
        'then the list at the rail\'s foot is folded to Larch.', (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await showView(tester, 'Projects');

      expect(footNames(tester), ['Larch']);
    });

    testWidgets('when you click Projects and then Chats, '
        'then Search shows again, its row selected.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );
      await showChat(tester, ChatState.search.id);

      await showView(tester, 'Projects');
      await showView(tester, 'Chats');

      expect(
        find.descendant(
          of: find.byType(ChatArea),
          matching: find.text('Search'),
        ),
        findsOneWidget,
      );
      expect(
        tester.getRect(find.byType(RowSelection)),
        tester.getRect(
          find.ancestor(
            of: find.text('Search · Larch'),
            matching: find.byType(ChatRow),
          ),
        ),
      );
    });

    testWidgets('when you click Larch in its header, '
        "then Projects opens on Larch's Overview.", (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await tester.tap(
        find.descendant(
          of: find.byType(ProjectLink),
          matching: find.text('Larch'),
        ),
      );
      await settle(tester);

      expect(pageHeading('Larch'), findsOneWidget);
      expect(railChats(tester), ['Search', 'Home']);
    });
  });

  testWidgets('Given no chat open, '
      'when you click Projects, '
      'then the first project, Larch, opens on its Overview.', (tester) async {
    setDesktopDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    await showView(tester, 'Projects');

    expect(pageHeading('Larch'), findsOneWidget);
  });

  testWidgets(
    'Given field_notebook opened in Projects, then Chats shown with no chat open, '
    'when you click Projects, '
    'then field_notebook opens again.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showProject(tester, Projects.fieldNotebook.id);
      await showView(tester, 'Chats');

      await showView(tester, 'Projects');

      expect(pageHeading('field_notebook'), findsOneWidget);
    },
  );

  testWidgets(
    'Given field_notebook opened in Projects, then Chats shown, and Search opened, '
    'when you click Projects, '
    "then Larch opens, Search's project.",
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showProject(tester, Projects.fieldNotebook.id);
      await showView(tester, 'Chats');
      await showChat(tester, ChatState.search.id);

      await showView(tester, 'Projects');

      expect(pageHeading('Larch'), findsOneWidget);
    },
  );

  group("Given Projects open on field_notebook's Overview,", () {
    testWidgets('when you open Observações from the rail, '
        'then Observações shows, its row selected.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );
      await showProject(tester, Projects.fieldNotebook.id);

      await tester.tap(
        find.descendant(
          of: find.byType(Rail),
          matching: find.text('Observações'),
        ),
      );
      await settle(tester);

      expect(find.byType(ProjectPageView), findsNothing);
      expect(
        tester.getRect(find.byType(RowSelection)),
        tester.getRect(
          find.ancestor(
            of: find.descendant(
              of: find.byType(Rail),
              matching: find.text('Observações'),
            ),
            matching: find.byType(ChatRow),
          ),
        ),
      );
    });

    testWidgets('when you tap +, '
        'then a new chat opens in field_notebook, among its chats.', (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showProject(tester, Projects.fieldNotebook.id);

      await tester.tap(
        find.descendant(
          of: find.byType(Rail),
          matching: findGlyph(Glyphs.plus),
        ),
      );
      await settle(tester);

      expect(find.widgetWithText(HeaderChip, 'field_notebook'), findsOneWidget);
      expect(railChats(tester).first, 'New chat');
    });

    testWidgets('when you click its New chat, '
        'then a new chat opens in field_notebook.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showProject(tester, Projects.fieldNotebook.id);

      await tester.tap(
        find.descendant(
          of: find.byType(ProjectPageView),
          matching: find.text('New chat'),
        ),
      );
      await settle(tester);

      expect(find.widgetWithText(HeaderChip, 'field_notebook'), findsOneWidget);
    });

    testWidgets('when you click Notes, '
        "then the chat area shows field_notebook's Notes.", (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showProject(tester, Projects.fieldNotebook.id);

      await tester.tap(projectView('Notes'));
      await settle(tester);

      expect(find.byType(ProjectNotes), findsOneWidget);
      expect(pageHeading('Notes'), findsOneWidget);
    });

    testWidgets('when you click Notes, '
        'then midway Notes rises from below as it fades in.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showProject(tester, Projects.fieldNotebook.id);

      await tester.tap(projectView('Notes'));
      await tester.pump();
      await tester.pump(midMotion);
      final midway = (
        top: tester.getTopLeft(find.byType(ProjectNotes)).dy,
        opacity: opacityOf(tester, find.byType(ProjectNotes)),
      );
      await settle(tester);

      expect(
        midway.top,
        greaterThan(tester.getTopLeft(find.byType(ProjectNotes)).dy),
      );
      expect(midway.opacity, inExclusiveRange(0, 1));
    });

    testWidgets('when you click Notes, '
        'then Notes is the view selected.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showProject(tester, Projects.fieldNotebook.id);

      await tester.tap(projectView('Notes'));
      await settle(tester);

      expect(
        tester.getSemantics(
          find.descendant(
            of: find.byType(ProjectViews),
            matching: find.text('Notes'),
          ),
        ),
        isSemantics(label: 'Notes', isSelected: true),
      );
    });
  });

  testWidgets("Given Projects open on field_notebook's Notes, "
      'when you click Overview, '
      'then midway the Overview comes down from above as it fades in.', (
    tester,
  ) async {
    setDesktopDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    await showProject(
      tester,
      Projects.fieldNotebook.id,
      page: ProjectPage.notes,
    );

    await tester.tap(projectView('Overview'));
    await tester.pump();
    await tester.pump(midMotion);
    final midway = (
      top: tester.getTopLeft(find.byType(ProjectOverview)).dy,
      opacity: opacityOf(tester, find.byType(ProjectOverview)),
    );
    await settle(tester);

    expect(
      midway.top,
      lessThan(tester.getTopLeft(find.byType(ProjectOverview)).dy),
    );
    expect(midway.opacity, inExclusiveRange(0, 1));
  });

  testWidgets('Given herdr with three notes, '
      'when it opens in Projects, '
      'then its Notes counts 3.', (tester) async {
    setDesktopDrawingSize(tester);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.atRest,
        projects: ProjectState.projects,
      ),
    );

    await showProject(tester, Projects.herdr.id);

    expect(
      tester.getSemantics(
        find.descendant(
          of: find.byType(ProjectViews),
          matching: find.text('Notes'),
        ),
      ),
      isSemantics(label: 'Notes', value: '3'),
    );
  });

  testWidgets(
    "Given pebble_sync's Retry fix asking an Allow?, and no chat open, "
    'when you click Projects, '
    "then Larch's row at the foot counts the one folded project that needs you.",
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

      await showView(tester, 'Projects');

      expect(footValue(tester, 'Larch'), '1 folded project needs you');
    },
  );

  group(
    "Given Projects open on herdr's Notes, on a phone turned sideways with its keyboard up,",
    () {
      testWidgets('when you click herdr at the foot, '
          'then the five projects stay in the rail.', (tester) async {
        setSidewaysWithKeyboard(tester);
        await pumpApp(
          tester,
          backend: FakeBackend(
            chats: ChatState.atRest,
            projects: ProjectState.projects,
          ),
        );
        await showProject(tester, Projects.herdr.id, page: ProjectPage.notes);

        await tester.tap(footRow('herdr'));
        await settle(tester);

        expect(tester.takeException(), isNull);
        expect(
          tester.getRect(footList).bottom,
          lessThanOrEqualTo(tester.getRect(find.byType(Rail)).bottom),
        );
      });

      testWidgets('when you click herdr at the foot and scroll the projects, '
          'then pebble_sync, the last, shows.', (tester) async {
        setSidewaysWithKeyboard(tester);
        await pumpApp(
          tester,
          backend: FakeBackend(
            chats: ChatState.atRest,
            projects: ProjectState.projects,
          ),
        );
        await showProject(tester, Projects.herdr.id, page: ProjectPage.notes);

        await tester.tap(footRow('herdr'));
        await settle(tester);
        await tester.drag(footList, const Offset(0, -200));
        await settle(tester);

        final shown = tester.getRect(footList);
        final last = tester.getRect(footRow('pebble_sync'));
        expect(last.top, greaterThanOrEqualTo(shown.top));
        expect(last.bottom, lessThanOrEqualTo(shown.bottom));
      });
    },
  );

  group(
    "Given Projects open on Larch, pebble_sync's Retry fix asking an Allow?,",
    () {
      testWidgets('when you click Larch at the foot, '
          'then every project shows, in the order they were made.', (
        tester,
      ) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
        await showView(tester, 'Projects');

        await tester.tap(footRow('Larch'));
        await settle(tester);

        expect(footNames(tester), [
          'Larch',
          'field_notebook',
          'herdr',
          'Basalt upkeep',
          'pebble_sync',
        ]);
      });

      testWidgets('when you click Larch at the foot, '
          "then pebble_sync's row carries its need, and Larch counts none.", (
        tester,
      ) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
        await showView(tester, 'Projects');

        await tester.tap(footRow('Larch'));
        await settle(tester);

        expect(
          (footValue(tester, 'pebble_sync'), footValue(tester, 'Larch')),
          ('Needs you', null),
        );
      });

      testWidgets('when you click Larch at the foot, '
          'then midway the other projects are opening in at their places.', (
        tester,
      ) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
        await showView(tester, 'Projects');

        await tester.tap(footRow('Larch'));
        await tester.pump();
        await tester.pump(midMotion);
        final opening = footRowShown(tester, 'herdr');
        await settle(tester);

        expect(opening, inExclusiveRange(0, footRowShown(tester, 'herdr')));
      });

      testWidgets('when you click Larch at the foot twice, '
          'then the list folds to Larch again.', (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
        await showView(tester, 'Projects');

        await tester.tap(footRow('Larch'));
        await settle(tester);
        await tester.tap(footRow('Larch'));
        await settle(tester);

        expect(footNames(tester), ['Larch']);
      });

      testWidgets('when you click Larch at the foot, and then pebble_sync, '
          "then pebble_sync opens on its Overview.", (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
        await showView(tester, 'Projects');

        await tester.tap(footRow('Larch'));
        await settle(tester);
        await tester.tap(footRow('pebble_sync'));
        await settle(tester);

        expect(pageHeading('pebble_sync'), findsOneWidget);
      });

      testWidgets('when Retry fix\'s Allow? goes, '
          "then Larch's row counts none.", (tester) async {
        setDesktopDrawingSize(tester);
        final backend = FakeBackend(chats: ChatState.atRest);
        await pumpApp(tester, backend: backend);
        await showView(tester, 'Projects');

        backend.chats = [
          for (final chat in ChatState.atRest)
            chat.id == ChatState.retryFix.id
                ? chat.copyWith(approvals: const [])
                : chat,
        ];
        await deliver(tester);
        await settle(tester);

        expect(footValue(tester, 'Larch'), isNull);
      });
    },
  );

  group('Given Search open in Chats,', () {
    testWidgets('when you click Projects, '
        'then the next frame the rail is moving.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await tester.tap(viewLink('Projects'));
      await tester.pump();

      expect(tester.hasRunningAnimations, isTrue);
    });

    testWidgets(
      'when you click Projects, '
      "then midway Search's row lies between its place in Chats and its place under Larch's views.",
      (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
        await showChat(tester, ChatState.search.id);
        final inChats = tester.getTopLeft(railRow('Search')).dy;

        await tester.tap(viewLink('Projects'));
        await tester.pump();
        await tester.pump(midMotion);
        final midway = tester.getTopLeft(railRow('Search')).dy;
        await settle(tester);

        final inProjects = tester.getTopLeft(railRow('Search')).dy;
        expect(inProjects, isNot(inChats));
        expect(
          midway,
          inExclusiveRange(
            math.min(inChats, inProjects),
            math.max(inChats, inProjects),
          ),
        );
      },
    );

    testWidgets('when you click Projects, '
        "then midway Search's row is the one it was before the click.", (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);
      final before = tester.state(railRow('Search'));

      await tester.tap(viewLink('Projects'));
      await tester.pump();
      await tester.pump(midMotion);

      expect(tester.state(railRow('Search')), same(before));
    });

    testWidgets('when you click Projects, '
        "then midway Retry fix's row, pebble_sync's, is folding away.", (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);
      final open = railRowShown(tester, 'Retry fix');

      await tester.tap(viewLink('Projects'));
      await tester.pump();
      await tester.pump(midMotion);

      expect(railRowShown(tester, 'Retry fix'), inExclusiveRange(0, open));
    });

    testWidgets('when you click Projects, '
        "then midway Search's row still names Larch, fading out.", (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await tester.tap(viewLink('Projects'));
      await tester.pump();
      await tester.pump(midMotion);

      final palette = Palette.of(tester.element(find.byType(Rail)));
      expect(
        projectNameAlpha(tester, 'Search'),
        inExclusiveRange(0, palette.ink3.a),
      );
    });

    testWidgets('when you click Projects, '
        "then midway Larch's views rise from below as they fade in.", (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await tester.tap(viewLink('Projects'));
      await tester.pump();
      await tester.pump(midMotion);
      final midway = (
        top: tester.getTopLeft(projectView('Overview')).dy,
        opacity: opacityOf(tester, projectView('Overview')),
      );
      await settle(tester);

      expect(
        midway.top,
        greaterThan(tester.getTopLeft(projectView('Overview')).dy),
      );
      expect(midway.opacity, inExclusiveRange(0, 1));
    });

    testWidgets('when you click Projects, '
        "then within motion.md's limit the rail is at rest.", (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await tester.tap(viewLink('Projects'));
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
    });
  });

  group("Given Search open, then Projects on Larch's Overview,", () {
    testWidgets(
      'when you click Chats, '
      "then midway Search's row lies between its place under Larch's views and its place in Chats.",
      (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
        await showChat(tester, ChatState.search.id);
        await showView(tester, 'Projects');
        final inProjects = tester.getTopLeft(railRow('Search')).dy;

        await tester.tap(viewLink('Chats'));
        await tester.pump();
        await tester.pump(midMotion);
        final midway = tester.getTopLeft(railRow('Search')).dy;
        await settle(tester);

        final inChats = tester.getTopLeft(railRow('Search')).dy;
        expect(inChats, isNot(inProjects));
        expect(
          midway,
          inExclusiveRange(
            math.min(inChats, inProjects),
            math.max(inChats, inProjects),
          ),
        );
      },
    );

    testWidgets('when you click Chats, '
        "then midway Search's row is the one it was before the click.", (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);
      await showView(tester, 'Projects');
      final before = tester.state(railRow('Search'));

      await tester.tap(viewLink('Chats'));
      await tester.pump();
      await tester.pump(midMotion);

      expect(tester.state(railRow('Search')), same(before));
    });

    testWidgets('when you click Chats, '
        "then midway Retry fix's row, pebble_sync's, is opening in.", (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);
      final open = railRowShown(tester, 'Retry fix');
      await showView(tester, 'Projects');

      await tester.tap(viewLink('Chats'));
      await tester.pump();
      await tester.pump(midMotion);

      expect(railRowShown(tester, 'Retry fix'), inExclusiveRange(0, open));
    });

    testWidgets('when you click Chats, '
        "then within motion.md's limit the rail is at rest.", (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);
      await showView(tester, 'Projects');

      await tester.tap(viewLink('Chats'));
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
    });
  });

  testWidgets(
    "Given the rail in Projects, pebble_sync's Retry fix asking an Allow?, "
    'when you click Chats, '
    'then midway Chats, its Needs you first, comes down from above as it fades in.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showView(tester, 'Projects');

      await tester.tap(viewLink('Chats'));
      await tester.pump();
      await tester.pump(midMotion);
      final midway = (
        top: tester.getTopLeft(find.text('NEEDS YOU')).dy,
        opacity: opacityOf(tester, find.text('NEEDS YOU')),
      );
      await settle(tester);

      expect(
        midway.top,
        lessThan(tester.getTopLeft(find.text('NEEDS YOU')).dy),
      );
      expect(midway.opacity, inExclusiveRange(0, 1));
    },
  );

  testWidgets(
    'Given Search open, its composer holding the keyboard, '
    'when you click Larch in its header, '
    "then the next frame Search's composer has given up the keyboard, as Larch's Overview comes over it.",
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);
      await tester.tap(composerField);
      await tester.pump();

      await tester.tap(
        find.descendant(
          of: find.byType(ProjectLink),
          matching: find.text('Larch'),
        ),
      );
      await tester.pump();

      expect(
        tester.widget<EditableText>(composerField).focusNode.hasFocus,
        isFalse,
      );
    },
  );

  testWidgets(
    'Given reduced motion and the rail in Chats, '
    'when you click Projects, '
    "then the next frame shows Larch's views and its chats alone in place, with nothing moving.",
    (tester) async {
      setDesktopDrawingSize(tester);
      setReducedMotion(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

      await tester.tap(viewLink('Projects'));
      await tester.pump();

      expect(opacityOf(tester, projectView('Overview')), 1);
      expect(railChats(tester), ['Search', 'Home']);
      expect(tester.hasRunningAnimations, isFalse);
    },
  );

  testWidgets(
    "Given Projects open on Larch's Overview in the light theme, "
    'when the system turns dark, '
    "then within motion.md's limit the selected view's icon is in the dark theme's ink.",
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showView(tester, 'Projects');

      setSystemBrightness(tester, Brightness.dark);
      await tester.pump();
      await tester.pump(motionLimit);

      expect(
        tester
            .widget<Glyph>(
              find.descendant(
                of: projectView('Overview'),
                matching: find.byType(Glyph),
              ),
            )
            .color,
        Palette.dark.ink2,
      );
    },
  );

  testWidgets(
    'Given Search open in the light theme, '
    'when the system turns dark, '
    "then within motion.md's limit its project's name in its header is in the dark theme's muted ink.",
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      setSystemBrightness(tester, Brightness.dark);
      await tester.pump();
      await tester.pump(motionLimit);

      expect(
        tester
            .widget<Text>(
              find.descendant(
                of: find.byType(ProjectLink),
                matching: find.text('Larch'),
              ),
            )
            .style!
            .color,
        Palette.dark.ink3,
      );
    },
  );
}
