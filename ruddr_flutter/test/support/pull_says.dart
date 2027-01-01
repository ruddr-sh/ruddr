import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/pull_standing.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show PageCard;
import 'package:ruddr_flutter/src/model/work.dart';
import 'package:ruddr_flutter/src/shell/card_frame.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import 'fixtures.dart' show Projects;
import 'review_named.dart' show TwinReviews;
import 'work_fixtures.dart';

/// The review of harbor's PR [number] that Design pages holds, as the server
/// tells its card in the chat and its row in Work (S1022): of [commits], up to
/// [head], changing [size], its PR standing as [pull] says; in [group] of
/// Work's, waiting on you for [waits]; opened, and last written, [at]. Every
/// name in them is made up.
@immutable
class SaidPull {
  const SaidPull({
    required this.number,
    required this.title,
    required this.head,
    required this.commits,
    required this.size,
    required this.pull,
    required this.group,
    this.waits,
    required this.at,
  });

  final int number;
  final String title;
  final String head;
  final int commits;
  final ReviewSize? size;
  final ReviewPull? pull;
  final ReviewGroup? group;
  final WorkWaits? waits;
  final DateTime at;

  PageId get page => PageId(number);

  /// It with its PR as [pull] says now, its row in [group], waiting on you for
  /// [waits].
  SaidPull as({ReviewPull? pull, ReviewGroup? group, WorkWaits? waits}) =>
      SaidPull(
        number: number,
        title: title,
        head: head,
        commits: commits,
        size: size,
        pull: pull ?? this.pull,
        group: group ?? this.group,
        waits: waits ?? this.waits,
        at: at,
      );

  ChatReview get card => ChatReview(
    source: ReviewSource.pr,
    title: title,
    branch: _branch,
    baseBranch: 'main',
    head: head,
    fileCount: size?.files ?? 0,
    commitCount: commits,
    size: size,
    group: group,
    pull: pull,
  );

  WorkRow get row => WorkRow(
    key: 'pr:$number',
    closes: const [],
    kind: WorkKind.pr,
    chat: CodeWork.designPages.id,
    page: page,
    faces: [CodeWork.designPages.id],
    folders: [WorkFolder(name: 'harbor', branch: _branch)],
    title: title,
    files: size?.files ?? 0,
    added: size?.added ?? 0,
    removed: size?.removed ?? 0,
    at: at,
    group: group ?? ReviewGroup.toReview,
    waits: waits,
    closed: switch (pull?.state) {
      PullState.merged => ReviewClose.merged,
      PullState.closed => ReviewClose.closed,
      _ => null,
    },
    pull: pull,
  );

  String get _branch => 'work-$number';

  AgentPage get _listed => TwinReviews.rowOf(
    page,
    topic: 'pr-harbor-$number',
    repository: 'harbor',
    pull: number,
    title: title,
  );

  /// The server with Design pages' reviews of [pulls], the oldest first, each
  /// its card in the chat and its row in kestrel's Work, among [others].
  static FakeBackend backend(
    List<SaidPull> pulls, {
    List<WorkRow> others = const [],
  }) {
    final backend = CodeWork.backend(
      work: [for (final pull in pulls) pull.row, ...others],
      pages: [for (final pull in pulls) pull._listed],
      threads: {
        CodeWork.designPages.id: [
          for (final pull in pulls)
            PageCard(id: 'page:${pull.number}', at: pull.at, page: pull.page),
        ],
      },
    );
    for (final pull in pulls) {
      backend
        ..tellReview(
          TwinReviews.reviewOf(
            pull.page,
            head: pull.head,
            url: 'https://github.com/harbor-dev/harbor/pull/${pull.number}',
            title: pull.title,
          ),
        )
        ..tellReviewCard(pull.page, pull.card);
    }
    return backend;
  }

  /// Tells the chat and Work what [now] says, one [backend] holds.
  static void tell(FakeBackend backend, SaidPull now) {
    backend
      ..tellReviewCard(now.page, now.card)
      ..tellWork(Projects.kestrel.id, [now.row]);
  }
}

/// The card of harbor's review [number] in the chat on screen.
Finder pullCard(int number) => find.ancestor(
  of: find.textContaining('harbor#$number', findRichText: true),
  matching: find.byType(CardFrame),
);

/// The card, in the chat on screen, of the review titled [title].
Finder cardTitled(String title) => find.ancestor(
  of: find.textContaining(title, findRichText: true),
  matching: find.byType(CardFrame),
);

/// What the card of harbor's review [number] says after Review, in its order.
String cardSays(WidgetTester tester, int number) =>
    saidOn(tester, pullCard(number));

/// What [card] says after Review, in its order.
String saidOn(WidgetTester tester, Finder card) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: card, matching: find.byType(Text)),
  ))
    text.data ?? text.textSpan!.toPlainText(),
].skip(1).join(' / ');

/// How Open review stands on the card of harbor's review [number].
ButtonLook openReviewLook(WidgetTester tester, int number) => tester
    .widget<Button>(
      find.descendant(of: pullCard(number), matching: find.byType(Button)),
    )
    .look;
