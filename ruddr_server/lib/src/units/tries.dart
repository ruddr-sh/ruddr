import 'dart:async';
import 'dart:io';
import 'dart:math' show max, min;

import 'package:serverpod/serverpod.dart'
    show Column, Expression, Session, Transaction;

import '../agents/agent_service.dart' show WithSession;
import '../generated/protocol.dart';
import '../machine/disk_writes.dart';
import '../projects/repositories.dart' show Repositories;
import '../projects/ruddr_folder.dart';
import '../serial.dart';
import '../said_time.dart';
import '../server_clock.dart';
import '../team/team_service.dart';
import '../word_list.dart';
import 'ci_deal.dart' show FlakesException;
import 'dealt_here.dart';
import 'landing.dart';
import 'team_settings.dart' show LandTries;
import 'test_names.dart';
import 'try_deal.dart';
import 'try_report.dart';
import 'units.dart';
import 'wakes.dart' show Wakes;

/// The members' tests on GitHub's machines before a unit is handed in
/// (S679; team/p33 A), for a project whose settings name the workflow that
/// runs them ([LandTries]): `ruddr unit try <test files or folders…>`, from
/// a folder of its repository.
///
/// Each takes its folder's change as a unit's patch would, over its commit,
/// a unit's review worktree with the files its patch adds
/// ([Units.laidOutIn]), as one commit that names what to run, asks the
/// repository's push hook
/// what it holds, which refuses a private word before anything leaves this
/// machine, and pushes it as `try/<name>-<number>`, whose push starts the
/// workflow. The tries of a project hold no more of GitHub's machines
/// between them than its settings say, so a land's checks find the rest
/// free: one that finds too few free waits, the first asked first, and a
/// large one goes on part of its own ([_start]; S742). Once a
/// run ended, its report is fetched into its folder's
/// `.ruddr/scratch/tries/<number>/`, its asker is woken with what it came
/// to ([Wakes.askTests]; [tryWords]), and its branch goes, whether or not
/// its report came (L590).
///
/// One asked again as its folder moved on takes the place of its asker's
/// that waits still, and its asker can take one back
/// (`ruddr unit try --drop <n>`; [Tries.drop]; L595): either way the one
/// that goes is over at once, tells no one, and its run and its branch go
/// as its next step.
///
/// The coordinator of a team has the tries its members ask for listed, and
/// moves one that waits ahead of the members' (`ruddr unit try --first <n>`;
/// [Tries.first]; S722), as what its whole team waits for can stand behind one
/// that needs many machines.
///
/// Two agents that ask for the same tests from one folder, as it stands,
/// wait for one try, and each is woken (S721). One that takes it back, or
/// whose own newer one takes its place, stops waiting for it alone: it's
/// over once nobody waits for it, as when its last asker's chat goes.
///
/// It waits for the machines its files take, and holds those alone (S733):
/// the server deals them as it's asked, by the code its workflow's first job
/// has for a try that comes with no deal (try_deal.dart), and its commit's
/// message holds the deal, which the workflow's machines start from.
///
/// Each step is kept in its row ([UnitTry]) as it's done, and one that
/// can't reach GitHub is done again a minute later, so a lost connection,
/// or a restart, costs nothing, and no run is asked for twice: a branch
/// pushed already takes a second push of its commit as none.
final class Tries {
  Tries({
    required this.withSession,
    required this.team,
    required this.units,
    required this.wakes,
    DateTime Function()? now,
    Timer Function(Duration duration, void Function() callback)? timer,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
       _timer = timer ?? Timer.new,
       _log = log ?? ((_) {});

  final WithSession withSession;

  /// Who calls (SPEC §20).
  final TeamService team;

  /// The units, whose teams' places and whose git and gh it runs with.
  final Units units;

  /// The agents' asks to be woken, one of which each try is.
  final Wakes wakes;

  final DateTime Function() _now;

  /// Makes the timer of the next look: [Timer.new]'s unless given.
  final Timer Function(Duration duration, void Function() callback) _timer;
  final void Function(String message) _log;

  Landing get _landing => units.landing;

  /// How often the tries are looked at, as a land's pull request is.
  static const lookEvery = Duration(minutes: 1);

  /// How long GitHub may take to list a try's run once its branch was
  /// pushed: past it, the try is told it never started.
  static const startWait = Duration(minutes: 10);

  /// How long after GitHub had a try's report a fetch of it that fails is
  /// taken again (L590): past it, the try ends without it.
  static const reportWait = Duration(minutes: 10);

  /// How long a call waits for its push, which goes on after it.
  static const pushWait = Duration(seconds: 30);

  /// How many of its files a try has a machine for at most, and how many
  /// machines more, as each part it touches takes one at least, and so do
  /// its files' tests that need another setup than their part's, as those
  /// that start hc's core (S704): what it may take, until its run says what
  /// it took, where its workflow deals it in a way the server can't tell
  /// ([_dealtIn]).
  static const _filesAMachine = 20;
  static const _machinesMore = 5;

  /// How many machines the tries of a project have whatever its lands hold
  /// (S692), when GitHub runs as many for it.
  static const leastRoom = 12;

  /// How long a try stands first in line before nothing goes by it (S692):
  /// ten minutes, as at five the small ones behind a large one waited longer
  /// than it gained (S742, a day's tries replayed).
  static const passedFor = Duration(minutes: 10);

  /// The least of its machines a try goes on ([_leastFor]; S742): all of them
  /// up to [_wholeUpTo], more than the parts most tries' files are of, each
  /// with a machine of its own, and past that one in [_shareAtLeast], so its
  /// machines run at most about that many times as long.
  static const _wholeUpTo = 6;
  static const _shareAtLeast = 3;

  /// How long a folder's reports stay, as long as GitHub keeps them.
  static const _reportsStay = Duration(days: 3);

  /// The tries whose branches aren't gone, by their numbers.
  final _open = <int, UnitTry>{};

  /// The steps under way, by their tries' numbers: one at a time for each.
  final _moves = <int, Future<void>>{};

  /// The tries being taken back (L595): none of them is pushed meanwhile.
  final _leaving = <int>{};

  /// The tries whose calls wait for their push still, and those calls'
  /// chats.
  final _calling = <int, int>{};

  /// The tries being made ([_asked]), done once their askers wait for them.
  final _making = <int, Future<List<int>>>{};

  /// What each try's last step that failed said, logged once.
  final _trouble = <int, String>{};

  /// One write of the tries' rows after another.
  final _writes = Serial('tries');

  Timer? _looks;
  var _closed = false;

  /// Reads the tries under way, and drops those a stop left before their
  /// calls answered.
  Future<void> start() async {
    final rows = await withSession((session) async {
      await DiskWrites.atStart(
        () => UnitTry.db.deleteWhere(
          session,
          where: (t) => t.commit.equals(null),
        ),
      );
      return UnitTry.db.find(
        session,
        where: (t) => t.branchGoneAt.equals(null) & t.commit.notEquals(null),
        orderBy: (t) => t.id,
      );
    });
    _open
      ..clear()
      ..addAll({for (final row in rows) row.id!: row});
  }

  /// Takes up the tries a stop left where they stood, and takes the
  /// machines the lands let go as they do.
  void follow() {
    units.landJobsFell = _start;
    wakes.testsLeft = (target) => unawaited(_left(target));
    _look();
  }

  /// Stops looking, once the steps under way ended. A report on its way is
  /// let go, and fetched as the server is back (L590).
  Future<void> close() async {
    _closed = true;
    _looks?.cancel();
    _looks = null;
    _landing.stopDownloads();
    await idle;
    await _writes.idle;
  }

  /// Done once no step is under way.
  Future<void> get idle async {
    while (_moves.isNotEmpty) {
      await Future.wait([..._moves.values]);
    }
  }

  // The call.

  /// Runs the tests at [paths], files or folders named from [folder], which
  /// the caller's agent runs in, on GitHub's machines, as `ruddr unit try`
  /// does. Returns the CLI's line, `try 12 · on GitHub · takes 3 machines ·
  /// wakes you once it ends · …` and its runs' page, or that it waits for
  /// room and why ([_waitsFor]), or for GitHub;
  /// a line under it names the files git doesn't track there, which it
  /// leaves out. One asked again while it runs is that one, whoever asked
  /// for it, and wakes each who did (S721), and one whose
  /// folder moved on takes the place of the caller's that wait still, whose
  /// tests it holds: `try 14 · takes try 12's place, 3 before it · …`
  /// ([_takenBy]; L595).
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live chat;
  /// `invalid` for a team whose project runs none there ([Units.triesOf]),
  /// a folder in another repository, one not on GitHub, or at a commit
  /// without the workflow, a path with nothing git tracks, a change its
  /// repository's push hook refuses, or one GitHub does.
  Future<String> ask(String token, String folder, List<String> paths) async {
    final caller = await team.callerOf(token);
    final place = await units.triesOf(caller);
    final change = await _changeOf(caller, place, folder, paths);
    _landing.askAgain();
    final (:made, :taken, :again) = await _made(caller, place, change);
    final id = made.id!;
    for (final each in taken) {
      unawaited(_goes(each));
    }
    if (!again) {
      try {
        _start();
        _arm();
        await _moves[id]?.timeout(pushWait, onTimeout: () {});
      } finally {
        _calling.remove(id);
      }
      // Its own call's alone: one that joined it is woken with them.
      if (_refused.remove(id) case final words?) {
        throw _invalid('nothing was pushed: $words');
      }
    }
    final url =
        'https://github.com/${change.onGitHub}/actions?query='
        '${Uri.encodeQueryComponent('branch:${made.branch}')}';
    final row = _open[id] ?? made;
    return [
      [
        'try $id',
        if (again) 'asked for already',
        _standing(row, taken),
        [
          'takes ${_machinesOf(row)}',
          if (row.pushedAt != null && row.most < made.most)
            'in place of ${made.most}',
        ].join(' '),
        'wakes you once it ends',
        url,
      ].join(' · '),
      if (change.untracked.isNotEmpty)
        'left out, as git doesn\'t track them: '
            '${_some(change.untracked)} · git add -N takes one in',
    ].join('\n');
  }

  /// [change] as [caller]'s try, and the numbers of its own whose place it
  /// takes: a new one, or, [again], the one asked for already, by it or
  /// another, which it waits for too from then on (S721).
  ///
  /// Throws [AgentException] `invalid` as [_asked] does, for one that waits
  /// for another's call too: its commit is that one's.
  Future<({UnitTry made, List<int> taken, bool again})> _made(
    Chat caller,
    _Place place,
    _Change change,
  ) async {
    // Those that were over once it came to wait for them.
    final over = <int>{};
    while (true) {
      final (:row, :making) = await _writes.run(() async {
        for (final each in _open.values) {
          if (each.endedAt == null &&
              !over.contains(each.id) &&
              _isSame(each, change)) {
            return (row: each, making: null);
          }
        }
        final row = await _added(caller, place, change);
        final id = row.id!;
        _open[id] = row;
        _calling[id] = caller.id!;
        return (
          row: row,
          making: _making[id] = _asked(caller, row, change).whenComplete(() {
            // Never returned: it's this very step, which would wait for
            // itself.
            _making.remove(id);
          }),
        );
      });
      if (making != null) {
        try {
          return (made: row, taken: await making, again: false);
        } on Object {
          _calling.remove(row.id);
          rethrow;
        }
      }
      await _making[row.id];
      final taken = await _awaited(
        caller,
        row,
        joins: true,
        write: (session, tx, _, first) => _movedUp(session, tx, row.id!, first),
      );
      if (taken != null) return (made: row, taken: taken, again: true);
      over.add(row.id!);
    }
  }

  /// Where [row] stands, as its call says it, and the tries whose place it
  /// took, [taken]; for one that waits, its place in line and why it does
  /// ([_waitsFor]).
  String _standing(UnitTry row, List<int> taken) {
    final takes = switch (taken) {
      [] => null,
      [final one] => 'takes try $one\'s place',
      _ =>
        'takes the place of tries ${wordList([for (final id in taken) '$id'])}',
    };
    final going = switch (_trouble[row.id]) {
      _ when row.pushedAt != null => 'on GitHub',
      final words? =>
        'waits for GitHub, tried again each minute: '
            '${words.split('\n').first}',
      _ when row.commit == null || _moves.containsKey(row.id) =>
        'on its way to GitHub',
      null => null,
    };
    if (going != null) return [?takes, going].join(' · ');
    final line = _line(row.project);
    final before = line.indexWhere((each) => each.id == row.id);
    // Its line has it not while it's being taken back.
    if (before < 0) return takes ?? 'waits for room';
    return [
      switch (before) {
        0 => '${takes ?? 'waits for room'}, next in line',
        _ when takes != null => '$takes, $before before it',
        1 => 'waits for room, 1 try before it',
        _ => 'waits for room, $before tries before it',
      },
      _waitsFor(row, line.take(before)),
    ].join(' · ');
  }

  /// Why [row] waits, those [before] it in its line (S742): one of them that
  /// nothing goes by any more, or too few machines free.
  String _waitsFor(UnitTry row, Iterable<UnitTry> before) {
    if (before.where(_holdsLine).firstOrNull case final first?) {
      return 'nothing goes by try ${first.id} any more';
    }
    final room = _roomIn(row.project);
    final least = _leastFor(row, room);
    final free = max(0, room - _heldIn(row.project));
    return 'goes once $least ${least == 1 ? 'machine is' : 'machines are'} '
        'free, ${free == 0 ? 'none' : free} now';
  }

  /// Takes back try [number] of the caller's own, as `ruddr unit try --drop`
  /// does (L595): it tells the caller nothing, and is over at once unless
  /// another waits for it too, for whom it goes on (S721). One that waits
  /// leaves its line, and one on GitHub has its run stopped and its branch
  /// gone, its machines the next's. Returns the CLI's line, `try 12 ·
  /// dropped · its run is stopped`.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live chat;
  /// `notFound` for no try of the caller's so numbered; `invalid` for one
  /// that's over, or that it took back already.
  Future<String> drop(String token, String number) async {
    final caller = await team.callerOf(token);
    final id = _number.hasMatch(number) ? int.parse(number) : null;
    if (id == null || !await _askedFor(caller.id!, id)) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: id == null
            ? 'no try $number: a try is named by its number, as 12'
            : 'you asked for no try $id',
      );
    }
    _leaving.add(id);
    final bool? last;
    try {
      final row = _open[id];
      final now = _now().toUtc();
      last = row == null || row.endedAt != null
          ? null
          : await wakes.dropTests(
              caller.id!,
              _nameOf(id),
              (session, tx) => _writeOver(session, row, now, tx),
            );
      // Its run can have ended meanwhile.
      if (last == null || last && !_over(id, now)) {
        final goes = _open[id]?.endedAt == null && _open.containsKey(id);
        throw _invalid(
          goes ? 'you took try $id back already' : 'try $id is over already',
        );
      }
    } finally {
      _leaving.remove(id);
    }
    if (!last) {
      _start();
      return 'try $id · dropped · it goes on, as another waits for it';
    }
    final pushed = _open[id]?.pushedAt != null || _moves.containsKey(id);
    final gone = _goes(id);
    if (!pushed) return 'try $id · dropped · nothing was pushed';
    await gone.timeout(pushWait, onTimeout: () {});
    return [
      'try $id',
      'dropped',
      _open.containsKey(id)
          ? 'its run is stopped once GitHub takes it, tried again each minute'
          : 'its run is stopped',
    ].join(' · ');
  }

  /// The tries the caller's team waits for, as `ruddr unit try` with no
  /// tests lists them for its coordinator (S722): those on GitHub, the first
  /// pushed first, then those that wait, in their line's order; a line each,
  /// its number, who asked, the units it's for, its machines, where it stands
  /// and since when: `try 12 · server-implementer · S80 · 3 machines · on
  /// GitHub · since 10:04`.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live chat;
  /// `invalid` for a member's.
  Future<String> list(String token) async {
    final caller = await team.callerOf(token);
    if (caller.coordinatorChatId != null) {
      throw _invalid(
        'only your coordinator lists its team\'s tries: name the test files '
        'or folders to run',
      );
    }
    final askers = {
      for (final MapEntry(key: target, value: chats)
          in wakes.testsAwaited.entries)
        target: [
          for (final chatId in chats)
            if (units.nameIn(caller.id!, chatId) case final name?)
              chatId == caller.id ? 'you' : name,
        ],
    };
    bool isTheirs(UnitTry row) => askers[_nameOf(row.id!)]?.isNotEmpty ?? false;
    final going = [
      for (final row in _open.values)
        if (row.endedAt == null &&
            (row.pushedAt != null || _moves.containsKey(row.id)) &&
            isTheirs(row))
          row,
    ]..sort((a, b) => _sinceOf(a).compareTo(_sinceOf(b)));
    final now = _now();
    final lines = [
      for (final row in [
        ...going,
        for (final project in {for (final row in _open.values) row.project})
          ..._line(project).where(isTheirs),
      ])
        [
          'try ${row.id}',
          wordList(askers[_nameOf(row.id!)]!),
          if (row.units case final units? when units.isNotEmpty)
            wordList(units),
          _machinesOf(row),
          _standing(row, const []),
          'since ${timeNamed(_sinceOf(row), now)}',
        ].join(' · '),
    ];
    return lines.isEmpty
        ? 'no try of your team waits or runs'
        : lines.join('\n');
  }

  /// Since when [row] stands where it does: on GitHub, or in its line.
  static DateTime _sinceOf(UnitTry row) => row.pushedAt ?? row.askedAt;

  /// How many machines [row] takes, for one that waits at the most, as it may
  /// go on fewer ([_leastFor]).
  String _machinesOf(UnitTry row) => [
    if (row.pushedAt == null &&
        !_moves.containsKey(row.id) &&
        row.machines > _wholeUpTo)
      'up to',
    '${row.machines}',
    row.machines == 1 ? 'machine' : 'machines',
  ].join(' ');

  /// Moves try [number], one the caller's team waits for that waits itself,
  /// to the front of its project's line, as `ruddr unit try --first` does
  /// (S722; [_line]); one moved before keeps its place. Returns the CLI's
  /// line, `try 12 · moved · waits for room, 1 try before it · goes once 5
  /// machines are free, 2 now · takes 5 machines`, or that it went as it was
  /// moved.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live chat;
  /// `notFound` for no try of the caller's team so numbered; `invalid` for a
  /// member's call, or for one on GitHub, or over.
  Future<String> first(String token, String number) async {
    final caller = await team.callerOf(token);
    if (caller.coordinatorChatId != null) {
      throw _invalid(
        'only your coordinator moves a try: ask it with ruddr agent send '
        'coordinator, and why it can\'t wait',
      );
    }
    final id = _number.hasMatch(number) ? int.parse(number) : null;
    if (id == null || !await _askedIn(caller.id!, id)) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: id == null
            ? 'no try $number: a try is named by its number, as 12'
            : 'your team asked for no try $id',
      );
    }
    if (_open[id] case final row?
        when row.endedAt == null &&
            (row.pushedAt != null || _moves.containsKey(id))) {
      throw _invalid(switch (row.pushedAt) {
        final at? =>
          'try $id is on GitHub already, since ${timeNamed(at, _now())}',
        null => 'try $id is on its way to GitHub already',
      });
    }
    await _writes.run(() async {
      final row = _open[id];
      if (row == null || row.endedAt != null || row.movedAt != null) return;
      final at = _now().toUtc();
      await withSession(
        (session) => UnitTry.db.updateRow(
          session,
          row.copyWith(movedAt: at),
          columns: (t) => [t.movedAt],
        ),
      );
      // As it stands by now: it may have gone meanwhile.
      if (_open[id] case final now?) _open[id] = now.copyWith(movedAt: at);
    });
    _start();
    final row = _open[id];
    if (row == null || row.endedAt != null) {
      throw _invalid('try $id is over already');
    }
    return [
      'try $id',
      'moved',
      _standing(row, const []),
      'takes ${_machinesOf(row)}',
    ].join(' · ');
  }

  /// Whether an agent of team [teamId] asked for try [id], by its asks, as
  /// [_askedFor] reads them.
  Future<bool> _askedIn(int teamId, int id) async => [
    for (final ask in await withSession(
      (session) => WakeAsk.db.find(session, where: (t) => _asksFor(t, id)),
    ))
      ask.chatId,
  ].any((chatId) => units.nameIn(teamId, chatId) != null);

  /// The asks for try [id].
  static Expression<Object?> _asksFor(WakeAskTable t, int id) =>
      t.kind.equals(WakeKind.tests) & t.target.equals(_nameOf(id));

  /// Ends [target], a try nobody waits for any more, as its last asker's chat
  /// went, or dropped its wake by itself (S721; [Wakes.testsLeft]), as [drop]
  /// does. One that fails is logged, and its run goes on, telling no one.
  Future<void> _left(String target) async {
    final id = int.parse(target.substring(_nameOf('').length));
    final row = _open[id];
    if (_closed || row == null || row.endedAt != null) return;
    _leaving.add(id);
    try {
      final now = _now().toUtc();
      await withSession(
        (session) => session.db.transaction(
          (transaction) => _writeOver(session, row, now, transaction),
        ),
      );
      _over(id, now);
    } on Object catch (error) {
      _log('$target, which nobody waits for, goes on: $error');
    } finally {
      _leaving.remove(id);
    }
    await _goes(id);
  }

  /// Try [id]'s name, as its asks have it ([Wakes.askTests]).
  static String _nameOf(Object id) => 'try $id';

  /// A try's number, as its call printed it.
  static final _number = RegExp(r'^[1-9][0-9]{0,8}$');

  /// Whether chat [chatId] asked for try [id], by its asks, whose rows stay
  /// once told or dropped.
  Future<bool> _askedFor(int chatId, int id) => withSession(
    (session) async =>
        await WakeAsk.db.findFirstRow(
          session,
          where: (t) => t.chatId.equals(chatId) & _asksFor(t, id),
        ) !=
        null,
  );

  /// The tries whose place [row] takes, the first in line first (L595):
  /// those of [own], the names of those its asker waits for, that wait still,
  /// from its folder, each of whose tests is among its own. One on GitHub, or
  /// on its way there, runs on, as it may be about to end.
  List<UnitTry> _takenBy(UnitTry row, Set<String> own) => [
    for (final each in _line(row.project))
      if (own.contains(_nameOf(each.id!)) &&
          each.folder == row.folder &&
          _holds(row.paths, each.paths))
        each,
  ];

  /// Writes [row] as over at [at], before its run ended or began.
  Future<void> _writeOver(
    Session session,
    UnitTry row,
    DateTime at,
    Transaction transaction,
  ) => UnitTry.db.updateRow(
    session,
    row.copyWith(endedAt: at, machines: 0),
    columns: (t) => [t.endedAt, t.machines],
    transaction: transaction,
  );

  /// Keeps try [id] as over at [at], as [_writeOver] wrote it; false for one
  /// that ended by itself meanwhile.
  bool _over(int id, DateTime at) {
    final row = _open[id];
    if (row == null || row.endedAt != null) return false;
    _open[id] = row.copyWith(endedAt: at, machines: 0);
    return true;
  }

  /// Has try [id], once it's over before its run ended, go from GitHub
  /// ([_stopped]), as its step under way ends.
  Future<void> _goes(int id) async {
    await _moves[id];
    // One another waits for goes on (S721).
    if (_closed || _open[id]?.endedAt == null) return;
    _move(id);
    await _moves[id];
  }

  /// The first of [names], and how many more.
  static String _some(List<String> names) {
    const shown = 5;
    return [
      ...names.take(shown),
      if (names.length > shown) 'and ${names.length - shown} more',
    ].join(', ');
  }

  /// What a call asks to run, as its folder stands.
  Future<_Change> _changeOf(
    Chat caller,
    _Place place,
    String folder,
    List<String> paths,
  ) => _saying(() async {
    final (:project, folder: home, :branch, :tries) = place;
    final worktrees = units.worktrees;
    final top =
        (await worktrees.treeOf(folder))?.worktree ??
        (throw _invalid('$folder is in no git repository'));
    // The folder from its top, ending in `/`, empty for the top itself.
    final real = await Repositories.realPath(folder);
    final prefix = real == top ? '' : '${real.substring(top.length + 1)}/';
    if (await worktrees.repositoryOf(top) !=
        await worktrees.repositoryOf(home)) {
      throw _invalid(
        '$top isn\'t a folder of $project\'s repository: run its '
        'tests here, under its guard',
      );
    }
    final remote = Repositories.remoteKey(
      await _landing.remoteUrlOf(home, branch) ?? '',
    );
    const host = 'github.com/';
    if (_landing.gh == null || !remote.startsWith(host)) {
      throw _invalid(
        '${_landing.gh == null ? 'gh isn\'t on this machine' : '$project isn\'t on GitHub'}: '
        'run them here, under its guard',
      );
    }
    final asked = {
      for (final path in paths) _fromTop(path, top, prefix),
    }.toList();
    final (:tree, :untracked) = await _landing.trackedIn(
      top,
      added: await units.laidOutIn(caller, home, top),
    );
    final files = <String>{};
    for (final path in asked) {
      final held = await _landing.filesAt(top, tree, [path]);
      if (held.isEmpty) {
        final untold = untracked.any(
          (each) => each == path || each.startsWith('$path/'),
        );
        throw _invalid(
          untold
              ? 'git doesn\'t track $path: git add -N $path takes it in'
              : 'no $path in $top',
        );
      }
      files.addAll(held);
    }
    final file = '.github/workflows/${tries.workflow}';
    final workflow = await _landing.textAt(top, tree, file);
    if (workflow == null) {
      throw _invalid(
        'your folder has no $file, so GitHub would run nothing: '
        'bring it to $branch\'s tip',
      );
    }
    final deal = await _dealtIn(top, tree, workflow, (
      machines: tries.machines,
      paths: asked,
    ));
    return (
      folder: top,
      base: await _landing.headOf(top),
      tree: tree,
      untracked: untracked,
      units: await units.testedIn(caller, home, top),
      paths: asked,
      machines:
          deal?.jobs.length ??
          min(
            tries.machines,
            min(
              // One file's tests can need two setups.
              files.length + 1,
              (files.length / _filesAMachine).ceil() + _machinesMore,
            ),
          ),
      sent: takesDeal(workflow) ? deal : null,
      onGitHub: remote.substring(host.length),
    );
  });

  /// How [asked] is dealt over GitHub's machines (S733), so it waits for
  /// those its files take, and holds no others: as its workflow's first job
  /// would, by the files [folder] holds of [tree]. Null for a [workflow] that
  /// deals in a way of its own, and for a folder the server can't deal, as
  /// one that changes how its tests are dealt: its first job says then.
  ///
  /// Throws [AgentException] `invalid` for what no machine can run, each path
  /// with why, which that job would say once its turn came.
  Future<TryDeal?> _dealtIn(
    String folder,
    String tree,
    String workflow,
    TryAsked asked,
  ) async {
    if (!dealsHere(workflow)) return null;
    final held = {
      for (final file in await _landing.filesAt(folder, tree, const []))
        if (isNamedAsTest(file)) file,
    };
    try {
      return await dealtHere(folder, asked, held: held);
    } on FlakesException catch (error) {
      throw _invalid('nothing was pushed: ${error.message}');
    } on Object catch (error) {
      _log('a try in $folder is dealt on GitHub, as it can\'t be here: $error');
      return null;
    }
  }

  /// [path], named in a folder [prefix] from its worktree's top [top], from
  /// that top, as git names it.
  ///
  /// Throws [AgentException] `invalid` for one outside it, the top itself,
  /// or one a line can't hold.
  static String _fromTop(String path, String top, String prefix) {
    final from = switch (path) {
      _ when path.startsWith('$top/') => path.substring(top.length + 1),
      _ when path.startsWith('/') => null,
      _ => '$prefix$path',
    };
    final parts = <String>[];
    var inside = from != null && !from.contains(RegExp(r'[\x00-\x1f\x7f]'));
    for (final part in (from ?? '').split('/')) {
      switch (part) {
        case '' || '.':
          break;
        case '..' when parts.isEmpty:
          inside = false;
        case '..':
          parts.removeLast();
        case _:
          parts.add(part);
      }
    }
    if (!inside || parts.isEmpty) {
      throw _invalid(
        '$path isn\'t a test file or a folder of tests in $top',
      );
    }
    return parts.join('/');
  }

  /// Whether each of [older]'s tests is among [newer]'s: named by it, or in
  /// a folder it names.
  static bool _holds(List<String> newer, List<String> older) => older.every(
    (path) => newer.any((each) => path == each || path.startsWith('$each/')),
  );

  static bool _isSame(UnitTry row, _Change change) =>
      row.folder == change.folder &&
      row.base == change.base &&
      row.tree == change.tree &&
      row.paths.length == change.paths.length &&
      row.paths.toSet().containsAll(change.paths);

  /// [change], asked by [caller], written as a try, which gives its number.
  Future<UnitTry> _added(Chat caller, _Place place, _Change change) =>
      withSession(
        (session) => session.db.transaction((transaction) async {
          final row = await UnitTry.db.insertRow(
            session,
            UnitTry(
              project: place.project,
              repository: place.folder,
              onto: place.branch,
              folder: change.folder,
              workflow: place.tries.workflow,
              branch: '',
              base: change.base,
              tree: change.tree,
              paths: change.paths,
              most: change.machines,
              machines: change.machines,
              askedAt: _now().toUtc(),
              review: units.reviews(caller),
              units: change.units,
            ),
            transaction: transaction,
          );
          final name = (caller.memberName ?? TeamService.coordinator)
              .replaceAll(RegExp('[^A-Za-z0-9_-]+'), '-');
          return UnitTry.db.updateRow(
            session,
            row.copyWith(branch: 'try/$name-${row.id}'),
            transaction: transaction,
          );
        }),
      );

  /// Makes [row]'s commit and has its repository's push hook read it, then
  /// keeps it with its asker's wake, in the place of the tries it takes, whose
  /// numbers it returns ([_awaited]). One refused goes, and takes none.
  ///
  /// Throws [AgentException] `invalid` with the hook's or git's words.
  Future<List<int>> _asked(Chat caller, UnitTry row, _Change change) async {
    final id = row.id!;
    try {
      final commit = await _saying(() async {
        final commit = await _committed(row, row.folder, change.sent);
        final refused = await _landing.pushRefused(
          row.folder,
          row.onto,
          row.branch,
          commit,
        );
        if (refused != null) throw _invalid('nothing was pushed: $refused');
        return commit;
      });
      final taken = await _awaited(
        caller,
        row,
        write: (session, tx, askId, first) => UnitTry.db.updateRow(
          session,
          row.copyWith(
            commit: commit,
            wakeId: askId,
            askedAt: first?.askedAt ?? row.askedAt,
            movedAt: first?.movedAt,
            firstAt: first?.firstAt,
            review: row.review || (first?.review ?? false),
          ),
          transaction: tx,
        ),
      );
      return taken!;
    } on Object {
      _open.remove(id);
      await withSession((session) => UnitTry.db.deleteRow(session, row));
      rethrow;
    }
  }

  /// Has [caller] woken once [row] ends ([Wakes.askTests]), in the place of
  /// its own tries that [row] takes ([_takenBy]), whose numbers it returns:
  /// it waits for none of them any more, and each is over by then, but one
  /// another waits for (S721). [row] is kept as [write] writes it, given its
  /// ask and the first of those; with [joins], it's one asked for already,
  /// which may move on meanwhile, so its place alone is kept ([_movedUp]),
  /// and it's null once nobody waits for it, as one that ended.
  Future<List<int>?> _awaited(
    Chat caller,
    UnitTry row, {
    bool joins = false,
    required Future<UnitTry?> Function(
      Session session,
      Transaction transaction,
      int askId,
      UnitTry? first,
    )
    write,
  }) async {
    final chatId = caller.id!;
    final now = _now().toUtc();
    var taken = const <UnitTry>[];
    var over = const <UnitTry>[];
    UnitTry? kept;
    try {
      final waits = await wakes.askTests(
        chatId,
        _nameOf(row.id!),
        joins: joins,
        (session, tx, askId) async {
          taken = _takenBy(row, wakes.testsOf(chatId));
          over = [
            for (final each in taken)
              if (!wakes.testsAwaitedBeside(chatId, _nameOf(each.id!))) each,
          ];
          _leaving.addAll([for (final each in over) each.id!]);
          kept = await write(session, tx, askId, taken.firstOrNull);
          for (final each in over) {
            await _writeOver(session, each, now, tx);
          }
          return [for (final each in taken) _nameOf(each.id!)];
        },
      );
      if (!waits) return null;
      if (kept case final kept?) {
        if (joins ? _open[row.id] : kept case final now?) {
          _open[row.id!] = now.copyWith(
            askedAt: kept.askedAt,
            firstAt: kept.firstAt,
            movedAt: kept.movedAt,
            review: kept.review,
          );
        }
      }
      for (final each in over) {
        _over(each.id!, now);
      }
      return [for (final each in taken) each.id!];
    } finally {
      _leaving.removeAll([for (final each in over) each.id!]);
    }
  }

  /// Try [id], asked for already, in the place of [first], the first of those
  /// one that joins it leaves for it, written so (S721); null for one that
  /// waits no more, or stands before that one by itself.
  Future<UnitTry?> _movedUp(
    Session session,
    Transaction transaction,
    int id,
    UnitTry? first,
  ) async {
    final row = _open[id];
    if (row == null ||
        first == null ||
        row.pushedAt != null ||
        _moves.containsKey(id)) {
      return null;
    }
    final before = first.askedAt.isBefore(row.askedAt);
    final moved = row.movedAt == null && first.movedAt != null;
    if (!before && !moved) return null;
    return UnitTry.db.updateRow(
      session,
      row.copyWith(
        askedAt: before ? first.askedAt : row.askedAt,
        firstAt: first.firstAt ?? row.firstAt,
        movedAt: row.movedAt ?? first.movedAt,
        review: row.review || first.review,
      ),
      columns: (t) => [t.askedAt, t.firstAt, t.movedAt, t.review],
      transaction: transaction,
    );
  }

  /// The commit that asks for [row], made in [cwd], a worktree of its
  /// repository: its tree over its base, its message what each of its
  /// machines runs, [deal], or what to run and the machines it may take, for
  /// a workflow that deals it itself, or a deal GitHub would cut
  /// ([tryDealMessage]).
  ///
  /// Throws [LandException] with git's words.
  Future<String> _committed(UnitTry row, String cwd, TryDeal? deal) {
    final name = row.branch.substring('try/'.length);
    return _landing.committedOn(
      cwd,
      row.tree,
      row.base,
      (deal == null ? null : tryDealMessage(name, deal)) ??
          ['try: $name', '', 'machines ${row.most}', ...row.paths].join('\n'),
    );
  }

  /// [row] over the machines it goes on, fewer than it was dealt, its commit
  /// made again so: the deal its commit holds over those, or their number for
  /// a workflow that deals it itself.
  ///
  /// Throws [LandException] with git's words.
  Future<UnitTry> _onFewer(UnitTry row) async {
    final message = await _landing.messageOf(row.repository, row.commit!);
    final deal = message.startsWith('{')
        ? tryDealOver(tryDealOf(message), row.machines)
        : null;
    final machines = deal?.jobs.length ?? row.machines;
    final fewer = row.copyWith(most: machines, machines: machines);
    return _save(
      fewer.copyWith(commit: await _committed(fewer, row.repository, deal)),
      (t) => [t.commit, t.most, t.machines],
    );
  }

  /// [work], what git says of its failure as the caller's.
  static Future<T> _saying<T>(Future<T> Function() work) async {
    try {
      return await work();
    } on LandException catch (error) {
      throw _invalid(error.message);
    }
  }

  static AgentException _invalid(String message) =>
      AgentException(kind: AgentErrorKind.invalid, message: message);

  // The looks.

  /// Moves each try on from where it stands, those that wait as the
  /// machines let them, and looks again in a minute while one is open.
  void _look() {
    if (_closed) return;
    for (final row in [..._open.values]) {
      if (row.pushedAt != null || row.endedAt != null) _move(row.id!);
    }
    _start(again: true);
    _arm();
  }

  void _arm() {
    if (_closed || _open.isEmpty) return;
    _looks ??= _timer(lookEvery, () {
      _looks = null;
      _look();
    });
  }

  /// Pushes the tries that wait, in each project's line ([_line]), each on the
  /// machines free beside those its tries hold, in the room its lands leave
  /// ([_roomIn]), once they're as many as it goes on ([_leastFor]; S742). One
  /// that finds fewer lets those after it by, till it stood first for
  /// [passedFor]: nothing goes before it from then on, so it never waits for
  /// good. One GitHub couldn't be reached for is pushed [again] at the next
  /// minute's look alone.
  void _start({bool again = false}) {
    if (_closed) return;
    for (final project in {for (final row in _open.values) row.project}) {
      final room = _roomIn(project);
      var first = true;
      for (final row in _line(project)) {
        if (!again && _trouble.containsKey(row.id)) continue;
        final free = room - _heldIn(project);
        if (free < _leastFor(row, room)) {
          if (first) _stoodFirst(row);
          first = false;
          if (_holdsLine(row)) break;
          continue;
        }
        if (free > 0 && free < row.machines) {
          _open[row.id!] = row.copyWith(machines: free);
        }
        _move(row.id!);
      }
    }
  }

  /// How many machines free [row] goes on, of the [room] its project's tries
  /// have (S742): as many as its files take, or, for one of more than
  /// [_wholeUpTo], one in [_shareAtLeast] of them, its files dealt again over
  /// those it finds ([_onFewer]). One that takes more than the room goes once
  /// the others left it.
  static int _leastFor(UnitTry row, int room) => min(
    room,
    max(min(row.machines, _wholeUpTo), (row.machines / _shareAtLeast).ceil()),
  );

  /// [project]'s tries that wait for room, in the order they go (S692):
  /// one nothing goes by any more, then those a review asked for, as its
  /// answer is all that stands between a unit and its land, then those a
  /// coordinator moved, in the order it moved them (S722), then the
  /// members', each in the order they were asked, one that took another's
  /// place as that one was (L595). While one that was moved waits, one that
  /// nothing goes by has no place of its own for that, but the first of the
  /// members' for a member's: moved, it's after those moved before it.
  List<UnitTry> _line(String project) {
    final waiting = [
      for (final row in _open.values)
        if (row.project == project &&
            row.commit != null &&
            row.pushedAt == null &&
            row.endedAt == null &&
            !_leaving.contains(row.id) &&
            !_moves.containsKey(row.id))
          row,
    ];
    final moved = waiting.any((row) => row.movedAt != null);
    int rank(UnitTry row) => switch (_holdsLine(row)) {
      true when !moved => 0,
      _ when row.review => 1,
      _ when row.movedAt != null => 2,
      true => 3,
      false => 4,
    };
    DateTime since(UnitTry row) =>
        row.review ? row.askedAt : row.movedAt ?? row.askedAt;
    return waiting..sort(
      (a, b) => switch ((
        rank(a).compareTo(rank(b)),
        since(a).compareTo(since(b)),
      )) {
        (0, 0) => a.id!.compareTo(b.id!),
        (0, final order) || (final order, _) => order,
      },
    );
  }

  /// Whether nothing goes before [row] till it has its machines (S692), as
  /// it first stood first in line [passedFor] ago.
  bool _holdsLine(UnitTry row) => switch (row.firstAt) {
    final at? => _now().difference(at) >= passedFor,
    null => false,
  };

  /// Keeps when [row] first stood first in its line, through a restart too,
  /// and through one a review asked for since that went ahead of it, so
  /// those never have it wait for good.
  void _stoodFirst(UnitTry row) {
    if (row.firstAt != null) return;
    final stood = _open[row.id!] = row.copyWith(firstAt: _now().toUtc());
    unawaited(
      _writes
          .run(
            () => withSession(
              (session) => UnitTry.db.updateRow(
                session,
                stood,
                columns: (t) => [t.firstAt],
              ),
            ),
          )
          .then<void>(
            (_) {},
            onError: (Object error) => _log(
              'try ${row.id}: when it stood first wasn\'t written: $error',
            ),
          ),
    );
  }

  /// How many machines [project]'s tries may hold between them now (S692):
  /// those GitHub runs at once for it, as its settings say, less the ones
  /// its lands' jobs hold or wait for ([Units.landJobsOf]), and [leastRoom]
  /// at least.
  int _roomIn(String project) {
    final all = units.settings.current.projects[project]?.tries?.machines ?? 0;
    return max(
      min(leastRoom, all),
      all - units.landJobsOf(project, unknown: all),
    );
  }

  /// How many of GitHub's machines [project]'s tries hold: those pushed, or
  /// on their way there, whose runs haven't ended.
  int _heldIn(String project) => _open.values
      .where(
        (row) =>
            row.project == project &&
            row.endedAt == null &&
            (row.pushedAt != null || _moves.containsKey(row.id)),
      )
      .fold(0, (sum, row) => sum + row.machines);

  /// Takes try [id]'s next steps, unless one is under way: its push, a read
  /// of its run or its stop, its end or its branch's. One that fails is
  /// taken again at the next look.
  void _move(int id) {
    if (_moves.containsKey(id)) return;
    _moves[id] =
        () async {
          try {
            await _moved(_open[id]!);
            _trouble.remove(id);
          } on Object catch (error) {
            final words = '$error';
            if (_trouble[id] != words) _log('try $id: $words');
            _trouble[id] = words;
          }
        }().whenComplete(() {
          _moves.remove(id);
          // The machines it let go take the next.
          _start();
        });
  }

  Future<void> _moved(UnitTry row) async {
    if (row.endedAt != null) {
      if (!await _stopped(row)) return;
    } else if (row.pushedAt == null) {
      final pushed = await _pushed(row);
      if (pushed == null) return;
      row = pushed;
      // Its run is read from the next look on, or stopped by its next step,
      // for one taken back meanwhile.
      if (row.pushedAt != null) return;
    } else {
      final ended = await _read(row);
      if (ended == null) return;
      row = ended;
    }
    await _landing.removePushed(row.repository, row.onto, row.branch);
    await _save(
      row.copyWith(branchGoneAt: _now().toUtc()),
      (t) => [t.branchGoneAt],
    );
    _open.remove(row.id);
  }

  /// [row] pushed, which starts its run; or ended, for one its repository's
  /// hook or GitHub refuses since its call answered; null for one refused
  /// while its call waits, which goes ([_refused]).
  ///
  /// Throws [LandException] for one GitHub couldn't be reached with.
  Future<UnitTry?> _pushed(UnitTry row) async {
    // On fewer machines than it was dealt ([_start]), which its message says.
    if (row.machines < row.most) row = await _onFewer(row);
    final words = await _landing.push(row.repository, row.onto, [
      row.branch,
    ], row.commit!);
    if (words == null) {
      return _save(
        row.copyWith(pushedAt: _now().toUtc()),
        (t) => [t.pushedAt],
      );
    }
    final why = Landing.remoteRefusal(words);
    if (why != null) _log('try ${row.id}: GitHub refused its push: $words');
    final refused = why != null
        ? 'GitHub refused it ($why)'
        : await _landing.pushRefused(
            row.repository,
            row.onto,
            row.branch,
            row.commit!,
          );
    if (refused == null) throw LandException(words);
    if (_calling[row.id] case final chatId?) {
      _refused[row.id!] = refused;
      final last = await wakes.unaskTests(
        chatId,
        _nameOf(row.id!),
        (session, tx) => UnitTry.db.deleteRow(session, row, transaction: tx),
      );
      if (last ?? false) {
        _open.remove(row.id);
        return null;
      }
      // Another waits for it too, and is told (S721).
    }
    return _ended(
      row,
      why != null
          ? 'didn\'t run: $refused'
          : 'ran nothing, as its push was refused: $refused',
    );
  }

  /// Whether [row], over, has nothing running on GitHub any more, so its
  /// branch may go: the run of one taken back is stopped (L595), once GitHub
  /// lists it, which it does soon after its push. One that waited has none,
  /// unless its push went through with nothing heard of it.
  ///
  /// Throws [LandException] with git's or gh's words.
  Future<bool> _stopped(UnitTry row) async {
    if (row.pushedAt == null &&
        await _landing.remoteTipOf(
              row.repository,
              row.branch,
              of: row.onto,
            ) ==
            null) {
      return true;
    }
    final started = await _landing.runStartedBy(
      row.repository,
      row.commit!,
      row.workflow,
    );
    if (started == null) {
      return _now().difference(row.pushedAt ?? row.endedAt!) >= startWait;
    }
    if (!(await _landing.runOf(row.repository, started.run)).ended) {
      await _landing.cancelRun(row.repository, started.run);
    }
    return true;
  }

  /// Why the tries refused as they were pushed were, for their calls.
  final _refused = <int, String>{};

  /// [row] ended, told, its report fetched, once its run ended; null while
  /// it runs, with its run found and the machines it holds now kept.
  ///
  /// Throws [LandException] with gh's words for a read that failed.
  Future<UnitTry?> _read(UnitTry row) async {
    if (row.run == null) {
      final started = await _landing.runStartedBy(
        row.repository,
        row.commit!,
        row.workflow,
      );
      if (started == null) {
        if (_now().difference(row.pushedAt!) < startWait) return null;
        return _ended(
          row,
          'never started: GitHub has no run of it '
          '${startWait.inMinutes} minutes after its push',
        );
      }
      row = await _save(
        row.copyWith(run: started.run, url: started.url),
        (t) => [t.run, t.url],
      );
    }
    final run = await _landing.runOf(row.repository, row.run!);
    if (!run.ended) {
      // More than its first job listed: its files are dealt, so its jobs
      // not ended are the machines it holds.
      if (run.listed > 1) {
        final holds = min(row.most, max(1, run.going));
        if (holds != row.machines) {
          await _save(row.copyWith(machines: holds), (t) => [t.machines]);
        }
      }
      return null;
    }
    // A machine that never got to its tests, as its setup's download failed
    // or GitHub lost it, says nothing of the change: GitHub runs those once
    // more, as a land's, and the member hears of it only if they fail again
    // (S694).
    if (run.goesAgain) {
      try {
        await _landing.rerunFailed(row.repository, row.run!);
        _log(
          'try ${row.id}: ${wordList(run.failed)} failed on GitHub with '
          'nothing of it run, so ${run.failed.length == 1 ? 'it runs' : 'they run'} '
          'once more · ${row.url}',
        );
        return null;
      } on LandException catch (error) {
        _log(
          'try ${row.id}: ${wordList(run.failed)} couldn\'t run once more on '
          'GitHub: $error',
        );
      }
    }
    return _ended(row, await _report(row, run));
  }

  /// What [row]'s run, ended as [run] says, came to, its report fetched
  /// into its folder, or read alone for a folder that's gone; or that the
  /// report didn't come, and where it is (L590).
  ///
  /// Throws [LandException] with gh's words for a report to ask for again.
  Future<String> _report(UnitTry row, PullRun run) async {
    final tries = '${RuddrFolder.name}/scratch/tries';
    final here = await Directory(row.folder).exists();
    final scratch = here
        ? null
        : await Directory.systemTemp.createTemp('ruddr-try.');
    try {
      final into = here
          ? '${row.folder}/$tries/${row.id}'
          : '${scratch!.path}/report';
      if (here) {
        await units.worktrees.keepOutOfStatus(row.folder);
        await _tidied('${row.folder}/$tries');
      }
      // Its machines are GitHub's again, and its report may take minutes.
      await _save(row.copyWith(machines: 0), (t) => [t.machines]);
      _start();
      final stops = {
        if (run.failed.isNotEmpty)
          for (final MapEntry(key: job, value: stop) in (await _landing.stopsOf(
            row.repository,
            row.run!,
          )).entries)
            // Its folder in the report, as ci_flakes.dart's flakeFolder names it.
            job.replaceAll(' ', '-'): stop,
      };
      // Green whatever its tests say, so green too where its last job
      // ended before it left what they came to.
      final how = switch (run.conclusion) {
        '' => 'over',
        'success' => 'green all the same',
        final other => other,
      };
      final report = await _landing.artifactOf(
        row.repository,
        row.run!,
        tryArtifact,
      );
      if (report == null) {
        return [
          'ended with no report, its run $how · ${row.url}',
          for (final MapEntry(key: machine, value: stop) in stops.entries)
            ...stopWords(machine, stop),
        ].join('\n');
      }
      try {
        await _landing.fetchArtifact(row.repository, row.run!, report, into);
      } on LandException catch (error) {
        final lost = switch (error) {
          _ when _closed => null,
          LateDownload(:final waited) =>
            'didn\'t come in ${(waited.inSeconds / 60).round()} minutes',
          _ when _now().difference(report.madeAt) >= reportWait =>
            'couldn\'t be fetched: ${error.message.split('\n').first}',
          _ => null,
        };
        if (lost == null) rethrow;
        return 'ended, its run $how · its report, '
            '${megabytes(report.bytes)}, $lost · ${row.url}\n'
            'to have it by hand: gh run download ${row.run} -n $tryArtifact';
      }
      return await tryWords(
        into,
        where: [
          here
              ? 'its report is in $tries/${row.id}'
              : 'its folder is gone, so its report is at ${row.url}',
          ?await trySize(into, report.bytes),
        ].join(' · '),
        stops: stops,
      );
    } finally {
      await scratch?.delete(recursive: true);
    }
  }

  /// Removes the reports in [folder], a worktree's, fetched longer ago than
  /// GitHub keeps them ([_reportsStay]).
  Future<void> _tidied(String folder) async {
    if (!await Directory(folder).exists()) return;
    final before = _now().subtract(_reportsStay);
    await for (final entry in Directory(folder).list(followLinks: false)) {
      if (entry is Directory &&
          int.tryParse(entry.path.split('/').last) != null &&
          (await entry.stat()).modified.isBefore(before)) {
        await entry.delete(recursive: true);
      }
    }
  }

  /// [row] ended as [words] say, each who waits for it woken with them.
  Future<UnitTry> _ended(UnitTry row, String words) async {
    final ended = row.copyWith(endedAt: _now().toUtc(), machines: 0);
    await wakes.fireTests(
      _nameOf(row.id!),
      words,
      (session, tx) => UnitTry.db.updateRow(
        session,
        ended,
        columns: (t) => [t.endedAt, t.machines],
        transaction: tx,
      ),
    );
    return _kept(ended);
  }

  /// Writes [row]'s [columns] alone, as its wake may have gone since, with
  /// its chat, and keeps it.
  Future<UnitTry> _save(
    UnitTry row,
    List<Column<Object?>> Function(UnitTryTable t) columns,
  ) async {
    await withSession(
      (session) => UnitTry.db.updateRow(session, row, columns: columns),
    );
    return _kept(row);
  }

  /// Keeps [row] as a step of its left it: one taken back meanwhile stays
  /// over (L595).
  UnitTry _kept(UnitTry row) => _open[row.id!] = row.copyWith(
    endedAt: row.endedAt ?? _open[row.id!]?.endedAt,
  );
}

/// Where a team's tries run ([Units.triesOf]).
typedef _Place = ({
  String project,
  String folder,
  String branch,
  LandTries tries,
});

/// What a call asks to run (S679): its worktree's top [folder], at the
/// commit [base], its files' [tree], those git doesn't track left out,
/// [untracked]; the units it's for, [units], by their names; the test files
/// and folders, [paths], from its top; how many
/// [machines] it may take; and its repository's name on GitHub.
typedef _Change = ({
  String folder,
  String base,
  String tree,
  List<String> untracked,
  List<String> units,
  List<String> paths,
  int machines,
  TryDeal? sent,
  String onGitHub,
});
