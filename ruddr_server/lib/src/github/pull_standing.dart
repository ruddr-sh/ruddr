/// How a pull request stands on GitHub, who's in its review, and what GitHub
/// lets you do to it (S1006; review.md, *A pull request's own actions stand
/// where each shows*): what's asked of GitHub's GraphQL for it, what an answer
/// says ([standsOf]), and what you do to it there.
///
/// It goes with the questions there are, a project's PRs' ([pullPartsQuery])
/// and a review's threads' ([pullThreadsQuery]), and by itself as you act on
/// one ([pullStandingQuery]); each answer is read by the same rule, so a PR's
/// row and its review say the same.
///
/// Whom GitHub suggests goes with none of them: it works them out as it's
/// asked, 1.5 s for one PR, and 25 at once took it past the 10 s it gives a
/// question. So it's asked of one PR, as you're about to ask someone
/// ([suggestedPeopleQuery]).
library;

import '../generated/protocol.dart';
import 'pull_questions.dart';

/// How a PR [standing] stood when GitHub said so: its node's [id], which what
/// you do to it names; when it last moved, [updatedAt], as GitHub wrote it, and
/// when it closed.
typedef PullStands = ({
  String id,
  String? updatedAt,
  DateTime? closedAt,
  PullRequestStanding standing,
});

const _standing =
    '''
fragment standing on PullRequest {
  number state isDraft updatedAt
  author { __typename login avatarUrl }
  $standingParts
  timelineItems(last: 100, itemTypes: [PULL_REQUEST_REVIEW,
      REVIEW_REQUESTED_EVENT]) {
    pageInfo { hasPreviousPage }
    nodes { __typename $reviewParts $reviewAskParts }
  }
}''';

/// How PR `\$number` stands ([pullIn], [standsOf]).
const pullStandingQuery = '''
query PullStanding(\$owner: String!, \$name: String!, \$number: Int!) {
  repository(owner: \$owner, name: \$name) {
    pullRequest(number: \$number) { ...standing }
  }
}
$_standing''';

const _thread = '''
fragment thread on PullRequestReviewThread {
  id isResolved viewerCanResolve viewerCanUnresolve
  resolvedBy { login }
}''';

/// PR `\$number`'s review threads, a hundred after `\$after`, each with its
/// first comment's id, which REST names it by ([threadsIn]), and how the PR
/// stands ([pullIn], [standsOf]).
const pullThreadsQuery =
    '''
query PullThreads(\$owner: String!, \$name: String!, \$number: Int!,
    \$after: String) {
  repository(owner: \$owner, name: \$name) {
    pullRequest(number: \$number) {
      ...standing
      reviewThreads(first: 100, after: \$after) {
        pageInfo { hasNextPage endCursor }
        nodes { ...thread comments(first: 1) { nodes { databaseId } } }
      }
    }
  }
}
$_standing
$_thread''';

/// What each act on a PR, by its node's `\$id`, asks of GitHub, none for one
/// that isn't a PR's own move: each answers with it as it stands then ([pullIn]).
final pullActMutations = {
  for (final (act, field) in const [
    (PullRequestAct.ready, 'markPullRequestReadyForReview'),
    (PullRequestAct.draft, 'convertPullRequestToDraft'),
    (PullRequestAct.close, 'closePullRequest'),
    (PullRequestAct.reopen, 'reopenPullRequest'),
  ])
    act:
        '''
mutation PullAct(\$id: ID!) {
  done: $field(input: {pullRequestId: \$id}) {
    pullRequest { ...standing }
  }
}
$_standing''',
};

/// Asks `\$people`, `\$bots` and `\$teams` for their review of a PR, by its
/// node's `\$id`, beside those asked already ([pullIn]).
const askForReviewMutation = '''
mutation AskForReview(\$id: ID!, \$people: [String!], \$bots: [String!],
    \$teams: [String!]) {
  done: requestReviewsByLogin(input: {pullRequestId: \$id, union: true,
      userLogins: \$people, botLogins: \$bots, teamSlugs: \$teams}) {
    pullRequest { ...standing }
  }
}
$_standing''';

/// Resolves a review thread, by its node's `\$id`, and opens it again
/// ([threadDoneIn]).
const resolveThreadMutation = '''
mutation ResolveThread(\$id: ID!) {
  done: resolveReviewThread(input: {threadId: \$id}) {
    thread { ...thread }
  }
}
$_thread''';
const unresolveThreadMutation = '''
mutation UnresolveThread(\$id: ID!) {
  done: unresolveReviewThread(input: {threadId: \$id}) {
    thread { ...thread }
  }
}
$_thread''';

/// How many of the people, and of the teams, that your words find are asked.
const _peopleAtMost = 20;

/// Whom GitHub suggests for the review of PR `\$number` ([suggestedIn]).
const suggestedPeopleQuery = r'''
query SuggestedPeople($owner: String!, $name: String!, $number: Int!) {
  repository(owner: $owner, name: $name) {
    pullRequest(number: $number) {
      author { __typename login }
      suggestedReviewers {
        isAuthor isCommenter
        reviewer { login name avatarUrl }
      }
    }
  }
}''';

/// Who `\$find` finds among those with access to the repository, and its
/// organization's teams, none for one that's a person's ([foundIn]).
const foundPeopleQuery =
    '''
query FoundPeople(\$owner: String!, \$name: String!, \$number: Int!,
    \$find: String!) {
  repository(owner: \$owner, name: \$name) {
    pullRequest(number: \$number) { author { __typename login } }
    assignableUsers(first: $_peopleAtMost, query: \$find) {
      nodes { login name avatarUrl }
    }
    owner {
      __typename
      ... on Organization {
        teams(first: $_peopleAtMost, query: \$find) {
          nodes { slug name avatarUrl }
        }
      }
    }
  }
}''';

/// How [pull] stands, as a question that holds [standingParts] gives it to
/// [login], you, by its [timeline], in the shape of REST's, its last events
/// there unless given.
PullStands standsOf(
  Map<String, Object?> pull, {
  required String? login,
  List<Object?>? timeline,
}) {
  final listed = listedPullOf(pull);
  final state = switch (pull['state']) {
    'OPEN' when pull['isDraft'] == true => PullRequestState.draft,
    'OPEN' => PullRequestState.open,
    'MERGED' => PullRequestState.merged,
    'CLOSED' => PullRequestState.closed,
    _ => PullRequestState.unknown,
  };
  return (
    id: '${pull['id']}',
    updatedAt: pull['updatedAt'] as String?,
    closedAt: switch (pull['closedAt']) {
      final String at => DateTime.parse(at).toUtc(),
      _ => null,
    },
    standing: PullRequestStanding(
      state: state,
      may: _mayOf(pull, state),
      reviewers: reviewersOf(
        author: switch (listed['user']) {
          {'login': final String login} => login,
          _ => null,
        },
        timeline: timeline ?? timelineOf(pull).events,
        people: listed['requested_reviewers']! as List<Object?>,
        teams: listed['requested_teams']! as List<Object?>,
      ),
      login: login,
    ),
  );
}

/// What GitHub lets you do to [pull], in [state]. Its author, and who may
/// write to its repository, turn it into a draft and back; a review is asked
/// for by who may do more there than read it.
List<PullRequestAct> _mayOf(
  Map<String, Object?> pull,
  PullRequestState state,
) {
  final asks = switch (pull['repository']) {
    {'viewerPermission': final String permission} => permission != 'READ',
    _ => false,
  };
  final updates = pull['viewerCanUpdate'] == true;
  return switch (state) {
    PullRequestState.open || PullRequestState.draft => [
      if (updates)
        state == PullRequestState.draft
            ? PullRequestAct.ready
            : PullRequestAct.draft,
      if (pull['viewerCanClose'] == true) PullRequestAct.close,
      if (asks) PullRequestAct.ask,
    ],
    PullRequestState.closed => [
      if (pull['viewerCanReopen'] == true) PullRequestAct.reopen,
    ],
    PullRequestState.merged || PullRequestState.unknown => const [],
  };
}

/// Who's in the review of [author]'s PR, by its [timeline], oldest first, in
/// the shape of REST's (`issues/{n}/timeline`), and by those asked for it now,
/// [people] and [teams]: in the order each came into it. One whose ask was
/// taken back before they said anything isn't.
List<PullRequestReviewer> reviewersOf({
  required String? author,
  required List<Object?> timeline,
  required List<Object?> people,
  required List<Object?> teams,
}) {
  final found = <({String name, bool team}), PullRequestReviewer>{};
  void meets(
    Object? who,
    PullRequestReviewer Function(PullRequestReviewer held) as, {
    required bool team,
  }) {
    if (who is! Map<String, Object?>) return;
    if (who[team ? 'slug' : 'login'] case final String name
        when team || name != author) {
      final key = (name: name.toLowerCase(), team: team);
      final held =
          found[key] ??
          PullRequestReviewer(name: name, team: team, asked: false);
      found[key] = as(
        held.copyWith(
          avatarUrl: who['avatar_url'] as String? ?? held.avatarUrl,
        ),
      );
    }
  }

  for (final event in timeline.whereType<Map<String, Object?>>()) {
    switch (event) {
      case {'event': 'reviewed', 'submitted_at': final String at}:
        final said = reviewSaid('${event['state']}');
        meets(
          event['user'],
          (held) => _stands(held.said, over: said)
              ? held
              : held.copyWith(said: said, saidAt: DateTime.parse(at).toUtc()),
          team: false,
        );
      case {'event': 'review_requested', 'created_at': final String at}:
        final asked = DateTime.parse(at).toUtc();
        for (final (who, team) in [
          (event['requested_reviewer'], false),
          (event['requested_team'], true),
        ]) {
          meets(who, (held) => held.copyWith(askedAt: asked), team: team);
        }
    }
  }
  for (final (asked, team) in [(people, false), (teams, true)]) {
    for (final who in asked) {
      meets(who, (held) => held.copyWith(asked: true), team: team);
    }
  }
  return [
    for (final each in found.values)
      if (each.asked)
        each
      else if (each.said != null)
        each.copyWith(askedAt: null),
  ];
}

/// Whether someone's [said] stands over what they said after it: an approval,
/// or changes requested, over a comment, as GitHub shows it.
bool _stands(ReviewTalkState? said, {required ReviewTalkState over}) =>
    over == ReviewTalkState.commented &&
    (said == ReviewTalkState.approved ||
        said == ReviewTalkState.changesRequested);

/// A review's verdict by GitHub's [word] for it, in either API's case.
ReviewTalkState reviewSaid(String word) => switch (word.toLowerCase()) {
  'approved' => ReviewTalkState.approved,
  'changes_requested' => ReviewTalkState.changesRequested,
  'commented' => ReviewTalkState.commented,
  'dismissed' => ReviewTalkState.dismissed,
  _ => ReviewTalkState.unknown,
};

/// How a review thread stands on GitHub: its node's [id], whether it's
/// [resolved], by whom, and whether GitHub lets you resolve it, or open it
/// again once it is.
typedef ThreadStands = ({String id, bool resolved, String? by, bool canMove});

ThreadStands? _threadOf(Object? node) => switch (node) {
  {'id': final String id, 'isResolved': final bool resolved} => (
    id: id,
    resolved: resolved,
    by: switch (node['resolvedBy']) {
      {'login': final String login} when resolved => login,
      _ => null,
    },
    canMove: node[resolved ? 'viewerCanUnresolve' : 'viewerCanResolve'] == true,
  ),
  _ => null,
};

/// The PR of [data], what a question of these answers, or what you did to it
/// ([pullActMutations], [askForReviewMutation]), for [standsOf]; null for one
/// GitHub doesn't find, or an answer that doesn't say.
Map<String, Object?>? pullIn(Map<String, Object?> data) =>
    switch (data['done']) {
      {'pullRequest': final Map<String, Object?> pull} => pull,
      _ => foundIn(data, 'pullRequest'),
    };

/// The review threads of [data], [pullThreadsQuery]'s answer, each by its
/// first comment's id, and where the next page starts, null for the last.
({Map<int, ThreadStands> threads, String? after}) threadsIn(
  Map<String, Object?> data,
) {
  final page = pullIn(data)?['reviewThreads'];
  return (
    threads: {
      if (page case {'nodes': final List<Object?> nodes})
        for (final node in nodes)
          if (node case {
            'comments': {'nodes': [{'databaseId': final int id}, ...]},
          })
            id: ?_threadOf(node),
    },
    after: switch (page) {
      {'pageInfo': {'hasNextPage': true, 'endCursor': final String cursor}} =>
        cursor,
      _ => null,
    },
  );
}

/// How the thread stands that [data] answers what you did to it with; null for
/// an answer that doesn't say.
ThreadStands? threadDoneIn(Map<String, Object?> data) => switch (data['done']) {
  {'thread': final Object? thread} => _threadOf(thread),
  _ => null,
};

/// Whom you can ask for a review, as [data] gives them, [suggestedPeopleQuery]'s
/// answer or [foundPeopleQuery]'s: people, then teams, its author aside.
List<PullRequestPerson> peopleIn(Map<String, Object?> data) {
  final pull = pullIn(data);
  final author = switch (pull?['author']) {
    {'login': final String login} => login,
    _ => null,
  };
  List<Map<String, Object?>> nodesOf(Object? list) => [
    if (list case {'nodes': final List<Object?> nodes})
      ...nodes.whereType<Map<String, Object?>>(),
  ];
  PullRequestPerson? personOf(
    Object? who, {
    bool team = false,
    bool changedFiles = false,
    bool commented = false,
  }) => switch (who) {
    final Map<String, Object?> who
        when who[team ? 'slug' : 'login'] is String &&
            (team || who['login'] != author) =>
      PullRequestPerson(
        name: who[team ? 'slug' : 'login']! as String,
        team: team,
        called: switch (who['name']) {
          final String called when called.trim().isNotEmpty => called,
          _ => null,
        },
        avatarUrl: who['avatarUrl'] as String?,
        changedFiles: changedFiles,
        commented: commented,
      ),
    _ => null,
  };
  return [
    for (final each in pull?['suggestedReviewers'] as List? ?? const [])
      if (each case final Map<String, Object?> each)
        ?personOf(
          each['reviewer'],
          changedFiles: each['isAuthor'] == true,
          commented: each['isCommenter'] == true,
        ),
    for (final who in nodesOf(foundIn(data, 'assignableUsers'))) ?personOf(who),
    for (final who in nodesOf(foundIn(data, 'owner')?['teams']))
      ?personOf(who, team: true),
  ];
}
