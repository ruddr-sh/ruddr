import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../agents/agent_service.dart' show AgentService, WithSession;
import '../approvals/approval_service.dart';
import '../decisions/decision_service.dart' show DecisionService;
import '../generated/protocol.dart';
import '../github/github_client.dart';
import '../kept_then_told.dart';
import '../serial.dart';
import '../server_clock.dart';
import '../sleeps.dart';
import '../whole_file.dart';

/// Whether Ruddr asks you for a star on GitHub, and the star itself (S642;
/// stars.md, The app asks once; stars/p1 A).
///
/// - **It may ask** once all hold: it's your second day with this server or
///   later, by this machine's calendar, since its first start, the one the
///   calls keep ([CallSince]); [asksAfter]
///   messages or answers of yours went; you never closed the ask; and the
///   login this machine's `gh` has hasn't starred Ruddr. With no login,
///   that can't be known, and it may ask.
/// - **Your messages and answers** ([yoursOf]) are counted as the server
///   takes them, up to [asksAfter]: nothing else keeps how many went.
/// - **GitHub is read for whether you've starred Ruddr** as the server
///   starts and each [readEvery] after, whatever the ask waits for, and
///   closed too: Star Ruddr behind the R goes by it (L564). It's never read
///   with no login, nor once it said you have. A read that failed goes again
///   [readAgainAfter] later.
/// - **It's read once more as all the rest first holds,** so a star you gave
///   on GitHub meanwhile is known: nothing is asked before that one answered.
/// - **The login** is the one `gh` names itself ([GitHubClient.loginHere]),
///   with no read of GitHub: looked at as the server starts, as an app
///   starts watching, as you write, before a star and before each read, and
///   each [readAgainAfter] while there's none. Another login than the last
///   read's is read at once.
/// - **A star** ([give]) is one write, as that login, by your click alone.
/// - **What it keeps** is in its file at [path]: how many went, whether you
///   closed it, and whether you've starred Ruddr, once it's known. So a
///   reinstalled app doesn't ask again.
final class StarAsks {
  StarAsks({
    required this.github,
    required this.path,
    required this.withSession,
    DateTime Function()? now,
    Timer Function(Duration after, void Function() then)? timer,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
       _timer = timer ?? serverTimer,
       _log = log ?? ((_) {});

  /// GitHub, as this machine's `gh` login. None where the server reads no
  /// GitHub ([GitHubClient.started]): it stands as with no login.
  final GitHubClient? github;

  /// The file it keeps your answer in, in the server's data folder.
  final String path;

  final WithSession withSession;

  final DateTime Function() _now;
  final Timer Function(Duration after, void Function() then) _timer;
  final void Function(String message) _log;

  /// The file's name, in the server's data folder.
  static const fileName = 'star.json';

  /// How many messages or answers of yours went before it may ask.
  static const asksAfter = 10;

  /// How long after a read of GitHub that said you haven't starred Ruddr the
  /// next one goes.
  static const readEvery = Duration(days: 1);

  /// How long after a read of GitHub that failed the next one goes, and
  /// after a look that found no login, the next look.
  static const readAgainAfter = Duration(hours: 1);

  /// Ruddr among what you've starred: GitHub answers a GET of it 204 when
  /// you have and 404 when you haven't, and a PUT stars it.
  static const _starred = '/user/starred/ruddr-sh/ruddr';

  /// The looks, one after another, and the file's writes.
  final _looks = Serial('star looks');
  final _writes = Serial('star asks');
  final _changes = StreamController<StarAsk>.broadcast();
  final _following = <StreamSubscription<Object?>>[];

  _Kept _kept = const _Kept();

  /// The login `gh` named at the last look.
  String? _login;

  /// The start of your second day; none until it's looked at.
  DateTime? _secondDay;

  /// The read of GitHub under way, none while there's none; and whether a
  /// star is being given, which no read goes beside.
  Future<void>? _reading;
  var _giving = false;

  /// The last read of GitHub: the login it went as, whether it answered,
  /// and when the next goes.
  ({String login, bool answered, DateTime next})? _read;

  Timer? _next;
  StarAsk _told = StarAsk(asks: false, starred: false);
  var _closed = false;

  /// What counts as yours: each message you send in a chat or a thread, each
  /// chat you start with your first message, and each answer you give a
  /// decision, a check or an Allow?. What an agent sends another, or a
  /// coordinator answers for its member, isn't.
  static List<Stream<Object?>> yoursOf({
    required AgentService agents,
    required DecisionService decisions,
    required ApprovalService approvals,
  }) => [
    agents.yoursIn,
    agents.yourTasks,
    decisions.yourAnswers,
    approvals.yourAnswers,
  ];

  /// Reads what's kept, then counts each event of [yours], as [yoursOf]
  /// gives them.
  Future<void> start({required List<Stream<Object?>> yours}) async {
    _kept = await _readKept();
    // The server stopped meanwhile: it follows nothing (S930).
    if (_closed) return;
    for (final each in yours) {
      _following.add(each.listen((_) => _yoursWent()));
    }
    // The server's start doesn't wait for gh or GitHub.
    unawaited(_look());
  }

  /// Whether Ruddr asks you now, then again at each change.
  Stream<StarAsk> watch() => keptThenTold(
    before: _look,
    snapshot: () => _told,
    told: [_changes.stream],
  );

  /// Stars Ruddr as the login `gh` has now, by your click: what came of it.
  /// Starred once, it's never asked again.
  ///
  /// Throws [AgentException] `unavailable` while GitHub can't be reached or
  /// its rate limit holds the call: the ask stands as it was.
  Future<StarOutcome> give() async {
    _giving = true;
    try {
      return await _give();
    } finally {
      _giving = false;
      _tell();
    }
  }

  Future<StarOutcome> _give() async {
    await _look();
    final github = this.github;
    if (_login == null || github == null) return StarOutcome.noLogin;
    try {
      await github.put(_starred);
    } on GitHubException catch (error) {
      _log('no star was given: ${error.message}');
      switch (error.failure) {
        case GitHubFailure.noLogin:
          return StarOutcome.noLogin;
        case GitHubFailure.refused || GitHubFailure.unauthorized:
          return StarOutcome.refused;
        case GitHubFailure.unreachable || GitHubFailure.rateLimited:
          throw AgentException(
            kind: AgentErrorKind.unavailable,
            message: 'GitHub can\'t be reached: try again',
          );
      }
    }
    _keep(_kept.copyWith(starred: true));
    await written;
    return StarOutcome.starred;
  }

  /// Ends the ask for good, as you closed it.
  Future<void> close() async {
    _keep(_kept.copyWith(closed: true));
    await written;
  }

  /// Done once its file holds what it keeps now.
  Future<void> get written => _writes.idle;

  /// Done once each look, the reads of GitHub and each write under way are.
  Future<void> get settled async {
    await _looks.idle;
    while (_reading != null) {
      await _reading;
    }
    await written;
  }

  /// Follows nothing more, as the server stops, once its file is written.
  Future<void> stop() async {
    _closed = true;
    _next?.cancel();
    for (final each in _following) {
      await each.cancel();
    }
    await written;
    await _changes.close();
  }

  /// A message or an answer of yours went: counted until [asksAfter], and
  /// looked at while it may still change what's told.
  void _yoursWent() {
    if (_kept.starred == true) return;
    if (!_kept.closed && _kept.sent < asksAfter) {
      _keep(_kept.copyWith(sent: _kept.sent + 1));
    } else if ((_told.asks || _kept.closed) && _login != null) {
      return;
    }
    unawaited(_look());
  }

  /// Looks at what the ask rests on besides what's kept: the login `gh`
  /// has now, and, once enough of yours went, your second day. Then it's
  /// told, and GitHub read where a read is due.
  Future<void> _look() => _looks.run(() async {
    if (_closed) return;
    _login = await github?.loginHere();
    if (_kept.sent >= asksAfter && !_kept.over && _secondDay == null) {
      try {
        final first = await withSession(
          (session) => CallSince.db.findFirstRow(session),
        );
        if (first != null) {
          final day = first.at.toLocal();
          _secondDay = DateTime(day.year, day.month, day.day + 1);
        }
      } on Object catch (error) {
        _log('the server\'s first start couldn\'t be read: $error');
      }
    }
    _tell();
  });

  /// Whether all but GitHub's answer holds.
  bool get _due =>
      !_kept.over &&
      _kept.sent >= asksAfter &&
      switch (_secondDay) {
        final day? => !_now().isBefore(day),
        null => false,
      };

  /// Tells the apps what's asked now, where it changed; then reads GitHub
  /// where that's due, or waits for what's next.
  void _tell() {
    if (_closed) return;
    final starred = _kept.starred;
    final now = StarAsk(
      login: _login,
      asks: _due && (_login == null || starred == false),
      starred: starred ?? false,
    );
    if (now.login != _told.login ||
        now.asks != _told.asks ||
        now.starred != _told.starred) {
      _changes.add(_told = now);
    }
    _next?.cancel();
    _next = null;
    // Each of these tells again as it ends.
    if (starred == true || _giving || _reading != null) return;
    final next = _nextRead;
    if (_login case final login? when !_now().isBefore(next)) {
      _reading = _readAs(login);
      return;
    }
    final day = _kept.over || _due ? null : _secondDay;
    final at = day != null && day.isBefore(next) ? day : next;
    _next = _timer(at.difference(_now()), () => unawaited(_look()));
  }

  /// When GitHub is read next, now where that's due: for a login it wasn't
  /// read as, and, before the ask first shows, once more as all else holds.
  /// With no login, when one is looked for again.
  DateTime get _nextRead {
    final now = _now();
    if (_login == null) return now.add(readAgainAfter);
    final read = _read;
    if (read == null || read.login != _login) return now;
    if (read.answered && _due && _kept.starred == null) return now;
    return read.next;
  }

  /// Reads from GitHub whether you've starred Ruddr, as [login], and keeps
  /// that you have; that you haven't, only once it's all the ask waited
  /// for, since a star may come before that.
  Future<void> _readAs(String login) async {
    final beforeAsking = _due;
    bool? starred;
    try {
      await github!.read(_starred);
      starred = true;
    } on GitHubException catch (error) {
      if (error.failure == GitHubFailure.refused &&
          error.status == HttpStatus.notFound) {
        starred = false;
      } else {
        _log(
          'whether you\'ve starred Ruddr couldn\'t be read, and is read '
          'again in an hour: ${error.message}',
        );
      }
    } finally {
      _reading = null;
      _read = (
        login: login,
        answered: starred != null,
        next: _now().add(starred == null ? readAgainAfter : readEvery),
      );
    }
    if (_closed) return;
    // A star given meanwhile stands.
    if (_kept.starred != true &&
        (starred == true ||
            starred == false && beforeAsking && _kept.starred == null)) {
      _keep(_kept.copyWith(starred: starred));
    } else {
      _tell();
    }
  }

  /// Keeps [kept] from now on, in its file too, and tells what's asked.
  void _keep(_Kept kept) {
    _kept = kept;
    unawaited(
      _writes.run(() async {
        try {
          await writeFileWhole(path, jsonEncode(_kept.toJson()));
        } on FileSystemException catch (error) {
          _log('your answer couldn\'t be kept in $path: ${error.message}');
        }
      }),
    );
    _tell();
  }

  /// What the file holds; nothing yet with no file, and with one that
  /// can't be read, which is logged.
  Future<_Kept> _readKept() async {
    try {
      return _Kept.fromJson(jsonDecode(await File(path).readAsString()));
    } on PathNotFoundException {
      return const _Kept();
    } on Exception catch (error) {
      _log('what was kept in $path can\'t be read: $error');
      return const _Kept();
    }
  }
}

/// What the server keeps of the ask.
final class _Kept {
  const _Kept({this.sent = 0, this.closed = false, this.starred});

  factory _Kept.fromJson(Object? json) => switch (json) {
    {
      'sent': final int sent,
      'closed': final bool closed,
      'starred': final bool? starred,
    } =>
      _Kept(sent: sent, closed: closed, starred: starred),
    _ => throw const FormatException('not what the server keeps'),
  };

  /// How many messages and answers of yours went, up to
  /// [StarAsks.asksAfter].
  final int sent;

  /// Whether you closed the ask.
  final bool closed;

  /// Whether you've starred Ruddr: false once GitHub said you haven't as
  /// all else the ask waits for held, null until then.
  final bool? starred;

  /// Whether it's never asked again.
  bool get over => closed || starred == true;

  _Kept copyWith({int? sent, bool? closed, bool? starred}) => _Kept(
    sent: sent ?? this.sent,
    closed: closed ?? this.closed,
    starred: starred ?? this.starred,
  );

  Map<String, Object?> toJson() => {
    'sent': sent,
    'closed': closed,
    'starred': starred,
  };
}
