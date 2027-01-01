import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart' show IOClient;
import 'package:ruddr_client/refusal_words.dart' show sentenceOf;

import '../one_line.dart';
import '../refusals.dart';
import '../server_clock.dart';
import '../starts/limits.dart';
import '../starts/starts.dart';
import 'github_words.dart';

/// Why a read of GitHub failed.
enum GitHubFailure {
  /// gh has no login for github.com, or couldn't run.
  noLogin,

  /// GitHub refused gh's login (401), even after gh was asked again.
  unauthorized,

  /// A rate limit holds the call until [GitHubException.until]: the hour of
  /// the API it goes through, spent, or a secondary one.
  rateLimited,

  /// GitHub couldn't be reached, or didn't answer in time.
  unreachable,

  /// GitHub answered with another error, such as 404 for a thread's subject
  /// that's gone: [GitHubException.status], with its message.
  refused,
}

/// A read of GitHub that failed, and why.
final class GitHubException implements Exception {
  const GitHubException(
    this.failure,
    this.message, {
    this.status,
    this.until,
    this.said,
  });

  final GitHubFailure failure;
  final String message;

  /// GitHub's own words, alone, for one it answered as [GitHubFailure.refused]:
  /// what a refusal of what you did there says (S1006).
  final String? said;

  /// GitHub's status, when it answered.
  final int? status;

  /// When calls go again, for [GitHubFailure.rateLimited].
  final DateTime? until;

  /// What a refusal it ends in says to a person (`refusal`), its `{at}` being
  /// [until].
  String get says => switch (failure) {
    GitHubFailure.noLogin || GitHubFailure.unauthorized => sentenceOf(
      '$yourPc isn\'t signed in to GitHub. In a terminal there, run '
      '`gh auth login`.',
    ),
    GitHubFailure.rateLimited when until != null =>
      'GitHub\'s limit is reached. Ruddr reads it again at {at}.',
    GitHubFailure.rateLimited =>
      'GitHub\'s limit is reached. Try again in a few minutes.',
    GitHubFailure.unreachable =>
      'GitHub didn\'t answer. Check the connection of $yourPc, then try '
          'again.',
    GitHubFailure.refused => switch (status) {
      HttpStatus.forbidden => 'Your GitHub account isn\'t allowed to do this.',
      HttpStatus.notFound =>
        'GitHub doesn\'t have this, or your account can\'t see it.',
      final status? when status >= 400 && status < 500 =>
        'GitHub refused this. Check it on GitHub, then try again.',
      _ => 'GitHub had an error. Try again.',
    },
  };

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
  /// How many were made, a page of a list or a question of GraphQL's each: a
  /// 304 too, and one that the rate limit held, but not an answer that the
  /// poll interval kept.
  var made = 0;

  /// How many of them failed.
  var failed = 0;

  /// Whether GitHub was out of reach for one: it didn't answer, its rate
  /// limit held the call, or gh's login was missing or refused. An answer
  /// with another error isn't that.
  var lost = false;

  /// Counts one more, that failed as [error].
  void fell(GitHubException error) {
    failed += 1;
    lost = lost || error.failure != GitHubFailure.refused;
  }

  /// Counts [other]'s too.
  void add(GitHubCalls other) {
    made += other.made;
    failed += other.failed;
    lost = lost || other.lost;
  }
}

/// GitHub's two hours, each to its own end (S724): its REST API counts calls
/// and its GraphQL API points, so one that's spent holds only what goes
/// through it.
enum _Hour {
  rest('REST'),
  graphql('GraphQL');

  const _Hour(this.api);

  /// The API it's of, as the log names it.
  final String api;

  /// The hour a call of [url] counts in.
  static _Hour of(Uri url) => url.path == '/graphql' ? graphql : rest;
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
/// carry X-Poll-Interval isn't called again sooner.
///
/// **The rate limit** is two hours apart, REST's calls and GraphQL's points
/// (S724; [_Hour]): one that's spent stops what goes through its own API
/// until its reset, and the other's calls go on, so Post, a star and a
/// review wait on the one they use. A secondary limit is told for the
/// account, so it stops every call, for its Retry-After, else a minute
/// doubling while it repeats. The log says each once, and again when GitHub
/// answers. A read that spares the hour (S720), as a project's PRs', which
/// goes by itself every minute, waits for the next one once a fifth of its
/// own is left, so that what you press, and every other read, has that.
///
/// A write, Post's (S150, S258; github.md, What Post sends) or your star
/// (S642; stars.md), goes once: only a 401, for which GitHub wrote nothing,
/// sends it again. A GraphQL
/// read (S258) goes the same way, a POST that's never conditional.
///
/// Calls only go to the API's own origin, so the token reaches nothing
/// else: a file that GitHub keeps elsewhere, a job's log, is read with none
/// ([open]).
final class GitHubClient {
  GitHubClient({
    Uri? api,
    String? gh = 'gh',
    http.Client? client,
    DateTime Function()? now,
    int keptReads = 512,
    Duration ghWithin = answersWithin,
    void Function(String message)? log,
  }) : this._(
         client ?? http.Client(),
         client == null,
         api: api,
         gh: gh,
         now: now,
         keptReads: keptReads,
         ghWithin: ghWithin,
         log: log,
       );

  GitHubClient._(
    this._http,
    this._ownsHttp, {
    required Uri? api,
    required this.gh,
    required DateTime Function()? now,
    required this.keptReads,
    this.ghWithin = answersWithin,
    required void Function(String message)? log,
  }) : api = api ?? _gitHubs,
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

  /// How long gh may take to say who you are: every call to GitHub waits for
  /// it.
  final Duration ghWithin;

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

  /// No call goes before this, through either API, for a secondary limit.
  DateTime? _waitUntil;

  /// Until when each hour that's spent holds its own calls. GitHub's answers
  /// don't agree on an hour, neither on what's left nor on when it ends: the
  /// one that says it's spent the longest counts, whatever another says.
  final _spent = <_Hour, DateTime>{};

  /// What each hour has left, of how much and until when, as the answer that
  /// left it least says ([_spent]).
  final _room = <_Hour, ({int left, int limit, DateTime reset})>{};

  /// The part of an hour that a read that spares it leaves: a fifth.
  static const _spares = 5;

  /// Secondary limits naming no wait, in a row.
  var _secondaryLimits = 0;

  /// What the log last said went wrong; null once GitHub answered.
  String? _trouble;

  /// Your login, from `GET /user`; asked again once gh's token changes.
  /// [calls] counts the call it makes, none for a login it holds, which
  /// waits as a [read]'s with [sparing].
  Future<String> login({GitHubCalls? calls, bool sparing = false}) async {
    final login = _login ??= () async {
      final user = await read('/user', calls: calls, sparing: sparing);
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
      final result = await Starts.here.run(gh, [
        'config',
        'get',
        'user',
        '--host',
        'github.com',
      ], within: ghWithin);
      final login = (result.stdout as String).trim();
      return result.exitCode != 0 || login.isEmpty ? null : login;
    } on ProcessException {
      return null;
    }
  }

  /// Reads [url], a path of the API or one of its own URLs, its call
  /// counted in [calls]. With [sparing], it waits for the next hour, as one
  /// the rate limit holds, once a fifth of this one is left (S720).
  Future<GitHubRead> read(
    String url, {
    GitHubCalls? calls,
    bool sparing = false,
  }) async {
    final resolved = _resolve(url);
    final kept = await _get(resolved, calls, sparing: sparing);
    return GitHubRead._(_answered('read $resolved', [kept.body]), kept);
  }

  /// Reads every page of the list at [url], following each page's Link to the
  /// next: its answer's, or the last one's for a 304 that carries none, as
  /// the notifications' don't. Each page is the list, or, with [listOf], an
  /// object whose field [listOf] holds its part of it, as a compare's
  /// `commits` (S374). [calls] counts a call a page, and each waits as a
  /// [read]'s with [sparing].
  Future<GitHubPages> readPages(
    String url, {
    String? listOf,
    GitHubCalls? calls,
    bool sparing = false,
  }) async {
    final resolved = _resolve(url);
    final pages = <_Kept>[];
    final seen = <Uri>{};
    Uri? next = resolved;
    while (next != null && seen.add(next)) {
      final kept = await _get(next, calls, sparing: sparing);
      pages.add(kept);
      next = kept.next;
    }
    final changed = _answered('list $resolved', [
      for (final page in pages) page.body,
    ]);
    return GitHubPages._(changed, pages, listOf);
  }

  /// Opens the text GitHub keeps in a file beside its API and names at [url],
  /// a path of the API, as a job's log (S970): its bytes as they come, none of
  /// them kept here, its one call counted in [calls]. GitHub answers with where
  /// the file is, on another machine, by an address that opens it to whoever
  /// has it for some minutes: it's read with no token, and no word of it is
  /// ever said, in a failure or in the log.
  ///
  /// Throws [GitHubException] as a [read] does, [GitHubFailure.refused] with
  /// GitHub's 404 for a job that hasn't ended, and its 410 for a log it
  /// deleted. What's opened ends in [GitHubFailure.unreachable] where the rest
  /// of it doesn't come.
  Future<Stream<List<int>>> open(String url, {GitHubCalls? calls}) async {
    calls?.made++;
    try {
      final resolved = _resolve(url);
      _holdForLimit(resolved);
      Future<http.Response> send(String token) => _reaching(
        () async => http.Response.fromStream(
          await _http.send(
            http.Request('GET', resolved)
              ..followRedirects = false
              ..headers.addAll(_headers(token)),
          ),
        ),
      );
      final token = await _tokenNow();
      var answer = await send(token);
      if (answer.statusCode == HttpStatus.unauthorized) {
        final fresh = await _tokenAfterRefusal(token);
        if (fresh != token) answer = await send(fresh);
      }
      if (!answer.isRedirect) {
        _refuseFor(resolved, answer);
        _refused(resolved, answer);
      }
      _wentThrough(resolved, answer.headers);
      final place = switch (Uri.tryParse(answer.headers['location'] ?? '')) {
        final place? => resolved.resolveUri(place),
        null => null,
      };
      if (place == null ||
          place.host.isEmpty ||
          (place.scheme != 'https' && !_isApis(place))) {
        throw const GitHubException(
          GitHubFailure.refused,
          'GitHub names no place this file can be read safely at',
        );
      }
      final file = await _fileAt(place);
      if (file.statusCode != HttpStatus.ok) {
        _leave(file);
        throw GitHubException(
          GitHubFailure.refused,
          'GitHub names this file, and answers ${file.statusCode} for it',
        );
      }
      return _bytesOf(file);
    } on GitHubException catch (error) {
      calls?.fell(error);
      rethrow;
    }
  }

  /// GitHub's answer at [place], where it keeps a file beside its API: asked
  /// with no token, and with no word of the address in a failure.
  Future<http.StreamedResponse> _fileAt(Uri place, {bool follows = true}) =>
      _reaching(
        () => _http.send(
          http.Request('GET', place)
            ..followRedirects = follows
            ..headers['user-agent'] = 'ruddr',
        ),
        named: false,
      );

  /// Hears no more of [file].
  static void _leave(http.StreamedResponse file) =>
      unawaited(file.stream.listen((_) {}, onError: (_) {}).cancel());

  /// The bytes of [file] as they come, ending in [GitHubFailure.unreachable]
  /// where the rest of them doesn't.
  static Stream<List<int>> _bytesOf(http.StreamedResponse file) => file.stream
      .timeout(_timeout)
      .handleError(
        (Object error) => throw GitHubException(
          GitHubFailure.unreachable,
          'GitHub\'s file ended midway: ${error.runtimeType}',
        ),
      );

  /// Reads [path], a path of the API that has words said on GitHub, with them as
  /// GitHub draws them too, in `body_html` (S1037). It isn't kept: the addresses
  /// of its pictures there open them to whoever has them, for some minutes.
  ///
  /// Throws [GitHubException] as a [read] does.
  Future<Map<String, Object?>> drawn(String path) async =>
      await _sent(path, _drawnAt) as Map<String, Object?>;

  /// GitHub's answer for the words at [url], as it draws them, wherever its API
  /// has them now, as a repository's that was renamed: asked nowhere else.
  Future<http.Response> _drawnAt(Uri url, String token) async {
    var place = url;
    for (var sent = 0; ; sent++) {
      final answer = await http.Response.fromStream(
        await _http.send(
          http.Request('GET', place)
            ..followRedirects = false
            ..headers.addAll({
              ..._headers(token),
              'accept': 'application/vnd.github.full+json',
            }),
        ),
      );
      final next = Uri.tryParse(answer.headers['location'] ?? '');
      if (!answer.isRedirect || next == null || sent == _sentOn) return answer;
      place = place.resolveUri(next);
      if (!_isApis(place)) {
        throw const GitHubException(
          GitHubFailure.refused,
          'GitHub names no place of its API these words can be read at',
        );
      }
    }
  }

  /// Opens the picture at [address], as GitHub names it where it draws the words
  /// it's in ([drawn]; S1037): its bytes as they come, how many there are where
  /// that's said, and for how long GitHub says they hold, none for one it says
  /// nothing of. It's read with no token, and no word of its address is ever
  /// said. Only GitHub's own hosts are asked ([_keepsPictures]), wherever it's
  /// sent on to.
  ///
  /// Throws [GitHubException]: [GitHubFailure.refused] with GitHub's status; and
  /// with none for an address of another host, which nothing asks, and for one of
  /// GitHub's own pages, whose 404 may be a file that your login alone opens.
  Future<({Stream<List<int>> bytes, int? length, Duration? holds})> picture(
    Uri address,
  ) async {
    var place = address;
    for (var sent = 0; sent <= _sentOn; sent++) {
      if (!_keepsPictures(place)) {
        throw const GitHubException(
          GitHubFailure.refused,
          'GitHub names no place of its own this picture can be read at',
        );
      }
      final file = await _fileAt(place, follows: false);
      if (file.statusCode == HttpStatus.ok) {
        return (
          bytes: _bytesOf(file),
          length: file.contentLength,
          holds: _holds(file.headers['cache-control']),
        );
      }
      _leave(file);
      final next = Uri.tryParse(file.headers['location'] ?? '');
      if (!file.isRedirect || next == null) {
        throw GitHubException(
          GitHubFailure.refused,
          'GitHub names this picture, and answers ${file.statusCode} for it',
          // With no token, a private repository's own file is none there.
          status: place.host == _pages ? null : file.statusCode,
        );
      }
      place = place.resolveUri(next);
    }
    throw const GitHubException(
      GitHubFailure.refused,
      'GitHub sends this picture on and on',
    );
  }

  /// How many times a picture, or the words it's in, may be sent on.
  static const _sentOn = 3;

  /// Whether [place] is where GitHub keeps what people put up, or its copies of
  /// other sites' pictures; or one of its pages that is a repository's own file,
  /// or a workflow's badge. A stand-in's keeps them itself.
  bool _keepsPictures(Uri place) =>
      place.userInfo.isEmpty &&
      (place.scheme == 'https' &&
              place.port == 443 &&
              (place.host.endsWith('.githubusercontent.com') ||
                  place.host == _pages && _isPicturesPage(place)) ||
          api.host != _gitHubs.host && _isApis(place));

  static bool _isPicturesPage(Uri page) => switch (page.pathSegments) {
    [_, _, 'raw', _, ...] => true,
    [_, _, 'blob', _, ...] => page.queryParameters['raw'] == 'true',
    [_, _, 'actions', 'workflows', _, 'badge.svg'] => true,
    _ => false,
  };

  static final _gitHubs = Uri.https('api.github.com');

  /// The host of GitHub's own pages.
  static const _pages = 'github.com';

  /// For how long [cacheControl], an answer's, says it holds.
  static Duration? _holds(String? cacheControl) =>
      switch (_maxAge.firstMatch(cacheControl ?? '')?[1]) {
        final seconds? => Duration(seconds: int.parse(seconds)),
        null => null,
      };

  static final _maxAge = RegExp(
    r'(?:^|[\s,])max-age=(\d{1,9})\b',
    caseSensitive: false,
  );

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
    if (!_isApis(resolved)) {
      throw ArgumentError.value(url, 'url', 'not a URL of $api');
    }
    return resolved;
  }

  /// Whether [url] is of the API's own origin.
  bool _isApis(Uri url) =>
      url.scheme == api.scheme && url.host == api.host && url.port == api.port;

  /// Writes [body], as JSON, to [path], a path of the API, with a POST, as
  /// your gh login (S150; github.md, What Post sends), and returns GitHub's
  /// answer as JSON. It goes once: a 401, for which GitHub wrote nothing,
  /// sends it once more when gh's token changed, and nothing else sends it
  /// again, since GitHub may have taken one it never answered. REST's hour
  /// and a secondary limit hold it as they hold a read.
  ///
  /// It's the one way words leave for GitHub, a [put], a [delete] and a
  /// [change] having none and [graphql] only asking, so each of them, a `title` or a `body` of
  /// [body]'s, or of its comments', goes as [words] gives it, which names
  /// the files in it by their paths in their projects and the chats by
  /// their names alone (L645): whoever wrote it, and whenever. What shows words before they're posted, or
  /// looks for them after, takes them from [words] too.
  ///
  /// Throws [GitHubException] as a read does, [GitHubFailure.refused] for
  /// any answer but a 2xx.
  Future<Object?> post(
    String path,
    Map<String, Object?> body, {
    required GitHubWords words,
  }) async => _postJson(path, await _worded(body, words));

  /// [body], a post's or one of its comments', its words as [words] gives
  /// them.
  static Future<Map<String, Object?>> _worded(
    Map<String, Object?> body,
    GitHubWords words,
  ) async => {
    for (final MapEntry(:key, :value) in body.entries)
      key: switch ((key, value)) {
        ('title' || 'body', final String said) => await words(said),
        ('comments', final List<Object?> comments) => [
          for (final comment in comments)
            await _worded(comment! as Map<String, Object?>, words),
        ],
        _ => value,
      },
  };

  /// Deletes [path], a path of the API, with [body], as JSON, which names what
  /// of it goes, as your gh login: an ask for a review taken back (S1006). It
  /// goes, and throws, as a [post] does.
  Future<void> delete(String path, Map<String, Object?> body) => _sent(
    path,
    (url, token) => _http.delete(
      url,
      headers: {..._headers(token), 'content-type': 'application/json'},
      body: jsonEncode(body),
    ),
  );

  /// Puts [path], a path of the API, with no body, as your gh login (S642):
  /// a star. It goes, and throws, as a [post] does.
  Future<void> put(String path) => _sent(
    path,
    (url, token) => _http.put(url, headers: _headers(token)),
  );

  /// Reads [query], a GraphQL query of GitHub's with its [variables], as
  /// your gh login, and returns its `data` (S258: a review thread's
  /// resolved state, which REST doesn't carry). It's a POST, so it's never
  /// conditional and always costs GraphQL's hour, which alone holds it, with
  /// a secondary limit; it goes as a [post] does.
  ///
  /// Throws [GitHubException] as a read does, [GitHubFailure.rateLimited]
  /// for GraphQL's hour spent, which GitHub says in a 200's `errors`
  /// ([_limitIn]), [GitHubFailure.refused] for
  /// any answer but a 2xx, and for one whose `errors` GitHub filled; but,
  /// with [nullsMissing], not for one whose errors each name a place in
  /// its `data` that GitHub couldn't find (`NOT_FOUND`), which it answers
  /// null there, as `nodes(ids:)` answers an id it can't resolve (S374's
  /// probe); and, with [nullsRefused], for whatever reason it gives there,
  /// as `FORBIDDEN` for a repository whose organization asks for its SSO
  /// (S673). One that refuses the repository so, and isn't taken, has
  /// REST's status for it, 403.
  ///
  /// [calls] counts it, and it waits as a [read] does with [sparing].
  Future<Map<String, Object?>> graphql(
    String query, {
    Map<String, Object?> variables = const {},
    bool nullsMissing = false,
    bool nullsRefused = false,
    GitHubCalls? calls,
    bool sparing = false,
  }) async {
    calls?.made++;
    try {
      return await _answerTo(
        query,
        variables,
        nullsMissing: nullsMissing,
        nullsRefused: nullsRefused,
        sparing: sparing,
      );
    } on GitHubException catch (error) {
      calls?.fell(error);
      rethrow;
    }
  }

  /// Has GitHub do [mutation], one of its GraphQL's, with its [variables], as
  /// your gh login, and returns its `data` (S1006): what you do to a PR, by
  /// your click alone. It goes as a [post] does, and holds no words of yours: a
  /// comment goes by [post], which takes them as GitHub gets them.
  ///
  /// Throws [GitHubException] as [graphql] does, with GitHub's own words for
  /// what it refused ([GitHubException.said]).
  Future<Map<String, Object?>> change(
    String mutation, {
    Map<String, Object?> variables = const {},
  }) => _answerTo(
    mutation,
    variables,
    nullsMissing: false,
    nullsRefused: false,
    sparing: false,
  );

  /// GraphQL's answer to [query], as [graphql] says.
  Future<Map<String, Object?>> _answerTo(
    String query,
    Map<String, Object?> variables, {
    required bool nullsMissing,
    required bool nullsRefused,
    required bool sparing,
  }) async {
    final answer = await _postJson('/graphql', {
      'query': query,
      'variables': variables,
    }, sparing: sparing);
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
        said: said,
        status:
            errors.any((error) => error is Map && error['type'] == 'FORBIDDEN')
            ? HttpStatus.forbidden
            : null,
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

  /// POSTs [body], as JSON, to [path], as [post] says, [sparing] the hour as
  /// a [read] does.
  Future<Object?> _postJson(
    String path,
    Map<String, Object?> body, {
    bool sparing = false,
  }) {
    final json = jsonEncode(body);
    return _sent(
      path,
      sparing: sparing,
      (url, token) => _http.post(
        url,
        headers: {..._headers(token), 'content-type': 'application/json'},
        body: json,
      ),
    );
  }

  /// GitHub's answer, a 2xx, as JSON, null for one with no body, to the
  /// call [send] makes of [path] with gh's token, a write or a read that's
  /// never conditional: sent once, and once more
  /// after a 401 when that token changed, as [post] says. With [sparing],
  /// it waits as a [read] does.
  Future<Object?> _sent(
    String path,
    Future<http.Response> Function(Uri url, String token) send, {
    bool sparing = false,
  }) async {
    final url = _resolve(path);
    _holdForLimit(url, sparing: sparing);
    final token = await _tokenNow();
    var response = await _reaching(() => send(url, token));
    if (response.statusCode == HttpStatus.unauthorized) {
      final fresh = await _tokenAfterRefusal(token);
      if (fresh != token) response = await _reaching(() => send(url, fresh));
    }
    _refuseFor(url, response);
    final status = response.statusCode;
    if (status < 200 || status >= 300) _refused(url, response);
    final body = utf8.decode(response.bodyBytes);
    final answer = body.trim().isEmpty ? null : jsonDecode(body);
    if (_limitIn(url, response, answer: answer) case final limit?) {
      _held(url, response, limit);
    }
    _wentThrough(url, response.headers);
    return answer;
  }

  /// Throws while a limit holds [url]'s call: its own hour, spent, or a
  /// secondary one, whichever ends later; and, [sparing] the hour, once a
  /// fifth of it is left.
  void _holdForLimit(Uri url, {bool sparing = false}) {
    final hour = _Hour.of(url);
    final (until, calls) = switch ((_spent[hour], _waitUntil)) {
      (final spent?, final wait) when wait == null || !wait.isAfter(spent) => (
        spent,
        '${hour.api} calls',
      ),
      (_, final wait) => (wait, 'calls'),
    };
    if (until != null && _now().isBefore(until)) {
      throw GitHubException(
        GitHubFailure.rateLimited,
        'GitHub\'s rate limit holds $calls until ${until.toIso8601String()}',
        until: until,
      );
    }
    if (!sparing) return;
    if (_room[hour] case (:final left, :final limit, :final reset)?
        when left * _spares <= limit && _now().isBefore(reset)) {
      throw GitHubException(
        GitHubFailure.rateLimited,
        '$left of $limit are left of GitHub\'s ${hour.api} hour: they\'re '
        'left for the rest until ${reset.toIso8601String()}',
        until: reset,
      );
    }
  }

  /// [url]'s answer: GitHub's, its call counted in [calls], or the one kept
  /// while the poll interval holds. With [sparing], it waits as a [read]
  /// does.
  Future<_Kept> _get(
    Uri url,
    GitHubCalls? calls, {
    required bool sparing,
  }) async {
    final before = _kept[url];
    if (before?.pollAfter case final after? when _now().isBefore(after)) {
      return before!;
    }
    calls?.made++;
    try {
      return await _answerOf(url, before, sparing: sparing);
    } on GitHubException catch (error) {
      calls?.fell(error);
      rethrow;
    }
  }

  /// GitHub's answer to [url], [before] the one kept of it.
  Future<_Kept> _answerOf(
    Uri url,
    _Kept? before, {
    required bool sparing,
  }) async {
    _holdForLimit(url, sparing: sparing);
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

  /// [call]'s answer, in time; a failure to reach GitHub as one, which says
  /// what it called unless [named] is false.
  Future<T> _reaching<T extends http.BaseResponse>(
    Future<T> Function() call, {
    bool named = true,
  }) async {
    try {
      return await call().timeout(_timeout);
    } on Object catch (error) {
      if (named &&
          error is! IOException &&
          error is! http.ClientException &&
          error is! TimeoutException) {
        rethrow;
      }
      final message =
          'could not reach GitHub: ${named ? error : error.runtimeType}';
      _say('unreachable', message);
      throw GitHubException(GitHubFailure.unreachable, message);
    }
  }

  _Kept _answer(Uri url, http.Response response) {
    final status = response.statusCode;
    final headers = response.headers;
    _refuseFor(url, response);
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
      _refused(url, response);
    }
    _kept.remove(url);
    _kept[url] = answer;
    while (_kept.length > keptReads) {
      _kept.remove(_kept.keys.first);
    }
    _wentThrough(url, headers);
    return answer;
  }

  /// Throws for [response], [url]'s, when it's a 401 or a rate limit's.
  void _refuseFor(Uri url, http.Response response) {
    final status = response.statusCode;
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
    if (_limitIn(url, response) case final limit?) _held(url, response, limit);
  }

  /// Holds what [limit], which [response] says of [url]'s call, stops: the
  /// calls of its own hour when that's spent, else every call; and throws.
  Never _held(
    Uri url,
    http.Response response,
    ({DateTime until, bool spent}) limit,
  ) {
    final status = response.statusCode;
    final left = _left(response.headers);
    final String message;
    if (limit.spent) {
      message = _spentUntil(
        _Hour.of(url),
        limit.until,
        said: '($status, $left)',
      );
    } else {
      _waitUntil = limit.until;
      message =
          'GitHub\'s secondary rate limit ($status, $left): no calls until '
          '${limit.until.toIso8601String()}';
      _say(message, message);
    }
    throw GitHubException(
      GitHubFailure.rateLimited,
      message,
      status: status,
      until: limit.spent ? _spent[_Hour.of(url)] : limit.until,
    );
  }

  /// Holds [hour]'s calls until [until], as an answer [said] it's spent, or
  /// for as long as another answer held them already, when that's later;
  /// returns the log's words for it, said once for each time it ends at.
  String _spentUntil(_Hour hour, DateTime until, {required String said}) {
    final held = _spent[hour];
    final ends = held != null && held.isAfter(until) ? held : until;
    _spent[hour] = ends;
    final message =
        'GitHub\'s ${hour.api} rate limit $said: no ${hour.api} calls until '
        '${ends.toIso8601String()}';
    if (ends != held) _log(message);
    return message;
  }

  /// Throws for [response], [url]'s answer that's neither a 2xx nor a 304
  /// kept.
  Never _refused(Uri url, http.Response response) {
    _noteLeft(url, response.headers);
    throw GitHubException(
      GitHubFailure.refused,
      'GitHub answered ${response.statusCode}: ${_message(response)}',
      status: response.statusCode,
      said: _message(response),
    );
  }

  /// Notes that GitHub answered [url]'s call, with [headers].
  void _wentThrough(Uri url, Map<String, String> headers) {
    _secondaryLimits = 0;
    if (_trouble != null) {
      _trouble = null;
      _log('GitHub answers again');
    }
    final hour = _Hour.of(url);
    // Not one under way as the hour was found spent.
    if (_spent[hour] case final until? when !_now().isBefore(until)) {
      _spent.remove(hour);
      _log('GitHub answers ${hour.api} calls again');
    }
    _noteLeft(url, headers);
  }

  /// Notes what [headers], an answer's, say is left of [url]'s hour, unless
  /// another answer said less of one that hasn't ended ([_room]); and stops
  /// its calls until its reset when none are.
  void _noteLeft(Uri url, Map<String, String> headers) {
    final hour = _Hour.of(url);
    final left = int.tryParse(headers['x-ratelimit-remaining'] ?? '');
    final reset = _reset(headers);
    if (left == null || reset == null) return;
    final held = _room[hour];
    if (held == null || left <= held.left || !_now().isBefore(held.reset)) {
      final limit = int.tryParse(headers['x-ratelimit-limit'] ?? '');
      _room[hour] = (left: left, limit: limit ?? 0, reset: reset);
    }
    if (left == 0) {
      _spentUntil(hour, reset, said: 'is used up (${_left(headers)})');
    }
  }

  /// The limit that [response], GitHub's to [url]'s call, says stopped it,
  /// and until when: the hour [url] counts in, [spent], or a secondary one,
  /// which GitHub tells for the account; null when it says none.
  ///
  /// REST says one by a 403 or a 429. GraphQL may too, but says its own hour
  /// spent in a 200, by an error of its [answer] typed `RATE_LIMITED` or
  /// `RATE_LIMIT`, GitHub's two spellings, and may say a secondary one there
  /// in an error's message.
  ({DateTime until, bool spent})? _limitIn(
    Uri url,
    http.Response response, {
    Object? answer,
  }) {
    final status = response.statusCode;
    final headers = response.headers;
    final retryAfter = int.tryParse(headers['retry-after'] ?? '');
    final bool spent;
    if (status == HttpStatus.forbidden ||
        status == HttpStatus.tooManyRequests) {
      final usedUp = headers['x-ratelimit-remaining'] == '0';
      final said = _message(response).toLowerCase();
      if (status == HttpStatus.forbidden &&
          retryAfter == null &&
          !usedUp &&
          !said.contains('rate limit')) {
        return null;
      }
      spent = usedUp && !said.contains('secondary');
    } else if (answer case {
      'errors': final List<Object?> errors,
    } when _Hour.of(url) == _Hour.graphql) {
      final hour = errors.any(
        (error) =>
            error is Map &&
            const {'RATE_LIMITED', 'RATE_LIMIT'}.contains(error['type']),
      );
      final secondary = errors.any(
        (error) =>
            error is Map &&
            '${error['message']}'.toLowerCase().contains(
              'secondary rate limit',
            ),
      );
      if (!hour && !secondary) return null;
      spent = !secondary;
    } else {
      return null;
    }
    final DateTime until;
    if (retryAfter != null && retryAfter >= 0) {
      until = _now().add(Duration(seconds: retryAfter));
    } else if (_reset(headers) case final reset?
        when spent || headers['x-ratelimit-remaining'] == '0') {
      until = reset;
    } else {
      final doublings = math.min(_secondaryLimits++, _secondaryDoublings);
      until = _now().add(_secondaryWait * (1 << doublings));
    }
    return (until: until, spent: spent);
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
    return onOneLine(response.body);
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
      result = await Starts.here.run(gh, [
        'auth',
        'token',
        '--hostname',
        'github.com',
      ], within: ghWithin);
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
