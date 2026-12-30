import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/github/pull_standing.dart';
import 'package:test/test.dart';

import 'support/pull_shapes.dart';

/// Who's in a PR's review and what GitHub lets you do to it (S1006;
/// review.md, *A pull request's own actions stand where each shows*), by the
/// one rule its row and its review read ([standsOf]), on made-up PRs.
void main() {
  final nine = DateTime.utc(2026, 12, 29, 9);
  final ten = DateTime.utc(2026, 12, 29, 10);
  final eleven = DateTime.utc(2026, 12, 29, 11);

  Map<String, Object?> said(String who, String state, {required DateTime at}) =>
      reviewedEvent(
        id: at.hour,
        who: who,
        at: at,
        state: state,
        body: '',
        commit: 'a1',
        repository: 'acme/rocket-sled',
        number: 7,
      );

  /// Each of [reviewers], as who, whether they're asked now and what they last
  /// said.
  List<String> stands(List<PullRequestReviewer> reviewers) => [
    for (final each in reviewers)
      [
        each.team ? '@${each.name}' : each.name,
        if (each.asked) 'asked',
        ?each.said?.name,
      ].join(' '),
  ];

  /// A PR of sled-maker's in [state], a [draft] or not, where you may do what
  /// [permission] gives and all that GitHub lets a PR's own people do, as
  /// GraphQL gives it.
  Map<String, Object?> pullIn(
    String state, {
    required bool draft,
    required String permission,
    required bool yours,
  }) => {
    'id': 'PR_7',
    'state': state,
    'isDraft': draft,
    'updatedAt': '2026-12-29T09:00:00Z',
    'closedAt': state == 'OPEN' ? null : '2026-12-29T09:00:00Z',
    'author': {'__typename': 'User', 'login': 'sled-maker'},
    'viewerCanUpdate': yours,
    'viewerCanClose': yours,
    'viewerCanReopen': yours && state == 'CLOSED',
    'repository': {'viewerPermission': permission},
  };

  test(
    'Given a PR that rider approved and then commented on, '
    'when who is in its review is read, '
    'then rider approved it, as of the approval.',
    () {
      final [rider] = reviewersOf(
        author: 'sled-maker',
        timeline: [
          said('rider', 'approved', at: nine),
          said('rider', 'commented', at: ten),
        ],
        people: const [],
        teams: const [],
      );

      expect((rider.said, rider.saidAt), (ReviewTalkState.approved, nine));
    },
  );

  test(
    'Given a PR that rider commented on and then approved, '
    'when who is in its review is read, '
    'then rider approved it.',
    () {
      final reviewers = reviewersOf(
        author: 'sled-maker',
        timeline: [
          said('rider', 'commented', at: nine),
          said('rider', 'approved', at: ten),
        ],
        people: const [],
        teams: const [],
      );

      expect(stands(reviewers), ['rider approved']);
    },
  );

  test(
    'Given a PR that rider commented on, and whose review is asked of them again since, '
    'when who is in its review is read, '
    'then rider is asked, as of the last ask, beside what they said.',
    () {
      final [rider] = reviewersOf(
        author: 'sled-maker',
        timeline: [
          requestedEvent(login: 'rider', by: 'sled-maker', at: nine),
          said('rider', 'commented', at: ten),
          requestedEvent(login: 'rider', by: 'sled-maker', at: eleven),
        ],
        people: [gitHubUser('rider')],
        teams: const [],
      );

      expect(
        (rider.asked, rider.askedAt, rider.said),
        (true, eleven, ReviewTalkState.commented),
      );
    },
  );

  test(
    'Given a PR whose author answered in its threads, whose ask of fia was taken back, and that rider and the team sled-crew are asked for, '
    'when who is in its review is read, '
    'then rider and the team are, in the order they were asked, and neither its author nor fia.',
    () {
      final reviewers = reviewersOf(
        author: 'sled-maker',
        timeline: [
          requestedEvent(login: 'fia', by: 'sled-maker', at: nine),
          requestedEvent(team: 'sled-crew', by: 'sled-maker', at: nine),
          requestedEvent(login: 'rider', by: 'sled-maker', at: ten),
          said('sled-maker', 'commented', at: eleven),
        ],
        people: [gitHubUser('rider')],
        teams: const [
          {'slug': 'sled-crew'},
        ],
      );

      expect(stands(reviewers), ['@sled-crew asked', 'rider asked']);
    },
  );

  test(
    'Given a draft in a repository you write to, '
    'when what you can do to it is read, '
    'then it can be made ready, closed, and its review asked for.',
    () {
      final standing = standsOf(
        pullIn('OPEN', draft: true, permission: 'WRITE', yours: true),
        login: 'you',
      ).standing;

      expect(
        (standing.state, standing.may.map((act) => act.name).join(' ')),
        (PullRequestState.draft, 'ready close ask'),
      );
    },
  );

  test(
    'Given your open PR in a repository you only read, '
    'when what you can do to it is read, '
    'then it can go back to a draft and close, and its review isn\'t asked for.',
    () {
      final standing = standsOf(
        pullIn('OPEN', draft: false, permission: 'READ', yours: true),
        login: 'you',
      ).standing;

      expect(standing.may, [PullRequestAct.draft, PullRequestAct.close]);
    },
  );

  test(
    'Given someone else\'s open PR in a repository you only read, '
    'when what you can do to it is read, '
    'then it is nothing, and its state is there.',
    () {
      final standing = standsOf(
        pullIn('OPEN', draft: false, permission: 'READ', yours: false),
        login: 'you',
      ).standing;

      expect(
        (standing.state, standing.may.length),
        (PullRequestState.open, 0),
      );
    },
  );

  test(
    'Given a closed PR in a repository you write to, '
    'when what you can do to it is read, '
    'then it can open again, and nothing else.',
    () {
      final standing = standsOf(
        pullIn('CLOSED', draft: false, permission: 'WRITE', yours: true),
        login: 'you',
      ).standing;

      expect(standing.may, [PullRequestAct.reopen]);
    },
  );

  test(
    'Given a merged PR in a repository you write to, '
    'when what you can do to it is read, '
    'then it is nothing.',
    () {
      final standing = standsOf(
        pullIn('MERGED', draft: false, permission: 'WRITE', yours: true),
        login: 'you',
      ).standing;

      expect(
        (standing.state, standing.may.length),
        (PullRequestState.merged, 0),
      );
    },
  );
}
