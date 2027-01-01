import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:ruddr_server/src/github/github_client.dart';
import 'package:test/test.dart';

import '../../support/put_executables.dart' show putExecutable;
import '../../support/scratch_files.dart' show takeAway;
import 'graphql_answers.dart';
import 'graphql_pulls.dart';

/// A request the fake GitHub got: its method, its path with its query, its
/// headers, their names in lower case, and its body as it came.
typedef GitHubRequest = ({
  String method,
  String path,
  Map<String, String> headers,
  String body,
});

/// An issue posted to the fake GitHub (S150): its repository, as
/// `owner/name`, its number there, and the title and body it was posted
/// with.
typedef PostedToGitHub = ({
  String repository,
  int number,
  String title,
  String body,
});

/// A post's words as they were written, for what posts them with no
/// project beside it to name the files in them (L645).
Future<String> asWritten(String words) async => words;

/// GitHub's REST API on a loopback port of its own, with made-up content in
/// GitHub's shapes (S60), answering as GitHub did in S60's probe
/// (`docs/probes/s60-probe.txt`):
///
/// - Every answer to a token it accepts carries the rate limit's headers,
///   of the hour it counts in: REST's calls ([remaining]), or GraphQL's
///   points ([points]; S724), one a question here, or a question about PRs'
///   as GitHub counts it (S720). A 200 or a 404 of REST's
///   uses one call and a 304 none; with none left, it answers 403 with
///   GitHub's message. With no point left, GraphQL answers 200 with no data
///   and an error of type `RATE_LIMITED`, or as [spentType] spells it.
/// - Another token, or none, gets 401 Bad credentials, with no rate limit's
///   headers.
/// - Each answer has an ETag over its body; If-None-Match with it answers
///   304. A resource put with [put] or [putList] also honours
///   If-Modified-Since; the notifications ignore it.
/// - `/notifications` lists [threads], the latest `updated_at` first, the
///   unread ones only unless `all=true`, `per_page` (50 at most) a page,
///   with GitHub's Link and X-Poll-Interval. Their 304 carries no Link.
/// - A list put with [putList] pages as GitHub's other lists do, `per_page`
///   (30 by default, 100 at most) a page, its Link on a 304 too (the
///   server-reviewer's probe of a public repository's comments, S60).
/// - `POST /repos/{o}/{r}/issues` with a JSON `title` and `body` makes the
///   repository's next issue, kept in [issues], and answers 201 with its
///   `number` and `html_url`, as GitHub does (S150).
/// - Post review's writes (S258; github.md, What Post sends) answer as
///   GitHub documents them, with made-up ids: `POST …/pulls/{n}/reviews`
///   and `…/reviews/{id}/events` 200 with the review's `id`, `state` and
///   `html_url`, `…/comments/{id}/replies` 201 with the reply's `id` and
///   `html_url`, and Add single comment's `…/pulls/{n}/comments` (S516)
///   201 with the comment, its review its own. [writes] lists them, and
///   the PR's lists hold what they wrote, as GitHub's do. A comment on an
///   issue, `POST …/issues/{n}/comments` (S569), answers 201 with it, taken
///   into the issue's comments, the issue's `comments` and `updated_at`
///   moving with it, one put with [putRepoIssue] too (S985).
///   [loseNextAnswer] loses one's answer.
/// - A compare put with [putCompare] pages its `commits` as GitHub's
///   compare does (S374's probe of a public PR's force pushes): the
///   compare's object on every page, `per_page` of its commits on each,
///   with GitHub's Link.
/// - `/user/starred/{o}/{r}` answers a GET 204 when [stars] holds the
///   repository and 404 when it doesn't, with no body, and a PUT 204, which
///   stars it; 411 for a PUT that names no length, as GitHub asks one of
///   zero (S642).
/// - A repository put with [putRepository] answers `GET /repos/{o}/{r}`
///   with its `full_name`, whether it's a `fork`, and its `parent` for one,
///   as GitHub does (S673). `POST /graphql` asking two repositories' open
///   PRs' `totalCount`s, as `source` and `fork`, answers [openPulls]'
///   counts, one it doesn't hold a null repository and an error, `NOT_FOUND`
///   or, for one of [ssoRepositories], `FORBIDDEN`.
/// - `POST /graphql` answers a PR's `reviewThreads`, their first comments
///   and whether each is resolved, from [resolvedThreads]; what [login] does
///   to a PR, or to one of its threads (S1006), changing what's put of it, by
///   what it [lets] them; and force
///   pushes' events by their node ids, `nodes(ids:)`, with their old heads
///   and new ones, from [forcePushes], an id it doesn't hold a null node
///   and an error, as GitHub answers one (S374).
/// - A repository's issues put with [putRepoIssue] (S579) answer as
///   GitHub's issues endpoints do: `GET …/issues?state=all&since=…` lists
///   those updated at or after `since`, the open PRs of its list
///   ([putList] of `…/pulls`) among them, those it no longer holds closed,
///   and an issue put alone at its own path, as last put (S720), the least
///   recently updated first with `direction=asc`;
///   `GET …/issues/comments?since=…` their comments written or edited
///   since, each with its `issue_url`; `GET …/issues/{n}/comments` one's
///   own; and GraphQL's `issues(states: OPEN …)`, 100 a page, the most
///   recently updated first, each with its first 100 comments. GraphQL
///   finds no repository that holds none, nor [putRepository]'s, as
///   GitHub answers one you can't read: a null `repository` and its
///   NOT_FOUND.
/// - A question of a named operation (S720), as `query PullParts`, is
///   answered with what it asks alone, of the PRs, the issues and the
///   checks put for REST's paths, so both of GitHub's APIs answer of the
///   same ones ([graphqlRepository]); and of the branches put with
///   [putBranch].
/// - A job's log put with [putLog] (S970) answers with where its file is, by
///   an address that opens it, on what stands for GitHub's storage: there the
///   text goes to whoever has the address, and a call with a token of GitHub's
///   is refused, as the storage refuses one it doesn't know. One deleted with
///   [deleteLog] answers 410, as GitHub does, and one never put 404.
/// - What's put with a `body_html` has it only for a read that asks for the
///   words as GitHub draws them (S1037), as GitHub gives it; and a picture put
///   with [putPicture] is at its own address, which opens it to whoever has it,
///   as a log's does.
///
/// Gone after the test or group that started it.
final class FakeGitHub {
  FakeGitHub._(this._server, {required this.token, required this.login})
    : api = Uri(
        scheme: 'http',
        host: _server.address.host,
        port: _server.port,
      ) {
    _server.listen(_answer);
  }

  /// Starts a fake that takes [token] as the login of [login].
  static Future<FakeGitHub> start({
    required String token,
    required String login,
  }) async {
    final fake = FakeGitHub._(
      await HttpServer.bind(InternetAddress.loopbackIPv4, 0),
      token: token,
      login: login,
    );
    addTearDown(fake.close);
    return fake;
  }

  final HttpServer _server;

  /// Where it answers, as a client's `api`.
  final Uri api;

  /// The token it takes; any other gets 401.
  String token;

  /// The login `/user` names.
  String login;

  /// Every request it got, in order.
  final requests = <GitHubRequest>[];

  /// How many PRs each repository has open, by its `owner/name`, as
  /// GraphQL counts them (S673).
  final openPulls = <String, int>{};

  /// The repositories, by their `owner/name`, whose organization asks for
  /// its SSO, which the token hasn't been through: GraphQL refuses them
  /// (S673).
  final ssoRepositories = <String>{};

  /// The teams [login] is in, by their organization, each by its slug with
  /// the slugs of those above it, as GraphQL gives them (S876).
  final teams = <String, Map<String, List<String>>>{};

  /// The notifications, in any order.
  final threads = <Map<String, Object?>>[];

  /// What [login] starred, each as `owner/name` (S642).
  final stars = <String>{};

  /// The issues posted, in order.
  final issues = <PostedToGitHub>[];

  /// Each answer's status, in the order it answered: the request's method
  /// and path with its query.
  final answered = <({String method, String path, int status})>[];

  /// Whether each review thread of a PR is resolved, by its first
  /// comment's id, by the PR, as `acme/rocket-sled#7` (S258), as GraphQL's
  /// `reviewThreads` reads them: open for one of its comments' that isn't here.
  final resolvedThreads = <String, Map<int, bool>>{};

  /// Who resolved each of those that are, [login] unless given (S1006).
  final resolvers = <String, Map<int, String>>{};

  /// What it lets [login] do (S1006): each unless given.
  GitHubLets lets = const GitHubLets();

  /// The people that a repository's `assignableUsers` finds by their login or
  /// their name, and the teams its organization's `teams` finds by theirs,
  /// each by its login or its slug with that name (S1006).
  final people = <String, String?>{};
  final teamsFound = <String, String>{};

  /// Each force push's old head and new one, by its event's node id
  /// (S374), as GraphQL's `HeadRefForcePushedEvent` reads them: a null old
  /// head for one GitHub no longer holds.
  final forcePushes = <String, ({String? before, String after})>{};

  /// Each repository's issues as [putRepoIssue] put them, by `owner/name`
  /// and number: the issue, as REST gives one, and its comments, oldest
  /// first.
  final _repoIssues =
      <
        String,
        Map<
          int,
          ({Map<String, Object?> issue, List<Map<String, Object?>> comments})
        >
      >{};

  /// Puts [issue] in [repository], as REST gives one, with [comments], as
  /// REST gives them, oldest first, in place of what it held of it: the
  /// issues endpoints and GraphQL's open issues answer from them (S579).
  void putRepoIssue(
    String repository,
    Map<String, Object?> issue, {
    List<Map<String, Object?>> comments = const [],
  }) {
    final number = issue['number']! as int;
    (_repoIssues[repository] ??= {})[number] = (
      issue: issue,
      comments: [
        for (final comment in comments)
          {
            ...comment,
            'issue_url':
                'https://api.github.com/repos/$repository/issues/$number',
          },
      ],
    );
  }

  /// How many requests it got for [path], with any query, by [method].
  int callsTo(String path, {String method = 'GET'}) => [
    for (final request in requests)
      if (request.method == method &&
          (request.path == path || request.path.startsWith('$path?')))
        request,
  ].length;

  /// The questions it got of the operation [name], as `PullParts`, in order
  /// (S720).
  List<GitHubRequest> questions(String name) => [
    for (final request in requests)
      if (_named(request.path, request.body) == '/graphql#$name') request,
  ];

  /// The PRs that the question [body] holds asks, by their numbers.
  static List<int> _pullsIn(String body) => pullsAskedBy(
    (jsonDecode(body) as Map<String, Object?>)['query'] as String? ?? '',
  );

  /// The PRs each question of the operation [name] asked, by their numbers,
  /// in order (S720), past the first [past] requests.
  List<List<int>> pullsAsked(String name, {int past = 0}) => [
    for (final request in requests.skip(past))
      if (_named(request.path, request.body) == '/graphql#$name')
        _pullsIn(request.body),
  ];

  /// The repository of each question of the operation [name], as `owner/name`, in
  /// order (S1034).
  List<String> repositoriesAsked(String name) => [
    for (final request in questions(name))
      if (jsonDecode(request.body) case {
        'variables': {'owner': final String owner, 'name': final String name},
      })
        '$owner/$name',
  ];

  /// [path], or for a question of a named operation, `/graphql#` and its
  /// name, as [answerNext] and [holdsOnly] tell one from another.
  static String _named(String path, String body) {
    if (path != '/graphql') return path;
    final name = operationOf(
      (jsonDecode(body) as Map<String, Object?>)['query'] as String? ?? '',
    );
    return name == null ? path : '$path#$name';
  }

  /// Which questions GitHub stops, by their operation's name and the PRs they
  /// ask, answering 502, as it stops one too large for it (S720); none unless
  /// given.
  bool Function(String name, List<int> pulls)? stops;

  /// Each repository's PRs that its list held once and holds no longer, by
  /// their numbers: closed, last updated as the list without them was.
  final _closedPulls = <String, Map<int, Map<String, Object?>>>{};

  /// [repository]'s PRs, by their numbers, as its list holds them, and those
  /// closed since.
  Map<int, Map<String, Object?>> _pullsOf(String repository) => {
    ...?_closedPulls[repository],
    for (final pull in _lists['/repos/$repository/pulls']?.items ?? const [])
      if (pull case {'number': final int number})
        number: pull as Map<String, Object?>,
  };

  /// [repository]'s PRs put alone at `…/pulls/{n}`, as a review reads one, by
  /// their numbers (S1006).
  Map<int, Map<String, Object?>> _pullsAlone(String repository) {
    final alone = RegExp('^/repos/$repository/pulls/(\\d+)\$');
    return {
      for (final MapEntry(key: path, value: held) in _resources.entries)
        if (alone.firstMatch(path)?[1] case final number?)
          int.parse(number): jsonDecode(held.body) as Map<String, Object?>,
    };
  }

  /// [repository]'s PRs, by their numbers: as its list holds them, else as they're
  /// put alone; and one put alone as closed as it is there, which says how and when
  /// it ended, where the list only let it go (S1027).
  Map<int, Map<String, Object?>> _pullsHeld(String repository) {
    final alone = _pullsAlone(repository);
    return {
      ...alone,
      ..._pullsOf(repository),
      for (final MapEntry(key: number, value: pull) in alone.entries)
        if (pull['state'] == 'closed') number: pull,
    };
  }

  /// Changes PR [number] of [repository] by [change], wherever it's put, and
  /// moves its `updated_at` to now, as what's done to one there does (S1006): to
  /// a second past the one it had where that's later, as GitHub tells a move by
  /// that second alone, and the tests' moves come faster than anybody's.
  void movePull(
    String repository,
    int number,
    Map<String, Object?> Function(Map<String, Object?> pull) change,
  ) {
    final alone = '/repos/$repository/pulls/$number';
    var at = DateTime.now().toUtc();
    for (final pull in [
      if (_resources[alone] case final held?)
        jsonDecode(held.body) as Map<String, Object?>,
      ...?_lists['/repos/$repository/pulls']?.items
          .cast<Map<String, Object?>>()
          .where((pull) => pull['number'] == number),
      ?_closedPulls[repository]?[number],
    ]) {
      final next = DateTime.tryParse(
        '${pull['updated_at']}',
      )?.add(const Duration(seconds: 1));
      if (next != null && next.isAfter(at)) at = next;
    }
    Map<String, Object?> moved(Map<String, Object?> pull) => {
      ...change(pull),
      'updated_at': _timeOf(at),
    };
    if (_resources[alone] case final held?) {
      put(
        alone,
        moved(jsonDecode(held.body) as Map<String, Object?>),
        modified: at,
      );
    }
    final path = '/repos/$repository/pulls';
    final listed = _lists[path]?.items.cast<Map<String, Object?>>();
    final pull = listed?.where((pull) => pull['number'] == number).firstOrNull;
    if (listed != null && pull != null) {
      final now = moved(pull);
      if (now['state'] == 'closed') {
        putList(path, [...listed.where((each) => each != pull)], modified: at);
        _closedPulls[repository]![number] = now;
      } else {
        _lists[path] = (
          items: [for (final each in listed) each == pull ? now : each],
          modified: at,
        );
      }
    } else if (_closedPulls[repository]?[number] case final closed?) {
      final now = moved(closed);
      if (now['state'] == 'closed') {
        _closedPulls[repository]![number] = now;
      } else {
        _closedPulls[repository]!.remove(number);
        _listed(path, (items) => [...items, now]);
      }
    }
  }

  /// [repository]'s issue put alone at `…/issues/[number]`, last updated as
  /// it was put, when that's later than it says; null for none.
  Map<String, Object?>? _issueAlone(String repository, int number) {
    final held = _resources['/repos/$repository/issues/$number'];
    if (held == null) return null;
    final issue = jsonDecode(held.body);
    if (issue is! Map<String, Object?>) return null;
    final at = DateTime.tryParse('${issue['updated_at']}');
    return {
      ...issue,
      if (at == null || at.isBefore(held.modified))
        'updated_at': gitHubTime(held.modified),
    };
  }

  /// [repository]'s issues, by their numbers, and its PRs as its issues' list
  /// gives each, with a `pull_request` (S720).
  Map<int, Map<String, Object?>> _issuesAndPullsOf(String repository) {
    final alone = RegExp(
      '^/repos/$repository/issues/'
      r'(\d+)$',
    );
    return {
      for (final path in _resources.keys)
        if (alone.firstMatch(path) case final match?)
          int.parse(match[1]!): ?_issueAlone(repository, int.parse(match[1]!)),
      for (final MapEntry(key: number, value: held)
          in (_repoIssues[repository] ?? const {}).entries)
        number: held.issue,
      for (final MapEntry(key: number, value: pull) in _pullsOf(
        repository,
      ).entries)
        number: {
          for (final field in const [
            'number',
            'title',
            'user',
            'body',
            'draft',
            'created_at',
            'updated_at',
            'author_association',
          ])
            field: pull[field],
          'state': pull['state'] ?? 'open',
          'comments': 0,
          'labels': const <Object?>[],
          'pull_request': {'html_url': pull['html_url']},
        },
    };
  }

  /// The answer to a read of a repository's issues put with [putRepoIssue]
  /// at [uri]: its list since, its PRs among them, its comments since, or
  /// one's comments; null for none of them.
  ({String body, DateTime modified, String? link, bool notifications})?
  _repoIssuesRead(Uri uri) {
    final match = RegExp(
      r'^/repos/([^/]+/[^/]+)/issues(?:/(comments)|/(\d+)/comments)?$',
    ).firstMatch(uri.path);
    if (match == null) return null;
    final repository = match[1]!;
    final listed = match[2] == null && match[3] == null
        ? _issuesAndPullsOf(repository).values.toList()
        : const <Map<String, Object?>>[];
    if (_repoIssues[repository] == null && listed.isEmpty) return null;
    final held = _repoIssues[repository] ?? const {};
    final query = uri.queryParameters;
    final since = switch (query['since']) {
      final String at => DateTime.parse(at),
      null => DateTime.utc(1970),
    };
    DateTime updated(Map<String, Object?> item) =>
        DateTime.parse(item['updated_at']! as String);
    final List<Map<String, Object?>> items;
    if (match[3] case final String number) {
      final issue = held[int.parse(number)];
      if (issue == null) return null;
      items = issue.comments;
    } else if (match[2] != null) {
      items = [
        for (final issue in held.values)
          for (final comment in issue.comments)
            if (!updated(comment).isBefore(since)) comment,
      ]..sort((a, b) => updated(a).compareTo(updated(b)));
    } else {
      items = [
        for (final issue in listed)
          if ((query['state'] == 'all' || issue['state'] == 'open') &&
              !updated(issue).isBefore(since))
            issue,
      ]..sort((a, b) => updated(a).compareTo(updated(b)));
      if (query['direction'] != 'asc') {
        items.setAll(0, items.reversed.toList());
      }
    }
    final page = _page(uri, items, perPage: 30, most: 100);
    return (
      body: page.body,
      modified: [
        DateTime.utc(1970),
        for (final issue in listed) updated(issue),
        for (final issue in held.values) ...[
          updated(issue.issue),
          for (final comment in issue.comments) updated(comment),
        ],
      ].reduce((a, b) => a.isAfter(b) ? a : b),
      link: page.link,
      notifications: false,
    );
  }

  /// GraphQL's open issues of `owner/name`, the most recently updated
  /// first, 100 a page from [after], each with its first 100 comments.
  Map<String, Object?> _openIssuesOf(String repository, String? after) {
    final open =
        [
          for (final issue in (_repoIssues[repository] ?? const {}).values)
            if (issue.issue['state'] == 'open') issue,
        ]..sort(
          (a, b) => (b.issue['updated_at']! as String).compareTo(
            a.issue['updated_at']! as String,
          ),
        );
    final from = after == null ? 0 : int.parse(after);
    final page = open.skip(from).take(100).toList();
    Map<String, Object?>? author(Object? user) => switch (user) {
      {'login': final String login, 'avatar_url': final String url} => {
        'login': login,
        'avatarUrl': url,
      },
      _ => null,
    };
    return {
      'repository': {
        'issues': {
          'pageInfo': {
            'hasNextPage': from + page.length < open.length,
            'endCursor': '${from + page.length}',
          },
          'nodes': [
            for (final (:issue, :comments) in page)
              {
                'number': issue['number'],
                'title': issue['title'],
                'body': issue['body'],
                'createdAt': issue['created_at'],
                'updatedAt': issue['updated_at'],
                'authorAssociation': issue['author_association'],
                'url': issue['html_url'],
                'author': author(issue['user']),
                'labels': {
                  'nodes': [
                    for (final label in issue['labels'] as List? ?? const [])
                      {'name': (label as Map)['name']},
                  ],
                },
                'assignees': {
                  'nodes': [
                    for (final user in issue['assignees'] as List? ?? const [])
                      {'login': (user as Map)['login']},
                  ],
                },
                'comments': {
                  'totalCount': comments.length,
                  'nodes': [
                    for (final comment in comments.take(100))
                      {
                        'databaseId': comment['id'],
                        'body': comment['body'],
                        'createdAt': comment['created_at'],
                        'updatedAt': comment['updated_at'],
                        'authorAssociation': comment['author_association'],
                        'url': comment['html_url'],
                        'author': author(comment['user']),
                      },
                  ],
                },
              },
          ],
        },
      },
    };
  }

  /// The writes it took but issues' and GraphQL's reads (S258), in order:
  /// each POST's path and its JSON body.
  List<({String path, Map<String, Object?> body})> get writes => [
    for (final request in requests)
      if (request.method == 'POST' &&
          request.path != '/graphql' &&
          !RegExp(r'^/repos/[^/]+/[^/]+/issues$').hasMatch(request.path))
        (
          path: request.path,
          body: jsonDecode(request.body) as Map<String, Object?>,
        ),
  ];

  var _written = 0;

  /// The notifications' Last-Modified.
  DateTime notificationsModified = DateTime.utc(2026, 11, 10, 20);

  /// The notifications' X-Poll-Interval.
  Duration pollInterval = const Duration(seconds: 60);

  /// While given, each answer waits for it, as a slow GitHub's does: a
  /// read under way held, its requests taken (S579).
  Future<void>? holdsAnswers;

  /// Which requests [holdsAnswers] holds, by their paths, as one slow part
  /// of a read does, a question's with its operation's name, as
  /// `/graphql#PullParts` (S720); each one unless given.
  bool Function(String path)? holdsOnly;

  /// Whether a question that [holdsAnswers] holds, or a read of a repository's
  /// issues and PRs, is answered as things stood when it came, as GitHub reads
  /// them before a slow answer goes out (S1006); else as they stand once it's
  /// let go.
  bool answersAsAsked = false;

  /// REST's hour: calls an hour, how many are left, and when it resets.
  int limit = 5000;
  int remaining = 5000;
  DateTime reset = DateTime.utc(2026, 11, 10, 22);

  /// GraphQL's hour: how many points of its 5000 are left, and when it
  /// resets.
  int points = 5000;
  DateTime pointsReset = DateTime.utc(2026, 11, 10, 22);

  /// How GraphQL's error names its hour spent: GitHub has two spellings,
  /// `RATE_LIMITED`, as its docs' readers know it, and `RATE_LIMIT`.
  String spentType = 'RATE_LIMITED';

  final _resources = <String, ({String body, DateTime modified})>{};
  final _lists = <String, ({List<Object?> items, DateTime modified})>{};
  final _paged =
      <
        String,
        ({
          Map<String, Object?> object,
          String list,
          int perPage,
          int most,
          DateTime modified,
        })
      >{};
  final _next =
      <
        ({String? path, int status, Map<String, String> headers, String? body})
      >[];

  /// GitHub's 401 body.
  static const badCredentials =
      '{"message":"Bad credentials","documentation_url":'
      '"https://docs.github.com/rest","status":"401"}';

  /// Puts [body] at [path], last modified at [modified].
  void put(String path, Object? body, {required DateTime modified}) =>
      _resources[path] = (body: jsonEncode(body), modified: modified);

  /// The jobs' logs, by their paths, null for one GitHub deleted (S970).
  final _logs = <String, String?>{};

  /// Where [_logs]' files are, past which its key opens it.
  static const logFiles = '/storage/';

  /// Puts [text], a job's log, at [path], its `actions/jobs/{id}/logs`.
  void putLog(String path, String text) => _logs[path] = text;

  /// GitHub deletes the log at [path].
  void deleteLog(String path) => _logs[path] = null;

  /// The requests for the file of the log at [path], where GitHub sent them.
  List<GitHubRequest> filesReadOf(String path) => [
    for (final request in requests)
      if (request.path.startsWith('$logFiles${path.substring(1)}?')) request,
  ];

  /// What GitHub answers for each picture put up there, by its path (S1037).
  final _pictures =
      <String, ({List<int> bytes, int status, Map<String, String> headers})>{};

  /// Where [_pictures] are.
  static const pictureFiles = '/pictures/';

  /// Puts the picture [bytes] at the address it returns, [name] in its path,
  /// said to hold for [holds], in place of what was there; one GitHub has no
  /// more answers [status], and one kept elsewhere sends on to [sendsTo].
  Uri putPicture(
    String name,
    List<int> bytes, {
    Duration? holds,
    int status = HttpStatus.ok,
    Uri? sendsTo,
  }) {
    _pictures['$pictureFiles$name'] = (
      bytes: bytes,
      status: sendsTo == null ? status : HttpStatus.found,
      headers: {
        if (holds != null)
          'cache-control': 'max-age=${holds.inSeconds}, s-maxage=1',
        if (sendsTo != null) 'location': '$sendsTo',
      },
    );
    return api.resolve('$pictureFiles$name');
  }

  /// Has GitHub send a read of [path], a path of its API, on to [to], as it does
  /// for a repository that was renamed.
  void sendOn(String path, Uri to) => _sentOn[path] = to;
  final _sentOn = <String, Uri>{};

  /// The addresses of pictures whose minutes are over, each its path with its
  /// query: GitHub has nothing there (S1037).
  final spent = <String>{};

  /// The requests for pictures, in order.
  List<GitHubRequest> get picturesAsked => [
    for (final request in requests)
      if (request.path.startsWith(pictureFiles)) request,
  ];

  /// Each repository's branches, by `owner/name` and their full names, as
  /// `refs/heads/main`: their commits, the newest first, each with its parents
  /// (S970).
  final _branches =
      <String, Map<String, List<({String sha, List<String> parents})>>>{};

  /// Puts [commits], the newest first, as [repository]'s branch [branch], for
  /// GraphQL, their checks those put for REST's paths.
  void putBranch(
    String repository,
    String branch,
    List<({String sha, List<String> parents})> commits,
  ) => (_branches[repository] ??= {})['refs/heads/$branch'] = commits;

  /// Puts repository [name], `owner/name`, a fork of [parent] when given,
  /// as `GET /repos/{o}/{r}` answers it (S673), with no issue but those
  /// [putRepoIssue] puts, so that its issues' reads answer an empty list
  /// (S579).
  void putRepository(String name, {String? parent}) {
    _repoIssues[name] ??= {};
    put('/repos/$name', {
      'full_name': name,
      'name': name.split('/').last,
      'owner': {'login': name.split('/').first},
      'fork': parent != null,
      if (parent != null)
        'parent': {
          'full_name': parent,
          'name': parent.split('/').last,
          'owner': {'login': parent.split('/').first},
        },
    }, modified: DateTime.utc(2026, 12, 1));
  }

  /// The list at [path] as it stands, one of what was written to it too.
  List<Object?> listAt(String path) => [...?_lists[path]?.items];

  /// Puts the list of [items] at [path], a path with no query, last modified
  /// at [modified], read a page at a time. A PR that a repository's list
  /// holds no longer is closed since, on GitHub (S720).
  void putList(
    String path,
    List<Object?> items, {
    required DateTime modified,
  }) {
    if (RegExp(r'^/repos/([^/]+/[^/]+)/pulls$').firstMatch(path)?[1]
        case final repository?) {
      final before = _pullsOf(repository);
      final listed = {
        for (final item in items)
          if (item case {'number': final int number}) number,
      };
      _closedPulls[repository] = {
        for (final MapEntry(key: number, value: pull) in before.entries)
          if (!listed.contains(number))
            number: {
              ...pull,
              if (pull['state'] != 'closed') ...{
                'state': 'closed',
                'updated_at': gitHubTime(modified),
              },
            },
      };
    }
    _lists[path] = (items: [...items], modified: modified);
  }

  /// Puts [compare], a compare in GitHub's shape, at [path], a path with no
  /// query, last modified at [modified], its `commits` read a page at a
  /// time (S374).
  void putCompare(
    String path,
    Map<String, Object?> compare, {
    required DateTime modified,
  }) => _paged[path] = (
    object: compare,
    list: 'commits',
    perPage: 250,
    most: 250,
    modified: modified,
  );

  /// Puts [runs], a head's check runs in GitHub's shape, at [path], its
  /// `commits/{sha}/check-runs` with no query, last modified at [modified],
  /// with how many they are, read a page at a time (S698), and each alone, at
  /// `check-runs/{id}` (S970).
  void putCheckRuns(
    String path,
    List<Map<String, Object?>> runs, {
    required DateTime modified,
  }) {
    _paged[path] = (
      object: {'total_count': runs.length, 'check_runs': runs},
      list: 'check_runs',
      perPage: 30,
      most: 100,
      modified: modified,
    );
    final [repository, commit] = path.split('/commits/');
    for (final run in runs) {
      put('$repository/check-runs/${run['id']}', {
        ...run,
        'head_sha': commit.split('/').first,
      }, modified: modified);
    }
  }

  /// Answers the next request, or the next to [path] (with its query; or a
  /// question's operation, as `/graphql#PullParts`), with [status],
  /// [headers] and [body], as GitHub's secondary limit might.
  /// Rate limit's headers come only from [headers].
  void answerNext(
    int status, {
    String? path,
    Map<String, String> headers = const {},
    Object? body,
  }) => _next.add((
    path: path,
    status: status,
    headers: headers,
    body: body == null ? null : jsonEncode(body),
  ));

  /// Loses the answer to the next request to [path] (with its query; or a
  /// question's operation, as [answerNext] names one): its
  /// connection closes before any answer, as one lost on its way back
  /// does. With [taken], GitHub took its write first, as Post review's
  /// writes are taken; else it took nothing. [then] runs once it's lost.
  /// With [after], as many requests to it are answered before.
  void loseNextAnswer(
    String path, {
    required bool taken,
    int after = 0,
    void Function()? then,
  }) => _lost.add((path: path, taken: taken, after: after, then: then));

  final _lost =
      <({String path, bool taken, int after, void Function()? then})>[];

  /// A notification thread in GitHub's shape: [id] on a pull request of
  /// acme/rocket-sled, updated at [updatedAt].
  Map<String, Object?> thread({
    required String id,
    required DateTime updatedAt,
    required bool unread,
    String reason = 'subscribed',
    String title = 'Tune the sled\'s brakes',
  }) {
    final repo = '$api/repos/acme/rocket-sled';
    return {
      'id': id,
      'unread': unread,
      'reason': reason,
      'updated_at': gitHubTime(updatedAt),
      'last_read_at': unread ? null : gitHubTime(updatedAt),
      'subject': {
        'title': title,
        'url': '$repo/pulls/$id',
        'latest_comment_url': '$repo/issues/comments/${id}0',
        'type': 'PullRequest',
      },
      'repository': {
        'id': 7001,
        'node_id': 'R_fake7001',
        'name': 'rocket-sled',
        'full_name': 'acme/rocket-sled',
        'private': false,
        'owner': {'login': 'acme', 'id': 9001, 'type': 'Organization'},
        'html_url': 'https://github.com/acme/rocket-sled',
        'url': repo,
      },
      'url': '$api/notifications/threads/$id',
      'subscription_url': '$api/notifications/threads/$id/subscription',
    };
  }

  /// The requests made with [path], a path with its query.
  List<GitHubRequest> requestsOf(String path) => [
    for (final request in requests)
      if (request.path == path) request,
  ];

  /// Answers [request], its status kept in [answered] as its answer
  /// closes, before the client can read it.
  Future<void> _answer(HttpRequest request) async {
    final response = request.response;
    final path = request.uri.hasQuery
        ? '${request.uri.path}?${request.uri.query}'
        : request.uri.path;
    await _respond(request, () {
      answered.add((
        method: request.method,
        path: path,
        status: response.statusCode,
      ));
      return response.close();
    });
  }

  Future<void> _respond(
    HttpRequest request,
    Future<void> Function() close,
  ) async {
    final headers = <String, String>{};
    request.headers.forEach(
      (name, values) => headers[name.toLowerCase()] = values.join(', '),
    );
    final path = request.uri.hasQuery
        ? '${request.uri.path}?${request.uri.query}'
        : request.uri.path;
    final body = await utf8.decoder.bind(request).join();
    requests.add((
      method: request.method,
      path: path,
      headers: headers,
      body: body,
    ));
    final named = _named(path, body);
    GraphqlAnswer? asAsked;
    ({String body, DateTime modified, String? link, bool notifications})?
    listedAsAsked;
    if (holdsAnswers case final held? when holdsOnly?.call(named) ?? true) {
      if (answersAsAsked && path == '/graphql') asAsked = _answerNamed(body);
      if (answersAsAsked) listedAsAsked = _repoIssuesRead(request.uri);
      await held;
    }
    final response = request.response;
    final lost = _lost.indexWhere(
      (lost) => lost.path == path || lost.path == named,
    );
    if (lost >= 0 && _lost[lost].after > 0) {
      final (:path, :taken, :after, :then) = _lost[lost];
      _lost[lost] = (path: path, taken: taken, after: after - 1, then: then);
    } else if (lost >= 0) {
      final (path: _, :taken, after: _, :then) = _lost.removeAt(lost);
      if (taken && request.method == 'POST') {
        switch (_issuesOf.firstMatch(path)) {
          case final issues?:
            _takeIssue(issues[1]!, body);
          case null when path == '/graphql':
            _answerNamed(body);
          case null:
            _postReview(request.uri.path, body);
        }
      }
      then?.call();
      (await response.detachSocket(writeHeaders: false)).destroy();
      return;
    }
    if (named.split('#') case [
      _,
      final name,
    ] when stops?.call(name, _pullsIn(body)) ?? false) {
      response.statusCode = HttpStatus.badGateway;
      return close();
    }
    final canned = _next.indexWhere(
      (next) => next.path == null || next.path == path || next.path == named,
    );
    if (canned >= 0) {
      final next = _next.removeAt(canned);
      response.statusCode = next.status;
      next.headers.forEach(response.headers.set);
      if (next.body case final body? when next.status != 304) {
        response.headers.contentType = ContentType.json;
        response.write(body);
      }
      return close();
    }
    final authorization = headers['authorization'];
    if (path.startsWith(logFiles)) {
      final log = _logs['/${path.substring(logFiles.length).split('?').first}'];
      if (authorization != null || log == null) {
        response.statusCode = authorization == null
            ? HttpStatus.notFound
            : HttpStatus.unauthorized;
        return close();
      }
      response.headers.contentType = ContentType.text;
      response.add(utf8.encode(log));
      return close();
    }
    if (path.startsWith(pictureFiles)) {
      final picture = spent.contains(path) ? null : _pictures[request.uri.path];
      if (authorization != null || picture == null) {
        response.statusCode = authorization == null
            ? HttpStatus.notFound
            : HttpStatus.unauthorized;
        return close();
      }
      response.statusCode = picture.status;
      picture.headers.forEach(response.headers.set);
      response.add(picture.bytes);
      return close();
    }
    if (authorization != 'Bearer $token' && authorization != 'token $token') {
      response.statusCode = HttpStatus.unauthorized;
      response.headers.contentType = ContentType.json;
      response.write(badCredentials);
      return close();
    }
    if (remaining == 0 && request.uri.path != '/graphql') {
      _rateLimit(response);
      response.statusCode = HttpStatus.forbidden;
      response.headers.contentType = ContentType.json;
      response.write(
        jsonEncode({
          'message':
              'API rate limit exceeded for user ID 1. If you reach out to '
              'GitHub Support for help, please include the request ID '
              'FAKE:0000.',
          'documentation_url':
              'https://docs.github.com/rest/overview/rate-limits-for-the-rest-api',
          'status': '403',
        }),
      );
      return close();
    }
    if (_sentOn[path] case final to?) {
      remaining--;
      _rateLimit(response);
      response.statusCode = HttpStatus.movedPermanently;
      response.headers.set('location', '$to');
      return close();
    }
    if (_logs.containsKey(path)) {
      remaining--;
      _rateLimit(response);
      if (_logs[path] == null) {
        response.statusCode = HttpStatus.gone;
        response.headers.contentType = ContentType.json;
        response.write('{"message":"Server Error","status":"410"}');
        return close();
      }
      response.statusCode = HttpStatus.found;
      response.headers.set(
        'location',
        '$api$logFiles${path.substring(1)}?sig=made-up-signature',
      );
      return close();
    }
    final starOf = RegExp(
      r'^/user/starred/([^/]+/[^/]+)$',
    ).firstMatch(path)?[1];
    if (starOf != null) {
      final put = request.method == 'PUT';
      if (put && request.contentLength == 0) stars.add(starOf);
      if (stars.contains(starOf) || put) {
        remaining--;
        _rateLimit(response);
        response.statusCode = put && request.contentLength != 0
            ? HttpStatus.lengthRequired
            : HttpStatus.noContent;
        return close();
      }
    }
    if (request.method == 'DELETE') {
      final asks = RegExp(
        r'^/repos/([^/]+/[^/]+)/pulls/(\d+)/requested_reviewers$',
      ).firstMatch(path);
      remaining--;
      _rateLimit(response);
      response.headers.contentType = ContentType.json;
      if (asks == null) {
        response.statusCode = HttpStatus.notFound;
      } else {
        response.write(
          jsonEncode(_takeAsksBack(asks[1]!, int.parse(asks[2]!), body)),
        );
      }
      return close();
    }
    final issuesOf = request.method == 'POST'
        ? _issuesOf.firstMatch(path)
        : null;
    if (issuesOf != null) {
      _postIssue(response, issuesOf[1]!, body);
      return close();
    }
    if (request.method == 'POST') {
      if (request.uri.path == '/graphql') {
        final spent = points == 0;
        final asked = spent ? null : asAsked ?? _answerNamed(body);
        if (!spent) points = math.max(0, points - (asked?.points ?? 1));
        response.headers
          ..set('x-ratelimit-limit', '5000')
          ..set('x-ratelimit-remaining', '$points')
          ..set('x-ratelimit-used', '${5000 - points}')
          ..set(
            'x-ratelimit-reset',
            '${pointsReset.millisecondsSinceEpoch ~/ 1000}',
          )
          ..set('x-ratelimit-resource', 'graphql');
        if (spent) {
          response.headers.contentType = ContentType.json;
          response.write(
            jsonEncode({
              'errors': [
                {
                  'type': spentType,
                  'message': 'API rate limit exceeded for user ID 1.',
                },
              ],
            }),
          );
        } else if (asked != null) {
          response.headers.contentType = ContentType.json;
          response.write(
            jsonEncode({
              'data': asked.data,
              if (asked.errors.isNotEmpty) 'errors': asked.errors,
            }),
          );
        } else {
          _graphql(response, body);
        }
        return close();
      }
      if (_postReview(request.uri.path, body) case final answer?) {
        remaining--;
        _rateLimit(response);
        response.statusCode = answer.status;
        response.headers.contentType = ContentType.json;
        response.write(jsonEncode(answer.body));
        return close();
      }
    }
    final answer = request.method != 'GET'
        ? null
        : request.uri.path == '/user'
        ? (
            body: jsonEncode({'login': login, 'id': 1, 'type': 'User'}),
            modified: DateTime.utc(2026, 10, 7),
            link: null,
            notifications: false,
          )
        : request.uri.path == '/notifications'
        ? _notifications(request.uri)
        : request.uri.queryParameters['creator'] != null &&
              _issuesOf.hasMatch(request.uri.path)
        ? (
            body: jsonEncode(
              _madeBy(
                request.uri.queryParameters['creator']!,
                _issuesOf.firstMatch(request.uri.path)![1]!,
              ),
            ),
            modified: DateTime.now(),
            link: null,
            notifications: false,
          )
        : listedAsAsked ??
              _repoIssuesRead(request.uri) ??
              switch ((_resources[path], _lists[request.uri.path])) {
                (final resource?, _) => (
                  body: _asAsked(resource.body, headers['accept']),
                  modified: resource.modified,
                  link: null,
                  notifications: false,
                ),
                (null, final list?) => switch (_page(
                  request.uri,
                  list.items,
                  perPage: 30,
                  most: 100,
                )) {
                  final page => (
                    body: page.body,
                    modified: list.modified,
                    link: page.link,
                    notifications: false,
                  ),
                },
                (null, null) => switch (_paged[request.uri.path]) {
                  final paged? => switch (_page(
                    request.uri,
                    paged.object[paged.list] as List<Object?>? ?? const [],
                    perPage: paged.perPage,
                    most: paged.most,
                  )) {
                    final page => (
                      body: jsonEncode({
                        ...paged.object,
                        paged.list: jsonDecode(page.body),
                      }),
                      modified: paged.modified,
                      link: page.link,
                      notifications: false,
                    ),
                  },
                  null => null,
                },
              };
    if (answer == null) {
      remaining--;
      _rateLimit(response);
      response.statusCode = HttpStatus.notFound;
      response.headers.contentType = ContentType.json;
      response.write(
        '{"message":"Not Found","documentation_url":'
        '"https://docs.github.com/rest","status":"404"}',
      );
      return close();
    }
    final etag = '"${sha256.convert(utf8.encode(answer.body))}"';
    response.headers
      ..set('etag', etag)
      ..set('last-modified', HttpDate.format(answer.modified));
    if (answer.notifications) {
      response.headers.set('x-poll-interval', '${pollInterval.inSeconds}');
    }
    final since = HttpDate.parse(
      headers['if-modified-since'] ?? HttpDate.format(DateTime.utc(1970)),
    );
    final notModified =
        headers['if-none-match'] == etag ||
        (!answer.notifications && !answer.modified.isAfter(since));
    if (answer.link case final link?
        when !notModified || !answer.notifications) {
      response.headers.set('link', link);
    }
    if (notModified) {
      _rateLimit(response);
      response.statusCode = HttpStatus.notModified;
      return close();
    }
    remaining--;
    _rateLimit(response);
    response.headers.contentType = ContentType.json;
    response.write(answer.body);
    return close();
  }

  /// [body], a resource's, as a read that asks for [accept] gets it: with the
  /// words as GitHub draws them for one that asks for those alone.
  static String _asAsked(String body, String? accept) {
    if (accept == 'application/vnd.github.full+json') return body;
    return switch (jsonDecode(body)) {
      final Map<String, Object?> resource
          when resource.containsKey('body_html') =>
        jsonEncode({...resource}..remove('body_html')),
      _ => body,
    };
  }

  /// Makes [repository]'s next issue of [body], a request's, and answers
  /// 201 with it; 422 for a body with no title, as GitHub does. Its caller
  /// closes the answer.
  void _postIssue(HttpResponse response, String repository, String body) {
    remaining--;
    _rateLimit(response);
    response.headers.contentType = ContentType.json;
    final made = _takeIssue(repository, body);
    if (made == null) {
      response.statusCode = HttpStatus.unprocessableEntity;
      response.write(
        '{"message":"Validation Failed","documentation_url":'
        '"https://docs.github.com/rest","status":"422"}',
      );
      return;
    }
    response.statusCode = HttpStatus.created;
    response.write(jsonEncode(made));
  }

  static final _issuesOf = RegExp(r'^/repos/([^/]+/[^/]+)/issues$');

  /// [repository]'s next issue, made of [body], a request's, by [login] now,
  /// as its POST answers it; null for a body with no title.
  Map<String, Object?>? _takeIssue(String repository, String body) {
    final fields = jsonDecode(body) as Map<String, Object?>;
    final title = fields['title'];
    if (title is! String || title.isEmpty) return null;
    final number =
        issues.where((issue) => issue.repository == repository).length + 1;
    issues.add((
      repository: repository,
      number: number,
      title: title,
      body: fields['body'] as String? ?? '',
    ));
    final made = {
      'number': number,
      'html_url': 'https://github.com/$repository/issues/$number',
      'title': title,
      'body': fields['body'],
      'state': 'open',
    };
    (_posted[repository] ??= []).add({
      ...made,
      'user': {'login': login},
      'created_at': gitHubTime(DateTime.now()),
    });
    return made;
  }

  /// The issues posted in each repository, as REST gives them, oldest
  /// first: what `GET …/issues?creator=…` lists, with those put.
  final _posted = <String, List<Map<String, Object?>>>{};

  /// The issues of [repository] that [creator] made, the newest first, as
  /// `GET …/issues?state=all&creator=…&sort=created` lists them.
  List<Map<String, Object?>> _madeBy(String creator, String repository) =>
      [
            ..._posted[repository] ?? const <Map<String, Object?>>[],
            ...?_repoIssues[repository]?.values.map((held) => held.issue),
          ]
          .where((issue) => (issue['user'] as Map?)?['login'] == creator)
          .toList()
        ..sort(
          (a, b) => '${b['created_at']}'.compareTo('${a['created_at']}'),
        );

  /// A comment on lines as GitHub holds it, its id [id], of [fields] as they
  /// were written on [commit], in the review [review].
  static Map<String, Object?> _lineComment(
    Map<String, Object?> fields, {
    required int id,
    required int review,
    required Object? commit,
    required Map<String, Object?> user,
    required String Function(String anchor) pageOf,
  }) => {
    'id': id,
    'pull_request_review_id': review,
    'user': user,
    'body': fields['body'],
    'path': fields['path'],
    'commit_id': commit,
    'original_commit_id': commit,
    'line': fields['line'],
    'original_line': fields['line'],
    'start_line': fields['start_line'],
    'original_start_line': fields['start_line'],
    'side': fields['side'],
    'start_side': fields['start_side'],
    'subject_type': 'line',
    'created_at': '2026-11-29T12:00:00Z',
    'updated_at': '2026-11-29T12:00:00Z',
    'html_url': pageOf('discussion_r$id'),
  };

  /// The answer to Post review's write at [path] with [body], as GitHub
  /// documents it, with made-up ids, taken into the PR's lists as GitHub
  /// takes it (S258's review): a review into its reviews, its comments into
  /// its own, their lines left out as GitHub leaves them, and the PR's review
  /// comments, 90011 the first of 9001's, a
  /// review begun
  /// and submitted there in its state, a reply into its review comments
  /// on its thread's lines, a single comment into them on the lines it
  /// names (S516). Null for no write of Post's.
  ({int status, Map<String, Object?> body})? _postReview(
    String path,
    String body,
  ) {
    final fields = jsonDecode(body) as Map<String, Object?>;
    final id = 9000 + ++_written;
    String pageOf(RegExpMatch match, String anchor) =>
        'https://github.com/${match[1]}/pull/${match[2]}#$anchor';
    String stateOf(Object? event) => switch (event) {
      'APPROVE' => 'APPROVED',
      'REQUEST_CHANGES' => 'CHANGES_REQUESTED',
      _ => 'COMMENTED',
    };
    final user = {'login': login, 'id': 1, 'type': 'User'};
    if (RegExp(r'^/repos/([^/]+/[^/]+)/pulls/(\d+)/reviews$').firstMatch(path)
        case final review?) {
      final written = {
        'id': id,
        'user': user,
        'body': fields['body'] ?? '',
        'state': stateOf(fields['event']),
        'commit_id': fields['commit_id'],
        'submitted_at': '2026-11-29T12:00:00Z',
        'html_url': pageOf(review, 'pullrequestreview-$id'),
      };
      _listed(path, (items) => [...items, written]);
      if (fields['comments'] case final List<Object?> comments
          when comments.isNotEmpty) {
        final made = [
          for (final (at, comment)
              in comments.cast<Map<String, Object?>>().indexed)
            _lineComment(
              comment,
              id: 10 * id + at + 1,
              review: id,
              commit: fields['commit_id'],
              user: user,
              pageOf: (anchor) => pageOf(review, anchor),
            ),
        ];
        // GitHub's list of one review's leaves their lines out.
        _listed(
          '$path/$id/comments',
          (_) => [
            for (final comment in made)
              {
                for (final MapEntry(:key, :value) in comment.entries)
                  if (!key.contains('line') && !key.contains('side'))
                    key: value,
              },
          ],
        );
        _listed(
          '/repos/${review[1]}/pulls/${review[2]}/comments',
          (items) => [...items, ...made],
        );
      }
      return (status: HttpStatus.ok, body: written);
    }
    if (RegExp(
          r'^/repos/([^/]+/[^/]+)/pulls/(\d+)/reviews/(\d+)/events$',
        ).firstMatch(path)
        case final events?) {
      final submitted = int.parse(events[3]!);
      final state = stateOf(fields['event']);
      _listed(
        '/repos/${events[1]}/pulls/${events[2]}/reviews',
        (items) => [
          for (final item in items)
            if (item case {'id': final int id} when id == submitted)
              {
                ...item,
                'state': state,
                'body': fields['body'] ?? item['body'],
                'submitted_at': '2026-11-29T12:00:00Z',
              }
            else
              item,
        ],
      );
      return (
        status: HttpStatus.ok,
        body: {
          'id': submitted,
          'state': state,
          'html_url': pageOf(events, 'pullrequestreview-${events[3]}'),
        },
      );
    }
    if (RegExp(
          r'^/repos/([^/]+/[^/]+)/pulls/(\d+)/comments/(\d+)/replies$',
        ).firstMatch(path)
        case final reply?) {
      final to = int.parse(reply[3]!);
      final comments = '/repos/${reply[1]}/pulls/${reply[2]}/comments';
      final root = _lists[comments]?.items
          .whereType<Map<String, Object?>>()
          .where((item) => item['id'] == to)
          .firstOrNull;
      final written = {
        ...?root,
        'id': id,
        'pull_request_review_id': id,
        'user': user,
        'body': fields['body'],
        'created_at': '2026-11-29T12:00:00Z',
        'updated_at': '2026-11-29T12:00:00Z',
        'in_reply_to_id': to,
        'html_url': pageOf(reply, 'discussion_r$id'),
      };
      _listed(comments, (items) => [...items, written]);
      return (status: HttpStatus.created, body: written);
    }
    if (RegExp(r'^/repos/([^/]+/[^/]+)/pulls/(\d+)/comments$').firstMatch(path)
        case final single?) {
      final written = _lineComment(
        fields,
        id: id,
        review: id,
        commit: fields['commit_id'],
        user: user,
        pageOf: (anchor) => pageOf(single, anchor),
      );
      _listed(path, (items) => [...items, written]);
      return (status: HttpStatus.created, body: written);
    }
    if (RegExp(r'^/repos/([^/]+/[^/]+)/issues/(\d+)/comments$').firstMatch(path)
        case final comment?) {
      // As GitHub takes it (S569): into the issue's comments, the issue's
      // count and update moving with it.
      final at = DateTime.now().toUtc();
      final written = {
        'id': id,
        'user': user,
        'author_association': 'MEMBER',
        'body': fields['body'],
        'created_at': _timeOf(at),
        'updated_at': _timeOf(at),
        'html_url':
            'https://github.com/${comment[1]}/issues/${comment[2]}'
            '#issuecomment-$id',
      };
      final list = _lists[path];
      _lists[path] = (items: [...?list?.items, written], modified: at);
      final issue = '/repos/${comment[1]}/issues/${comment[2]}';
      if (_resources[issue] case final kept?) {
        final held = jsonDecode(kept.body) as Map<String, Object?>;
        _resources[issue] = (
          body: jsonEncode({
            ...held,
            'comments': (held['comments'] as int? ?? 0) + 1,
            'updated_at': _timeOf(at),
          }),
          modified: at,
        );
      }
      final listed = _repoIssues[comment[1]]?[int.parse(comment[2]!)];
      if (listed != null) {
        putRepoIssue(
          comment[1]!,
          {
            ...listed.issue,
            'comments': listed.comments.length + 1,
            'updated_at': _timeOf(at),
          },
          comments: [...listed.comments, written],
        );
      }
      return (status: HttpStatus.created, body: written);
    }
    return null;
  }

  /// [at] as GitHub writes a time, to the second.
  static String _timeOf(DateTime at) =>
      '${at.toUtc().toIso8601String().split('.').first}Z';

  /// Changes the list put at [path] by [change], as a write changes it;
  /// one never put starts empty.
  void _listed(
    String path,
    List<Object?> Function(List<Object?> items) change,
  ) {
    final list = _lists[path];
    _lists[path] = (
      items: change(list?.items ?? const []),
      modified: list?.modified ?? DateTime.utc(2026, 11, 29, 12),
    );
  }

  /// GraphQL's answer to the question [body] asks, of a named operation, of
  /// a repository's PRs (S720); null for one with no name.
  GraphqlAnswer? _answerNamed(String body) {
    final request = jsonDecode(body) as Map<String, Object?>;
    final question = request['query'] as String? ?? '';
    final given = request['variables']! as Map<String, Object?>;
    if (operationOf(question) == null) return null;
    final repository = '${given['owner']}/${given['name']}';
    final api = '/repos/$repository';
    List<Object?> statuses(String head) => switch (jsonDecode(
      _resources['$api/commits/$head/status?per_page=100']?.body ?? '{}',
    )) {
      {'statuses': final List<Object?> statuses} => statuses,
      _ => const [],
    };
    List<Object?> runs(String head) {
      final paged = _paged['$api/commits/$head/check-runs']?.object;
      final alone =
          _resources['$api/commits/$head/check-runs?per_page=100']?.body;
      return switch (alone == null ? paged : jsonDecode(alone)) {
        {'check_runs': final List<Object?> runs} => runs,
        _ => const [],
      };
    }

    return answerTo(
      question,
      variables: given,
      root: {
        'repository': (Map<String, Object?> args) =>
            _lists.containsKey('$api/pulls') ||
                _repoIssues.containsKey(repository) ||
                _pullsAlone(repository).isNotEmpty
            ? {
                ...graphqlRepository(
                  repository: repository,
                  pulls: _pullsHeld(repository),
                  lets: lets,
                  threads: (number) => _threadsOf(repository, number),
                  issue: (number) =>
                      _repoIssues[repository]?[number]?.issue ??
                      _issueAlone(repository, number),
                  list: (path) => _lists['$api/$path']?.items ?? const [],
                  runs: runs,
                  statuses: statuses,
                  branch: (name) => _branches[repository]?[name],
                  you: login,
                  issueOf: (repository, number) =>
                      _repoIssues[repository]?[number]?.issue ??
                      _issueAlone(repository, number),
                ),
                'assignableUsers': (Map<String, Object?> args) => connectionOf([
                  for (final MapEntry(key: login, value: name)
                      in people.entries)
                    if ('$login $name'.toLowerCase().contains(
                      '${args['query']}'.toLowerCase(),
                    ))
                      {
                        '__typename': 'User',
                        'login': login,
                        'name': name,
                        'avatarUrl': 'https://avatars.example/$login',
                      },
                ], args),
                'owner': {
                  '__typename': 'Organization',
                  'teams': (Map<String, Object?> args) => connectionOf([
                    for (final MapEntry(key: slug, value: name)
                        in teamsFound.entries)
                      if ('$slug $name'.toLowerCase().contains(
                        '${args['query']}'.toLowerCase(),
                      ))
                        {
                          '__typename': 'Team',
                          'slug': slug,
                          'name': name,
                          'avatarUrl': null,
                        },
                  ], args),
                },
              }
            : null,
        ..._changes(),
        'organization': (Map<String, Object?> args) =>
            switch (teams[args['login']]) {
              final held? => {
                '__typename': 'Organization',
                'teams': (Map<String, Object?> args) => connectionOf([
                  if ((args['userLogins']! as List).contains(login))
                    for (final MapEntry(key: slug, value: above)
                        in held.entries)
                      {
                        '__typename': 'Team',
                        'slug': slug,
                        'ancestors': (Map<String, Object?> args) =>
                            connectionOf([
                              for (final each in above)
                                {'__typename': 'Team', 'slug': each},
                            ], args),
                      },
                ], args),
              },
              null => null,
            },
      },
    );
  }

  /// The review threads of PR [number] of [repository]: each of its comments
  /// that answers none, and each of [resolvedThreads]', in GraphQL's shape, its
  /// node's id `PRRT_<its first comment's id>`.
  List<Map<String, Object?>> _threadsOf(String repository, int number) {
    final pull = '$repository#$number';
    final held = resolvedThreads[pull] ?? const <int, bool>{};
    return [
      for (final id in {
        for (final comment
            in _lists['/repos/$repository/pulls/$number/comments']?.items ??
                const [])
          if (comment case final Map<String, Object?> comment
              when comment['in_reply_to_id'] == null)
            comment['id']! as int,
        ...held.keys,
      })
        _threadShape(pull, id, resolved: held[id] ?? false),
    ];
  }

  Map<String, Object?> _threadShape(
    String pull,
    int id, {
    required bool resolved,
  }) => {
    '__typename': 'PullRequestReviewThread',
    'id': 'PRRT_$id',
    'isResolved': resolved,
    'viewerCanResolve': lets.resolve && !resolved,
    'viewerCanUnresolve': lets.resolve && resolved,
    'resolvedBy': resolved
        ? {'__typename': 'User', 'login': resolvers[pull]?[id] ?? login}
        : null,
    'comments': (Map<String, Object?> args) => connectionOf([
      {'__typename': 'PullRequestReviewComment', 'databaseId': id},
    ], args),
  };

  /// What GraphQL changes as it's asked to (S1006): a PR's state, its draft and
  /// who's asked for its review, each by its node's id, and a review thread's
  /// resolve; each answered with what it changed, as it stands then. A PR of
  /// that number, or a thread of that id, in whichever repository has one.
  Map<String, Object?> _changes() {
    Map<String, Object?> inputOf(Map<String, Object?> args) =>
        args['input']! as Map<String, Object?>;
    Map<String, Object?>? pullOf(
      Map<String, Object?> args,
      Map<String, Object?> Function(Map<String, Object?> pull) change,
    ) {
      final number = int.parse(
        '${inputOf(args)['pullRequestId']}'.substring(3),
      );
      final repositories = {
        for (final path in [..._resources.keys, ..._lists.keys])
          ?RegExp('^/repos/([^/]+/[^/]+)/pulls').firstMatch(path)?[1],
      };
      for (final repository in repositories) {
        Map<String, Object?>? held() => _pullsHeld(repository)[number];
        if (held() == null) continue;
        movePull(repository, number, change);
        return {
          '__typename': 'PullRequestPayload',
          'pullRequest': graphqlPull(
            number,
            held()!,
            repository: repository,
            list: (path) =>
                _lists['/repos/$repository/$path']?.items ?? const [],
            runs: (_) => const [],
            statuses: (_) => const [],
            lets: lets,
            threads: () => _threadsOf(repository, number),
          ),
        };
      }
      return null;
    }

    Map<String, Object?>? threadOf(
      Map<String, Object?> args, {
      required bool resolved,
    }) {
      final id = int.parse('${inputOf(args)['threadId']}'.substring(5));
      for (final path in _lists.keys) {
        final match = RegExp(
          r'^/repos/([^/]+/[^/]+)/pulls/(\d+)/comments$',
        ).firstMatch(path);
        if (match == null ||
            !_threadsOf(
              match[1]!,
              int.parse(match[2]!),
            ).any((thread) => thread['id'] == 'PRRT_$id')) {
          continue;
        }
        final pull = '${match[1]}#${match[2]}';
        (resolvedThreads[pull] ??= {})[id] = resolved;
        if (resolved) (resolvers[pull] ??= {}).putIfAbsent(id, () => login);
        if (!resolved) resolvers[pull]?.remove(id);
        return {
          '__typename': 'ThreadPayload',
          'thread': _threadShape(pull, id, resolved: resolved),
        };
      }
      return null;
    }

    String now() => _timeOf(DateTime.now());
    return {
      'markPullRequestReadyForReview': (Map<String, Object?> args) =>
          pullOf(args, (pull) => {...pull, 'draft': false}),
      'convertPullRequestToDraft': (Map<String, Object?> args) =>
          pullOf(args, (pull) => {...pull, 'draft': true}),
      'closePullRequest': (Map<String, Object?> args) => pullOf(
        args,
        (pull) => {...pull, 'state': 'closed', 'closed_at': now()},
      ),
      'reopenPullRequest': (Map<String, Object?> args) => pullOf(
        args,
        (pull) => {...pull, 'state': 'open', 'closed_at': null},
      ),
      'requestReviewsByLogin': (Map<String, Object?> args) => pullOf(
        args,
        (pull) => {
          ...pull,
          'requested_reviewers': [
            ...pull['requested_reviewers'] as List? ?? const [],
            for (final asked in [
              ...inputOf(args)['userLogins'] as List? ?? const [],
              ...inputOf(args)['botLogins'] as List? ?? const [],
            ])
              {
                'login': asked,
                'avatar_url': 'https://avatars.example/$asked',
              },
          ],
          'requested_teams': [
            ...pull['requested_teams'] as List? ?? const [],
            for (final asked in inputOf(args)['teamSlugs'] as List? ?? const [])
              {'slug': '$asked'.split('/').last},
          ],
        },
      ),
      'resolveReviewThread': (Map<String, Object?> args) =>
          threadOf(args, resolved: true),
      'unresolveReviewThread': (Map<String, Object?> args) =>
          threadOf(args, resolved: false),
    };
  }

  /// Takes off PR [number] of [repository] the asks for a review that [body]
  /// names, as `DELETE …/pulls/{n}/requested_reviewers` does (S1006), and
  /// answers with the PR.
  Map<String, Object?> _takeAsksBack(
    String repository,
    int number,
    String body,
  ) {
    final fields = jsonDecode(body) as Map<String, Object?>;
    final people = fields['reviewers'] as List? ?? const [];
    final teams = fields['team_reviewers'] as List? ?? const [];
    movePull(
      repository,
      number,
      (pull) => {
        ...pull,
        'requested_reviewers': [
          for (final each in pull['requested_reviewers'] as List? ?? const [])
            if (!people.contains((each as Map)['login'])) each,
        ],
        'requested_teams': [
          for (final each in pull['requested_teams'] as List? ?? const [])
            if (!teams.contains((each as Map)['slug'])) each,
        ],
      },
    );
    return _pullsHeld(repository)[number]!;
  }

  /// Answers GraphQL's read of a PR's `reviewThreads` from
  /// [resolvedThreads], every thread on one page. Its caller closes the
  /// answer.
  void _graphql(HttpResponse response, String body) {
    final request = jsonDecode(body) as Map<String, Object?>;
    final variables = request['variables'] as Map<String, Object?>;
    if ((request['query'] as String? ?? '').contains('issues(states: OPEN')) {
      final repository = '${variables['owner']}/${variables['name']}';
      response.headers.contentType = ContentType.json;
      response.write(
        jsonEncode(
          _repoIssues.containsKey(repository)
              ? {
                  'data': _openIssuesOf(
                    repository,
                    variables['after'] as String?,
                  ),
                }
              : {
                  'data': {'repository': null},
                  'errors': [
                    {
                      'type': 'NOT_FOUND',
                      'path': ['repository'],
                      'message':
                          'Could not resolve to a Repository with the name '
                          "'$repository'.",
                    },
                  ],
                },
        ),
      );
      return;
    }
    if (variables case {
      'sourceOwner': final String sourceOwner,
      'sourceName': final String sourceName,
      'forkOwner': final String forkOwner,
      'forkName': final String forkName,
    }) {
      final asked = {
        'source': '$sourceOwner/$sourceName',
        'fork': '$forkOwner/$forkName',
      };
      response.headers.contentType = ContentType.json;
      response.write(
        jsonEncode({
          'data': {
            for (final MapEntry(key: alias, value: repository) in asked.entries)
              alias: switch (openPulls[repository]) {
                final count? => {
                  'pullRequests': {'totalCount': count},
                },
                null => null,
              },
          },
          if (asked.values.any((each) => !openPulls.containsKey(each)))
            'errors': [
              for (final MapEntry(key: alias, value: repository)
                  in asked.entries)
                if (ssoRepositories.contains(repository))
                  {
                    'type': 'FORBIDDEN',
                    'path': [alias],
                    'extensions': {'saml_failure': true},
                    'message':
                        'Resource protected by organization SAML enforcement. '
                        'You must grant your OAuth token access to this '
                        'organization.',
                  }
                else if (!openPulls.containsKey(repository))
                  {
                    'type': 'NOT_FOUND',
                    'path': [alias],
                    'message':
                        'Could not resolve to a Repository with the name '
                        "'$repository'.",
                  },
            ],
        }),
      );
      return;
    }
    if (variables['ids'] case final List<Object?> ids) {
      final missing = [
        for (final (at, id) in ids.indexed)
          if (!forcePushes.containsKey(id)) (at: at, id: id),
      ];
      response.headers.contentType = ContentType.json;
      response.write(
        jsonEncode({
          'data': {
            'nodes': [
              for (final id in ids)
                if (forcePushes[id] case (:final before, :final after))
                  {
                    'id': id,
                    'beforeCommit': before == null ? null : {'oid': before},
                    'afterCommit': {'oid': after},
                  }
                else
                  null,
            ],
          },
          if (missing.isNotEmpty)
            'errors': [
              for (final (:at, :id) in missing)
                {
                  'type': 'NOT_FOUND',
                  'path': ['nodes', at],
                  'message':
                      'Could not resolve to a node with the global id of '
                      "'$id'",
                },
            ],
        }),
      );
      return;
    }
    final threads =
        resolvedThreads['${variables['owner']}/${variables['name']}'
            '#${variables['number']}'] ??
        const <int, bool>{};
    response.headers.contentType = ContentType.json;
    response.write(
      jsonEncode({
        'data': {
          'repository': {
            'pullRequest': {
              'reviewThreads': {
                'pageInfo': {'hasNextPage': false, 'endCursor': null},
                'nodes': [
                  for (final MapEntry(key: id, value: resolved)
                      in threads.entries)
                    {
                      'isResolved': resolved,
                      'comments': {
                        'nodes': [
                          {'databaseId': id},
                        ],
                      },
                    },
                ],
              },
            },
          },
        },
      }),
    );
  }

  ({String body, DateTime modified, String? link, bool notifications})
  _notifications(Uri uri) {
    final listed = [
      for (final thread in threads)
        if (uri.queryParameters['all'] == 'true' || thread['unread'] == true)
          thread,
    ]..sort((a, b) => '${b['updated_at']}'.compareTo('${a['updated_at']}'));
    final page = _page(uri, listed, perPage: 50, most: 50);
    return (
      body: page.body,
      modified: notificationsModified,
      link: page.link,
      notifications: true,
    );
  }

  /// The page of [items] that [uri] asks for, [perPage] a page unless it
  /// asks for another count, [most] at most, with GitHub's Link.
  ({String body, String? link}) _page(
    Uri uri,
    List<Object?> items, {
    required int perPage,
    required int most,
  }) {
    final query = uri.queryParameters;
    perPage = (int.tryParse(query['per_page'] ?? '') ?? perPage).clamp(1, most);
    final page = int.tryParse(query['page'] ?? '') ?? 1;
    final last = items.isEmpty ? 1 : (items.length + perPage - 1) ~/ perPage;
    String pageUrl(int number) => uri
        .replace(
          scheme: api.scheme,
          host: api.host,
          port: api.port,
          queryParameters: {...query, 'page': '$number'},
        )
        .toString();
    final links = [
      if (page > 1) '<${pageUrl(math.min(page - 1, last))}>; rel="prev"',
      if (page < last) '<${pageUrl(page + 1)}>; rel="next"',
      if (last > 1 || page > 1) '<${pageUrl(last)}>; rel="last"',
      if (page > 1) '<${pageUrl(1)}>; rel="first"',
    ];
    return (
      body: jsonEncode(items.skip((page - 1) * perPage).take(perPage).toList()),
      link: links.isEmpty ? null : links.join(', '),
    );
  }

  void _rateLimit(HttpResponse response) => response.headers
    ..set('x-ratelimit-limit', '$limit')
    ..set('x-ratelimit-remaining', '$remaining')
    ..set('x-ratelimit-used', '${limit - remaining}')
    ..set('x-ratelimit-reset', '${reset.millisecondsSinceEpoch ~/ 1000}')
    ..set('x-ratelimit-resource', 'core');

  Future<void> close() => _server.close(force: true);
}

/// A time as GitHub writes it, to the second: `2026-11-10T21:04:05Z`.
String gitHubTime(DateTime time) =>
    '${time.toUtc().toIso8601String().split('.').first}Z';

/// A stand-in for gh, in a scratch folder of its own: `gh auth token
/// --hostname github.com` prints [token] and a newline, as gh does, or with
/// none fails as gh does with no login; and `gh config get user --host
/// github.com` prints its login's name, or with none fails as gh does
/// (S642). Gone after the test or group that made it.
final class FakeGh {
  FakeGh._(this._folder);

  static Future<FakeGh> make({required String? token, String? login}) async {
    final folder = await Directory.systemTemp.createTemp('fake-gh.');
    addTearDown(() => takeAway(folder));
    final gh = FakeGh._(folder.path);
    await putExecutable(gh.path, _script);
    await gh.setToken(token);
    if (login != null) await gh.setLogin(login);
    return gh;
  }

  static const _script = r'''#!/bin/sh
here=$(dirname "$0")
echo "$PPID" >> "$here/parents"
if [ "$*" = "config get user --host github.com" ]; then
  if [ ! -f "$here/login" ]; then
    echo 'could not find key "user"' >&2
    exit 1
  fi
  cat "$here/login"
  exit 0
fi
echo "$*" >> "$here/asked"
if [ "$*" != "auth token --hostname github.com" ]; then
  echo "fake gh: unexpected arguments: $*" >&2
  exit 2
fi
if [ ! -f "$here/token" ]; then
  echo "no oauth token found for github.com" >&2
  exit 1
fi
cat "$here/token"
''';

  final String _folder;

  /// The executable, as a client's `gh`.
  String get path => '$_folder/gh';

  /// Gives gh the login of [token], or takes its login away with null.
  Future<void> setToken(String? token) async {
    final file = File('$_folder/token');
    if (token == null) {
      if (file.existsSync()) await file.delete();
    } else {
      await file.writeAsString('$token\n');
    }
  }

  /// Names gh's login [login].
  Future<void> setLogin(String login) =>
      File('$_folder/login').writeAsString('$login\n');

  /// The processes that started gh, one for each time, in order.
  List<int> get startedBy => [
    for (final line in File('$_folder/parents').readAsLinesSync())
      int.parse(line),
  ];

  /// How many times gh was asked for the token.
  int get asked {
    final file = File('$_folder/asked');
    return file.existsSync() ? file.readAsLinesSync().length : 0;
  }
}

/// The failure [action] ends in; a test fails when it answers instead.
Future<GitHubException> failureOf(Future<Object?> action) async {
  try {
    await action;
  } on GitHubException catch (failure) {
    return failure;
  }
  throw StateError('GitHub answered: no failure');
}

/// A client of [fake] asking [gh] for its token, on the clock [now], adding
/// what it logs to [log], and keeping [keptReads] URLs' answers; closed after
/// the test or group.
GitHubClient clientOf(
  FakeGitHub fake,
  FakeGh gh, {
  required DateTime Function() now,
  required List<String> log,
  int keptReads = 512,
}) {
  final client = GitHubClient(
    api: fake.api,
    gh: gh.path,
    now: now,
    keptReads: keptReads,
    log: log.add,
  );
  addTearDown(client.close);
  return client;
}
