import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/work.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/needs_you.dart';

import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/page_fixtures.dart';

// What a chat's row says under its name while something needs you there
// (needs-you/p2 E): the newest of it (L280), a page counted once; and in Focus's
// Not blocking, what its agent goes on with (round 2 of design page 2,
// rlist 3; A67b's answer 4).

/// Design pages' decision [id], [code] (P[id]), of [kind], in [state],
/// opened at [openedAt], going on with [goesOnWith].
Decision designPages(
  int id, {
  required DateTime openedAt,
  DecisionKind kind = DecisionKind.one,
  DecisionState state = DecisionState.waiting,
  String? goesOnWith,
}) => Decision(
  id: DecisionId(id),
  project: Projects.herdr.id,
  topic: 'shell',
  code: 'p$id',
  chat: DecisionsPage.designPages.id,
  state: state,
  kind: kind,
  latestVersion: 1,
  openedAt: openedAt,
  goesOnWith: goesOnWith,
);

/// What waits on Design pages' row, of [decisions], with [pages].
ChatWaits waitsOf(List<ListedDecision> decisions, [List<AgentPage>? pages]) =>
    waitsByChat(
      [DecisionsPage.designPages],
      decisions,
      pages,
    )[DecisionsPage.designPages.id]!;

/// What Design pages' row says of the newest of [decisions] that needs you,
/// with [pages].
String lineOf(List<ListedDecision> decisions, [List<AgentPage>? pages]) =>
    entryWords(waitsOf(decisions, pages).lead! as NeedEntry);

/// Design pages' one row of Not blocking, of [decisions], with [pages].
Need goingOnOf(List<ListedDecision> decisions, [List<AgentPage>? pages]) =>
    notBlockingOf([DecisionsPage.designPages], decisions, pages).single;

/// Design pages' review of its branch "shell", waiting on you for [waits]
/// since 14:30 (A188), dropped by its agent at [droppedAt] when given.
AgentPage designPagesReview(WorkWaits? waits, {DateTime? droppedAt}) =>
    AgentPage(
      id: const PageId(90),
      project: Projects.herdr.id,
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
  test('Given P1 alone waiting on you in Design pages, '
      'when its row is worded, '
      "then it says Decision and P1's question.", () {
    final line = lineOf([
      ListedDecision(
        designPages(1, openedAt: DateTime(2026, 11, 6, 14)),
        'Which bar?',
      ),
    ]);

    expect(line, 'Decision · Which bar?');
  });

  test(
    'Given P1, opened at 14:00, and P2, at 14:10, waiting on you in Design pages, '
    'when its row is worded, '
    "then it says Decision and P2's question, the newest's.",
    () {
      final line = lineOf([
        ListedDecision(
          designPages(2, openedAt: DateTime(2026, 11, 6, 14, 10)),
          'Which tab?',
        ),
        ListedDecision(
          designPages(1, openedAt: DateTime(2026, 11, 6, 14)),
          'Which bar?',
        ),
      ]);

      expect(line, 'Decision · Which tab?');
    },
  );

  test('Given check C1 alone waiting on you in Design pages, '
      'when its row is worded, '
      "then it says Check and C1's question.", () {
    final line = lineOf([
      ListedDecision(
        designPages(
          1,
          openedAt: DateTime(2026, 11, 6, 14),
          kind: DecisionKind.check,
        ),
        'Is the bar right?',
      ),
    ]);

    expect(line, 'Check · Is the bar right?');
  });

  test(
    'Given P9 and P10 waiting on you on the decisions page, nothing else in Design pages, '
    'when its row is worded, '
    'then it says Page, the page and how many of its questions wait.',
    () {
      final line = lineOf(
        [
          ListedDecision(PagesPage.p9, PagesPage.p9Question),
          ListedDecision(PagesPage.p10, PagesPage.p10Question),
        ],
        [PagesPage.page],
      );

      expect(line, 'Page · Decisions page, 2 questions');
    },
  );

  test(
    'Given P9 and P10 on the decisions page, from 14:20, and P1, from 14:10, waiting on you in Design pages, '
    'when its row is worded, '
    'then it says Page, the page, the newest, and how many of its questions wait.',
    () {
      final line = lineOf(
        [
          ListedDecision(
            designPages(1, openedAt: DateTime(2026, 11, 6, 14, 10)),
            'Which bar?',
          ),
          ListedDecision(PagesPage.p9, PagesPage.p9Question),
          ListedDecision(PagesPage.p10, PagesPage.p10Question),
        ],
        [PagesPage.page],
      );

      expect(line, 'Page · Decisions page, 2 questions');
    },
  );

  test(
    'Given P1, from 14:30, and P9 and P10 on the decisions page, from 14:20, waiting on you in Design pages, '
    'when its row is worded, '
    "then it says Decision and P1's question, the newest's.",
    () {
      final line = lineOf(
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

      expect(line, 'Decision · Which bar?');
    },
  );

  test(
    'Given P9 and P10 on the decisions page and P1 waiting on you in Design pages, '
    'when its row counts them, '
    'then it counts 2 on gold, the page once.',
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

      expect(waits.gold, 2);
    },
  );

  test('Given P9 alone waiting on you on the decisions page, '
      'when its row is worded, '
      "then it says Page and P9's question, as it stands alone there.", () {
    final line = lineOf(
      [ListedDecision(PagesPage.p9, PagesPage.p9Question)],
      [PagesPage.page],
    );

    expect(line, 'Page · ${PagesPage.p9Question}');
  });

  test(
    "Given P9 on the decisions page, and P11 asked in the page's topic but not pinned on it, "
    'when its row counts them, '
    'then it counts 1 on gold, the page once.',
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

      expect(waits.gold, 1);
    },
  );

  test('Given P1 going on with A without you in Design pages, '
      'when its row of Not blocking is worded, '
      'then it says it goes on with A.', () {
    final need = goingOnOf([
      ListedDecision(
        designPages(
          1,
          openedAt: DateTime(2026, 11, 6, 14),
          state: DecisionState.notBlocking,
          goesOnWith: 'A',
        ),
        'Which bar?',
      ),
    ]);

    expect(goesOnWordsOf(need.entries), 'Goes on with A');
  });

  test('Given P1 going on with A and P2 with B without you in Design pages, '
      'when its row of Not blocking is worded, '
      'then it says it goes on with A and B.', () {
    final need = goingOnOf([
      ListedDecision(
        designPages(
          1,
          openedAt: DateTime(2026, 11, 6, 14),
          state: DecisionState.notBlocking,
          goesOnWith: 'A',
        ),
        'Which bar?',
      ),
      ListedDecision(
        designPages(
          2,
          openedAt: DateTime(2026, 11, 6, 14, 10),
          state: DecisionState.notBlocking,
          goesOnWith: 'B',
        ),
        'Which tab?',
      ),
    ]);

    expect(goesOnWordsOf(need.entries), 'Goes on with A and B');
  });

  test('Given P1 going on with A and check C2 without you in Design pages, '
      'when its row of Not blocking is worded, '
      'then it says it goes on with A, and a check.', () {
    final need = goingOnOf([
      ListedDecision(
        designPages(
          1,
          openedAt: DateTime(2026, 11, 6, 14),
          state: DecisionState.notBlocking,
          goesOnWith: 'A',
        ),
        'Which bar?',
      ),
      ListedDecision(
        designPages(
          2,
          openedAt: DateTime(2026, 11, 6, 14, 10),
          kind: DecisionKind.check,
          state: DecisionState.notBlocking,
        ),
        'Is the bar right?',
      ),
    ]);

    expect(goesOnWordsOf(need.entries), 'Goes on with A, and a check');
  });

  test(
    'Given P1 going on with A and checks C2 and C3 without you in Design pages, '
    'when its row of Not blocking is worded, '
    'then it says it goes on with A, and 2 checks.',
    () {
      final need = goingOnOf([
        ListedDecision(
          designPages(
            1,
            openedAt: DateTime(2026, 11, 6, 14),
            state: DecisionState.notBlocking,
            goesOnWith: 'A',
          ),
          'Which bar?',
        ),
        ListedDecision(
          designPages(
            2,
            openedAt: DateTime(2026, 11, 6, 14, 10),
            kind: DecisionKind.check,
            state: DecisionState.notBlocking,
          ),
          'Is the bar right?',
        ),
        ListedDecision(
          designPages(
            3,
            openedAt: DateTime(2026, 11, 6, 14, 20),
            kind: DecisionKind.check,
            state: DecisionState.notBlocking,
          ),
          'Is the tab right?',
        ),
      ]);

      expect(goesOnWordsOf(need.entries), 'Goes on with A, and 2 checks');
    },
  );

  test('Given check C1 alone going on without you in Design pages, '
      'when its row of Not blocking is worded, '
      'then it says a check.', () {
    final need = goingOnOf([
      ListedDecision(
        designPages(
          1,
          openedAt: DateTime(2026, 11, 6, 14),
          kind: DecisionKind.check,
          state: DecisionState.notBlocking,
        ),
        'Is the bar right?',
      ),
    ]);

    expect(goesOnWordsOf(need.entries), 'A check');
  });

  test('Given checks C1 and C2 going on without you in Design pages, '
      'when its row of Not blocking is worded, '
      'then it says 2 checks.', () {
    final need = goingOnOf([
      ListedDecision(
        designPages(
          1,
          openedAt: DateTime(2026, 11, 6, 14),
          kind: DecisionKind.check,
          state: DecisionState.notBlocking,
        ),
        'Is the bar right?',
      ),
      ListedDecision(
        designPages(
          2,
          openedAt: DateTime(2026, 11, 6, 14, 10),
          kind: DecisionKind.check,
          state: DecisionState.notBlocking,
        ),
        'Is the tab right?',
      ),
    ]);

    expect(goesOnWordsOf(need.entries), '2 checks');
  });

  test(
    "Given P1 going on with A without you, and Design pages' review waiting on you, "
    'when its row of Not blocking is worded, '
    'then it says it goes on with A, the review adding no words.',
    () {
      final need = goingOnOf(
        [
          ListedDecision(
            designPages(
              1,
              openedAt: DateTime(2026, 11, 6, 14),
              state: DecisionState.notBlocking,
              goesOnWith: 'A',
            ),
            'Which bar?',
          ),
        ],
        [designPagesReview(WorkWaits.answer)],
      );

      expect(goesOnWordsOf(need.entries), 'Goes on with A');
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
