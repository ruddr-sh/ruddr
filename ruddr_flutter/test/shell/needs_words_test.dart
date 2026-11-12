import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/needs_you.dart';

import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/page_fixtures.dart';

// What a chat's row of Needs you or Not blocking says under its name, in
// round 2 of design page 2 (round2.html, rlist 1, 3, 8 and 9; A67b's answers
// 3 and 4): its decisions, a page counted once, as one row.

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

/// Design pages' one row of Needs you, of [decisions], with [pages].
Need needOf(List<ListedDecision> decisions, [List<AgentPage>? pages]) =>
    needsOf([DecisionsPage.designPages], decisions, pages).single;

/// Design pages' one row of Not blocking, of [decisions].
Need goingOnOf(List<ListedDecision> decisions) =>
    notBlockingOf([DecisionsPage.designPages], decisions).single;

void main() {
  test('Given P1 alone waiting on you in Design pages, '
      'when its row is worded, '
      "then it says Decision and P1's question.", () {
    final need = needOf([
      ListedDecision(
        designPages(1, openedAt: DateTime(2026, 11, 6, 14)),
        'Which bar?',
      ),
    ]);

    expect(needsWords(need), 'Decision · Which bar?');
  });

  test(
    'Given P1, opened at 14:00, and P2, at 14:10, waiting on you in Design pages, '
    'when its row is worded, '
    "then it says Decisions and P1's question, the oldest's.",
    () {
      final need = needOf([
        ListedDecision(
          designPages(2, openedAt: DateTime(2026, 11, 6, 14, 10)),
          'Which tab?',
        ),
        ListedDecision(
          designPages(1, openedAt: DateTime(2026, 11, 6, 14)),
          'Which bar?',
        ),
      ]);

      expect(needsWords(need), 'Decisions · Which bar?');
    },
  );

  test('Given check C1 alone waiting on you in Design pages, '
      'when its row is worded, '
      "then it says Check and C1's question.", () {
    final need = needOf([
      ListedDecision(
        designPages(
          1,
          openedAt: DateTime(2026, 11, 6, 14),
          kind: DecisionKind.check,
        ),
        'Is the bar right?',
      ),
    ]);

    expect(needsWords(need), 'Check · Is the bar right?');
  });

  test(
    'Given P9 and P10 waiting on you on the decisions page, nothing else in Design pages, '
    'when its row is worded, '
    'then it says Page, the page and how many of its questions wait.',
    () {
      final need = needOf(
        [
          ListedDecision(PagesPage.p9, PagesPage.p9Question),
          ListedDecision(PagesPage.p10, PagesPage.p10Question),
        ],
        [PagesPage.page],
      );

      expect(needsWords(need), 'Page · Decisions page, 2 questions');
    },
  );

  test(
    'Given P9 and P10 on the decisions page, from 14:20, and P1, from 14:30, waiting on you in Design pages, '
    'when its row is worded, '
    'then it says Decisions, the page, the oldest, and how many of its questions wait.',
    () {
      final need = needOf(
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

      expect(needsWords(need), 'Decisions · Decisions page, 2 questions');
    },
  );

  test(
    'Given P1, from 14:00, and P9 and P10 on the decisions page, from 14:20, waiting on you in Design pages, '
    'when its row is worded, '
    "then it says Decisions and P1's question, the oldest's.",
    () {
      final need = needOf(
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

      expect(needsWords(need), 'Decisions · Which bar?');
    },
  );

  test(
    'Given P9 and P10 on the decisions page and P1 waiting on you in Design pages, '
    'when its row counts them, '
    'then it counts 2, the page once.',
    () {
      final need = needOf(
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

      expect(need.entries.length, 2);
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

    expect(goesOnWords(need), 'Goes on with A');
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

    expect(goesOnWords(need), 'Goes on with A and B');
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

    expect(goesOnWords(need), 'Goes on with A, and a check');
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

      expect(goesOnWords(need), 'Goes on with A, and 2 checks');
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

    expect(goesOnWords(need), 'A check');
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

    expect(goesOnWords(need), '2 checks');
  });
}
