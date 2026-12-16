import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/work.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/needs_you.dart';

import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/page_fixtures.dart';

// What waits on a chat's row (needs-you/p2 E): its gold count, each of a
// page's questions counted (L392), and since when the newest of what needs you has waited,
// as Focus's Needs you times it (L280); and the reviews its Not blocking holds
// (A188). Its line stays its chat's own, whatever waits (the owner,
// 2026-12-01), as focus_test reads it.

/// Design pages' decision [id], [code] (P[id]), waiting on you since
/// [openedAt].
Decision designPages(int id, {required DateTime openedAt}) => Decision(
  id: DecisionId(id),
  project: Projects.kestrel.id,
  topic: 'shell',
  code: 'p$id',
  chat: DecisionsPage.designPages.id,
  state: DecisionState.waiting,
  kind: DecisionKind.one,
  latestVersion: 1,
  openedAt: openedAt,
);

/// What waits on Design pages' row, of [decisions], with [pages].
ChatWaits waitsOf(List<ListedDecision> decisions, [List<AgentPage>? pages]) =>
    waitsByChat(
      [DecisionsPage.designPages],
      decisions,
      pages,
    )[DecisionsPage.designPages.id]!;

/// Since when the newest of [decisions] that needs you, with [pages], has
/// waited on Design pages' row, as Focus's Needs you times it.
DateTime? sinceOf(List<ListedDecision> decisions, [List<AgentPage>? pages]) =>
    waitsOf(decisions, pages).since;

/// Design pages' review of its branch "shell", waiting on you for [waits]
/// since 14:30 (A188), dropped by its agent at [droppedAt] when given.
AgentPage designPagesReview(WorkWaits? waits, {DateTime? droppedAt}) =>
    AgentPage(
      id: const PageId(90),
      project: Projects.kestrel.id,
      topic: 'review-shell',
      chat: DecisionsPage.designPages.id,
      file: '',
      latestVersion: 0,
      kind: PageKind.review,
      title: 'shell',
      waitsOnYou: waits,
      waitsOnYouSince: DateTime(2026, 11, 6, 14, 30),
      droppedAt: droppedAt,
    );

void main() {
  test(
    'Given P1, opened at 14:00, and P2, at 14:10, waiting on you in Design pages, '
    "when its row's wait is timed, "
    "then it counts from 14:10, P2's, the newest.",
    () {
      final since = sinceOf([
        ListedDecision(
          designPages(2, openedAt: DateTime(2026, 11, 6, 14, 10)),
          'Which tab?',
        ),
        ListedDecision(
          designPages(1, openedAt: DateTime(2026, 11, 6, 14)),
          'Which bar?',
        ),
      ]);

      expect(since, DateTime(2026, 11, 6, 14, 10));
    },
  );

  test(
    'Given P1, from 14:30, and P9 and P10 on the decisions page, from 14:20, waiting on you in Design pages, '
    "when its row's wait is timed, "
    "then it counts from 14:30, P1's, the newest.",
    () {
      final since = sinceOf(
        [
          ListedDecision(
            designPages(1, openedAt: DateTime(2026, 11, 6, 14, 30)),
            'Which bar?',
          ),
          ListedDecision(PagesPage.p9, PagesPage.p9Question),
          ListedDecision(PagesPage.p10, PagesPage.p10Question),
        ],
        [PagesPage.page],
      );

      expect(since, DateTime(2026, 11, 6, 14, 30));
    },
  );

  test(
    'Given P9 and P10 on the decisions page and P1 waiting on you in Design pages, '
    'when its row counts them, '
    'then it counts 3 on gold, each of the page\'s questions.',
    () {
      final waits = waitsOf(
        [
          ListedDecision(
            designPages(1, openedAt: DateTime(2026, 11, 6, 14)),
            'Which bar?',
          ),
          ListedDecision(PagesPage.p9, PagesPage.p9Question),
          ListedDecision(PagesPage.p10, PagesPage.p10Question),
        ],
        [PagesPage.page],
      );

      expect(waits.gold, 3);
    },
  );

  test(
    "Given P9 on the decisions page, and P11 asked in the page's topic but not pinned on it, "
    'when its row counts them, '
    'then it counts 2 on gold, P11 with P9, which the page holds.',
    () {
      final p11 = Decision(
        id: const DecisionId(211),
        project: PagesPage.page.project,
        topic: PagesPage.page.topic,
        code: 'p11',
        chat: DecisionsPage.designPages.id,
        state: DecisionState.waiting,
        kind: DecisionKind.one,
        latestVersion: 1,
        openedAt: DateTime(2026, 11, 6, 14, 22),
      );

      final waits = waitsOf(
        [
          ListedDecision(PagesPage.p9, PagesPage.p9Question),
          ListedDecision(p11, 'Which rows does the list keep?'),
        ],
        [PagesPage.page],
      );

      expect(waits.gold, 2);
    },
  );

  test(
    "Given Design pages' review waiting on you, its agent having answered your note, and dropped by its agent since, "
    'when the rows of Not blocking are listed, '
    'then Design pages has none.',
    () {
      final rows = notBlockingOf(
        [DecisionsPage.designPages],
        const [],
        [
          designPagesReview(
            WorkWaits.answer,
            droppedAt: DateTime(2026, 11, 6, 14, 40),
          ),
        ],
      );

      expect(rows, isEmpty);
    },
  );

  test(
    "Given Design pages' review waiting on you, its agent having answered your note, "
    'when your notes on it are given to its agent, its page changing nothing a row shows, '
    "then what waits on Design pages' row stays the same.",
    () {
      final review = designPagesReview(WorkWaits.answer);

      expect(
        waitsOf(const [], [review.copyWith(watchedUpTo: 2)]),
        waitsOf(const [], [review]),
      );
    },
  );
}
