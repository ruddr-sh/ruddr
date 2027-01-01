import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/live_terminal.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewGroup;
import 'package:ruddr_flutter/src/model/work.dart';
import 'package:ruddr_flutter/src/shell/projects_rail.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/shell/side_widths.dart' show SideWidths;

import 'app.dart';
import 'fixtures.dart';
import 'phone.dart';
import 'project_terminals.dart' show projectViewNamed, waitOutMotion;
import 'pull_requests.dart' show HarborPulls;
import 'system.dart' show setSystemBrightness;

/// A rail as narrow as a drag leaves it.
const narrowRail = SideWidths(rail: SideWidths.railLeast);

/// harbor on GitHub, [decisions] of its Docs pass waiting on you, and with
/// [work], a piece of its work, and with [printed], a terminal that printed
/// while hidden.
FakeBackend harborWaiting({
  required int decisions,
  bool work = false,
  bool printed = false,
}) {
  final backend = HarborPulls.backend(const [])
    ..decisions = [
      for (var at = 1; at <= decisions; at++)
        Decision(
          id: DecisionId(700 + at),
          project: MadeUp.harbor.id,
          topic: 'guide',
          code: 'p$at',
          chat: MadeUp.docsPass.id,
          state: DecisionState.waiting,
          kind: DecisionKind.one,
          latestVersion: 1,
          openedAt: DateTime(2026, 11, 6, 14, at),
        ),
    ];
  if (work) {
    backend.tellWork(MadeUp.harbor.id, [
      WorkRow(
        key: 'chat:${MadeUp.docsPass.id.value}',
        closes: const [],
        kind: WorkKind.chat,
        chat: MadeUp.docsPass.id,
        faces: [MadeUp.docsPass.id],
        folders: const [WorkFolder(name: 'harbor', branch: 'guide')],
        files: 2,
        added: 14,
        removed: 3,
        at: DateTime(2026, 11, 6, 14, 20),
        group: ReviewGroup.waitingOnYou,
        waits: WorkWaits.ask,
      ),
    ]);
  }
  if (printed) {
    backend.addChatTerminal(
      ChatTerminal(
        address: 't-guide',
        chat: MadeUp.docsPass.id,
        name: 'npm run docs',
        startedAt: DateTime(2026, 11, 6, 14, 2),
        printedAt: DateTime(2026, 11, 6, 14, 12),
        unseen: true,
      ),
    );
  }
  return backend;
}

/// Starts the app on [backend] in a desktop's window, its rail as [widths]
/// has it, in [theme], in Projects on [project], its [page] in the chat area.
Future<void> startOnViews(
  WidgetTester tester,
  FakeBackend backend, {
  required ProjectId project,
  ProjectPage page = ProjectPage.overview,
  SideWidths widths = const SideWidths(),
  Brightness theme = Brightness.light,
}) async {
  setSystemBrightness(tester, theme);
  setWindowSize(tester, const Size(1280, 800));
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(sideWidths: widths),
    clock: drawingClock(HarborPulls.drawnAt),
  );
  await showProject(tester, project, page: page);
  await waitOutMotion(tester);
}

/// Where the project's view named [label] stands in the window.
Rect viewRect(WidgetTester tester, String label) =>
    tester.getRect(projectViewNamed(label));

/// The project's views as they stand: the names in each row, from the top,
/// each from the left.
List<List<String>> viewsInRows(WidgetTester tester) {
  final views = [
    for (final view in tester.widgetList<ProjectViewRow>(
      find.byType(ProjectViewRow),
    ))
      (name: view.label, rect: viewRect(tester, view.label)),
  ];
  final tops = {for (final view in views) view.rect.top}.toList()..sort();
  return [
    for (final top in tops)
      [
        for (final view in [
          for (final view in views)
            if (view.rect.top == top) view,
        ]..sort((a, b) => a.rect.left.compareTo(b.rect.left)))
          view.name,
      ],
  ];
}
