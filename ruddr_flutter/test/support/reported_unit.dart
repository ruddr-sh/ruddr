import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/files.dart';
import 'package:ruddr_flutter/src/model/named_file.dart';
import 'package:ruddr_flutter/src/model/state.dart';

import 'files_fixtures.dart';
import 'state_page_fixtures.dart';

/// Sync v2's A21, How long a sync takes, whose result is a report (S794),
/// and that report as Files reads it, in the folder the server keeps the
/// team's in.
abstract final class ReportedUnit {
  static const title = 'How long a sync takes';

  /// Where the server keeps Sync v2's units' reports, and this one there.
  static const folder = '/home/you/.local/share/ruddr/units/5/reports';
  static const file = 'A21.r1.md';

  /// Sync v2's own folder, and its team's reports as Files lists them.
  static final own = FilesWorktree(
    path: StatePage.syncV2.folder!,
    name: 'pebble_sync',
    branch: 'main',
    main: true,
  );
  static final reports = FilesWorktree(
    path: folder,
    name: 'reports',
    branch: 'Sync v2',
    kind: FilesWorktreeKind.ruddr,
    within: own.path,
    answers: StatePage.syncV2.id,
  );

  /// A21, reported at 16:50.
  static final reported = StatePage.unit(
    'A21',
    title,
    status: UnitStatus.landed,
    reports: true,
    place: 1,
    item: item.id,
    steps: [
      ...inReview.steps,
      StatePage.step(UnitStepKind.passed, 16, 50, 'reviewer'),
      StatePage.step(UnitStepKind.landed, 16, 50, 'ruddr'),
    ],
  );

  /// A21 in review, its report handed in at 16:10.
  static final inReview = StatePage.unit(
    'A21',
    title,
    status: UnitStatus.review,
    reports: true,
    place: 1,
    item: item.id,
    steps: [
      StatePage.step(UnitStepKind.added, 15, 0, 'coordinator'),
      StatePage.step(UnitStepKind.started, 15, 20, 'implementer'),
      StatePage.step(UnitStepKind.done, 16, 10, 'implementer'),
    ],
  );

  /// Its item, done, as the server writes it.
  static final item = StateBlock(
    id: 'sync-time',
    title: title,
    lines: [
      StatePage.unitLine(
        2,
        16,
        50,
        'A21 · reported · [its report]($folder/$file)',
        unit: 'A21',
      ),
      StatePage.unitLine(
        1,
        16,
        10,
        'A21 · in review, round 1 · reviewer',
        unit: 'A21',
      ),
    ],
    changedAt: StatePage.at(16, 50),
    droppedAt: StatePage.at(16, 50),
  );

  /// Sync v2 with [unit] alone in its state, its report in its team's
  /// folder of them, [worktrees] those its project lists.
  static FakeBackend backend(
    StateUnit unit, {
    List<FilesWorktree>? worktrees,
  }) =>
      StatePage.backend(
          state: StatePage.today.copyWith(
            units: [unit],
            blocks: [StatePage.headline, item],
          ),
          worktrees: worktrees ?? [own, reports],
          files: [
            CodeFiles.markdown(
              file,
              '# How long a sync takes\n\n2.1 s.\n',
              worktree: folder,
            ),
          ],
        )
        ..filesNamedIn[StatePage.syncV2.id] = {
          '$folder/$file': NamedFile([
            (
              project: StatePage.syncV2.projectId!,
              worktree: folder,
              path: file,
            ),
          ]),
        };
}
