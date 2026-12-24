import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/star/star_asks.dart';
import 'package:test/test.dart';

import '../../chats/support/fake_clock.dart';
import '../../github/support/fake_github.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../support/scratch_files.dart';

/// Ruddr's repository on GitHub, and the path a star of it is read and given
/// at.
const ruddr = 'ruddr-sh/ruddr';
const starPath = '/user/starred/$ruddr';

/// A server's ask for a star (S642; mechanics only): its data folder a
/// scratch one, its first start on the database, GitHub and `gh` stand-ins
/// ([FakeGitHub], [FakeGh]), so nothing here reaches the real ones, and
/// every time on a clock the test moves ([clock]). Its server starts with
/// [serverStarts], again on the same data folder as a restart does.
final class StarWorld {
  StarWorld._(
    this._sessionBuilder,
    this._folder,
    this.clock,
    this.github,
    this.gh,
  );

  /// A world whose Ruddr first started at [firstStart], now at [now], its
  /// gh logged in as [login], which GitHub takes, or with no login for
  /// null; its server not started.
  static Future<StarWorld> make(
    TestSessionBuilder sessionBuilder, {
    required DateTime firstStart,
    required DateTime now,
    required String? login,
  }) async {
    final session = sessionBuilder.build();
    await CallSince.db.deleteWhere(session, where: (t) => t.id > 0);
    await CallSince.db.insertRow(session, CallSince(at: firstStart.toUtc()));
    return StarWorld._(
      sessionBuilder,
      await newScratch('star-data'),
      FakeClock(now),
      await FakeGitHub.start(token: 'gho_$login', login: login ?? 'nobody'),
      await FakeGh.make(
        token: login == null ? null : 'gho_$login',
        login: login,
      ),
    );
  }

  final TestSessionBuilder _sessionBuilder;
  final String _folder;
  final FakeClock clock;
  final FakeGitHub github;
  final FakeGh gh;

  /// The server's ask, once it started.
  late StarAsks star;

  /// What the app read of the ask, in order, since the server last started.
  final seen = <StarAsk>[];

  late StreamController<int> _yours;
  StreamSubscription<StarAsk>? _watching;

  /// Logs gh in as [login], which GitHub takes from now on in place of any
  /// before it.
  Future<void> logsIn(String login) async {
    github
      ..token = 'gho_$login'
      ..login = login;
    await gh.setToken('gho_$login');
    await gh.setLogin(login);
  }

  /// Starts the server, stopping the one before it, on the same data
  /// folder, and the app watching its ask, until what it reads is settled.
  /// Yours are what [youSend] sends, or what [yours] tell when given, as a
  /// server's own services do.
  Future<void> serverStarts({List<Stream<Object?>>? yours}) async {
    if (_watching != null) await _stop();
    final sent = _yours = StreamController<int>.broadcast(sync: true);
    star = StarAsks(
      github: clientOf(github, gh, now: clock.now, log: []),
      path: '$_folder/${StarAsks.fileName}',
      withSession: <T>(action) => action(_sessionBuilder.build()),
      now: clock.now,
      timer: clock.timer,
    );
    await star.start(yours: yours ?? [sent.stream]);
    seen.clear();
    final first = Completer<void>();
    _watching = star.watch().listen((ask) {
      seen.add(ask);
      if (!first.isCompleted) first.complete();
    });
    addTearDown(_stop);
    await first.future;
    await settled();
  }

  /// Waits until each look, read and write the server has under way is done,
  /// and the app has read all it was told of the ask ([seen]).
  Future<void> settled() async {
    await star.settled;
    await pumpEventQueue();
  }

  Future<void> _stop() async {
    await _watching?.cancel();
    _watching = null;
    await star.stop();
    if (!_yours.isClosed) await _yours.close();
  }

  /// [count] messages or answers of yours go, one after another, until what
  /// the app reads is settled.
  Future<void> youSend(int count) async {
    for (var sent = 0; sent < count; sent++) {
      _yours.add(sent);
    }
    await settled();
  }

  /// Moves the clock to [to], until what the app reads is settled.
  Future<void> timeComes(DateTime to) async {
    clock.moveTo(to);
    await settled();
  }

  /// What the app reads now: the login, whether it may ask, and whether
  /// you've starred Ruddr.
  (String?, {bool asks, bool starred}) get appReads => (
    seen.last.login,
    asks: seen.last.asks,
    starred: seen.last.starred,
  );

  /// How GitHub was asked of the star, in order: each request's method and
  /// the token it went with.
  List<(String, String?)> get starRequests => [
    for (final request in github.requestsOf(starPath))
      (request.method, request.headers['authorization']),
  ];
}
