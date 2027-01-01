/// The questions that a reading of a project's PRs asks GitHub's GraphQL
/// (S720; `docs/probes/s720-prs-in-the-hour.md`), each about many PRs at
/// once, and their answers in REST's shape, which the rules of a row read
/// (whose_move.dart, pull_facts.dart): so a row says the same whichever of
/// GitHub's APIs gave a part of it.
///
/// GitHub counts a question's lists, not what they hold: a point is a
/// hundred lists. Every part of 25 PRs is 2 points, as are the checks'
/// counts of 100. It stops a question after 10 s, or once it's too large, so
/// each has its most PRs.
library;

import '../generated/protocol.dart' show ReviewChecksState;
import 'check_end.dart';
import 'pull_facts.dart';

/// How many PRs [standingPullsQuery] lists a page, and how many each of the
/// other questions holds at most, by the probe: every part of 50 took up to
/// 9 s, and of 100 was refused.
const pullsStandingAtOnce = 100;
const pullPartsAtOnce = 25;
const pullChecksAtOnce = 100;
const firstFailuresAtOnce = 10;
const issueCardsAtOnce = 100;

/// How many of a head's suites [firstFailuresQuery] reads: a head with more
/// has its check runs read by REST.
const suitesReadAtMost = 20;

/// How many of the issues a PR closes are asked: GitHub links ten by hand, and a
/// description seldom names as many.
const _closingAtMost = 20;

/// Someone asked for their review.
const _reviewer = '''
requestedReviewer {
        __typename
        ... on User { login avatarUrl }
        ... on Bot { login avatarUrl }
        ... on Mannequin { login avatarUrl }
        ... on Team { slug avatarUrl }
      }''';

/// What of a PR says how it stands, who's asked for its review and what GitHub
/// lets you do to it, beside its state, its author and its timeline
/// (pull_standing.dart; S1006).
const standingParts = '''
id closedAt viewerCanClose viewerCanReopen viewerCanUpdate
  repository { viewerPermission }
  reviewRequests(first: 100) { nodes { $_reviewer } }''';

/// A review, and an ask for one, of a PR's timeline ([timelineOf]).
const reviewParts = '''
... on PullRequestReview {
        author { __typename login avatarUrl } state submittedAt commit { oid }
      }''';
const reviewAskParts = '''
... on ReviewRequestedEvent { createdAt $_reviewer }''';

/// The last events of a PR's timeline, of the kinds its tag reads
/// ([timelineOf]).
const _timeline =
    '''
timelineItems(last: 100, itemTypes: [PULL_REQUEST_REVIEW, ISSUE_COMMENT,
      PULL_REQUEST_COMMIT, HEAD_REF_FORCE_PUSHED_EVENT,
      REVIEW_REQUESTED_EVENT, REOPENED_EVENT]) {
    pageInfo { hasPreviousPage }
    nodes {
      __typename
      $reviewParts
      ... on IssueComment { author { __typename login } createdAt }
      ... on PullRequestCommit {
        commit { oid committedDate author { name email } }
      }
      ... on HeadRefForcePushedEvent {
        actor { __typename login } createdAt afterCommit { oid }
      }
      $reviewAskParts
      ... on ReopenedEvent { createdAt }
    }
  }''';

/// The open PRs of a repository, the latest opened first, a page after
/// `$after`: when each last moved, and its head.
const standingPullsQuery =
    '''
query StandingPulls(\$owner: String!, \$name: String!, \$after: String) {
  repository(owner: \$owner, name: \$name) {
    pullRequests(states: OPEN, first: $pullsStandingAtOnce, after: \$after,
        orderBy: {field: CREATED_AT, direction: DESC}) {
      pageInfo { hasNextPage endCursor }
      nodes { number updatedAt headRefOid }
    }
  }
}''';

/// Every part of PRs [numbers], each under `p<number>` ([listedPullOf],
/// [timelineOf], [closingOf], [filesListedOf], [countedChecksOf], [pendingIn]).
String pullPartsQuery(Iterable<int> numbers) =>
    '''
query PullParts(\$owner: String!, \$name: String!) {
  repository(owner: \$owner, name: \$name) {
${_each(numbers, 'p', 'pullRequest', 'parts')}
  }
}
fragment parts on PullRequest {
  number state title body isDraft createdAt updatedAt authorAssociation
  headRefOid headRefName headRepository { nameWithOwner } baseRefName
  baseRepository { nameWithOwner url defaultBranchRef { name } }
  author { __typename login avatarUrl }
  $standingParts
  pending: reviews(states: PENDING, first: 1) {
    nodes { author { __typename login } }
  }
  $_timeline
  closingIssuesReferences(first: $_closingAtMost) {
    nodes { number repository { nameWithOwner } }
  }
  files(first: 100) {
    totalCount
    nodes { path additions deletions changeType }
  }
  ...checks
}
$_checks''';

/// How many PRs the repository has open (`open`), and of PRs [numbers],
/// each under `p<number>`, its head, when it last moved and the counts of
/// its head's checks ([countedChecksOf]).
String pullChecksQuery(Iterable<int> numbers) =>
    '''
query PullChecks(\$owner: String!, \$name: String!) {
  repository(owner: \$owner, name: \$name) {
    open: pullRequests(states: OPEN) { totalCount }
${_each(numbers, 'p', 'pullRequest', 'standing')}
  }
}
fragment standing on PullRequest { state updatedAt headRefOid ...checks }
$_checks''';

/// What the cards of the reviews of PRs [cards] say of each (S1022), under
/// `p<number>`: its last commit, when it last moved, whether it's a draft and
/// the counts of its checks ([countedChecksOf]); and of those [timed], among
/// them, what says whose move it is too ([timelineOf], [listedPullOf]).
///
/// It carries what else shows of them (S1027): of those [bare], among [cards],
/// which no open review tells of, their title, when they ended, and who opened
/// them and when; of PRs [closing], in [cards] or not, the issues they close
/// ([closingOf]), each with its card; and of [issues], each under `i<number>`, their
/// cards, as [issueCardsQuery] has them, and whether you opened them.
String pullCardsQuery(
  Iterable<int> cards, {
  required Set<int> timed,
  Set<int> bare = const {},
  Set<int> closing = const {},
  Iterable<int> issues = const [],
}) {
  final carded = cards.toSet();
  String partsOf(int number) => [
    if (carded.contains(number)) timed.contains(number) ? 'timed' : 'card',
    if (bare.contains(number)) 'bare',
    if (closing.contains(number)) 'closing',
  ].join(' ...');
  return '''
query PullCards(\$owner: String!, \$name: String!) {
  repository(owner: \$owner, name: \$name) {
${[
    for (final number in {...carded, ...closing}) _each([number], 'p', 'pullRequest', partsOf(number)),
    if (issues.isNotEmpty) _each(issues, 'i', 'issueOrPullRequest', 'opened'),
  ].join('\n')}
  }
}
${carded.isEmpty ? '' : '''
fragment card on PullRequest {
  state updatedAt headRefOid isDraft ...checks
}
'''}${timed.isEmpty ? '' : '''
fragment timed on PullRequest {
  ...card
  number author { __typename login avatarUrl }
  reviewRequests(first: 100) { nodes { $_reviewer } }
  $_timeline
}
'''}${bare.isEmpty ? '' : '''
fragment bare on PullRequest { title closedAt createdAt viewerDidAuthor }
'''}${closing.isEmpty ? '' : '''
fragment closing on PullRequest {
  updatedAt
  closingIssuesReferences(first: $_closingAtMost) {
    nodes { ...issue repository { nameWithOwner } }
  }
}
'''}${issues.isEmpty ? '' : '''
fragment opened on Issue { ...issue viewerDidAuthor }
'''}${issues.isEmpty && closing.isEmpty ? '' : '''
fragment issue on Issue { $_issueCard }
'''}${carded.isEmpty ? '' : _checks}''';
}

/// The issues that [pull] closes, as GitHub has it (S1027): those its description
/// names, of a PR into the default branch, and those linked by hand in its
/// Development, each by its [repository], as `owner/name`, and its [number], with
/// its [card] where the question asked it ([issueIn]). Null where it didn't ask, or
/// GitHub didn't give them.
List<({String repository, int number, Map<String, Object?> card})>? closingOf(
  Map<String, Object?> pull,
) => switch (pull['closingIssuesReferences']) {
  final Map<String, Object?> closing => [
    for (final issue in _nodesOf(closing))
      if (issue case {
        'number': final int number,
        'repository': {'nameWithOwner': final String repository},
      })
        (repository: repository, number: number, card: issue),
  ],
  _ => null,
};

/// Whether you opened [thing], a PR or an issue as [pullCardsQuery] gives one, and
/// when it was opened (S1027); null where GitHub didn't say both.
({bool byYou, DateTime at})? openingOf(Map<String, Object?> thing) =>
    switch (thing) {
      {'viewerDidAuthor': final bool byYou, 'createdAt': final String at} =>
        switch (DateTime.tryParse(at)) {
          final at? => (byYou: byYou, at: at.toUtc()),
          null => null,
        },
      _ => null,
    };

/// When [thing], a PR or an issue as [pullCardsQuery] gives one, closed or
/// merged; null for one that's open.
DateTime? closedAtIn(Map<String, Object?> thing) => switch (thing['closedAt']) {
  final String at => DateTime.tryParse(at)?.toUtc(),
  _ => null,
};

/// The checks that failed of the commits [heads], and apart those cancelled
/// (S897), as a run that ends at its first failure may cancel hundreds; each
/// commit under `c<its place>` ([failuresIn]).
String firstFailuresQuery(List<String> heads) =>
    '''
query FirstFailures(\$owner: String!, \$name: String!) {
  repository(owner: \$owner, name: \$name) {
${[
      for (final (at, head) in heads.indexed) '    c$at: object(oid: "$head") { ...failures }',
    ].join('\n')}
  }
}
fragment failures on Commit {
  status { contexts { context state createdAt } }
  checkSuites(first: $suitesReadAtMost) {
    totalCount
    nodes {
      checkRuns(first: 100, filterBy: {checkType: LATEST,
          conclusions: [FAILURE, TIMED_OUT, STARTUP_FAILURE]}) {
        nodes { name status conclusion completedAt }
      }
      cancelled: checkRuns(first: 100, filterBy: {checkType: LATEST,
          conclusions: [CANCELLED]}) {
        nodes { name status conclusion completedAt }
      }
    }
  }
}''';

/// The cards of the issues [numbers], each under `i<number>`, none for a
/// PR's ([issueIn]).
String issueCardsQuery(Iterable<int> numbers) =>
    '''
query IssueCards(\$owner: String!, \$name: String!) {
  repository(owner: \$owner, name: \$name) {
${_each(numbers, 'i', 'issueOrPullRequest', 'card')}
  }
}
fragment card on Issue { $_issueCard }''';

/// What an issue's card says of it ([issueIn]).
const _issueCard = '''
number title state createdAt closedAt
  comments { totalCount }
  labels(first: 100) { nodes { name } }''';

/// The teams of organization `$owner` that `$you` is in, each with those
/// above it, whose requests are its own too ([teamsIn]; S876): a point.
const yourTeamsQuery = r'''
query YourTeams($owner: String!, $you: String!) {
  organization(login: $owner) {
    teams(first: 100, userLogins: [$you]) {
      pageInfo { hasNextPage }
      nodes { slug ancestors(first: 100) { nodes { slug } } }
    }
  }
}''';

/// How many of a branch's last commits [baseChecksQuery] looks at: past them,
/// a check's end there says little of the branch as it is.
const _commitsLookedAt = 20;

/// The last commits of the branch `\$branch`, as `refs/heads/main`, each with
/// its first parent and how many checks it has, by their states
/// ([lastCheckedIn]; S970): a point.
const baseChecksQuery =
    '''
query BaseChecks(\$owner: String!, \$name: String!, \$branch: String!) {
  repository(owner: \$owner, name: \$name) {
    ref(qualifiedName: \$branch) {
      target {
        ... on Commit {
          history(first: $_commitsLookedAt) {
            nodes { oid parents(first: 1) { nodes { oid } } ...counts }
          }
        }
      }
    }
  }
}
$_counts''';

String _each(Iterable<int> numbers, String as, String field, String part) => [
  for (final number in numbers)
    '    $as$number: $field(number: $number) { ...$part }',
].join('\n');

/// The counts of a head's checks, by their states: never the checks
/// themselves, as a head can have hundreds.
const _checks = '''
fragment checks on PullRequest {
  commits(last: 1) { nodes { commit { ...counts } } }
}
$_counts''';

const _counts = '''
fragment counts on Commit {
  statusCheckRollup {
    contexts(first: 1) {
      checkRunCount
      checkRunCountsByState { state count }
      statusContextCount
      statusContextCountsByState { state count }
    }
  }
}''';

/// Copilot's logins as GraphQL gives them, its agent's and its reviewer's:
/// REST has both as `Copilot`.
const _copilots = {'copilot-swe-agent', 'copilot-pull-request-reviewer'};

/// The login of [actor] as REST writes it, a bot's with its `[bot]`; null
/// for an account that's gone.
String? _loginOf(Object? actor) => switch (actor) {
  {'__typename': 'Bot', 'login': final String login}
      when _copilots.contains(login) =>
    'Copilot',
  {'__typename': 'Bot', 'login': final String login} => '$login[bot]',
  {'login': final String login} => login,
  _ => null,
};

Map<String, Object?>? _userOf(Object? actor) => switch (_loginOf(actor)) {
  final login? => {
    'login': login,
    if (actor case {'avatarUrl': final String url}) 'avatar_url': url,
  },
  null => null,
};

Map<String, Object?>? _teamOf(Object? reviewer) => switch (reviewer) {
  {'slug': final String slug} => {
    'slug': slug,
    if (reviewer case {'avatarUrl': final String url}) 'avatar_url': url,
  },
  _ => null,
};

List<Map<String, Object?>> _nodesOf(Object? list) => [
  if (list case {'nodes': final List<Object?> nodes})
    ...nodes.whereType<Map<String, Object?>>(),
];

/// The page of open PRs that [data], [standingPullsQuery]'s answer, holds:
/// each one's number with when it last moved and its head, and where the
/// next page starts, none for the last. Null for a repository GitHub
/// doesn't let you read.
({
  Map<int, ({String? updatedAt, String? head})> pulls,
  String? after,
})?
standingIn(Map<String, Object?> data) => switch (data) {
  {'repository': {'pullRequests': final Map<String, Object?> page}} => (
    pulls: {
      for (final node in _nodesOf(page))
        node['number']! as int: (
          updatedAt: node['updatedAt'] as String?,
          head: node['headRefOid'] as String?,
        ),
    },
    after: switch (page['pageInfo']) {
      {'hasNextPage': true, 'endCursor': final String cursor} => cursor,
      _ => null,
    },
  ),
  _ => null,
};

/// What [data], an answer about many of a repository's PRs, issues or
/// commits, holds under [name]; null for one it couldn't find.
Map<String, Object?>? foundIn(Map<String, Object?> data, String name) =>
    switch (data['repository']) {
      final Map<String, Object?> repository =>
        repository[name] as Map<String, Object?>?,
      _ => null,
    };

/// The slugs of the teams that [data], [yourTeamsQuery]'s answer, holds, and
/// whether they're [whole]: false where GitHub gave some alone, or none of
/// the organization, which says nothing of the teams you aren't in.
({Set<String> slugs, bool whole}) teamsIn(Map<String, Object?> data) {
  final teams = switch (data['organization']) {
    {'teams': final Map<String, Object?> teams} => teams,
    _ => null,
  };
  return (
    slugs: {
      for (final team in _nodesOf(teams))
        for (final each in [team, ..._nodesOf(team['ancestors'])])
          if (each case {'slug': final String slug}) slug,
    },
    whole: switch (teams) {
      {'pageInfo': {'hasNextPage': false}} => true,
      _ => false,
    },
  );
}

/// How many PRs are open, by [pullChecksQuery]'s answer [data]; null when it
/// doesn't say.
int? openCountIn(Map<String, Object?> data) => switch (foundIn(data, 'open')) {
  {'totalCount': final int count} => count,
  _ => null,
};

/// Whether [pull], as either question gives one, is still open.
bool isOpenPull(Map<String, Object?> pull) => pull['state'] == 'OPEN';

/// [pull], as [pullPartsQuery] gives one, in the shape of an open PR of
/// REST's list (`pulls?state=open`).
Map<String, Object?> listedPullOf(Map<String, Object?> pull) {
  final requested = [
    for (final request in _nodesOf(pull['reviewRequests']))
      request['requestedReviewer'],
  ];
  return {
    'number': pull['number'],
    'title': pull['title'],
    'body': pull['body'],
    'draft': pull['isDraft'],
    'created_at': pull['createdAt'],
    'updated_at': pull['updatedAt'],
    'author_association': pull['authorAssociation'],
    'user': _userOf(pull['author']),
    'head': {
      'sha': pull['headRefOid'],
      'ref': pull['headRefName'],
      'repo': switch (pull['headRepository']) {
        {'nameWithOwner': final String name} => {'full_name': name},
        // The fork it came from is gone.
        _ => null,
      },
    },
    'base': {
      'ref': pull['baseRefName'],
      'repo': switch (pull['baseRepository']) {
        final Map<String, Object?> repository
            when repository['url'] is String =>
          {
            'full_name': repository['nameWithOwner'],
            'clone_url': repository['url'],
            'default_branch': switch (repository['defaultBranchRef']) {
              {'name': final String name} => name,
              _ => null,
            },
          },
        _ => null,
      },
    },
    'requested_reviewers': [
      for (final reviewer in requested) ?_userOf(reviewer),
    ],
    'requested_teams': [for (final reviewer in requested) ?_teamOf(reviewer)],
  };
}

/// [pull]'s timeline, as [pullPartsQuery] gives its last 100 events, in the
/// shape of REST's (`issues/{n}/timeline`), oldest first, and whether
/// they're [whole].
({List<Map<String, Object?>> events, bool whole}) timelineOf(
  Map<String, Object?> pull,
) {
  final items = pull['timelineItems'];
  return (
    whole: switch (items) {
      {'pageInfo': {'hasPreviousPage': true}} => false,
      _ => true,
    },
    events: [
      for (final item in _nodesOf(items))
        switch (item['__typename']) {
          'PullRequestReview' => {
            'event': 'reviewed',
            'user': _userOf(item['author']),
            'submitted_at': item['submittedAt'],
            'state': item['state'],
            'commit_id': _oidOf(item['commit']),
          },
          'IssueComment' => {
            'event': 'commented',
            'user': _userOf(item['author']),
            'created_at': item['createdAt'],
          },
          'PullRequestCommit' => switch (item['commit']) {
            final Map<String, Object?> commit => {
              'event': 'committed',
              'sha': commit['oid'],
              'committer': {'date': commit['committedDate']},
              'author': commit['author'],
            },
            _ => const {},
          },
          'HeadRefForcePushedEvent' => {
            'event': 'head_ref_force_pushed',
            'actor': _userOf(item['actor']),
            'created_at': item['createdAt'],
            'commit_id': _oidOf(item['afterCommit']),
          },
          'ReviewRequestedEvent' => {
            'event': 'review_requested',
            'created_at': item['createdAt'],
            'requested_reviewer': _userOf(item['requestedReviewer']),
            'requested_team': _teamOf(item['requestedReviewer']),
          },
          'ReopenedEvent' => {
            'event': 'reopened',
            'created_at': item['createdAt'],
          },
          _ => const {},
        },
    ],
  );
}

String? _oidOf(Object? commit) => switch (commit) {
  {'oid': final String oid} => oid,
  _ => null,
};

/// [pull]'s files, as [pullPartsQuery] gives its first 100, in the shape of
/// REST's (`pulls/{n}/files`), and whether they're [whole]. GraphQL names no
/// file's path before a rename, and says of a file it gave no diff only that
/// it has no line added or removed, which is what tells one left uncounted.
({List<Map<String, Object?>> files, bool whole}) filesListedOf(
  Map<String, Object?> pull,
) {
  final listed = _nodesOf(pull['files']);
  return (
    whole: switch (pull['files']) {
      {'totalCount': final int count} => count <= listed.length,
      _ => true,
    },
    files: [
      for (final file in listed)
        {
          'filename': file['path'],
          'status': switch (file['changeType']) {
            'RENAMED' => 'renamed',
            'DELETED' => 'removed',
            'ADDED' => 'added',
            _ => 'modified',
          },
          'additions': file['additions'],
          'deletions': file['deletions'],
          'changes':
              (file['additions'] as int? ?? 0) +
              (file['deletions'] as int? ?? 0),
        },
    ],
  );
}

/// Whether your review of [pull], as [pullPartsQuery] gives it, waits
/// unsubmitted: GitHub names a pending review to its author alone.
bool pendingIn(Map<String, Object?> pull, {required String? login}) =>
    _nodesOf(pull['pending']).any(
      (review) => login != null && _loginOf(review['author']) == login,
    );

/// The states that a check not done yet stands in, a run's and a status's.
const _running = {
  'QUEUED',
  'IN_PROGRESS',
  'PENDING',
  'WAITING',
  'REQUESTED',
};

/// How many checks a head has, how many are done, how many failed and how
/// many were cancelled (S897).
typedef CountedChecks = ({int checks, int done, int failed, int cancelled});

/// How many checks the head of [pull] has, by [checksOf]'s count, as either
/// question gives them. The first that failed, or was cancelled, is another
/// question's ([firstFailuresQuery]).
CountedChecks countedChecksOf(Map<String, Object?> pull) => _countedIn(
  switch (_nodesOf(pull['commits']).lastOrNull) {
    {'commit': final Object? commit} => commit,
    _ => null,
  },
);

/// How many checks [commit] has, as [_counts] asks them.
CountedChecks _countedIn(Object? commit) {
  final counts = switch (commit) {
    {
      'statusCheckRollup': {'contexts': final Map<String, Object?> counts},
    } =>
      counts,
    // A head with no check has no roll-up.
    _ => const <String, Object?>{},
  };
  int of(bool Function(String state) takes) => [
    for (final list in [
      counts['checkRunCountsByState'],
      counts['statusContextCountsByState'],
    ])
      for (final each in list as List? ?? const <Object?>[])
        if (each case {
          'state': final String state,
          'count': final int count,
        } when takes(state))
          count,
  ].fold(0, (sum, count) => sum + count);
  int ended(ReviewChecksState stands) =>
      of((state) => CheckEnd.of(state)?.stands == stands);
  final checks =
      (counts['checkRunCount'] as int? ?? 0) +
      (counts['statusContextCount'] as int? ?? 0);
  return (
    checks: checks,
    done: checks - of(_running.contains),
    failed: ended(ReviewChecksState.failed),
    cancelled: ended(ReviewChecksState.cancelled),
  );
}

/// The newest commit of a branch whose checks all ended, as [data],
/// [baseChecksQuery]'s answer, has it (S970): null where none has any that
/// did, and then whether any [runs] still. A merge's second parent is another
/// branch's commit, whose checks were a PR's, so each commit's first parent
/// alone is followed.
({String? sha, bool runs}) lastCheckedIn(Map<String, Object?> data) {
  final history = switch (foundIn(data, 'ref')?['target']) {
    {'history': final Object? history} => history,
    _ => null,
  };
  final commits = {
    for (final commit in _nodesOf(history)) commit['oid']: commit,
  };
  var runs = false;
  Object? at = commits.keys.firstOrNull;
  while (true) {
    final commit = commits.remove(at);
    if (commit == null) break;
    final (:checks, :done, failed: _, cancelled: _) = _countedIn(commit);
    if (checks > 0 && done == checks) return (sha: '$at', runs: false);
    runs = runs || checks > 0;
    at = _nodesOf(commit['parents']).firstOrNull?['oid'];
  }
  return (sha: null, runs: runs);
}

/// The first check that failed of [commit], else the first cancelled, as
/// [firstFailuresQuery] gives them, by its name, as [checksOf] picks it; null for none. Not [whole] when
/// it has more suites than were read.
({String? name, bool whole}) failuresIn(Map<String, Object?> commit) {
  final suites = commit['checkSuites'];
  return (
    whole: switch (suites) {
      {'totalCount': final int count} => count <= suitesReadAtMost,
      _ => true,
    },
    name: checksOf(
      checkRowsOf(
        [
          for (final suite in _nodesOf(suites))
            for (final run in [
              ..._nodesOf(suite['checkRuns']),
              ..._nodesOf(suite['cancelled']),
            ])
              {
                'name': run['name'],
                'status': 'completed',
                'conclusion': '${run['conclusion']}'.toLowerCase(),
                'completed_at': run['completedAt'],
              },
        ],
        [
          if (commit['status'] case {
            'contexts': final List<Object?> contexts,
          })
            for (final status in contexts.whereType<Map<String, Object?>>())
              {
                'context': status['context'],
                'state': '${status['state']}'.toLowerCase(),
                'updated_at': status['createdAt'],
              },
        ],
      ),
    ).failing,
  );
}

/// [issue], as [issueCardsQuery] gives one, in the shape of REST's
/// (`issues/{n}`); null for a PR's, which it gives nothing of.
Map<String, Object?>? issueIn(Map<String, Object?>? issue) =>
    issue == null || issue['number'] == null
    ? null
    : {
        'number': issue['number'],
        'title': issue['title'],
        'state': '${issue['state']}'.toLowerCase(),
        'created_at': issue['createdAt'],
        'comments': switch (issue['comments']) {
          {'totalCount': final int count} => count,
          _ => 0,
        },
        'labels': [
          for (final label in _nodesOf(issue['labels']))
            {'name': label['name']},
        ],
      };
