import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart' show IOClient;

import '../server_clock.dart';

/// Why a read of GitHub failed.
enum GitHubFailure {
  /// gh has no login for github.com, or couldn't run.
  noLogin,

  /// GitHub refused gh's login (401), even after gh was asked again.
  unauthorized,

  /// The rate limit holds every call until [GitHubException.until].
  rateLimited,

  /// GitHub couldn't be reached, or didn't answer in time.
  unreachable,

  /// GitHub answered with another error, such as 404 for a thread's subject
  /// that's gone: [GitHubException.status], with its message.
  refused,
}

/// A read of GitHub that failed, and why.
final class GitHubException implements Exception {
  const GitHubException(this.failure, this.message, {this.status, this.until});

  final GitHubFailure failure;
  final String message;

  /// GitHub's status, when it answered.
  final int? status;

  /// When calls go again, for [GitHubFailure.rateLimited].
  final DateTime? until;

  @override
  String toString() => 'GitHubException(${failure.name}): $message';
}

/// One read of a URL: its body, and whether it changed since the last read
/// of that URL. A 304, or a read the poll interval held back, answers the
/// body kept from before.
final class GitHubRead {
  GitHubRead._(this.changed, this._kept);

  /// Whether the body differs from the one the last read of this URL
  /// answered; a first read's always does.
  final bool changed;
  final _Kept _kept;

  /// The body as JSON, decoded once per read.
  late final Object? json = jsonDecode(_kept.body);

  /// GitHub's X-Poll-Interval for this URL, if its answers carry one.
  Duration? get pollInterval => _kept.pollInterval;
}

/// The pages of a list, read through their Links (S60), every page
/// conditionally.
final class GitHubPages {
  GitHubPages._(this.changed, this._pages, this._listOf);

  /// Whether the list differs from the one the last read of it answered
  /// whole. A read that failed partway answered nothing, so the next one
  /// compares with the one before it.
  final bool changed;

  final List<_Kept> _pages;

  /// The field of each page's object that holds its items, as a compare's
  /// `commits`; null for pages that are lists.
  final String? _listOf;

  /// Every page's items, in order.
  late final List<Object?> items = [
    for (final page in _pages)
      ...switch ((jsonDecode(page.body), _listOf)) {
        (final List<Object?> items, null) => items,
        (final Map<String, Object?> object, final field?) =>
          object[field] as List<Object?>? ?? const [],
        _ => const [],
      },
  ];

  /// The first page's X-Poll-Interval, if its answers carry one.
  Duration? get pollInterval => _pages.first.pollInterval;
}

/// The calls that the reads given it made of GitHub (S672), as a first
/// reading of a project's PRs counts its own.
final class GitHubCalls {
  /// How many were made, a page of a list each: a 304 too, and one that the
  /// rate limit held, but not an answer that the poll interval kept.
  var made = 0;

  /// How many of them failed.
  var failed = 0;

  /// Whether GitHub was out of reach for one: it didn't answer, its rate
  /// limit held the call, or gh's login was missing or refused. An answer
  /// with another error isn't that.
  var lost = false;

  /// Counts [other]'s too.
  void add(GitHubCalls other) {
    made += other.made;
    failed += other.failed;
    lost = lost || other.lost;
  }
}

/// GitHub's REST API, read as your gh login (S60; SPEC §15, §26).
///
/// The token is gh's (`gh auth token`), asked at the first call and again
/// after a 401, which tries its call once more when the token changed. With
/// no login, a read fails and the next asks gh again, so `gh auth login`
/// needs no restart.
///
/// Reads are conditional: each sends the last ETag of its URL as
/// If-None-Match, and the notifications send Last-Modified as
/// If-Modified-Since too, which GitHub ignores there (the probe,
/// `docs/probes/s60-probe.txt`). A 304 changes nothing. A URL whose answers
/// carry X-Poll-Interval isn't called again sooner. The rate limit stops
/// every call until its reset, or a secondary limit's Retry-After, else a
/// minute doubling while it repeats; the log says so once, and again when
/// GitHub answers.
///
/// A write, Post's (S150, S258; github.md, What Post sends) or your star
/// (S642; stars.md), goes once: only a 401, for which GitHub wrote nothing,
/// sends it again. A GraphQL
/// read (S258) goes the same way, a POST that's never conditional.
///
/// Calls only go to the API's own origin, so the token reaches nothing
/// else.
final class GitHubClient {
  GitHubClient({
    Uri? api,
    String? gh = 'gh',
    http.Client? client,
    DateTime Function()? now,
    int keptReads = 512,
    void Function(String message)? log,
  }) : this._(
         client ?? http.Client(),
         client == null,
         api: api,
         gh: gh,
         now: now,
         keptReads: keptReads,
         log: log,
       );

  GitHubClient._(
    this._http,
    this._ownsHttp, {
    required Uri? api,
    required this.gh,
    required DateTime Function()? now,
    required this.keptReads,
    required void Function(String message)? log,
  }) : api = api ?? Uri.https('api.github.com'),
       _now = now ?? serverNow,
       _log = log ?? ((_) {});

  /// The variable that names GitHub's stand-in on this machine, which a
  /// test's server reads in GitHub's place (S618): an origin, as
  /// `http://127.0.0.1:41234`, whose API answers at its root, as GitHub's
  /// does at api.github.com, and whose PRs' answers name their clones, so
  /// it names both.
  static const standInVariable = 'RUDDR_GITHUB';

  /// The GitHub the server reads, from [environment], once, as it starts
  /// (S618): GitHub's own API, asking [gh] for its token and logging to
  /// [log], unless [standInVariable] names a stand-in on this machine,
  /// `127.0.0.1` or `localhost`, read in its place. gh's token goes with
  /// every call, so one it names elsewhere is refused: [log] says so, and
  /// the server reads no GitHub, never GitHub's own in its place. The
  /// stand-in is called directly, whatever proxy the environment names,
  /// which would read the token over its plain HTTP; GitHub's own is
  /// HTTPS, which a proxy only tunnels.
  static GitHubClient? started(
    Map<String, String> environment, {
    required String? gh,
    required void Function(String message) log,
  }) {
    final named = environment[standInVariable];
    if (named == null) return GitHubClient(gh: gh, log: log);
    final address = Uri.tryParse(named);
    if (address == null ||
        (address.scheme != 'http' && address.scheme != 'https') ||
        (address.host != '127.0.0.1' && address.host != 'localhost') ||
        address.userInfo.isNotEmpty ||
        (address.path.isNotEmpty && address.path != '/') ||
        address.hasQuery ||
        address.hasFragment) {
      log(
        '$standInVariable names "$named", not a stand-in on this machine '
        '(http://127.0.0.1:<port> or http://localhost:<port>): the server '
        'reads no GitHub',
      );
      return null;
    }
    return GitHubClient._(
      IOClient(HttpClient()..findProxy = (_) => 'DIRECT'),
      true,
      api: Uri(scheme: address.scheme, host: address.host, port: address.port),
      gh: gh,
      now: null,
      keptReads: 512,
      log: log,
    );
  }

  /// Where the API answers: GitHub's, or a test's fake.
  final Uri api;

  /// The gh to ask for the token, by its full path as the server found it
  /// (S137); null for none, and GitHub is off.
  final String? gh;

  /// How many URLs' last answers are kept for conditional reads, the latest
  /// answered; another URL's next read is a full one, still unchanged when
  /// its body is.
  final int keptReads;

  /// The API version every call asks for.
  static const apiVersion = '2022-11-28';

  /// The waits for a secondary rate limit that names none: a minute, doubling
  /// while it repeats, to 64 minutes at most.
  static const _secondaryWait = Duration(minutes: 1);
  static const _secondaryDoublings = 6;

  static const _timeout = Duration(seconds: 30);

  final http.Client _http;
  final bool _ownsHttp;
  final DateTime Function() _now;
  final void Function(String message) _log;

  /// Each URL's last answer, the least recently answered first.
  final _kept = <Uri, _Kept>{};

  /// What each read (`read <url>`) and list (`list <url>`) last answered: the
  /// first 8 bytes of its pages' SHA-256. Kept for the server's run, with no
  /// bound, so no bound can make an unchanged read look changed (S60's
  /// review).
  final _delivered = <String, int>{};

  /// gh's token, as last asked; null until it gives one.
  Future<String>? _token;

  Future<String>? _login;

  /// No call goes before this, for the rate limit.
  DateTime? _waitUntil;

  /// Secondary limits naming no wait, in a row.
  var _secondaryLimits = 0;

  /// What the log last said went wrong; null once GitHub answered.
  String? _trouble;

  /// Your login, from `GET /user`; asked again once gh's token changes.
  /// [calls] counts the call it makes, none for a login it holds.
  Future<String> login({GitHubCalls? calls}) async {
    final login = _login ??= () async {
      final user = await read('/user', calls: calls);
      return (user.json as Map<String, Object?>)['login'] as String;
    }();
    try {
      return await login;
    } on Object {
      if (identical(_login, login)) _login = null;
      rethrow;
    }
  }

  /// Your login as gh names it itself, with no call of GitHub (S642): null
  /// with none, or with no gh. Once it's another than it was, as after
  /// `gh auth switch`, gh is asked its token again, so what goes next goes
  /// as the login this names.
  Future<String?> loginHere() async {
    final login = await _namedByGh();
    if (_named case final before? when before != login) _token = null;
    _named = login;
    return login;
  }

  /// The login [loginHere] gave last.
  String? _named;

  Future<String?> _namedByGh() async {
    final gh = this.gh;
    if (gh == null) return null;
    try {
      final result = await Process.run(gh, [
        'config',
        'get',
        'user',
        '--host',
        'github.com',
      ]);
      final login = (result.stdout as String).trim();
      return result.exitCode != 0 || login.isEmpty ? null : login;
    } on ProcessException {
      return null;
    }
  }

  /// Reads [url], a path of the API or one of its own URLs, its call
  /// counted in [calls].
  Future<GitHubRead> read(String url, {GitHubCalls? calls}) async {
    final resolved = _resolve(url);
    final kept = await _get(resolved, calls);
    return GitHubRead._(_answered('read $resolved', [kept.body]), kept);
  }

  /// Reads every page of the list at [url], following each page's Link to the
  /// next: its answer's, or the last one's for a 304 that carries none, as
  /// the notifications' don't. Each page is the list, or, with [listOf], an
  /// object whose field [listOf] holds its part of it, as a compare's
  /// `commits` (S374). [calls] counts a call a page.
  Future<GitHubPages> readPages(
    String url, {
    String? listOf,
    GitHubCalls? calls,
  }) async {
    final resolved = _resolve(url);
    final pages = <_Kept>[];
    final seen = <Uri>{};
    Uri? next = resolved;
    while (next != null && seen.add(next)) {
      final kept = await _get(next, calls);
      pages.add(kept);
      next = kept.next;
    }
    final changed = _answered('list $resolved', [
      for (final page in pages) page.body,
    ]);
    return GitHubPages._(changed, pages, listOf);
  }

  /// Notes that [read] answers [bodies], its pages'; whether they differ
  /// from what it last answered.
  bool _answered(String read, List<String> bodies) {
    final bytes = sha256.convert(utf8.encode(bodies.join('\u0000'))).bytes;
    var digest = 0;
    for (final byte in bytes.take(8)) {
      digest = digest << 8 | byte;
    }
    final before = _delivered[read];
    _delivered[read] = digest;
    return before != digest;
  }

  Uri _resolve(String url) {
    final resolved = api.resolve(url);
    if (resolved.scheme != api.scheme ||
        resolved.host != api.host ||
        resolved.port != api.port) {
      throw ArgumentError.value(url, 'url', 'not a URL of $api');
    }
    return resolved;
  }

  /// Writes [body], as JSON, to [path], a path of the API, with a POST, as
  /// your gh login (S150; github.md, What Post sends), and returns GitHub's
  /// answer as JSON. It goes once: a 401, for which GitHub wrote nothing,
  /// sends it once more when gh's token changed, and nothing else sends it
  /// again, since GitHub may have taken one it never answered. The rate
  /// limit holds it as it holds a read.
  ///
  /// Throws [GitHubException] as a read does, [GitHubFailure.refused] for
  /// any answer but a 2xx.
  Future<Object?> post(String path, Map<String, Object?> body) =>
      _postJson(path, body);

  /// Puts [path], a path of the API, with no body, as your gh login (S642):
  /// a star. It goes, and throws, as a [post] does.
  Future<void> put(String path) => _write(
    path,
    (url, token) => _http.put(url, headers: _headers(token)),
  );

  /// Reads [query], a GraphQL query of GitHub's with its [variables], as
  /// your gh login, and returns its `data` (S258: a review thread's
  /// resolved state, which REST doesn't carry). It's a POST, so it's never
  /// conditional and always costs the GraphQL limit; it goes as a [post]
  /// does, and the rate limit holds it as it holds a read.
  ///
  /// Throws [GitHubException] as a read does, [GitHubFailure.refused] for
  /// any answer but a 2xx, and for one whose `errors` GitHub filled; but,
  /// with [nullsMissing], not for one whose errors each name a place in
  /// its `data` that GitHub couldn't find (`NOT_FOUND`), which it answers
  /// null there, as `nodes(ids:)` answers an id it can't resolve (S374's
  /// probe); and, with [nullsRefused], for whatever reason it gives there,
  /// as `FORBIDDEN` for a repository whose organization asks for its SSO
  /// (S673).
  Future<Map<String, Object?>> graphql(
    String query, {
    Map<String, Object?> variables = const {},
    bool nullsMissing = false,
    bool nullsRefused = false,
  }) async {
    final answer = await _postJson('/graphql', {
      'query': query,
      'variables': variables,
    });
    if (answer
        case {
          'errors': final List errors,
        }
        when errors.isNotEmpty &&
            !(nullsRefused && errors.every(_placed)) &&
            !(nullsMissing && errors.every(_missing))) {
      final said = [
        for (final error in errors)
          if (error case {'message': final String message}) message,
      ].join('; ');
      throw GitHubException(
        GitHubFailure.refused,
        'GitHub\'s GraphQL answered errors: $said',
      );
    }
    if (answer case {'data': final Map<String, Object?> data}) return data;
    throw const GitHubException(
      GitHubFailure.refused,
      'GitHub\'s GraphQL answered no data',
    );
  }

  /// Whether [error], one of a GraphQL answer's `errors`, is GitHub's
  /// `NOT_FOUND` of a place in its `data`.
  static bool _missing(Object? error) =>
      _placed(error) && (error! as Map)['type'] == 'NOT_FOUND';

  /// Whether [error], one of a GraphQL answer's `errors`, names a place in
  /// its `data`.
  static bool _placed(Object? error) =>
      error is Map &&
      error['path'] is List &&
      (error['path'] as List).isNotEmpty;

  /// POSTs [body], as JSON, to [path], as [post] says.
  Future<Object?> _postJson(String path, Map<String, Object?> body) async {
    final json = jsonEncode(body);
    final response = await _write(
      path,
      (url, token) => _http.post(
        url,
        headers: {..._headers(token), 'content-type': 'application/json'},
        body: json,
      ),
    );
    final answer = utf8.decode(response.bodyBytes);
    return answer.trim().isEmpty ? null : jsonDecode(answer);
  }

  /// GitHub's answer, a 2xx, to the write [send] makes of [path] with gh's
  /// token: sent once, and once more after a 401 when that token changed,
  /// as [post] says.
  Future<http.Response> _write(
    String path,
    Future<http.Response> Function(Uri url, String token) send,
  ) async {
    final url = _resolve(path);
    _holdForLimit();
    final token = await _tokenNow();
    var response = await _reaching(() => send(url, token));
    if (response.statusCode == HttpStatus.unauthorized) {
      final fresh = await _tokenAfterRefusal(token);
      if (fresh != token) response = await _reaching(() => send(url, fresh));
    }
    _refuseFor(response);
    final status = response.statusCode;
    if (status < 200 || status >= 300) _refused(response);
    _wentThrough(response.headers);
    return response;
  }

  /// Throws while the rate limit holds every call.
  void _holdForLimit() {
    if (_waitUntil case final until? when _now().isBefore(until)) {
      throw GitHubException(
        GitHubFailure.rateLimited,
        'GitHub\'s rate limit holds calls until ${until.toIso8601String()}',
        until: until,
      );
    }
  }

  /// [url]'s answer: GitHub's, its call counted in [calls], or the one kept
  /// while the poll interval holds.
  Future<_Kept> _get(Uri url, GitHubCalls? calls) async {
    final before = _kept[url];
    if (before?.pollAfter case final after? when _now().isBefore(after)) {
      return before!;
    }
    calls?.made++;
    try {
      return await _answerOf(url, before);
    } on GitHubException catch (error) {
      if (calls != null) {
        calls
          ..failed += 1
          ..lost = calls.lost || error.failure != GitHubFailure.refused;
      }
      rethrow;
    }
  }

  /// GitHub's answer to [url], [before] the one kept of it.
  Future<_Kept> _answerOf(Uri url, _Kept? before) async {
    _holdForLimit();
    final token = await _tokenNow();
    var response = await _send(url, token, before);
    if (response.statusCode == HttpStatus.unauthorized) {
      final fresh = await _tokenAfterRefusal(token);
      if (fresh != token) response = await _send(url, fresh, _kept[url]);
    }
    return _answer(url, response);
  }

  /// The headers every call sends with [token].
  static Map<String, String> _headers(String token) => {
    'authorization': 'Bearer $token',
    'accept': 'application/vnd.github+json',
    'x-github-api-version': apiVersion,
    'user-agent': 'ruddr',
  };

  Future<http.Response> _send(Uri url, String token, _Kept? kept) => _reaching(
    () => _http.get(
      url,
      headers: {
        ..._headers(token),
        'if-none-match': ?kept?.etag,
        if (url.path == '/notifications')
          'if-modified-since': ?kept?.lastModified,
      },
    ),
  );

  /// [call]'s answer, in time; a failure to reach GitHub as one.
  Future<http.Response> _reaching(Future<http.Response> Function() call) async {
    try {
      return await call().timeout(_timeout);
    } on Object catch (error) {
      if (error is! IOException &&
          error is! http.ClientException &&
          error is! TimeoutException) {
        rethrow;
      }
      final message = 'could not reach GitHub: $error';
      _say('unreachable', message);
      throw GitHubException(GitHubFailure.unreachable, message);
    }
  }

  _Kept _answer(Uri url, http.Response response) {
    final status = response.statusCode;
    final headers = response.headers;
    _refuseFor(response);
    final pollInterval = switch (int.tryParse(
      headers['x-poll-interval'] ?? '',
    )) {
      final seconds? when seconds > 0 => Duration(seconds: seconds),
      _ => null,
    };
    final _Kept answer;
    if (status == HttpStatus.notModified && _kept[url] != null) {
      final kept = _kept[url]!;
      answer = kept.answered(
        etag: headers['etag'],
        // A list's 304 names its pages as they are now, except the
        // notifications', which carry no Link.
        next: headers.containsKey('link') ? _next(headers['link']) : kept.next,
        pollInterval: pollInterval,
        at: _now(),
      );
    } else if (status >= 200 && status < 300) {
      answer = _Kept(
        body: utf8.decode(response.bodyBytes),
        etag: headers['etag'],
        lastModified: headers['last-modified'],
        next: _next(headers['link']),
        pollInterval: pollInterval,
        at: _now(),
      );
    } else {
      _refused(response);
    }
    _kept.remove(url);
    _kept[url] = answer;
    while (_kept.length > keptReads) {
      _kept.remove(_kept.keys.first);
    }
    _wentThrough(headers);
    return answer;
  }

  /// Throws for [response] when it's a 401 or a rate limit's.
  void _refuseFor(http.Response response) {
    final status = response.statusCode;
    final headers = response.headers;
    if (status == HttpStatus.unauthorized) {
      // gh was asked again for this call: the next one's 401 asks it again.
      final message =
          'GitHub refused gh\'s login (401 ${_message(response)}): '
          'run `gh auth login`';
      _say('unauthorized', message);
      throw GitHubException(
        GitHubFailure.unauthorized,
        message,
        status: status,
      );
    }
    if (_rateLimit(response) case final wait?) {
      final until = _now().add(wait.wait);
      _waitUntil = until;
      final message =
          'GitHub\'s ${wait.why} ($status, ${_left(headers)}): no calls until '
          '${until.toIso8601String()}';
      _say(message, message);
      throw GitHubException(
        GitHubFailure.rateLimited,
        message,
        status: status,
        until: until,
      );
    }
  }

  /// Throws for [response], an answer that's neither a 2xx nor a 304 kept.
  Never _refused(http.Response response) {
    _limitUsedUp(response.headers);
    throw GitHubException(
      GitHubFailure.refused,
      'GitHub answered ${response.statusCode}: ${_message(response)}',
      status: response.statusCode,
    );
  }

  /// Notes that GitHub answered, with [headers].
  void _wentThrough(Map<String, String> headers) {
    _secondaryLimits = 0;
    if (_trouble != null) {
      _trouble = null;
      _log('GitHub answers again');
    }
    _limitUsedUp(headers);
  }

  /// Stops the calls until the rate limit's reset when [headers], an
  /// answer's, say none are left.
  void _limitUsedUp(Map<String, String> headers) {
    if (headers['x-ratelimit-remaining'] == '0') {
      if (_reset(headers) case final reset?) {
        _waitUntil = reset;
        final message =
            'GitHub\'s rate limit is used up (${_left(headers)}): no calls '
            'until ${reset.toIso8601String()}';
        _say(message, message);
      }
    }
  }

  /// The wait a rate-limited answer asks for, and which limit; null when the
  /// answer isn't one.
  ({Duration wait, String why})? _rateLimit(http.Response response) {
    final status = response.statusCode;
    if (status != HttpStatus.forbidden &&
        status != HttpStatus.tooManyRequests) {
      return null;
    }
    final headers = response.headers;
    final retryAfter = int.tryParse(headers['retry-after'] ?? '');
    final usedUp = headers['x-ratelimit-remaining'] == '0';
    final said = _message(response).toLowerCase();
    if (status == HttpStatus.forbidden &&
        retryAfter == null &&
        !usedUp &&
        !said.contains('rate limit')) {
      return null;
    }
    final why = usedUp && !said.contains('secondary')
        ? 'rate limit'
        : 'secondary rate limit';
    if (retryAfter != null && retryAfter >= 0) {
      return (wait: Duration(seconds: retryAfter), why: why);
    }
    if (usedUp) {
      if (_reset(headers) case final reset?) {
        return (wait: reset.difference(_now()), why: why);
      }
    }
    final doublings = math.min(_secondaryLimits++, _secondaryDoublings);
    return (wait: _secondaryWait * (1 << doublings), why: why);
  }

  /// When the rate limit resets, from its header.
  static DateTime? _reset(Map<String, String> headers) =>
      switch (int.tryParse(headers['x-ratelimit-reset'] ?? '')) {
        final seconds? => DateTime.fromMillisecondsSinceEpoch(
          seconds * 1000,
          isUtc: true,
        ),
        null => null,
      };

  static String _left(Map<String, String> headers) => switch ((
    headers['x-ratelimit-remaining'],
    headers['x-ratelimit-limit'],
  )) {
    (final left?, final limit?) => '$left of $limit left',
    _ => 'no limit named',
  };

  /// The next page in a Link header, if any.
  Uri? _next(String? link) {
    if (link == null) return null;
    for (final part in link.split(',')) {
      final match = RegExp(r'^\s*<([^>]*)>(.*)$').firstMatch(part);
      if (match == null) continue;
      if (RegExp(r'rel="?next"?').hasMatch(match[2]!)) {
        final next = Uri.parse(match[1]!);
        if (next.scheme == api.scheme &&
            next.host == api.host &&
            next.port == api.port) {
          return next;
        }
      }
    }
    return null;
  }

  /// GitHub's message in an error's body, else its body as it came.
  static String _message(http.Response response) {
    try {
      final body = jsonDecode(response.body);
      if (body case {'message': final String message}) return message;
    } on FormatException {
      // Not JSON: the body itself.
    }
    return response.body.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// gh's token: asked now unless it's been given.
  Future<String> _tokenNow() async {
    final token = _token ??= _askGh();
    try {
      return await token;
    } on Object {
      if (identical(_token, token)) _token = null;
      rethrow;
    }
  }

  /// gh's token after GitHub refused [refused]: asked again, unless another
  /// call has already asked since.
  Future<String> _tokenAfterRefusal(String refused) async {
    final current = _token;
    if (current != null) {
      try {
        if (await current == refused && identical(_token, current)) {
          _token = null;
        }
      } on GitHubException {
        // Asked again below.
      }
    }
    return _tokenNow();
  }

  Future<String> _askGh() async {
    final gh = this.gh;
    if (gh == null) {
      const message =
          'there\'s no gh on this machine: install GitHub\'s CLI, or name it '
          'in settings.yaml';
      _say('noLogin', message);
      throw GitHubException(GitHubFailure.noLogin, message);
    }
    final ProcessResult result;
    try {
      result = await Process.run(gh, [
        'auth',
        'token',
        '--hostname',
        'github.com',
      ]);
    } on ProcessException catch (error) {
      final message = 'could not run gh: ${error.message}';
      _say('noLogin', message);
      throw GitHubException(GitHubFailure.noLogin, message);
    }
    final token = (result.stdout as String).trim();
    if (result.exitCode != 0 || token.isEmpty) {
      final said = (result.stderr as String).trim();
      final message =
          'gh has no login for github.com'
          '${said.isEmpty ? '' : ' ($said)'}: run `gh auth login`';
      _say('noLogin', message);
      throw GitHubException(GitHubFailure.noLogin, message);
    }
    if (_asked case final before? when before != token) {
      // Another login, maybe another account's. Kept answers stay: GitHub's
      // ETags vary by token.
      _login = null;
    }
    _asked = token;
    return token;
  }

  /// The token gh gave last.
  String? _asked;

  /// Logs [message] unless what went wrong is still [key].
  void _say(String key, String message) {
    if (_trouble == key) return;
    _trouble = key;
    _log(message);
  }

  void close() {
    if (_ownsHttp) _http.close();
  }
}

/// A URL's last answer.
final class _Kept {
  _Kept({
    required this.body,
    required this.etag,
    required this.lastModified,
    required this.next,
    required this.pollInterval,
    required DateTime at,
  }) : pollAfter = pollInterval == null ? null : at.add(pollInterval);

  final String body;
  final String? etag;
  final String? lastModified;

  /// The next page, from its Link.
  final Uri? next;
  final Duration? pollInterval;

  /// No call goes for this URL before this.
  final DateTime? pollAfter;

  /// This answer, as a 304 [at] keeps it.
  _Kept answered({
    required String? etag,
    required Uri? next,
    required Duration? pollInterval,
    required DateTime at,
  }) => _Kept(
    body: body,
    etag: etag ?? this.etag,
    lastModified: lastModified,
    next: next,
    pollInterval: pollInterval ?? this.pollInterval,
    at: at,
  );
}
