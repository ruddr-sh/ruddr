import 'graphql_answers.dart';

/// The PRs, issues and commits of [repository], by its full name, as GitHub's
/// GraphQL holds them (S720), from what the fake holds of them in REST's
/// shapes, so both of its APIs answer of the same ones: [pulls], open or
/// closed, and [issues], by their numbers; what [list] gives at a path under the repository, as
/// `issues/7/timeline`; a head's check [runs] and commit [statuses]; and the
/// commits of a [branch], by its full name, the newest first, each with its
/// parents (S970). What GitHub lets you do there is [lets], and how each PR's
/// review [threads] stand, by its number (S1006). [you] opened those whose author
/// has that login, and a PR closes the issues that [issueOf] finds in any repository,
/// this one's [issues] alone where it isn't given (S1027).
Map<String, Object?> graphqlRepository({
  required String repository,
  required Map<int, Map<String, Object?>> pulls,
  required Map<String, Object?>? Function(int number) issue,
  required List<Object?> Function(String path) list,
  required List<Object?> Function(String head) runs,
  required List<Object?> Function(String head) statuses,
  required List<({String sha, List<String> parents})>? Function(String name)
  branch,
  GitHubLets lets = const GitHubLets(),
  List<Map<String, Object?>> Function(int number)? threads,
  String? you,
  Map<String, Object?>? Function(String repository, int number)? issueOf,
}) {
  final asked = <int, Map<String, Object?>>{
    for (final MapEntry(key: number, value: pull) in pulls.entries)
      number: graphqlPull(
        number,
        pull,
        repository: repository,
        list: list,
        runs: runs,
        statuses: statuses,
        lets: lets,
        threads: () => threads?.call(number) ?? const [],
        you: you,
        issueOf: issueOf ?? (_, number) => issue(number),
      ),
  };
  final open = [
    for (final number in pulls.keys.toList()..sort((a, b) => b - a))
      if (pulls[number]!['state'] != 'closed') asked[number],
  ];
  return {
    '__typename': 'Repository',
    'pullRequests': (Map<String, Object?> args) => connectionOf(open, args),
    'pullRequest': (Map<String, Object?> args) => asked[args['number']],
    'issueOrPullRequest': (Map<String, Object?> args) =>
        asked[args['number']] ??
        _issue(issue(args['number']! as int), you: you),
    'object': (Map<String, Object?> args) =>
        _commit(args['oid']! as String, runs: runs, statuses: statuses),
    'ref': (Map<String, Object?> args) =>
        switch (branch(args['qualifiedName']! as String)) {
          final commits? => {
            '__typename': 'Ref',
            'target': {
              ..._commit(commits.first.sha, runs: runs, statuses: statuses),
              'history': (Map<String, Object?> args) => connectionOf([
                for (final (:sha, :parents) in commits)
                  {
                    ..._commit(sha, runs: runs, statuses: statuses),
                    'parents': (Map<String, Object?> args) => connectionOf([
                      for (final parent in parents)
                        {'__typename': 'Commit', 'oid': parent},
                    ], args),
                  },
              ], args),
            },
          },
          null => null,
        },
  };
}

/// What GitHub lets a login do in a repository (S1006): its [permission] there,
/// as GraphQL names it, and whether it may change a PR, close one, open one
/// again, and resolve its threads, each true unless given.
final class GitHubLets {
  const GitHubLets({
    this.permission = 'WRITE',
    this.update = true,
    this.close = true,
    this.reopen = true,
    this.resolve = true,
  });

  final String permission;
  final bool update;
  final bool close;
  final bool reopen;
  final bool resolve;
}

/// PR [number] of [repository] as GraphQL holds it, from its shape in REST,
/// [pull], whose base may leave its repository's name out, and what
/// [graphqlRepository] takes: its node's id is `PR_<number>`.
Map<String, Object?> graphqlPull(
  int number,
  Map<String, Object?> pull, {
  required String repository,
  required List<Object?> Function(String path) list,
  required List<Object?> Function(String head) runs,
  required List<Object?> Function(String head) statuses,
  required GitHubLets lets,
  required List<Map<String, Object?>> Function() threads,
  String? you,
  Map<String, Object?>? Function(String repository, int number)? issueOf,
}) {
  final closed = pull['state'] == 'closed';
  final merged = pull['merged_at'] != null || pull['merged'] == true;
  final head = (pull['head']! as Map)['sha']! as String;
  final base = pull['base']! as Map<String, Object?>;
  final its = (base['repo']! as Map)['full_name'] as String? ?? repository;
  final requests = [
    for (final user in pull['requested_reviewers'] as List? ?? const [])
      {
        '__typename': 'ReviewRequest',
        'requestedReviewer': _actor(user, 'User'),
      },
    for (final team in pull['requested_teams'] as List? ?? const [])
      {
        '__typename': 'ReviewRequest',
        'requestedReviewer': {
          '__typename': 'Team',
          'slug': (team as Map)['slug'],
          'avatarUrl': team['avatar_url'],
        },
      },
  ];
  return {
    '__typename': 'PullRequest',
    'id': 'PR_$number',
    'number': number,
    'state': merged
        ? 'MERGED'
        : closed
        ? 'CLOSED'
        : 'OPEN',
    'closedAt': pull['closed_at'],
    'viewerCanUpdate': lets.update,
    'viewerCanClose': lets.close && !closed,
    'viewerCanReopen': lets.reopen && closed && !merged,
    'repository': {
      '__typename': 'Repository',
      'viewerPermission': lets.permission,
    },
    'suggestedReviewers': [
      for (final suggested in pull['suggested'] as List? ?? const [])
        {'__typename': 'SuggestedReviewer', ...suggested as Map},
    ],
    'reviewThreads': (Map<String, Object?> args) =>
        connectionOf(threads(), args),
    'viewerDidAuthor': you != null && (pull['user'] as Map?)?['login'] == you,
    'closingIssuesReferences': (Map<String, Object?> args) => connectionOf([
      for (final (:repository, :number) in _closedBy(pull, of: its))
        if (issueOf?.call(repository, number) case final issue?
            when !issue.containsKey('pull_request'))
          {
            ..._issue(issue, you: you)!,
            'repository': {
              '__typename': 'Repository',
              'nameWithOwner': repository,
            },
          },
    ], args),
    'title': pull['title'],
    'body': pull['body'] ?? '',
    'isDraft': pull['draft'] ?? false,
    'createdAt': pull['created_at'],
    'updatedAt': pull['updated_at'],
    'authorAssociation': pull['author_association'],
    'author': _actor(pull['user'], 'User'),
    'headRefOid': head,
    'headRefName': (pull['head']! as Map)['ref'],
    'headRepository': switch ((pull['head']! as Map)['repo']) {
      {'full_name': final String name} => {
        '__typename': 'Repository',
        'nameWithOwner': name,
      },
      _ => null,
    },
    'baseRefName': base['ref'],
    'baseRepository': {
      '__typename': 'Repository',
      'nameWithOwner': its,
      'url': (base['repo']! as Map)['clone_url'],
      'defaultBranchRef': {'__typename': 'Ref', 'name': 'main'},
    },
    'reviewRequests': (Map<String, Object?> args) =>
        connectionOf(requests, args),
    'reviews': (Map<String, Object?> args) => connectionOf([
      for (final review in list('pulls/$number/reviews'))
        if (review case {
          'state': final String state,
        } when (args['states'] ?? state) == state)
          {
            '__typename': 'PullRequestReview',
            'author': _actor((review as Map)['user'], 'User'),
          },
    ], args),
    'timelineItems': (Map<String, Object?> args) => connectionOf([
      for (final event in list('issues/$number/timeline'))
        if (_event(event! as Map<String, Object?>) case (
          :final type,
          :final of,
        ) when (args['itemTypes']! as List).contains(type))
          of,
    ], args),
    'files': (Map<String, Object?> args) => connectionOf([
      for (final file in list('pulls/$number/files'))
        if (file case final Map<String, Object?> file)
          {
            '__typename': 'PullRequestChangedFile',
            'path': file['filename'],
            'additions': file['additions'],
            'deletions': file['deletions'],
            'changeType': switch (file['status']) {
              'added' => 'ADDED',
              'removed' => 'DELETED',
              'renamed' => 'RENAMED',
              _ => 'MODIFIED',
            },
          },
    ], args),
    'commits': (Map<String, Object?> args) => connectionOf([
      {
        '__typename': 'PullRequestCommit',
        'commit': _commit(head, runs: runs, statuses: statuses),
      },
    ], args),
  };
}

/// [user] as GraphQL names an actor, of type [type] unless REST's login says
/// it's a bot's, which GraphQL gives without its `[bot]`; Copilot, REST's
/// name for both of its, is its reviewer's in a [type] of that, else its
/// agent's.
Map<String, Object?>? _actor(Object? user, String type) => switch (user) {
  {'login': 'Copilot'} => {
    '__typename': 'Bot',
    'login': type == 'Reviewer'
        ? 'copilot-pull-request-reviewer'
        : 'copilot-swe-agent',
    'avatarUrl': (user as Map)['avatar_url'],
  },
  {'login': final String login} when login.endsWith('[bot]') => {
    '__typename': 'Bot',
    'login': login.substring(0, login.length - '[bot]'.length),
    'avatarUrl': (user as Map)['avatar_url'],
  },
  {'login': final String login} => {
    '__typename': 'User',
    'login': login,
    'avatarUrl': (user as Map)['avatar_url'],
  },
  _ => null,
};

/// REST's timeline [event] as GraphQL gives it, with the kind a question
/// asks it by; null for one no row reads.
({String type, Map<String, Object?> of})? _event(Map<String, Object?> event) {
  Map<String, Object?>? commitOf(Object? sha) =>
      sha == null ? null : {'__typename': 'Commit', 'oid': sha};
  return switch (event['event']) {
    'reviewed' => (
      type: 'PULL_REQUEST_REVIEW',
      of: {
        '__typename': 'PullRequestReview',
        'author': _actor(event['user'], 'Reviewer'),
        'state': '${event['state']}'.toUpperCase(),
        'submittedAt': event['submitted_at'],
        'commit': commitOf(event['commit_id']),
      },
    ),
    'commented' => (
      type: 'ISSUE_COMMENT',
      of: {
        '__typename': 'IssueComment',
        'author': _actor(event['user'], 'User'),
        'createdAt': event['created_at'],
      },
    ),
    'committed' => (
      type: 'PULL_REQUEST_COMMIT',
      of: {
        '__typename': 'PullRequestCommit',
        'commit': {
          '__typename': 'Commit',
          'oid': event['sha'],
          'committedDate': (event['committer']! as Map)['date'],
          'author': {
            '__typename': 'GitActor',
            'name': (event['author']! as Map)['name'],
            'email': (event['author']! as Map)['email'],
          },
        },
      },
    ),
    'head_ref_force_pushed' => (
      type: 'HEAD_REF_FORCE_PUSHED_EVENT',
      of: {
        '__typename': 'HeadRefForcePushedEvent',
        'actor': _actor(event['actor'], 'User'),
        'createdAt': event['created_at'],
        'afterCommit': commitOf(event['commit_id']),
      },
    ),
    'review_requested' => (
      type: 'REVIEW_REQUESTED_EVENT',
      of: {
        '__typename': 'ReviewRequestedEvent',
        'createdAt': event['created_at'],
        'requestedReviewer': event['requested_team'] == null
            ? _actor(event['requested_reviewer'], 'Reviewer')
            : {
                '__typename': 'Team',
                'slug': (event['requested_team']! as Map)['slug'],
                'avatarUrl': (event['requested_team']! as Map)['avatar_url'],
              },
      },
    ),
    'reopened' => (
      type: 'REOPENED_EVENT',
      of: {'__typename': 'ReopenedEvent', 'createdAt': event['created_at']},
    ),
    _ => null,
  };
}

/// The commit [head], its checks counted by their states, as its roll-up
/// counts them, none for a head with none, and its check runs in a suite for
/// each app that ran some.
Map<String, Object?> _commit(
  String head, {
  required List<Object?> Function(String head) runs,
  required List<Object?> Function(String head) statuses,
}) {
  final checks = runs(head).cast<Map<String, Object?>>();
  final contexts = statuses(head).cast<Map<String, Object?>>();
  String stateOf(Map<String, Object?> run) =>
      '${run['status'] == 'completed' ? run['conclusion'] : run['status']}'
          .toUpperCase();
  List<Map<String, Object?>> counted(String type, Iterable<String> states) {
    final counts = <String, int>{};
    for (final state in states) {
      counts[state] = (counts[state] ?? 0) + 1;
    }
    return [
      for (final MapEntry(key: state, value: count) in counts.entries)
        {'__typename': type, 'state': state, 'count': count},
    ];
  }

  final apps = <Object?, List<Map<String, Object?>>>{};
  for (final run in checks) {
    (apps[(run['app'] as Map?)?['slug']] ??= []).add(run);
  }
  return {
    '__typename': 'Commit',
    'oid': head,
    'statusCheckRollup': checks.isEmpty && contexts.isEmpty
        ? null
        : {
            '__typename': 'StatusCheckRollup',
            'contexts': (Map<String, Object?> args) => {
              '__typename': 'StatusCheckRollupContextConnection',
              'checkRunCount': checks.length,
              'checkRunCountsByState': counted('CheckRunStateCount', [
                for (final run in checks) stateOf(run),
              ]),
              'statusContextCount': contexts.length,
              'statusContextCountsByState': counted('StatusContextStateCount', [
                for (final status in contexts)
                  '${status['state']}'.toUpperCase(),
              ]),
            },
          },
    'status': contexts.isEmpty
        ? null
        : {
            '__typename': 'Status',
            'contexts': [
              for (final status in contexts)
                {
                  '__typename': 'StatusContext',
                  'context': status['context'],
                  'state': '${status['state']}'.toUpperCase(),
                  'createdAt': status['updated_at'] ?? status['created_at'],
                },
            ],
          },
    'checkSuites': (Map<String, Object?> args) => connectionOf([
      for (final suite in apps.values)
        {
          '__typename': 'CheckSuite',
          'checkRuns': (Map<String, Object?> args) => connectionOf([
            for (final run in suite)
              if (((args['filterBy']! as Map)['conclusions']! as List).contains(
                stateOf(run),
              ))
                {
                  '__typename': 'CheckRun',
                  'name': run['name'],
                  'status': 'COMPLETED',
                  'conclusion': stateOf(run),
                  'completedAt': run['completed_at'],
                },
          ], args),
        },
    ], args),
  };
}

/// The words GitHub reads in a PR's description as closing an issue.
final _closing = RegExp(
  r'\b(?:close[sd]?|fix(?:e[sd])?|resolve[sd]?)\b:?\s+'
  r'(?:(?:https?://github\.com/)?([\w.-]+)/([\w.-]+)(?:#|/issues/))?#?(\d+)\b',
  caseSensitive: false,
);

/// The issues that [pull], a PR [of] that repository, closes, as GitHub has it:
/// those its description says that it closes, where it goes into the default
/// branch, and those linked by hand, its `linked_issues`, each as
/// `owner/name#5`; each once.
Set<({String repository, int number})> _closedBy(
  Map<String, Object?> pull, {
  required String of,
}) {
  final base = pull['base']! as Map<String, Object?>;
  return {
    if (base['ref'] == 'main')
      for (final match in _closing.allMatches('${pull['body'] ?? ''}'))
        // `#` comes before the number unless an issue's address names it.
        if (match[1] != null || match[0]!.contains('#'))
          (
            repository: match[1] == null ? of : '${match[1]}/${match[2]}',
            number: int.parse(match[3]!),
          ),
    for (final linked in pull['linked_issues'] as List? ?? const [])
      if ('$linked'.split('#') case [final repository, final number])
        (repository: repository, number: int.parse(number)),
  };
}

Map<String, Object?>? _issue(
  Map<String, Object?>? issue, {
  required String? you,
}) => issue == null
    ? null
    : {
        '__typename': issue.containsKey('pull_request')
            ? 'PullRequest'
            : 'Issue',
        'number': issue['number'],
        'title': issue['title'],
        'state': '${issue['state']}'.toUpperCase(),
        'createdAt': issue['created_at'],
        'closedAt': issue['closed_at'],
        'viewerDidAuthor':
            you != null && (issue['user'] as Map?)?['login'] == you,
        'comments': {
          '__typename': 'IssueCommentConnection',
          'totalCount': issue['comments'],
        },
        'labels': (Map<String, Object?> args) => connectionOf([
          for (final label in issue['labels'] as List? ?? const [])
            {'__typename': 'Label', 'name': (label as Map)['name']},
        ], args),
      };
