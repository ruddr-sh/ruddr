import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:ruddr_server/src/github/github_client.dart';
import 'package:test/test.dart';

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

/// GitHub's REST API on a loopback port of its own, with made-up content in
/// GitHub's shapes (S60), answering as GitHub did in S60's probe
/// (`docs/probes/s60-probe.txt`):
///
/// - Every answer to a token it accepts carries the rate limit's headers.
///   A 200 or a 404 uses one call and a 304 none; with none left, it answers
///   403 with GitHub's message.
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

  /// The notifications, in any order.
  final threads = <Map<String, Object?>>[];

  /// The issues posted, in order.
  final issues = <PostedToGitHub>[];

  /// The notifications' Last-Modified.
  DateTime notificationsModified = DateTime.utc(2026, 11, 10, 20);

  /// The notifications' X-Poll-Interval.
  Duration pollInterval = const Duration(seconds: 60);

  /// The rate limit: calls an hour, how many are left, and when it resets.
  int limit = 5000;
  int remaining = 5000;
  DateTime reset = DateTime.utc(2026, 11, 10, 22);

  final _resources = <String, ({String body, DateTime modified})>{};
  final _lists = <String, ({List<Object?> items, DateTime modified})>{};
  final _next =
      <
        ({
          String? path,
          int status,
          Map<String, String> headers,
          String? body,
        })
      >[];

  /// GitHub's 401 body.
  static const badCredentials =
      '{"message":"Bad credentials","documentation_url":'
      '"https://docs.github.com/rest","status":"401"}';

  /// Puts [body] at [path], last modified at [modified].
  void put(String path, Object? body, {required DateTime modified}) =>
      _resources[path] = (body: jsonEncode(body), modified: modified);

  /// Puts the list of [items] at [path], a path with no query, last modified
  /// at [modified], read a page at a time.
  void putList(
    String path,
    List<Object?> items, {
    required DateTime modified,
  }) => _lists[path] = (items: [...items], modified: modified);

  /// Answers the next request, or the next to [path] (with its query), with
  /// [status], [headers] and [body], as GitHub's secondary limit might.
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

  Future<void> _answer(HttpRequest request) async {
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
    final response = request.response;
    final canned = _next.indexWhere(
      (next) => next.path == null || next.path == path,
    );
    if (canned >= 0) {
      final next = _next.removeAt(canned);
      response.statusCode = next.status;
      next.headers.forEach(response.headers.set);
      if (next.body case final body? when next.status != 304) {
        response.headers.contentType = ContentType.json;
        response.write(body);
      }
      return response.close();
    }
    final authorization = headers['authorization'];
    if (authorization != 'Bearer $token' && authorization != 'token $token') {
      response.statusCode = HttpStatus.unauthorized;
      response.headers.contentType = ContentType.json;
      response.write(badCredentials);
      return response.close();
    }
    if (remaining == 0) {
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
      return response.close();
    }
    final issuesOf = request.method == 'POST'
        ? RegExp(r'^/repos/([^/]+/[^/]+)/issues$').firstMatch(path)
        : null;
    if (issuesOf != null) return _postIssue(response, issuesOf[1]!, body);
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
        : switch ((_resources[path], _lists[request.uri.path])) {
            (final resource?, _) => (
              body: resource.body,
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
            (null, null) => null,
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
      return response.close();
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
      return response.close();
    }
    remaining--;
    _rateLimit(response);
    response.headers.contentType = ContentType.json;
    response.write(answer.body);
    return response.close();
  }

  /// Makes [repository]'s next issue of [body], a request's, and answers
  /// 201 with it; 422 for a body with no title, as GitHub does.
  Future<void> _postIssue(
    HttpResponse response,
    String repository,
    String body,
  ) {
    final fields = jsonDecode(body) as Map<String, Object?>;
    remaining--;
    _rateLimit(response);
    response.headers.contentType = ContentType.json;
    final title = fields['title'];
    if (title is! String || title.isEmpty) {
      response.statusCode = HttpStatus.unprocessableEntity;
      response.write(
        '{"message":"Validation Failed","documentation_url":'
        '"https://docs.github.com/rest","status":"422"}',
      );
      return response.close();
    }
    final number =
        issues.where((issue) => issue.repository == repository).length + 1;
    issues.add((
      repository: repository,
      number: number,
      title: title,
      body: fields['body'] as String? ?? '',
    ));
    response.statusCode = HttpStatus.created;
    response.write(
      jsonEncode({
        'number': number,
        'html_url': 'https://github.com/$repository/issues/$number',
        'title': title,
        'body': fields['body'],
        'state': 'open',
      }),
    );
    return response.close();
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
      body: jsonEncode(
        items.skip((page - 1) * perPage).take(perPage).toList(),
      ),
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
/// none fails as gh does with no login. Gone after the test or group that
/// made it.
final class FakeGh {
  FakeGh._(this._folder);

  static Future<FakeGh> make({required String? token}) async {
    final folder = await Directory.systemTemp.createTemp('fake-gh.');
    addTearDown(() => folder.delete(recursive: true));
    final gh = FakeGh._(folder.path);
    await File(gh.path).writeAsString(_script);
    final chmod = await Process.run('chmod', ['755', gh.path]);
    if (chmod.exitCode != 0) throw StateError('chmod: ${chmod.stderr}');
    await gh.setToken(token);
    return gh;
  }

  static const _script = r'''#!/bin/sh
here=$(dirname "$0")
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
