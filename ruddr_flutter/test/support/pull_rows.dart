import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/work.dart';

import 'review_named.dart' show TwinReviews;
import 'work_fixtures.dart';

/// Two PRs of harbor that Design pages holds, each waiting on you, as its agent
/// answered your note (L758). Every name in them is made up.
abstract final class TwoPulls {
  static const tides = 'fix: Keep the `tide` tables after a restart';
  static const berths = 'docs: Say which berths are free';

  /// harbor's PR [number], titled [title], from [branch], its agent's answer
  /// written [minutes] after 15:00, and its review's page.
  static (WorkRow, AgentPage) pull(
    int number, {
    required String title,
    required String branch,
    required int minutes,
  }) => (
    WorkRow(
      key: 'pr:$number',
      closes: const [],
      kind: WorkKind.pr,
      chat: CodeWork.designPages.id,
      page: PageId(number),
      faces: [CodeWork.designPages.id],
      folders: [WorkFolder(name: 'harbor', branch: branch)],
      title: title,
      files: 3,
      added: 41,
      removed: 6,
      at: DateTime(2026, 11, 19, 15, minutes),
      group: ReviewGroup.waitingOnYou,
      waits: WorkWaits.answer,
    ),
    TwinReviews.rowOf(
      PageId(number),
      topic: 'pr-harbor-$number',
      repository: 'harbor',
      pull: number,
      title: title,
    ),
  );

  /// kestrel's work with both PRs, the first titled [first], the second
  /// [second], and [others] beside them.
  static FakeBackend backend({
    String first = tides,
    String second = berths,
    List<WorkRow> others = const [],
  }) {
    final (firstRow, firstPage) = pull(
      481,
      title: first,
      branch: 'fix/tide-restart',
      minutes: 38,
    );
    final (secondRow, secondPage) = pull(
      493,
      title: second,
      branch: 'docs/free-berths',
      minutes: 20,
    );
    return CodeWork.backend(
      work: [firstRow, secondRow, ...others],
      pages: [firstPage, secondPage],
    );
  }
}
