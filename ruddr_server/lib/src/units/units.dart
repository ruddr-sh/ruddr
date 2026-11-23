import 'dart:async';
import 'dart:io';

import 'package:serverpod/serverpod.dart' show Session, Transaction;

import '../agents/agent_service.dart' show AgentService, WithSession;
import '../chats/compactions.dart';
import '../decisions/owed_lines.dart';
import '../generated/protocol.dart';
import '../projects/repositories.dart' show Repositories;
import '../state/state_service.dart';
import '../team/team_service.dart';
import 'landing.dart';
import 'review_worktrees.dart';
import 'team_settings.dart';
import 'team_units.dart';
import 'unit_files.dart';
import '../serial.dart';
import 'wakes.dart';

/// A step written with a unit's row: its kind, who took it, its text, its
/// patch's sha256, and a done's base and the units it was checked over
/// ([UnitStep.base], [UnitStep.over]).
typedef _Step = ({
  UnitStepKind kind,
  String by,
  String? text,
  String? patchSha,
  String? base,
  List<String>? over,
});

/// A line written with a unit's row, owed to chat [chatId]: a member's, or
/// with [wakes] its coordinator's wake.
typedef _Line = ({int chatId, String line, bool wakes});

/// Where a team's units are checked and land ([Units._placeOf], S134): its
/// project's name; how they land; the folder whose HEAD a done is checked
/// at and a review made at, whose repository a land is made in and whose
/// branch it moves, where its after-land script runs, and those words of
/// it; and the team the settings name, null for none: its name, its
/// worktree as they name it, and its branch.
typedef _Place = ({
  String? project,
  ProjectLand? land,
  String folder,
  String head,
  ({String name, String named, String branch})? team,
});

_Step _stepOf(
  UnitStepKind kind,
  String by, {
  String? text,
  String? patchSha,
  String? base,
  List<String>? over,
}) => (
  kind: kind,
  by: by,
  text: text,
  patchSha: patchSha,
  base: base,
  over: over,
);

/// A coordinator's team through Ruddr (S79; design page 10, The team
/// through Ruddr): its units, each with its brief, its place in its
/// member's queue and its status, and their handing on, as `ruddr unit`
/// drives them.
///
/// A unit's brief is a file ([UnitFiles]), its text alone; what it is and
/// where it stands are its `team_unit` row's, with a `unit_step` row for
/// each step, and no file copies them (team/p7 C): a member reads its
/// queue through `ruddr unit next` and `show`. A
/// member is handed its next unit once it rests with none in hand, its
/// transcript marking its turn's end (SPEC §22): the team's settings
/// compact it first when they say so ([TeamSettings]), then its line goes.
/// A done goes to its reviewer the same way, its worktree made and the
/// patches of the chain it's built over applied, then its own
/// ([ReviewWorktrees]); findings go
/// back to its member at once; a light unit's done goes to the
/// coordinator. What needs the coordinator wakes it: a pass, a light
/// unit's done, a question, a block, a third round and each after it, a
/// repeat's park, and a stall; the wakes that come within [gather] of the
/// first go as one.
///
/// The lines go as your notes do ([OwedLines]): typed into the chat's
/// agent; each `unit_line` row keeps
/// whether its line went, across a restart too. A unit's row, its steps,
/// the lines they owe and its item's line in the coordinator's state are
/// written in one transaction, so a restart finds all of them or none, and
/// a line goes only once its item says it.
final class Units implements OwedLines, TeamUnits {
  Units({
    required this.withSession,
    required this.team,
    required this.files,
    required this.settings,
    ReviewWorktrees? worktrees,
    Landing? landing,
    this.compactor,
    this.state,
    this.gather = const Duration(minutes: 1),
    this.compactWait = const Duration(minutes: 5),
    DateTime Function()? now,
    Timer Function(Duration duration, void Function() callback)? timer,
    void Function(String message)? log,
  }) : worktrees = worktrees ?? ReviewWorktrees(),
       landing = landing ?? Landing(),
       _now = now ?? DateTime.now,
       _timer = timer ?? Timer.new,
       _log = log ?? ((_) {});

  final WithSession withSession;

  /// Who calls, and the names of the caller's team (SPEC §20).
  final TeamService team;

  /// The briefs, the queues and the patches.
  final UnitFiles files;

  /// The team's workflow: its lanes, its members' defaults, its compaction
  /// and its stall.
  final TeamSettings settings;

  final ReviewWorktrees worktrees;

  /// A land's git and its commands (S80).
  final Landing landing;

  /// What tells a member rests, compacts it, and gives its context; set by
  /// `run` before [follow], as it's made after the decisions. Without it, a
  /// member rests once its agent takes typing, and none is compacted.
  Compactor? compactor;

  /// The coordinators' state, whose item a unit's `--item` names; set by
  /// `run` before [follow]. Without it, no item is written.
  StateService? state;

  /// The agents' asks to be woken (S157), a land's fired in the
  /// transaction of the step that ends it; set by `run` before [follow].
  /// Without it, none fires.
  Wakes? wakes;

  /// The caller's settled decision as a ruling, from its token and the
  /// decision's id (L205; DecisionService.ruling), which `release
  /// --decision` carries to a parked unit's member; set by `run`, as the
  /// decisions are made after the units. Without it, `--decision` is
  /// refused.
  Future<String> Function(String token, String decision)? rulingOf;

  /// How long the coordinator's wakes wait for those that come with them.
  final Duration gather;

  /// How long a handing on waits for the compaction it sent to end.
  final Duration compactWait;

  final DateTime Function() _now;

  /// Makes the units' timers, the gather's and the stall's: [Timer.new]'s
  /// unless given.
  final Timer Function(Duration duration, void Function() callback) _timer;
  final void Function(String message) _log;

  AgentService get agents => team.agents;

  /// The units, by their rows' ids.
  final _units = <int, TeamUnit>{};

  /// The lines not told yet, by their rows' ids.
  final _lines = <int, UnitLine>{};

  /// The units whose last step was a question or a block: they wait on the
  /// coordinator, and stall for none.
  final _asking = <int>{};

  /// The commit each landed unit landed as, by its row's id, as its landed
  /// step says, for its item's line.
  final _landedAs = <int, String>{};

  final _owed = StreamController<int>.broadcast(sync: true);

  /// Each unit as it's written, for a team's review (S131): told after
  /// its write, never inside it.
  final _unitChanges = StreamController<TeamUnit>.broadcast();

  /// Each coordinator's timer for its gathered wakes.
  final _gathers = <int, Timer>{};

  /// The members being handed their next now, and those looked at again
  /// once it's done.
  final _handing = <int>{};
  final _again = <int>{};

  /// Since when each member chat rests, as last seen.
  final _restingSince = <int, DateTime>{};

  Timer? _stallTimer;
  final _subscriptions = <StreamSubscription<Object?>>[];
  final _writes = Serial();
  var _closed = false;

  /// The units a land under way takes, by their rows' ids, and the lands
  /// called, one after another (S80).
  final _landing = <int>{};
  var _lands = Future<void>.value();

  /// The units committed whose land's index, push and after-land script
  /// are still to end, by their rows' ids: a unit started after one's land
  /// waits for them too (design page 10, The land).
  final _afterLand = <int>{};

  /// A unit's name, as its brief's first line gives it: `S79`, `A71`.
  static final _name = RegExp(r'^[A-Za-z]+[0-9]+[a-z]?$');

  /// A brief's first line: `- **S79. Its title**`, `# S79. Its title` or
  /// `S79. Its title`.
  static final _briefLine = RegExp(
    r'^\s*(?:[-*+]\s+)?(?:#+\s+)?(\*\*)?([A-Za-z]+[0-9]+[a-z]?)\.\s+(.+)$',
  );

  @override
  Stream<int> get owed => _owed.stream;

  /// Reads the units and the lines not told yet.
  Future<void> start() async {
    final (units, lines, steps) = await withSession(
      (session) async => (
        await TeamUnit.db.find(session, orderBy: (t) => t.id),
        await UnitLine.db.find(
          session,
          where: (t) => t.toldAt.equals(null),
          orderBy: (t) => t.id,
        ),
        await UnitStep.db.find(session, orderBy: (t) => t.id),
      ),
    );
    _units
      ..clear()
      ..addAll({for (final unit in units) unit.id!: unit});
    _lines
      ..clear()
      ..addAll({for (final line in lines) line.id!: line});
    final last = <int, UnitStepKind>{
      for (final step in steps) step.unitId: step.kind,
    };
    _asking
      ..clear()
      ..addAll([
        for (final MapEntry(:key, :value) in last.entries)
          if (value == UnitStepKind.asked || value == UnitStepKind.blocked) key,
      ]);
    _landedAs
      ..clear()
      ..addAll({
        for (final step in steps)
          if (step.kind == UnitStepKind.landed && step.text != null)
            step.unitId: step.text!,
      });
  }

  /// Follows the members as they rest, and the lines owed: each member's
  /// next is handed once it rests, and the wakes kept go once gathered.
  /// Nothing is written again: what a unit is and where it stands, its item
  /// included, came with its rows ([_write]).
  Future<void> follow() async {
    try {
      await agents.loaded;
    } on Object {
      return;
    }
    if (_closed) return;
    _subscriptions
      ..add(agents.chatChanges.listen((change) => _soon(change.chat.id!)))
      ..add(
        agents.watchFleet().listen((event) {
          if (event.agent?.chatId case final chatId?) _soon(chatId);
        }),
      )
      ..add(
        agents.lanesAnswered.listen((agentId) {
          if (agents.chatIdOfAgent(agentId) case final chatId?) {
            _soon(chatId);
          }
        }),
      );
    if (compactor case final compactor?) {
      _subscriptions.add(
        compactor.list.changes.listen((event) {
          if (event.row case final row?) _soon(row.chatId);
        }),
      );
    }
    final chats = {for (final line in _lines.values) line.chatId};
    for (final chatId in chats) {
      _gatherFor(chatId);
      if (owes(chatId) && !_owed.isClosed) _owed.add(chatId);
    }
    for (final chat in agents.chats.values.toList()) {
      if (chat.coordinatorChatId != null) _soon(chat.id!);
    }
  }

  Future<void> close() async {
    _closed = true;
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
    for (final timer in _gathers.values) {
      timer.cancel();
    }
    _gathers.clear();
    _stallTimer?.cancel();
    await _writes.idle;
    await _owed.close();
    await _unitChanges.close();
  }

  // A team's review's (S131).

  @override
  List<TeamUnit> unitsOf(int chatId) => [
    for (final unit in _units.values)
      if (unit.coordinatorChatId == chatId) unit,
  ]..sort((a, b) => a.id!.compareTo(b.id!));

  @override
  Stream<TeamUnit> get changes => _unitChanges.stream;

  @override
  String patchOf(TeamUnit unit, int round) =>
      files.patchOf(unit.coordinatorChatId, unit.name, round);

  @override
  List<TeamUnit> overOf(TeamUnit unit) => _overChain(unit);

  @override
  Future<List<UnitStep>> findingsOf(TeamUnit unit) => withSession(
    (session) => UnitStep.db.find(
      session,
      where: (t) =>
          t.unitId.equals(unit.id!) & t.kind.equals(UnitStepKind.findings),
      orderBy: (t) => t.id,
    ),
  );

  @override
  Future<({String base, List<({TeamUnit unit, int round})> over})?> checkedOf(
    TeamUnit unit,
    int round,
  ) async {
    final dones = await withSession(
      (session) => UnitStep.db.find(
        session,
        where: (t) =>
            t.unitId.equals(unit.id!) &
            t.kind.equals(UnitStepKind.done) &
            t.round.equals(round),
        orderBy: (t) => t.id,
      ),
    );
    final done = dones.lastOrNull;
    final base = done?.base;
    if (done == null || base == null) return null;
    final over = <({TeamUnit unit, int round})>[];
    for (final named in done.over ?? const <String>[]) {
      final cut = named.lastIndexOf(':');
      final number = cut < 0 ? null : int.tryParse(named.substring(cut + 1));
      final under = cut < 0
          ? null
          : _units.values
                .where(
                  (each) =>
                      each.coordinatorChatId == unit.coordinatorChatId &&
                      each.name == named.substring(0, cut),
                )
                .firstOrNull;
      if (under == null || number == null) return null;
      over.add((unit: under, round: number));
    }
    return (base: base, over: over);
  }

  @override
  Future<String?> folderOf(int chatId) async {
    final coordinator = agents.chat(chatId);
    if (coordinator == null) return null;
    return (await _placeOf(coordinator, checked: false)).folder;
  }

  /// Tells a team's review [unit] as it's kept now (S131).
  void _told(TeamUnit unit) {
    if (!_unitChanges.isClosed) _unitChanges.add(unit);
  }

  // The coordinator's verbs.

  /// Adds a unit to the caller's team, as `ruddr unit add` does: its brief
  /// [brief], whose first line names it, built by [member], reviewed by
  /// [review] or the member's reviewer in the team's settings, in its
  /// lane there; queued after [after], a unit of the member's, else after
  /// its last; built over [over], a unit not landed yet; started once
  /// [afterLand] lands; held until released with [hold]; shown by the
  /// caller's state's item [item], which the first unit under it makes,
  /// titled by its brief (S102); a fix with [fix], else a feature. Returns
  /// the CLI's line, as `S79 · queued for server-implementer · 2nd`.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `invalid` for a member as caller, a brief whose first line names
  /// no unit, a name taken, a lane the settings don't have, no reviewer for
  /// a reviewed lane or one for the coordinator's, or an [item] that can't
  /// show units ([StateService.takesUnits]); `notFound` for a member, a
  /// reviewer or a unit named that the team hasn't.
  Future<String> add(
    String token, {
    required String member,
    required String brief,
    String? review,
    String? after,
    String? over,
    String? afterLand,
    bool hold = false,
    String? item,
    bool fix = false,
  }) async {
    final caller = await _coordinator(token);
    final teamId = caller.id!;
    final first = brief.split('\n').first;
    final match = _briefLine.firstMatch(first);
    if (match == null) {
      throw _invalid(
        "the brief's first line names the unit: - **S79. Its title**",
      );
    }
    final name = match[2]!;
    var title = match[3]!.trim();
    if (match[1] != null && title.contains('**')) {
      title = title.substring(0, title.indexOf('**')).trim();
    }
    team.chatNamed(caller, member);
    final (:lane, :reviewer) = _laneFor(member, review);
    if (reviewer != null) team.chatNamed(caller, reviewer);
    if (item != null) await state?.takesUnits(teamId, item);
    return _locked(() async {
      if (_named(teamId, name) case final taken?) {
        throw _invalid('$name is added already: ${_statusOf(taken)}');
      }
      final afterUnit = after == null ? null : _unitIn(teamId, after);
      if (afterUnit != null && afterUnit.member != member) {
        throw _invalid(
          '${afterUnit.name} is ${afterUnit.member}\'s, not '
          '$member\'s',
        );
      }
      final overUnit = over == null ? null : _unitIn(teamId, over);
      if (overUnit != null && _isOver(overUnit)) {
        throw _invalid(
          '${overUnit.name} is ${overUnit.status.name}: build '
          'over a unit not landed yet',
        );
      }
      final landsFirst = afterLand == null ? null : _unitIn(teamId, afterLand);
      final place = await _placeAfter(teamId, member, afterUnit);
      await files.writeBrief(teamId, name, brief);
      final at = _now().toUtc();
      final unit = await _write(
        TeamUnit(
          coordinatorChatId: teamId,
          name: name,
          title: title,
          member: member,
          reviewer: reviewer,
          lane: lane,
          kind: fix ? StateItemKind.fix : StateItemKind.feature,
          status: hold ? UnitStatus.held : UnitStatus.queued,
          heldFrom: hold ? UnitStatus.queued : null,
          place: place,
          overUnit: overUnit?.name,
          afterLand: landsFirst?.name,
          item: item,
          round: 0,
          addedAt: at,
          steppedAt: at,
        ),
        steps: [
          _stepOf(UnitStepKind.added, TeamService.coordinator),
          if (hold) _stepOf(UnitStepKind.held, TeamService.coordinator),
        ],
      );
      _changed(unit);
      final position =
          _queueOf(
            teamId,
            member,
          ).indexWhere((queued) => queued.id == unit.id) +
          1;
      return '$name · ${hold ? 'held' : 'queued'} for $member · '
          '${_ordinal(position)}';
    });
  }

  /// Moves unit [unit] of the caller's team, queued or held before it
  /// started: after [after], first with [first], or to [to]'s queue, last,
  /// with that member's lane and reviewer. Returns the CLI's line, as
  /// `S80 · server-implementer's 1st`.
  ///
  /// Throws [AgentException]: as [add] for the caller; `invalid` for none
  /// or more than one of [after], [first] and [to], a unit that started, or
  /// an [after] of another member's; `notFound` for a unit or a member the
  /// team hasn't.
  Future<String> move(
    String token,
    String unit, {
    String? after,
    bool first = false,
    String? to,
  }) async {
    final caller = await _coordinator(token);
    final teamId = caller.id!;
    if ([after != null, first, to != null].where((given) => given).length !=
        1) {
      throw _invalid(
        'move takes one of --after <unit>, --first, --to <member>',
      );
    }
    if (to != null) team.chatNamed(caller, to);
    return _locked(() async {
      var moved = _unitIn(teamId, unit);
      if (!_waitsToStart(moved)) {
        throw _invalid(
          '${moved.name} is ${_statusOf(moved)}: only a unit '
          'not started moves',
        );
      }
      final from = moved.member;
      if (to != null) {
        final (:lane, :reviewer) = _laneFor(to, null);
        moved = moved.copyWith(
          member: to,
          lane: lane,
          reviewer: reviewer,
          place: await _placeAfter(teamId, to, null),
        );
      } else {
        final afterUnit = after == null ? null : _unitIn(teamId, after);
        if (afterUnit != null && afterUnit.member != moved.member) {
          throw _invalid(
            '${afterUnit.name} is ${afterUnit.member}\'s, not '
            '${moved.member}\'s',
          );
        }
        if (afterUnit?.id == moved.id) {
          throw _invalid('${moved.name} goes after another unit');
        }
        moved = moved.copyWith(
          place: first
              ? await _placeFirst(teamId, moved.member)
              : await _placeAfter(teamId, moved.member, afterUnit),
        );
      }
      moved = await _write(
        moved,
        steps: [
          _stepOf(
            UnitStepKind.moved,
            TeamService.coordinator,
            text: to != null ? 'from $from to $to' : null,
          ),
        ],
      );
      _changed(moved);
      final position =
          _queueOf(
            teamId,
            moved.member,
          ).indexWhere((queued) => queued.id == moved.id) +
          1;
      return '${moved.name} · ${moved.member}\'s ${_ordinal(position)}';
    });
  }

  /// Drops unit [unit] of the caller's team: it leaves its member's queue,
  /// and its brief stays. Returns the CLI's line, `S80 · dropped`.
  ///
  /// Throws [AgentException]: as [add] for the caller; `invalid` for a
  /// unit landed or dropped; `notFound` for a unit the team hasn't.
  Future<String> drop(String token, String unit) async {
    final caller = await _coordinator(token);
    return _locked(() async {
      final dropped = _unitIn(caller.id!, unit);
      if (_isOver(dropped)) {
        throw _invalid('${dropped.name} is ${dropped.status.name} already');
      }
      final saved = await _write(
        dropped.copyWith(
          status: UnitStatus.dropped,
          heldFrom: null,
          handedAt: null,
        ),
        steps: [_stepOf(UnitStepKind.dropped, TeamService.coordinator)],
      );
      _changed(saved);
      return '${saved.name} · dropped';
    });
  }

  /// Holds the caller's team's units [units] where they are: one in hand
  /// is taken from its member, who keeps its work as a patch, or its
  /// reviewer, and none starts until released. Returns the CLI's line, as
  /// `S79 S80 · held`.
  ///
  /// Throws [AgentException]: as [add] for the caller; `invalid` for a
  /// unit held, landed or dropped; `notFound` for one the team hasn't.
  /// None is held unless all can be.
  Future<String> hold(String token, List<String> units) async {
    final caller = await _coordinator(token);
    return _locked(() async {
      final held = [for (final name in units) _unitIn(caller.id!, name)];
      for (final unit in held) {
        if (_isOver(unit) || unit.status == UnitStatus.held) {
          throw _invalid('${unit.name} is ${unit.status.name} already');
        }
      }
      for (final unit in held) {
        final saved = await _write(
          unit.copyWith(
            status: UnitStatus.held,
            heldFrom: unit.status,
            handedAt: null,
          ),
          steps: [_stepOf(UnitStepKind.held, TeamService.coordinator)],
          lines: [
            if (unit.handedAt != null)
              ?_lineTo(
                _holderOf(unit),
                unit,
                unit.status == UnitStatus.review
                    ? 'unit ${unit.name} is held: leave its review; it comes '
                          'back when it\'s released'
                    : 'unit ${unit.name} is held: keep your work on it as a '
                          'patch and take it out of your tree; it comes back '
                          'when it\'s released',
              ),
          ],
        );
        _changed(saved);
      }
      return '${[for (final unit in held) unit.name].join(' ')} · held';
    });
  }

  /// Releases the caller's team's held and parked units [units] (design
  /// page 10, for a hold and a park). A held one goes on where it was held,
  /// one that was in hand handed again once its holder rests. A parked one,
  /// once the owner allows another fix, goes back to its member with the
  /// findings that parked it, for another round; with [flag], its repeated
  /// finding is kept as a flag instead, and it passes, ready to land, when
  /// that was its last blocker. Returns the CLI's lines, as
  /// `S79 S80 · released`, `S81 · back to server-implementer with its
  /// findings, for round 4` or `S81 · passed, its repeat kept as a flag`.
  ///
  /// A parked one takes a ruling (L205): the words [ruling], the settled
  /// decision [decision] ([rulingOf]), or both, the decision first. Its
  /// member gets it in the same line, ahead of the findings, which it
  /// stands over where they disagree; it's kept as the release's step,
  /// which `unit show` lists and each later `unit next` of its member's
  /// and its reviewer's prints ([_nextOf]). With [flag], it's the pass's
  /// reason.
  ///
  /// Throws [AgentException]: as [add] for the caller; `invalid` for a
  /// unit neither held nor parked, [flag] or a ruling for one not parked,
  /// or a [decision] not settled, as [rulingOf] says; `notFound` for one
  /// the team hasn't, or a [decision] the caller's project hasn't. None is
  /// released unless all can be.
  Future<String> release(
    String token,
    List<String> units, {
    bool flag = false,
    String ruling = '',
    String? decision,
  }) async {
    final caller = await _coordinator(token);
    final ruled = [
      if (decision != null)
        await (rulingOf ??
            (throw _invalid('--decision reads no decisions here')))(
          token,
          decision,
        ),
      if (ruling.trim().isNotEmpty) ruling.trim(),
    ].join('\n\n');
    return _locked(() async {
      final released = [for (final name in units) _unitIn(caller.id!, name)];
      for (final unit in released) {
        if (unit.status != UnitStatus.held &&
            unit.status != UnitStatus.parked) {
          throw _invalid(
            '${unit.name} is ${_statusOf(unit)}: release takes a held or a '
            'parked unit',
          );
        }
        if (flag && unit.status != UnitStatus.parked) {
          throw _invalid('--flag is for a parked unit: ${unit.name} is held');
        }
        if (ruled.isNotEmpty && unit.status != UnitStatus.parked) {
          throw _invalid('a ruling is for a parked unit: ${unit.name} is held');
        }
      }
      final held = <String>[];
      final printed = <String>[];
      for (final unit in released) {
        if (unit.status == UnitStatus.held) {
          final saved = await _write(
            unit.copyWith(
              status: unit.heldFrom ?? UnitStatus.queued,
              heldFrom: null,
            ),
            steps: [_stepOf(UnitStepKind.released, TeamService.coordinator)],
          );
          held.add(saved.name);
          _changed(saved);
          continue;
        }
        final parking = await _lastStep(unit, UnitStepKind.findings);
        final findings = parking?.text?.trim() ?? '';
        final TeamUnit saved;
        if (flag) {
          saved = await _write(
            unit.copyWith(
              status: UnitStatus.passed,
              passedAt: _now().toUtc(),
              handedAt: null,
            ),
            steps: [
              _stepOf(
                UnitStepKind.released,
                TeamService.coordinator,
                text: 'its repeat kept as a flag: $findings',
              ),
              _stepOf(
                UnitStepKind.passed,
                TeamService.coordinator,
                // The ruling, the pass's reason (L205).
                text: ruled.isEmpty ? null : ruled,
                patchSha: unit.patchSha,
              ),
            ],
          );
          printed.add('${saved.name} · passed, its repeat kept as a flag');
        } else {
          final from =
              'unit ${unit.name} findings, round ${unit.round}, from '
              '${parking?.by ?? unit.reviewer}';
          saved = await _write(
            unit.copyWith(status: UnitStatus.fixing, handedAt: _now().toUtc()),
            steps: [
              _stepOf(
                UnitStepKind.released,
                TeamService.coordinator,
                text: ruled.isEmpty
                    ? 'another fix, as the owner allows'
                    : '$_ruledFix$ruled',
              ),
            ],
            lines: [
              ?_lineTo(
                unit.member,
                unit,
                ruled.isEmpty
                    ? '$from · the owner allows another fix · fix them, then '
                          'ruddr unit done ${unit.name} --patch <file>\n'
                          '$findings'
                    : '$from · the owner allows another fix, with a ruling '
                          '· fix them as it rules, then ruddr unit done '
                          '${unit.name} --patch <file>\n'
                          '${_rulingHead(unit.round + 1)}\n$ruled\n'
                          'The findings, round ${unit.round}:\n$findings',
              ),
            ],
          );
          printed.add(
            '${saved.name} · back to ${saved.member} with its findings, for '
            'round ${saved.round + 1}',
          );
        }
        _changed(saved);
      }
      return [
        if (held.isNotEmpty) '${held.join(' ')} · released',
        ...printed,
      ].join('\n');
    });
  }

  /// Answers the last question on unit [unit] of the caller's team with
  /// [text], to the member that asked. Returns the CLI's line, as
  /// `S79 · answered server-implementer`.
  ///
  /// Throws [AgentException]: as [add] for the caller; `invalid` for a
  /// blank answer, or a unit with no question; `notFound` for one the team
  /// hasn't.
  Future<String> answer(String token, String unit, String text) async {
    final caller = await _coordinator(token);
    if (text.trim().isEmpty) {
      throw _invalid("pipe the answer in: unit answer $unit <<'MD'");
    }
    return _locked(() async {
      final answered = _unitIn(caller.id!, unit);
      final asked = (await withSession(
        (session) => UnitStep.db.find(
          session,
          where: (t) =>
              t.unitId.equals(answered.id!) &
              (t.kind.equals(UnitStepKind.asked) |
                  t.kind.equals(UnitStepKind.blocked)),
          orderBy: (t) => t.id,
        ),
      )).lastOrNull;
      if (asked == null) throw _invalid('${answered.name} has no question');
      await _write(
        answered,
        steps: [
          _stepOf(
            UnitStepKind.answered,
            TeamService.coordinator,
            text: text,
          ),
        ],
        lines: [
          ?_lineTo(
            asked.by,
            answered,
            'unit ${answered.name} answer from the coordinator:\n$text',
          ),
        ],
      );
      return '${answered.name} · answered ${asked.by}';
    });
  }

  // Everyone's.

  /// Unit [unit] of the caller's team: its status, its people, its steps
  /// and its brief, as `ruddr unit show` prints them.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `notFound` for a unit the team hasn't.
  Future<String> show(String token, String unit) async {
    final caller = await team.callerOf(token);
    final shown = _unitIn(_teamOf(caller), unit);
    final steps = await withSession(
      (session) => UnitStep.db.find(
        session,
        where: (t) => t.unitId.equals(shown.id!),
        orderBy: (t) => t.id,
      ),
    );
    final brief = await files.readBrief(shown.coordinatorChatId, shown.name);
    return [
      _headOf(shown),
      if (shown.patchSha case final sha?)
        'patch ${files.patchOf(shown.coordinatorChatId, shown.name, shown.round)} '
            '· sha256 $sha',
      'steps:',
      for (final step in steps)
        '  ${_timeOf(step.at)} ${step.kind.name} by ${step.by}'
            '${step.round > 0 ? ', round ${step.round}' : ''}'
            '${step.text == null ? '' : ': ${step.text!.split('\n').first}'}',
      '',
      brief?.trimRight() ??
          '(its brief is gone: ${files.briefOf(shown.coordinatorChatId, shown.name)})',
    ].join('\n');
  }

  // A member's verbs.

  /// The caller's unit, as `ruddr unit next` prints it: the one it works
  /// on, its findings first, else its next, which it starts; for a
  /// reviewer, the unit to review, its worktree made and its patch
  /// applied. After a compaction, the same call brings it back. One the
  /// team's settings compact the caller before isn't handed here, as the
  /// caller's turn runs: it comes as a line once the caller rests and is
  /// compacted. Nor is one its role starts it fresh before (S125): it comes
  /// as a line in the fresh session.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `invalid` for a coordinator.
  Future<String> next(String token) async {
    final caller = await _member(token);
    final teamId = caller.coordinatorChatId!;
    final name = caller.memberName!;
    final inHand = _inHandOf(teamId, name);
    if (inHand != null) return _nextOf(inHand);
    final waiting = _nextToHand(teamId, name);
    if (waiting == null) return _nothingFor(teamId, name);
    if (await _freshFirst(caller.id!, waiting)) {
      return 'unit ${waiting.name} is your next, in a fresh session, as your '
          'role says: end your turn, and it comes there as a line';
    }
    if (_compactsFirst(caller.id!, waiting)) {
      return 'unit ${waiting.name} is your next, after your compaction: end '
          'your turn, and it comes as a line once you\'re compacted';
    }
    // Handed meanwhile, as its rest's handing may have just done.
    final handed =
        await _hand(caller.id!, waiting, line: false) ??
        _inHandOf(teamId, name);
    if (handed != null) return _nextOf(handed);
    return _units[waiting.id]?.status == UnitStatus.fixing
        ? 'nothing for you: ${waiting.name}\'s patch went back to '
              '${waiting.member}'
        : _nothingFor(teamId, name);
  }

  /// `ruddr unit next`'s words for member [name] of team [teamId] with
  /// nothing to take now: its queue, what waits in it, or that it's empty.
  String _nothingFor(int teamId, String name) {
    final queue = _queueAfter(teamId, name, null);
    return queue.isEmpty
        ? 'nothing for you: your queue is empty'
        : ['nothing for you now', ...queue].join('\n');
  }

  /// Hands the caller's unit [unit] on, done with its patch at [patch], an
  /// absolute path, and [note]: to its reviewer, or the coordinator for a
  /// light one. The patch must apply on the coordinator's HEAD, or its
  /// team's worktree's when its settings give it one ([_placeOf]), over the
  /// patches of the units it's built over, the whole chain of those not
  /// landed yet ([_overChain]). Returns the CLI's line, as
  /// `S79 · to server-reviewer, round 1 · sha256 3b10923f1846 · end your
  /// turn`.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `invalid` for a unit not the caller's, one not worked on or
  /// fixed now, a patch that can't be read or doesn't apply, or a team
  /// whose settings put it where it can't be ([_placeOf]); `notFound` for
  /// a unit the team hasn't.
  Future<String> done(
    String token,
    String unit,
    String patch,
    String note,
  ) async {
    final caller = await _member(token);
    final teamId = caller.coordinatorChatId!;
    final named = _unitIn(teamId, unit);
    _mustBeMembers(named, caller);
    if (named.status != UnitStatus.working &&
        named.status != UnitStatus.fixing) {
      throw _invalid(
        '${named.name} is ${_statusOf(named)}: done follows '
        'its work or its findings',
      );
    }
    if (!await File(patch).exists() || await File(patch).length() == 0) {
      throw _invalid('no patch at $patch');
    }
    final place = await _placeOf(agents.chat(teamId)!);
    final chain = _overChain(named);
    // The commit it's checked on, where a team's review reads it once HEAD
    // moved on (S131).
    String? base;
    try {
      base = await worktrees.headOf(place.folder);
    } on ReviewWorktreeException {
      base = null;
    }
    final words = await worktrees.check(
      place.folder,
      [..._patchesOf(chain), patch],
      at: base ?? 'HEAD',
      what: ReviewWorktrees.reviewOf([named.name]),
    );
    if (words != null) {
      throw _invalid(
        '${named.name}\'s patch doesn\'t apply on ${place.head}'
        '${chain.isEmpty ? '' : ' over ${_namesOf(chain)}'}: $words',
      );
    }
    return _locked(() async {
      final current = _units[named.id]!;
      if (current.status != named.status) {
        throw _invalid('${current.name} is ${_statusOf(current)} now');
      }
      final round = current.round + 1;
      final kept = await files.keepPatch(teamId, current.name, round, patch);
      final at = _now().toUtc();
      final saved = await _write(
        current.copyWith(
          status: UnitStatus.review,
          round: round,
          patchSha: kept.sha,
          doneAt: at,
          handedAt: null,
        ),
        steps: [
          _stepOf(
            UnitStepKind.done,
            current.member,
            text: note.trim().isEmpty ? null : note,
            patchSha: kept.sha,
            base: base,
            over: [for (final each in chain) '${each.name}:${each.round}'],
          ),
        ],
        lines: [
          if (current.reviewer == null)
            _wakeOf(
              current,
              'unit ${current.name} done, light, round $round, by '
              '${current.member} · its patch ${kept.path} · sha256 '
              '${kept.sha} · ruddr unit findings ${current.name}, or unit '
              'pass ${current.name}'
              '${note.trim().isEmpty ? '' : '\n${note.trim()}'}',
            ),
        ],
      );
      final short = kept.sha.substring(0, 12);
      _changed(saved);
      return '${saved.name} · to ${saved.reviewer ?? 'the coordinator'}, '
          'round $round · sha256 $short · end your turn: your next comes as '
          'a line';
    });
  }

  /// Asks the coordinator [text] on unit [unit], the caller's or one it
  /// reviews: a question its member goes on with its default for, or with
  /// [block] one it can't go on without. Returns the CLI's line, as
  /// `S79 · asked the coordinator`.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `invalid` for a blank question, or a unit neither the caller's
  /// nor one it reviews; `notFound` for a unit the team hasn't.
  Future<String> ask(
    String token,
    String unit,
    String text, {
    bool block = false,
  }) async {
    final caller = await _member(token);
    if (text.trim().isEmpty) {
      throw _invalid(
        "pipe the question in, its default first: unit ask "
        "$unit <<'MD'",
      );
    }
    final named = _unitIn(caller.coordinatorChatId!, unit);
    final name = caller.memberName!;
    if (named.member != name && named.reviewer != name) {
      throw _invalid(
        '${named.name} is ${named.member}\'s: you neither build '
        'nor review it',
      );
    }
    return _locked(() async {
      final asked = _units[named.id]!;
      await _write(
        asked,
        steps: [
          _stepOf(
            block ? UnitStepKind.blocked : UnitStepKind.asked,
            name,
            text: text,
          ),
        ],
        lines: [
          _wakeOf(
            asked,
            block
                ? 'unit ${asked.name} blocked: $name asks · ruddr unit answer '
                      '${asked.name}\n${text.trim()}'
                : 'unit ${asked.name} question from $name · ruddr unit '
                      'answer ${asked.name}\n${text.trim()}',
          ),
        ],
      );
      return '${asked.name} · ${block ? 'blocked: the coordinator is told' : 'asked the coordinator'}';
    });
  }

  // A reviewer's verbs, and the coordinator's at its gate.

  /// Gives unit [unit]'s findings [text] of its review: to its member, at
  /// once. From a third review on, with [repeats], a blocker repeats what
  /// an earlier round fixed, and in a lane that parks repeats the unit
  /// parks as the owner's question instead. The coordinator gives a passed
  /// unit back the same way, in either lane, as after a land that failed
  /// (S110): its next round goes as any round does. Returns the CLI's
  /// line, as `S79 · findings to server-implementer, round 1`.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `invalid` for blank findings, a unit neither in review nor, for
  /// its coordinator, passed, one landing now, a caller that isn't its
  /// reviewer, or the coordinator for a light one, or [repeats] before a
  /// third review; `notFound` for a unit the team hasn't.
  Future<String> findings(
    String token,
    String unit,
    String text, {
    bool repeats = false,
  }) async {
    final caller = await team.callerOf(token);
    if (text.trim().isEmpty) {
      throw _invalid("pipe the findings in: unit findings $unit <<'MD'");
    }
    return _locked(() async {
      final passed = _passedOf(caller, unit);
      final reviewed = passed ?? _reviewedBy(caller, unit);
      if (repeats && reviewed.round < 3) {
        throw _invalid(
          '--repeats is for a third review on: '
          '${reviewed.name} is in its round ${reviewed.round}',
        );
      }
      final by = _nameOf(caller);
      final lane = _laneOf(reviewed);
      final round = reviewed.round;
      if (repeats && lane.parksRepeats) {
        final saved = await _write(
          reviewed.copyWith(status: UnitStatus.parked, handedAt: null),
          steps: [
            _stepOf(UnitStepKind.findings, by, text: text),
            _stepOf(UnitStepKind.parked, by),
          ],
          lines: [
            _wakeOf(
              reviewed,
              'unit ${reviewed.name} parked, round $round: $by says a '
              'blocker repeats what an earlier round fixed · the owner\'s '
              'decision · ruddr unit release ${reviewed.name}, or with '
              '--flag\n${text.trim()}',
            ),
          ],
        );
        _changed(saved);
        return '${saved.name} · parked: a repeat, for the owner';
      }
      final saved = await _write(
        reviewed.copyWith(
          status: UnitStatus.fixing,
          handedAt: _now().toUtc(),
        ),
        steps: [_stepOf(UnitStepKind.findings, by, text: text)],
        lines: [
          ?_lineTo(
            reviewed.member,
            reviewed,
            'unit ${reviewed.name} findings, round $round, from $by · fix '
            'them, then ruddr unit done ${reviewed.name} --patch <file>\n'
            '${text.trim()}',
          ),
          if (round >= 3 &&
              lane.wakesOnThirdRound &&
              reviewed.reviewer != null &&
              passed == null)
            _wakeOf(
              reviewed,
              'unit ${reviewed.name} findings, round $round, by $by, back to '
              '${reviewed.member}\n${text.trim()}',
            ),
        ],
      );
      _changed(saved);
      return '${saved.name} · findings to ${saved.member}, round $round';
    });
  }

  /// Passes unit [unit]'s review: it's ready to land, which wakes the
  /// coordinator. Returns the CLI's line, `S79 · passed, round 2`.
  ///
  /// Throws [AgentException]: as [findings] for the caller and the unit.
  Future<String> pass(String token, String unit) async {
    final caller = await team.callerOf(token);
    return _locked(() async {
      final reviewed = _reviewedBy(caller, unit);
      final by = _nameOf(caller);
      final saved = await _write(
        reviewed.copyWith(
          status: UnitStatus.passed,
          passedAt: _now().toUtc(),
          handedAt: null,
        ),
        steps: [
          _stepOf(UnitStepKind.passed, by, patchSha: reviewed.patchSha),
        ],
        lines: [
          if (reviewed.reviewer != null && _laneOf(reviewed).wakesOnPass)
            _wakeOf(
              reviewed,
              'unit ${reviewed.name} passed, round ${reviewed.round}, by $by '
              '· sha256 ${reviewed.patchSha?.substring(0, 12)} · ruddr unit '
              'land ${reviewed.name}',
            ),
        ],
      );
      _changed(saved);
      return '${saved.name} · passed, round ${saved.round}';
    });
  }

  // The land's (S80).

  /// Lands the caller's units [names], each passed, as one commit with
  /// [message] on its project's branch, or its team's own ([_placeOf],
  /// S134), as `ruddr unit land` does (design page 10, The land; the
  /// team's settings' `projects`): it returns once
  /// they're found ready, and the land runs on. In a scratch worktree of
  /// the branch's tip with each unit's patch applied, the one its pass
  /// names, those it's built over first, the project's check, then
  /// [check], run under the project's guard; then the commit, the branch
  /// moved only from the tip it checked, the index of the tree that has the
  /// branch taking the commit's files, the units landed, the push, and the
  /// project's after-land script, handed the commit and the units; then the
  /// units that start after their land, which waited for all of it. A
  /// failure wakes the coordinator: a check that fails, which commits
  /// nothing and keeps its worktree and its log, a branch that moved, an
  /// index that didn't take the commit's files, a push, or the after-land
  /// script; once committed, what follows doesn't run, and the units that
  /// start after their land are held, for the coordinator to release; one
  /// that committed nothing says the coordinator's findings give a unit
  /// back to its member ([findings], S110). A land that passes shows in
  /// the units' items alone. Returns the CLI's
  /// line, as `S80 · landing on
  /// projects: its check runs, and a failure wakes you`.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `invalid` for a member as caller, no message, a unit not passed
  /// or landing now, one built over a unit not landed that the land
  /// doesn't take, a project the team's settings have no land for, a team
  /// they put where it can't be, a branch the repository hasn't, a patch
  /// changed since its pass, or patches that don't apply on the branch;
  /// `notFound` for a unit the team hasn't.
  Future<String> land(
    String token,
    List<String> names, {
    required String message,
    String? check,
  }) async {
    final caller = await _coordinator(token);
    final teamId = caller.id!;
    if (message.trim().isEmpty) {
      throw _invalid(
        "pipe the commit's message in: unit land ${names.join(' ')} <<'MD'",
      );
    }
    final place = await _placeOf(caller);
    final land =
        place.land ??
        (throw _invalid(
          'the team\'s settings say nothing of how ${place.project ?? 'your '
                  'chat\'s project'} lands: give it projects: '
          '${place.project ?? '<project>'}: branch: <branch>',
        ));
    final units = _toLand(teamId, names);
    final cwd = place.folder;
    final tip =
        await landing.tipOf(cwd, land.branch) ??
        (throw _invalid('$cwd has no branch ${land.branch} to land on'));
    final patches = <String>[];
    for (final unit in units) {
      final patch = files.patchOf(teamId, unit.name, unit.round);
      if (await files.shaOf(patch) != unit.patchSha) {
        throw _invalid(
          '${unit.name}\'s patch changed since its pass: $patch',
        );
      }
      patches.add(patch);
    }
    final landed = ReviewWorktrees.landOf([
      for (final unit in units) unit.name,
    ]);
    final words = await worktrees.check(
      cwd,
      patches,
      at: tip,
      what: landed,
    );
    if (words != null) {
      throw _invalid(
        '${_namesOf(units)} ${units.length > 1 ? 'don\'t' : 'doesn\'t'} '
        'apply on ${land.branch}: $words',
      );
    }
    _landing.addAll([for (final unit in units) unit.id!]);
    final command = [
      ?land.check,
      ?check,
    ].where((each) => each.trim().isNotEmpty).toList();
    // Counted in its folder from here to its end, which a rename of its
    // project waits for (S129).
    final done = worktrees.work.run(
      cwd,
      landed,
      () => _lands.then(
        (_) => _landRun(
          teamId,
          place,
          land,
          units,
          patches,
          message: message.trim(),
          checks: command,
        ),
      ),
    );
    _lands = done.then<void>((_) {}, onError: (Object _) {});
    return '${_namesOf(units)} · landing on ${land.branch}: '
        '${command.isEmpty ? '' : 'its check runs, and '}a failure wakes you';
  }

  /// Completes once the lands called so far have ended (S80).
  Future<void> get lands => _lands;

  /// Where [coordinator]'s team's units are checked and land, as the
  /// team's settings say ([_Place]): its project's name, null for none;
  /// how they land, null when the settings say nothing of it; the folder
  /// whose HEAD a done is checked at, a review made at and a land made
  /// from, where its after-land script runs, and those words of it. Its
  /// coordinator's folder and its project's land, unless the project's
  /// `teams:` name its chat (S134; team/p12 A): then the worktree there,
  /// `<parent>/<worktree>` beside the repository, by its real path
  /// ([Repositories.realPath]), on its branch, the project's when it names
  /// none, with its check, the project's when it names none, under the
  /// project's guard. A team on its project's branch is in the project's
  /// own folder when it names no worktree; one on a branch of its own
  /// names its worktree, pushes and runs after its land only what it
  /// names, its after-land script in its worktree. Without [checked], it
  /// isn't refused.
  ///
  /// Throws [AgentException] `invalid` for a team on its project's branch
  /// in a worktree that isn't the project's, one on a branch of its own
  /// that names no worktree, or a worktree that isn't on its branch.
  Future<_Place> _placeOf(Chat coordinator, {bool checked = true}) async {
    final projectId = coordinator.projectId;
    final project = projectId == null
        ? null
        : await withSession(
            (session) => Project.db.findById(session, projectId),
          );
    final land = project == null
        ? null
        : settings.current.projects[project.name];
    final name = coordinator.name;
    final team = name == null ? null : land?.teams[name];
    if (project == null || land == null || name == null || team == null) {
      return (
        project: project?.name,
        land: land,
        folder: coordinator.cwd,
        head: 'the coordinator\'s HEAD',
        team: null,
      );
    }
    final home = await Repositories.realPath(project.folder);
    final parent = home.substring(0, home.lastIndexOf('/'));
    final named = team.worktree ?? home.substring(parent.length + 1);
    final worktree = await Repositories.realPath('$parent/$named');
    final branch = team.branch ?? land.branch;
    final placed = (name: name, named: named, branch: branch);
    final own = branch != land.branch;
    if (checked && !own && worktree != home) {
      throw _invalid(
        'team $name lands on ${land.branch}, ${project.name}\'s own branch, '
        'so its worktree is ${project.name}\'s, not $named: give it a branch '
        'of its own, or no worktree',
      );
    }
    if (checked && own && team.worktree == null) {
      final holder = await landing.holderOf(home, branch);
      throw _invalid(
        'team $name lands on $branch, a branch of its own, so it names its '
        'worktree: '
        '${holder == null ? 'no worktree has $branch checked out' : '$branch is checked out in $holder'}',
      );
    }
    if (checked) {
      if (await _offBranch(
            placed,
            worktree,
            await landing.holderOf(home, branch),
          )
          case final words?) {
        throw _invalid(words);
      }
    }
    return (
      project: project.name,
      land: (
        branch: branch,
        push: team.push ?? (own ? const <String>[] : land.push),
        guard: land.guard,
        check: team.check ?? land.check,
        after: team.after ?? (own ? null : land.after),
        teams: const <String, TeamLand>{},
      ),
      folder: worktree,
      head: '$branch\'s HEAD in $named',
      team: placed,
    );
  }

  /// Why [team]'s worktree, at [worktree], isn't where its units land
  /// (S134): it isn't on its branch, which [holder] has checked out, or no
  /// worktree has, as `git worktree list` says, [now] when it was before;
  /// null when it is, by their real paths.
  static Future<String?> _offBranch(
    ({String name, String named, String branch}) team,
    String worktree,
    String? holder, {
    bool now = false,
  }) async {
    if (holder != null && await Repositories.realPath(holder) == worktree) {
      return null;
    }
    return 'team ${team.name}\'s worktree ${team.named} isn\'t on its branch '
        '${team.branch}${now ? ' now' : ''}, '
        '${holder == null ? 'which no worktree has' : 'which $holder has'} '
        'checked out';
  }

  /// Team [teamId]'s units [names], each passed and landing in no land now,
  /// in the order they land: each after the units it's built over, which
  /// must land with it.
  List<TeamUnit> _toLand(int teamId, List<String> names) {
    final named = <TeamUnit>[];
    for (final name in names) {
      final unit = _unitIn(teamId, name);
      if (named.any((each) => each.id == unit.id)) continue;
      if (_landing.contains(unit.id)) throw _invalid('${unit.name} lands now');
      if (unit.status != UnitStatus.passed) {
        throw _invalid(
          '${unit.name} is ${_statusOf(unit)}: a land takes passed units',
        );
      }
      named.add(unit);
    }
    final ordered = <TeamUnit>[];
    void place(TeamUnit unit) {
      if (ordered.any((each) => each.id == unit.id)) return;
      for (final over in _overChain(unit)) {
        final taken = named.where((each) => each.id == over.id).firstOrNull;
        if (taken == null) {
          throw _invalid(
            '${unit.name} is built over ${over.name}, not landed: land them '
            'together, ruddr unit land ${over.name} ${unit.name}',
          );
        }
        place(taken);
      }
      ordered.add(unit);
    }

    named.forEach(place);
    return ordered;
  }

  /// The land of team [teamId]'s [units], with their [patches], in its
  /// [place]'s folder's repository as [land] says, its after-land script
  /// run in that folder, run on once [Units.land] returned: what fails
  /// wakes the coordinator, and once it committed, holds the units that
  /// start after its land. A team the settings name has its worktree on
  /// its branch still once its checks ran, or nothing is committed.
  Future<void> _landRun(
    int teamId,
    _Place place,
    ProjectLand land,
    List<TeamUnit> units,
    List<String> patches, {
    required String message,
    required List<String> checks,
  }) async {
    final cwd = place.folder;
    final names = [for (final unit in units) unit.name];
    final name = names.join('-').toLowerCase();
    String? commit;
    // What failed, for the coordinator: its words and its last lines.
    ({String words, String tail})? failed;
    try {
      final tip =
          await landing.tipOf(cwd, land.branch) ??
          (throw LandException('$cwd has no branch ${land.branch} now'));
      final String worktree;
      try {
        worktree = await worktrees.prepareLand(cwd, names, tip, patches);
      } on ReviewWorktreeException catch (error) {
        throw LandException(
          '${units.length > 1 ? 'they don\'t' : 'it doesn\'t'} apply on '
          '${land.branch} now: ${error.message}',
        );
      }
      final log = '$worktree.log';
      if (checks.isNotEmpty) {
        final command = [for (final each in checks) '(\n$each\n)'].join(' && ');
        final guard = land.guard;
        final ran = await landing.run(
          worktree,
          guard == null ? command : '$guard "\$@"',
          guard == null ? const [] : [log, '/bin/bash', '-c', command],
          log: guard == null ? log : null,
        );
        if (ran.exit != 0) {
          failed = (
            words:
                'not landed: its check failed with exit ${ran.exit}, so '
                'nothing was committed · its log $log · its worktree '
                '$worktree',
            tail: ran.tail,
          );
          return;
        }
      }
      final holder = await landing.holderOf(cwd, land.branch);
      if (place.team case final team?) {
        if (await _offBranch(team, cwd, holder, now: true) case final words?) {
          throw LandException('$words, so nothing was committed');
        }
      }
      String? unsynced;
      await _locked(() async {
        for (final unit in units) {
          final current = _units[unit.id]!;
          if (current.status != UnitStatus.passed ||
              current.patchSha != unit.patchSha) {
            throw LandException(
              '${current.name} is ${_statusOf(current)} now, so nothing was '
              'committed',
            );
          }
        }
        final made = await landing.commit(worktree, message);
        final paths = await landing.changed(cwd, tip, made);
        if (holder != null && await landing.staged(holder, paths)) {
          throw LandException(
            '$holder\'s index holds staged changes to its files, so nothing '
            'was committed: commit or unstage them, then land again',
          );
        }
        if (await landing.move(cwd, land.branch, made, tip) case final now?) {
          throw LandException(
            '${land.branch} moved while its check ran, from '
            '${tip.substring(0, 7)} to ${now.substring(0, 7)}, so nothing was '
            'committed: land again',
          );
        }
        final short = made.substring(0, 7);
        commit = made;
        // What starts after its land waits for the rest of it.
        _afterLand.addAll([for (final unit in units) unit.id!]);
        await _markLanded(teamId, names, commit: short);
        if (holder != null) {
          try {
            await landing.sync(holder, paths);
          } on LandException catch (error) {
            _log('$holder\'s index didn\'t take $short\'s files: $error');
            unsynced = error.message;
          }
        }
      });
      final made = commit!;
      final short = made.substring(0, 7);
      await worktrees.removeLand(cwd, names);
      await _deleteIfThere(log);
      if (unsynced case final words?) {
        // What it leaves you: what didn't run, then what to do.
        final skipped = [
          if (land.push.isNotEmpty) 'it wasn\'t pushed',
          if (land.after != null) 'its after-land script didn\'t run',
        ];
        final todo = [
          'git reset them there',
          if (land.push.isNotEmpty) 'push it',
          if (land.after != null) 'run it',
        ];
        failed = (
          words:
              'landed as $short, but $holder\'s index didn\'t take its '
              'files${skipped.isEmpty ? '' : ', so ${skipped.join(' and ')}'}: '
              '${todo.join(', then ')}',
          tail: words,
        );
        return;
      }
      if (land.push.isNotEmpty) {
        final words = await landing.push(cwd, land.branch, land.push, made);
        if (words != null) {
          failed = (
            words:
                'landed as $short, but its push failed, so its after-land '
                'script didn\'t run: push it, then run it',
            tail: words,
          );
          return;
        }
      }
      if (land.after case final after?) {
        final afterLog =
            '${worktree.substring(0, worktree.lastIndexOf('/'))}/'
            'after-land-$name.log';
        final ran = await landing.run(cwd, '$after "\$@"', [
          made,
          ...names,
        ], log: afterLog);
        if (ran.exit != 0) {
          failed = (
            words:
                'landed as $short · its after-land script failed with exit '
                '${ran.exit} · its log $afterLog',
            tail: ran.tail,
          );
          return;
        }
        await _deleteIfThere(afterLog);
      }
    } on LandException catch (error) {
      failed = (
        words: commit == null
            ? 'not landed: ${error.message}'
            : 'landed as ${commit!.substring(0, 7)}, then ${error.message}',
        tail: '',
      );
    } on Object catch (error) {
      _log(
        'the land of ${_namesOf(units)} in ${place.project} stopped: $error',
      );
      failed = (
        words: commit == null
            ? 'not landed: $error'
            : 'landed as ${commit!.substring(0, 7)}, then $error',
        tail: '',
      );
    } finally {
      // One that committed nothing ends with its wake, in the lock its
      // failure is written in ([_landWake]), so no ask to be woken comes
      // between its end and that (S157).
      if (commit != null || failed == null) {
        _landing.removeAll([for (final unit in units) unit.id!]);
      }
      // Once committed, what waits for its land starts, or is held when
      // the rest of it failed, for you to release.
      final held = commit == null
          ? const <String>[]
          : await _afterLandEnded(teamId, units, hold: failed != null);
      if (failed case (:final words, :final tail)) {
        final waiting = held.join(' ');
        await _landWake(
          units,
          // A land that committed nothing ends its units' asks with it.
          ends: commit == null ? words : null,
          [
            words,
            if (held.isNotEmpty)
              '$waiting ${held.length > 1 ? 'wait' : 'waits'} for its land, '
                  'held: ruddr unit release $waiting',
            // Not landed, each is still passed: its findings give it back
            // to its member (S110).
            if (commit == null)
              'ruddr unit findings ${names.join(' or ')} gives it back',
          ].join(' · '),
          tail,
        );
      }
    }
  }

  /// Ends team [teamId]'s land of [landed] for the units that start after
  /// it: they start now, or, with [hold], since what followed its commit
  /// failed, they're held for the coordinator to release. Returns the names
  /// of those held.
  Future<List<String>> _afterLandEnded(
    int teamId,
    List<TeamUnit> landed, {
    required bool hold,
  }) => _locked(() async {
    final names = {for (final unit in landed) unit.name.toLowerCase()};
    _afterLand.removeAll([for (final unit in landed) unit.id!]);
    final waiting = [
      for (final unit in _units.values)
        if (unit.coordinatorChatId == teamId &&
            unit.status == UnitStatus.queued &&
            names.contains(unit.afterLand?.toLowerCase()))
          unit,
    ];
    if (!hold) {
      for (final unit in waiting) {
        _soonByName(teamId, unit.member);
      }
      return const <String>[];
    }
    for (final unit in waiting) {
      final saved = await _write(
        unit.copyWith(
          status: UnitStatus.held,
          heldFrom: UnitStatus.queued,
          handedAt: null,
        ),
        steps: [_stepOf(UnitStepKind.held, 'ruddr')],
      );
      _changed(saved);
    }
    return [for (final unit in waiting) unit.name];
  });

  /// Wakes [units]' coordinator: `unit S80 <words>`, then [tail], the last
  /// lines of what failed; with [ends], a land that ended so with nothing
  /// committed, their rows keep its words and their asks to be woken fire
  /// with it, and the land ends there (S157).
  Future<void> _landWake(
    List<TeamUnit> units,
    String words,
    String tail, {
    String? ends,
  }) => _locked(() async {
    final ids = [for (final unit in units) unit.id!];
    try {
      final first = _units[units.first.id] ?? units.first;
      await _write(
        ends == null ? first : first.copyWith(landFailed: ends),
        lines: [
          _wakeOf(
            first,
            'unit ${_namesOf(units)} $words${tail.isEmpty ? '' : '\n$tail'}',
          ),
        ],
        landEnds: ends == null ? null : (units: ids, words: ends, failed: true),
      );
    } finally {
      if (ends != null) _landing.removeAll(ids);
    }
  });

  static Future<void> _deleteIfThere(String path) async {
    try {
      await File(path).delete();
    } on FileSystemException {
      // Never written.
    }
  }

  /// Marks coordinator [coordinatorChatId]'s units [names] landed, in
  /// [commit]: each one's item is done with its row ([_write]), its brief
  /// stays where it is, landed by its row, its review worktree goes, and
  /// the units that wait for its land can start.
  Future<void> landed(
    int coordinatorChatId,
    List<String> names, {
    String? commit,
  }) => _locked(() => _markLanded(coordinatorChatId, names, commit: commit));

  /// [landed]'s work, within the units' lock.
  Future<void> _markLanded(
    int coordinatorChatId,
    List<String> names, {
    String? commit,
  }) async {
    for (final name in names) {
      final unit = _unitIn(coordinatorChatId, name);
      if (unit.status == UnitStatus.landed) continue;
      if (commit != null) _landedAs[unit.id!] = commit;
      final saved = await _write(
        unit.copyWith(
          status: UnitStatus.landed,
          landedAt: _now().toUtc(),
          handedAt: null,
          heldFrom: null,
          landFailed: null,
        ),
        steps: [_stepOf(UnitStepKind.landed, 'ruddr', text: commit)],
        // Its asks to be woken, which say what `unit show` says.
        landEnds: (
          units: [unit.id!],
          words: commit == null ? 'landed' : 'landed as $commit',
          failed: false,
        ),
      );
      final coordinator = agents.chat(coordinatorChatId);
      if (coordinator != null && saved.reviewer != null) {
        await worktrees.remove(
          (await _placeOf(coordinator, checked: false)).folder,
          saved.name,
        );
      }
      _changed(saved);
      for (final waiting in _units.values.toList()) {
        if (waiting.coordinatorChatId == coordinatorChatId &&
            waiting.afterLand?.toLowerCase() == saved.name.toLowerCase()) {
          _soonByName(coordinatorChatId, waiting.member);
        }
      }
    }
  }

  /// [views], the caller's team as `ruddr agent ls` lists it, each with
  /// its unit in hand, its queue after it and its context (S79).
  List<TeamMemberView> withWork(List<TeamMemberView> views) => [
    for (final view in views) _withWork(view),
  ];

  TeamMemberView _withWork(TeamMemberView view) {
    final chat = agents.chat(view.chatId);
    final context = compactor?.list.rowOf(view.chatId)?.contextTokens;
    final teamId = chat?.coordinatorChatId;
    final name = chat?.memberName;
    if (teamId == null || name == null) {
      return view.copyWith(contextTokens: context);
    }
    final inHand = _inHandOf(teamId, name);
    final queue = [
      for (final unit in _queueOf(teamId, name))
        if (unit.id != inHand?.id) unit.name,
    ];
    return view.copyWith(
      unit: inHand?.name,
      queue: queue.isEmpty ? null : queue,
      contextTokens: context,
    );
  }

  // The lines.

  @override
  bool owes(int chatId) => _dueFor(chatId).isNotEmpty;

  @override
  List<OwedLine> owedTo(int chatId) => [
    for (final line in _dueFor(chatId))
      (id: line.id!, at: line.at, line: line.line),
  ];

  @override
  Future<void> given(Iterable<int> ids) => _locked(() async {
    final now = _now().toUtc();
    final chats = <int>{};
    for (final id in ids) {
      final line = _lines.remove(id);
      if (line == null) continue;
      chats.add(line.chatId);
      await withSession(
        (session) => UnitLine.db.updateRow(
          session,
          line.copyWith(toldAt: now),
          columns: (t) => [t.toldAt],
        ),
      );
    }
    for (final chatId in chats) {
      _gathers.remove(chatId)?.cancel();
      _gatherFor(chatId);
    }
  });

  /// Chat [chatId]'s lines not told that are due: its member's at once,
  /// its coordinator's wakes once [gather] has passed since the first.
  List<UnitLine> _dueFor(int chatId) {
    final lines = [
      for (final line in _lines.values)
        if (line.chatId == chatId) line,
    ];
    final firstWake = lines.where((line) => line.wakes).firstOrNull;
    final wakesDue =
        firstWake != null && !_now().isBefore(firstWake.at.add(gather));
    return [
      for (final line in lines)
        if (!line.wakes || wakesDue) line,
    ];
  }

  /// Times chat [chatId]'s gathered wakes, from the first not told.
  ///
  /// A timer counts whole milliseconds on a clock of its own, so it can
  /// fire before [_now] reads the wakes' time, the more so on a wall clock
  /// slewed behind it: its wait is rounded up, and one that fires before
  /// they're due times them again.
  void _gatherFor(int chatId) {
    if (_gathers.containsKey(chatId) || _closed) return;
    final firstWake = _lines.values
        .where((line) => line.chatId == chatId && line.wakes)
        .firstOrNull;
    if (firstWake == null) return;
    final wait = firstWake.at.add(gather).difference(_now()).inMicroseconds;
    final milliseconds = wait <= 0 ? 0 : (wait + 999) ~/ 1000;
    _gathers[chatId] = _timer(Duration(milliseconds: milliseconds), () {
      _gathers.remove(chatId);
      if (owes(chatId)) {
        if (!_owed.isClosed) _owed.add(chatId);
      } else {
        _gatherFor(chatId);
      }
    });
  }

  /// [line], a wake of [unit]'s coordinator.
  static _Line _wakeOf(TeamUnit unit, String line) =>
      (chatId: unit.coordinatorChatId, line: line, wakes: true);

  /// [line], owed to [unit]'s team's member [name]; null, logged, for a
  /// member the team hasn't.
  _Line? _lineTo(String? name, TeamUnit unit, String line) {
    final chat = name == null ? null : _chatNamed(unit.coordinatorChatId, name);
    if (chat == null) {
      _log(
        'no $name in chat ${unit.coordinatorChatId}\'s team for '
        '${unit.name}\'s line',
      );
      return null;
    }
    return (chatId: chat.id!, line: line, wakes: false);
  }

  // The handing on.

  /// Looks at member chat [chatId] once what told its change is taken in.
  void _soon(int chatId) {
    if (_closed) return;
    final chat = agents.chat(chatId);
    if (chat == null || chat.coordinatorChatId == null) return;
    if (_rests(chatId)) {
      _restingSince.putIfAbsent(chatId, _now);
    } else {
      _restingSince.remove(chatId);
    }
    _armStall();
    scheduleMicrotask(() => unawaited(_consider(chatId)));
  }

  void _soonByName(int teamId, String? name) {
    if (name == null) return;
    if (_chatNamed(teamId, name)?.id case final chatId?) _soon(chatId);
  }

  /// Whether member chat [chatId]'s agent rests: its transcript marked its
  /// turn's end after all the server typed, and nothing waits on it
  /// ([Compactor.settled], SPEC §22), so hc saying idle within a turn isn't
  /// rest; else, with no compactor, it takes typing.
  bool _rests(int chatId) =>
      compactor?.settled(chatId) ?? agents.takesTyping(chatId);

  /// Hands member chat [chatId] its next unit if it has none in hand and
  /// rests.
  Future<void> _consider(int chatId) async {
    if (_closed) return;
    if (!_handing.add(chatId)) {
      _again.add(chatId);
      return;
    }
    try {
      final chat = agents.chat(chatId);
      final teamId = chat?.coordinatorChatId;
      final name = chat?.memberName;
      if (teamId == null || name == null) return;
      if (_inHandOf(teamId, name) != null) return;
      final next = _nextToHand(teamId, name);
      if (next == null || !_rests(chatId)) return;
      await _hand(chatId, next, line: true);
    } on Object catch (error) {
      _log('could not hand chat $chatId its next unit: $error');
    } finally {
      _handing.remove(chatId);
      if (_again.remove(chatId)) unawaited(_consider(chatId));
    }
  }

  /// Hands [unit] to member chat [chatId]: for a review, its worktree made
  /// and its patches applied, then its fresh start if its role says so
  /// (S125), else its compaction if the settings say so, then, with [line],
  /// its line, written with it. Without [line], as `ruddr unit next` asks
  /// within the member's turn, a unit it starts fresh or compacts before
  /// isn't handed. A patch that no longer applies goes back to its member.
  /// Returns the unit handed, or null when it went back, waits for a fresh
  /// start or a compaction, or changed meanwhile: another status, round or
  /// holder.
  Future<TeamUnit?> _hand(
    int chatId,
    TeamUnit unit, {
    required bool line,
  }) async {
    // A session about to be replaced isn't compacted first.
    final fresh = await _freshFirst(chatId, unit);
    final compacts = !fresh && _compactsFirst(chatId, unit);
    if ((fresh || compacts) && !line) return null;
    final review = unit.status == UnitStatus.review;
    final teamId = unit.coordinatorChatId;
    if (review) {
      final coordinator = agents.chat(teamId);
      if (coordinator == null) return null;
      final _Place place;
      try {
        place = await _placeOf(coordinator);
      } on AgentException catch (error) {
        await _bounce(unit, 'its review can\'t be made: ${error.message}');
        return null;
      }
      try {
        await worktrees.prepare(place.folder, unit.name, [
          ..._patchesOf(_overChain(unit)),
          files.patchOf(teamId, unit.name, unit.round),
        ]);
      } on ReviewWorktreeException catch (error) {
        await _bounce(
          unit,
          'its patch doesn\'t apply on ${place.head} now: ${error.message}',
        );
        return null;
      }
    }
    if (fresh && !await _startFresh(chatId)) return null;
    if (compacts && !await _compact(chatId)) return null;
    return _locked(() async {
      final current = _units[unit.id];
      if (current == null ||
          current.status != unit.status ||
          current.handedAt != null ||
          current.round != unit.round ||
          _holderOf(current) != agents.chat(chatId)?.memberName) {
        return null;
      }
      final at = _now().toUtc();
      final started = current.status == UnitStatus.queued;
      final rewrites = _laneOf(current).tests == 'reviewer';
      final saved = await _write(
        current.copyWith(
          status: started ? UnitStatus.working : current.status,
          startedAt: started ? at : current.startedAt,
          handedAt: at,
        ),
        steps: [if (started) _stepOf(UnitStepKind.started, current.member)],
        lines: [
          if (line)
            (
              chatId: chatId,
              line: switch (current.status) {
                UnitStatus.review =>
                  'unit ${current.name} to review, round ${current.round}, '
                      'from ${current.member}'
                      '${rewrites ? ' · its lane, ${current.lane}, has you '
                                'rewrite its tests' : ''} · ruddr unit next',
                _ when !started =>
                  'unit ${current.name} is released: put back the work you '
                      'kept, then ruddr unit next',
                _ =>
                  'unit ${current.name} is yours: ${current.title} · ruddr '
                      'unit next',
              },
              wakes: false,
            ),
        ],
      );
      _changed(saved, consider: false);
      return saved;
    });
  }

  /// Over how many tokens [unit]'s holder compacts before it's handed
  /// [unit], as the team's settings say: a reviewer before a unit's first
  /// review, an implementer before a unit it starts; 0 always; null never.
  int? _thresholdFor(TeamUnit unit) {
    final workflow = settings.current;
    return switch (unit.status) {
      UnitStatus.review when unit.round == 1 => workflow.compactReviewer,
      UnitStatus.queued => workflow.compactImplementer,
      _ => null,
    };
  }

  /// Whether member chat [chatId] starts fresh before it's handed [unit]
  /// (S125): its role says `between-units`, [unit] is one it hasn't held,
  /// a unit's first review or one it starts, the moments [_thresholdFor]
  /// compacts at, and it has had a turn. A unit's later rounds come into
  /// the session as it stands.
  Future<bool> _freshFirst(int chatId, TeamUnit unit) async {
    final first = switch (unit.status) {
      UnitStatus.review => unit.round == 1,
      UnitStatus.queued => true,
      _ => false,
    };
    if (!first || compactor?.list.rowOf(chatId)?.lastTurnEndedAt == null) {
      return false;
    }
    return await agents.startsFresh(chatId) == StartsFresh.betweenUnits;
  }

  /// Starts member chat [chatId]'s agent fresh before its next unit, as its
  /// role says (S125), by Start fresh's own path, at its rest
  /// ([AgentService.startFreshByRole], [_rests]), as [_compact] goes in at
  /// it: then waits until the fresh agent rests, as [_compact] waits for a
  /// compaction's end. Returns whether its unit goes on now: not when its
  /// agent no longer rests, as when your message began a turn while its
  /// role was read or its worktree made, which waits for its next rest. One
  /// that fails to start is logged, and its unit is handed on the session
  /// as it stands.
  Future<bool> _startFresh(int chatId) async {
    try {
      if (!await agents.startFreshByRole(chatId, ready: () => _rests(chatId))) {
        _log(
          'chat $chatId didn\'t rest to start fresh: its unit waits for its '
          'next rest',
        );
        return false;
      }
    } on Object catch (error) {
      _log('chat $chatId didn\'t start fresh before its unit: $error');
      return true;
    }
    final compactor = this.compactor;
    if (compactor == null) return true;
    final rested = await compactor.until(
      () => _rests(chatId),
      timeout: compactWait,
    );
    if (!rested) {
      _log('chat $chatId didn\'t rest in time once fresh: its unit goes on');
    }
    return true;
  }

  /// Whether member chat [chatId] compacts before it's handed [unit]: the
  /// settings say so ([_thresholdFor]), it has had a turn, and its context
  /// is over the threshold.
  bool _compactsFirst(int chatId, TeamUnit unit) {
    final threshold = _thresholdFor(unit);
    final row = compactor?.list.rowOf(chatId);
    if (threshold == null || row?.lastTurnEndedAt == null) return false;
    return threshold == 0 || (row?.contextTokens ?? 0) > threshold;
  }

  /// Compacts member chat [chatId]'s agent before its next unit, once its
  /// transcript marked its turn's end ([Compactor.settled], SPEC §22): then
  /// waits for the compaction's end. Returns whether `/compact` went in;
  /// when it didn't, the unit waits for the member's next rest.
  Future<bool> _compact(int chatId) async {
    final compactor = this.compactor;
    if (compactor == null) return true;
    if (!await compactor.compactFor(chatId, CompactionCause.idle)) {
      return false;
    }
    final ended = await compactor.until(
      () =>
          !(agents.agentOf(chatId)?.live ?? false) ||
          compactor.list.rowOf(chatId)?.compactingSince == null,
      timeout: compactWait,
    );
    if (!ended) {
      _log('chat $chatId\'s compaction didn\'t end in time: its unit goes on');
    }
    return true;
  }

  /// Sends [unit]'s review back to its member, for [text]: its patch
  /// doesn't apply where its review is made now, or its review can't be
  /// made there.
  Future<void> _bounce(TeamUnit unit, String text) => _locked(() async {
    final current = _units[unit.id];
    if (current == null || current.status != UnitStatus.review) return;
    final saved = await _write(
      current.copyWith(status: UnitStatus.fixing, handedAt: _now().toUtc()),
      steps: [_stepOf(UnitStepKind.findings, 'ruddr', text: text)],
      lines: [
        ?_lineTo(
          current.member,
          current,
          'unit ${current.name}: $text · bring it up to date, then ruddr '
          'unit done ${current.name} --patch <file>',
        ),
      ],
    );
    _changed(saved);
  });

  // The stall.

  /// Times the next stall: a unit in a member's hand with no step while
  /// the member rests, for the settings' stall.
  void _armStall() {
    _stallTimer?.cancel();
    _stallTimer = null;
    if (_closed) return;
    final stall = settings.current.stall;
    if (stall == null) return;
    final now = _now();
    DateTime? soonest;
    for (final unit in _units.values) {
      if (unit.handedAt == null ||
          unit.stalledAt != null ||
          _asking.contains(unit.id)) {
        continue;
      }
      final holder = _chatNamed(
        unit.coordinatorChatId,
        (unit.status == UnitStatus.review ? unit.reviewer : unit.member) ?? '',
      );
      final since = holder == null ? null : _restingSince[holder.id];
      if (since == null) continue;
      final from = since.isAfter(unit.steppedAt) ? since : unit.steppedAt;
      final due = from.add(stall);
      if (!due.isAfter(now)) {
        unawaited(_stalled(unit, stall));
      } else if (soonest == null || due.isBefore(soonest)) {
        soonest = due;
      }
    }
    if (soonest != null) {
      _stallTimer = _timer(soonest.difference(now), _armStall);
    }
  }

  Future<void> _stalled(TeamUnit unit, Duration stall) => _locked(() async {
    final current = _units[unit.id];
    if (current == null ||
        current.stalledAt != null ||
        current.handedAt == null) {
      return;
    }
    await _write(
      current.copyWith(stalledAt: _now().toUtc()),
      steps: [_stepOf(UnitStepKind.stalled, 'ruddr')],
      lines: [
        _wakeOf(
          current,
          'unit ${current.name} stalls: ${_holderOf(current)} rests with no '
          'step for ${_durationOf(stall)}',
        ),
      ],
    );
  });

  // The rows.

  /// Saves [unit]'s row whole, and keeps it: for a row whose place alone
  /// moves.
  Future<TeamUnit> _save(TeamUnit unit) async {
    final saved = await withSession(
      (session) => TeamUnit.db.updateRow(session, unit),
    );
    _units[saved.id!] = saved;
    _told(saved);
    // Its coordinator's Today and Next (S102).
    await state?.unitChanged(saved);
    return saved;
  }

  /// Writes [unit]'s row whole, a new one inserted, with its [steps], the
  /// [lines] they owe, and its item's line for where it stands now
  /// ([_itemOf]; [StateService.unitItem]), in one transaction, so a restart
  /// finds all of them or none: no file copies them (team/p7 C). Then keeps
  /// them, tells its coordinator's state of the unit (S102), and sends or
  /// gathers the lines, each after the item says it. A step but the
  /// stall's own clears its stall.
  Future<TeamUnit> _write(
    TeamUnit unit, {
    List<_Step> steps = const [],
    List<_Line> lines = const [],
    ({List<int> units, String words, bool failed})? landEnds,
  }) async {
    final at = _now().toUtc();
    final row = steps.any((step) => step.kind != UnitStepKind.stalled)
        ? unit.copyWith(steppedAt: at, stalledAt: null)
        : unit;
    final state = this.state;
    // The asks to be woken its step fired, and the other units' rows a
    // failed land wrote, kept once it's committed.
    var woken = const <WakeAsk>[];
    final failedToo = <TeamUnit>[];
    Future<(TeamUnit, List<UnitLine>)> written(
      Future<void> Function(Session session, Transaction transaction) item,
    ) => withSession(
      (session) => session.db.transaction((transaction) async {
        final saved = row.id == null
            ? await TeamUnit.db.insertRow(
                session,
                row,
                transaction: transaction,
              )
            : await TeamUnit.db.updateRow(
                session,
                row,
                transaction: transaction,
              );
        for (final step in steps) {
          await UnitStep.db.insertRow(
            session,
            UnitStep(
              unitId: saved.id!,
              at: at,
              kind: step.kind,
              by: step.by,
              round: saved.round,
              text: step.text,
              patchSha: step.patchSha,
              base: step.base,
              over: step.over,
            ),
            transaction: transaction,
          );
        }
        final owed = [
          for (final line in lines)
            await UnitLine.db.insertRow(
              session,
              UnitLine(
                chatId: line.chatId,
                unitId: saved.id!,
                at: at,
                line: line.line,
                wakes: line.wakes,
              ),
              transaction: transaction,
            ),
        ];
        await item(session, transaction);
        // The other units of a land that committed nothing keep its words
        // too ([row] keeps them for its own).
        if (landEnds case (:final units, :final words, failed: true)) {
          for (final id in units) {
            if (id == saved.id || _units[id] == null) continue;
            failedToo.add(
              await TeamUnit.db.updateRow(
                session,
                _units[id]!.copyWith(landFailed: words),
                columns: (t) => [t.landFailed],
                transaction: transaction,
              ),
            );
          }
        }
        // The asks waiting for a land that ends with it (S157).
        if ((wakes, landEnds) case (final wakes?, final ends?)) {
          woken = await wakes.firingLand(
            session,
            transaction,
            ends.units,
            (_) => ends.words,
          );
        }
        return (saved, owed);
      }),
    );
    final (saved, owed) = state == null
        ? await written((_, _) async {})
        : await state.unitItem(row.coordinatorChatId, _itemOf(row), written);
    _units[saved.id!] = saved;
    for (final unit in failedToo) {
      _units[unit.id!] = unit;
    }
    _told(saved);
    // Its coordinator's Today and Next, its steps' bars (S102).
    await state?.unitChanged(saved);
    for (final step in steps) {
      switch (step.kind) {
        case UnitStepKind.asked || UnitStepKind.blocked:
          _asking.add(saved.id!);
        case UnitStepKind.added || UnitStepKind.stalled:
          break;
        case _:
          _asking.remove(saved.id!);
      }
    }
    for (final line in owed) {
      _lines[line.id!] = line;
    }
    for (final line in owed) {
      if (line.wakes) {
        _gatherFor(line.chatId);
      } else if (!_owed.isClosed) {
        _owed.add(line.chatId);
      }
    }
    // The asks its step fired, owed once its own lines are kept, so those
    // its wakes gather take them along ([gathering]).
    wakes?.fired(woken);
    return saved;
  }

  /// [unit]'s last step of [kind], or null.
  Future<UnitStep?> _lastStep(TeamUnit unit, UnitStepKind kind) async =>
      (await withSession(
        (session) => UnitStep.db.find(
          session,
          where: (t) => t.unitId.equals(unit.id!) & t.kind.equals(kind),
          orderBy: (t) => t.id,
        ),
      )).lastOrNull;

  /// After [unit] changed: its member and its reviewer each looked at for
  /// its next, unless not [consider], and the stall timed again.
  void _changed(TeamUnit unit, {bool consider = true}) {
    if (consider) {
      _soonByName(unit.coordinatorChatId, unit.member);
      _soonByName(unit.coordinatorChatId, unit.reviewer);
    }
    _armStall();
  }

  // The item: the coordinator's state's line for where a unit stands,
  // written with its rows.

  /// The line [unit]'s item takes for where it stands, which its write
  /// writes with its rows ([_write]), and where the item stands from all
  /// its units, [unit] as it is now among them ([_standingOf]); null for a
  /// unit with no item. A new item is the unit's: its title, a feature or
  /// a fix as it is (S102).
  UnitItem? _itemOf(TeamUnit unit) {
    final block = unit.item;
    if (block == null) return null;
    final (:upNext, :done) = _standingOf(unit);
    UnitItem item(String line, {List<String>? who}) => (
      block: block,
      line: line,
      who: who,
      done: done,
      upNext: upNext,
      makes: (title: unit.title, kind: unit.kind),
    );
    return switch (unit.status) {
      UnitStatus.queued => item('${unit.name} · queued for ${unit.member}'),
      UnitStatus.working => item(
        '${unit.name} · ${unit.member} works on it',
        who: [unit.member],
      ),
      UnitStatus.review when unit.reviewer == null => item(
        '${unit.name} · at your gate, round ${unit.round}',
        who: [unit.member],
      ),
      UnitStatus.review => item(
        '${unit.name} · in review, round ${unit.round} · ${unit.reviewer}',
        who: [unit.member, ?unit.reviewer],
      ),
      UnitStatus.fixing => item(
        '${unit.name} · round ${unit.round}\'s findings · ${unit.member} '
        'fixes them',
        who: [unit.member],
      ),
      UnitStatus.passed => item(
        '${unit.name} · passed, round ${unit.round}',
        who: [unit.member, ?unit.reviewer],
      ),
      UnitStatus.parked => item(
        '${unit.name} · parked, round ${unit.round}: a repeat, the owner\'s '
        'decision',
      ),
      UnitStatus.held => item('${unit.name} · held'),
      UnitStatus.dropped => item('${unit.name} · dropped'),
      UnitStatus.landed => item(
        '${unit.name} · landed${switch (_landedAs[unit.id]) {
          final commit? => ' as $commit',
          null => '',
        }}',
      ),
    };
  }

  /// Where [unit]'s item stands from its units (S102; state.md, Today and
  /// Next), [unit] as it is now among them: done once each is landed or
  /// dropped; under way while one of them is started and neither landed
  /// nor dropped; else up next, one waiting to start, those landed beside
  /// it, as when a unit joins one done.
  ({bool upNext, bool done}) _standingOf(TeamUnit unit) {
    final under = [
      for (final other in _units.values)
        if (other.id != unit.id &&
            other.coordinatorChatId == unit.coordinatorChatId &&
            other.item == unit.item)
          other,
      unit,
    ];
    final open = [
      for (final each in under)
        if (each.status != UnitStatus.dropped) each,
    ];
    if (open.every((each) => each.status == UnitStatus.landed)) {
      return (upNext: false, done: true);
    }
    final underWay = open.any(
      (each) => each.status != UnitStatus.landed && !_waitsToStart(each),
    );
    return (upNext: !underWay, done: false);
  }

  // Who and which.

  Future<Chat> _coordinator(String token) async {
    final caller = await team.callerOf(token);
    if (caller.coordinatorChatId != null) {
      throw _invalid('only your coordinator does that');
    }
    return caller;
  }

  Future<Chat> _member(String token) async {
    final caller = await team.callerOf(token);
    if (caller.coordinatorChatId == null || caller.memberName == null) {
      throw _invalid('only a member of a team does that');
    }
    return caller;
  }

  static int _teamOf(Chat caller) => caller.coordinatorChatId ?? caller.id!;

  static String _nameOf(Chat caller) =>
      caller.memberName ?? TeamService.coordinator;

  /// Team [teamId]'s member named [name], the newest, live ones first.
  Chat? _chatNamed(int teamId, String name) {
    final coordinator = agents.chat(teamId);
    if (coordinator == null) return null;
    try {
      return team.chatNamed(coordinator, name);
    } on AgentException {
      return null;
    }
  }

  /// Team [teamId]'s unit named [name], its case aside; null for none.
  TeamUnit? _named(int teamId, String name) => _units.values
      .where(
        (unit) =>
            unit.coordinatorChatId == teamId &&
            unit.name.toLowerCase() == name.toLowerCase(),
      )
      .firstOrNull;

  /// Team [teamId]'s unit named [name]. Throws [AgentException] `notFound`
  /// for none.
  TeamUnit _unitIn(int teamId, String name) =>
      _named(teamId, name) ??
      (throw AgentException(
        kind: AgentErrorKind.notFound,
        message: _name.hasMatch(name)
            ? 'no unit $name in your team'
            : 'no unit $name in your team: a unit is named as S79',
      ));

  /// The unit [caller] reviews named [unit], in review: its reviewer's, or
  /// the coordinator's at its gate for a light one.
  TeamUnit _reviewedBy(Chat caller, String unit) {
    final reviewed = _unitIn(_teamOf(caller), unit);
    final name = _nameOf(caller);
    final reviews = reviewed.reviewer == null
        ? caller.coordinatorChatId == null
        : reviewed.reviewer == name;
    if (!reviews) {
      throw _invalid(
        reviewed.reviewer == null
            ? '${reviewed.name} is light: the coordinator reviews it'
            : '${reviewed.name} is ${reviewed.reviewer}\'s to review',
      );
    }
    if (reviewed.status != UnitStatus.review) {
      throw _invalid(
        '${reviewed.name} is ${_statusOf(reviewed)}, not in '
        'review',
      );
    }
    return reviewed;
  }

  /// The passed unit named [unit] when [caller] is its coordinator, who
  /// gives it back with findings (S110); null for any other caller, or a
  /// unit not passed, which [_reviewedBy] takes.
  ///
  /// Throws [AgentException] `invalid` for one landing now.
  TeamUnit? _passedOf(Chat caller, String unit) {
    if (caller.coordinatorChatId != null) return null;
    final named = _unitIn(_teamOf(caller), unit);
    if (named.status != UnitStatus.passed) return null;
    if (_landing.contains(named.id)) throw _invalid('${named.name} lands now');
    return named;
  }

  void _mustBeMembers(TeamUnit unit, Chat caller) {
    if (unit.member != caller.memberName) {
      throw _invalid('${unit.name} is ${unit.member}\'s');
    }
  }

  /// The lane and the reviewer of a unit of [member]'s, by the settings'
  /// defaults, [review] naming another reviewer.
  ({String lane, String? reviewer}) _laneFor(String member, String? review) {
    final workflow = settings.current;
    final defaults = workflow.members[member];
    final lane = defaults?.lane ?? 'standard';
    final settled = workflow.lanes[lane];
    if (settled == null) {
      throw _invalid('the team\'s settings have no lane $lane');
    }
    if (settled.byCoordinator) {
      if (review != null) {
        throw _invalid('$member\'s lane, $lane, is reviewed by you');
      }
      return (lane: lane, reviewer: null);
    }
    final reviewer = review ?? defaults?.reviewer;
    if (reviewer == null) {
      throw _invalid(
        '$member has no reviewer in the team\'s settings: name '
        'one with --review',
      );
    }
    return (lane: lane, reviewer: reviewer);
  }

  Lane _laneOf(TeamUnit unit) =>
      settings.current.lanes[unit.lane] ??
      TeamWorkflow.fallback.lanes[unit.lane] ??
      TeamWorkflow.fallback.lanes['standard']!;

  /// Whether [unit] is over: landed or dropped.
  static bool _isOver(TeamUnit unit) =>
      unit.status == UnitStatus.landed || unit.status == UnitStatus.dropped;

  /// Whether [unit] hasn't started: queued, or held before it started.
  static bool _waitsToStart(TeamUnit unit) =>
      unit.status == UnitStatus.queued ||
      (unit.status == UnitStatus.held && unit.heldFrom == UnitStatus.queued);

  /// The unit member [name] of team [teamId] has in hand: one it fixes, else
  /// one it works on or reviews, handed to it.
  TeamUnit? _inHandOf(int teamId, String name) {
    final inHand = [
      for (final unit in _units.values)
        if (unit.coordinatorChatId == teamId &&
            unit.handedAt != null &&
            ((unit.member == name &&
                    (unit.status == UnitStatus.working ||
                        unit.status == UnitStatus.fixing)) ||
                (unit.reviewer == name && unit.status == UnitStatus.review)))
          unit,
    ];
    return inHand
            .where((unit) => unit.status == UnitStatus.fixing)
            .firstOrNull ??
        inHand.firstOrNull;
  }

  /// The unit member [name] of team [teamId] is handed next: one released
  /// to it, else its first queued that waits for no land, else the first
  /// done waiting for its review.
  TeamUnit? _nextToHand(int teamId, String name) {
    for (final unit in _queueOf(teamId, name)) {
      if (unit.handedAt != null || unit.status == UnitStatus.held) continue;
      if (unit.status == UnitStatus.queued && _waitsForLand(unit)) continue;
      return unit;
    }
    return null;
  }

  /// Whether [unit] waits for the land of the unit it starts after: until
  /// that one is landed, and its land's after-land script is done.
  bool _waitsForLand(TeamUnit unit) {
    final first = unit.afterLand;
    if (first == null) return false;
    final landed = _named(unit.coordinatorChatId, first);
    return landed?.status != UnitStatus.landed ||
        _afterLand.contains(landed!.id);
  }

  /// Member [name]'s queue in team [teamId]: what it has in hand, then the
  /// units it builds in their order, then those it reviews as they came.
  List<TeamUnit> _queueOf(int teamId, String name) {
    bool builds(TeamUnit unit) =>
        unit.member == name &&
        switch (unit.status) {
          UnitStatus.queued || UnitStatus.working || UnitStatus.fixing => true,
          UnitStatus.held =>
            unit.heldFrom != UnitStatus.review &&
                unit.heldFrom != UnitStatus.passed &&
                unit.heldFrom != UnitStatus.parked,
          _ => false,
        };
    bool reviews(TeamUnit unit) =>
        unit.reviewer == name &&
        (unit.status == UnitStatus.review ||
            (unit.status == UnitStatus.held &&
                unit.heldFrom == UnitStatus.review));
    final mine = [
      for (final unit in _units.values)
        if (unit.coordinatorChatId == teamId && builds(unit)) unit,
    ]..sort((a, b) => a.place.compareTo(b.place));
    final toReview = [
      for (final unit in _units.values)
        if (unit.coordinatorChatId == teamId && reviews(unit)) unit,
    ]..sort((a, b) => (a.doneAt ?? a.addedAt).compareTo(b.doneAt ?? b.addedAt));
    final all = [...mine, ...toReview];
    final inHand = _inHandOf(teamId, name);
    return [?inHand, ...all.where((unit) => unit.id != inHand?.id)];
  }

  /// The place after [after] in [member]'s queue, else after its last,
  /// the places after it moved down one.
  Future<int> _placeAfter(int teamId, String member, TeamUnit? after) async {
    final theirs = [
      for (final unit in _units.values)
        if (unit.coordinatorChatId == teamId && unit.member == member) unit,
    ];
    if (after == null) {
      return theirs.fold<int>(
            0,
            (last, unit) => unit.place > last ? unit.place : last,
          ) +
          1;
    }
    final place = after.place + 1;
    for (final unit in theirs) {
      if (unit.place >= place) {
        await _save(unit.copyWith(place: unit.place + 1));
      }
    }
    return place;
  }

  /// The place before [member]'s first.
  Future<int> _placeFirst(int teamId, String member) async {
    final theirs = [
      for (final unit in _units.values)
        if (unit.coordinatorChatId == teamId && unit.member == member) unit,
    ];
    return theirs.fold<int>(
          1,
          (first, unit) => unit.place < first ? unit.place : first,
        ) -
        1;
  }

  /// The units [unit] is built over, base first, whose patches apply before
  /// its own: the one it names, the one that one names, and so on, while
  /// each hasn't landed and has a patch.
  List<TeamUnit> _overChain(TeamUnit unit) {
    final chain = <TeamUnit>[];
    final seen = {unit.id};
    var at = unit;
    while (at.overUnit != null) {
      final over = _named(at.coordinatorChatId, at.overUnit!);
      if (over == null ||
          over.status == UnitStatus.landed ||
          over.round == 0 ||
          !seen.add(over.id)) {
        break;
      }
      chain.insert(0, over);
      at = over;
    }
    return chain;
  }

  /// The latest patch of each unit in [chain].
  List<String> _patchesOf(List<TeamUnit> chain) => [
    for (final unit in chain)
      files.patchOf(unit.coordinatorChatId, unit.name, unit.round),
  ];

  /// [chain]'s names, as `S79 and S80`.
  static String _namesOf(List<TeamUnit> chain) => switch (chain) {
    [] => '',
    [final only] => only.name,
    [...final rest, final last] =>
      '${rest.map((unit) => unit.name).join(', ')} and ${last.name}',
  };

  /// Who has [unit] in hand while it's handed: its reviewer in review, else
  /// its member.
  static String? _holderOf(TeamUnit unit) =>
      unit.status == UnitStatus.review ? unit.reviewer : unit.member;

  // What's printed.

  /// What `ruddr unit next` prints of [unit] for the member it's handed to.
  Future<String> _nextOf(TeamUnit unit) async {
    final teamId = unit.coordinatorChatId;
    final brief = await files.readBrief(teamId, unit.name);
    final steps = await withSession(
      (session) => UnitStep.db.find(
        session,
        where: (t) => t.unitId.equals(unit.id!),
        orderBy: (t) => t.id,
      ),
    );
    String? last(UnitStepKind kind) =>
        steps.where((step) => step.kind == kind).lastOrNull?.text;
    final review = unit.status == UnitStatus.review;
    final coordinator = agents.chat(teamId);
    final over = _overChain(unit);
    final overs = [for (final each in over) '${each.name}\'s'].join(' and ');
    final name = review ? unit.reviewer ?? unit.member : unit.member;
    final rulings = _rulingsIn(steps);
    return [
      _headOf(unit),
      'brief ${files.briefOf(teamId, unit.name)}',
      ..._queueAfter(teamId, name, unit),
      if (review) ...[
        if (coordinator != null)
          if (await _placeOf(coordinator, checked: false) case final place)
            'worktree ${await worktrees.pathOf(place.folder, unit.name)}, '
                'at ${place.head} with '
                '${over.isEmpty ? '' : '$overs patch${over.length > 1 ? 'es' : ''} and '}its '
                'patch applied',
        'patch ${files.patchOf(teamId, unit.name, unit.round)} · sha256 '
            '${unit.patchSha}',
        if (_laneOf(unit).tests == 'reviewer')
          'its lane, ${unit.lane}: you rewrite its tests',
        if (unit.round >= 3)
          'from this round on: a blocker that repeats what an earlier round '
              'fixed goes with --repeats',
        for (final ruled in rulings)
          'its ruling, on its release for round ${ruled.round}: review '
              'against it, and raise no finding it overrules\n${ruled.ruling}',
        if (last(UnitStepKind.done) case final note?) 'its note:\n$note',
      ] else if (unit.status == UnitStatus.fixing) ...[
        for (final ruled in rulings)
          '${_rulingHead(ruled.round)}\n${ruled.ruling}',
        'findings, round ${unit.round}:\n${last(UnitStepKind.findings) ?? ''}',
      ],
      '',
      brief?.trimRight() ?? '(its brief is gone)',
      '',
      if (review)
        "then: ruddr unit findings ${unit.name} <<'MD', or ruddr unit pass "
            '${unit.name}'
      else
        "then: ruddr unit done ${unit.name} --patch <file> <<'MD', its note "
            "and flags; a question: ruddr unit ask ${unit.name} <<'MD'",
    ].join('\n');
  }

  /// The start of a release's step's text that carries a ruling (L205),
  /// the ruling after it.
  static const _ruledFix = 'another fix, with this ruling: ';

  /// What comes before a ruling, for the member, on a release for round
  /// [round] (L205).
  static String _rulingHead(int round) =>
      'Released for round $round with this ruling. Where a finding below '
      'disagrees with it, the ruling stands.';

  /// The rulings [steps], a unit's, were released with (L205), in order,
  /// each with the round it was released for.
  static List<({int round, String ruling})> _rulingsIn(List<UnitStep> steps) =>
      [
        for (final step in steps)
          if (step.kind == UnitStepKind.released)
            if (step.text case final text? when text.startsWith(_ruledFix))
              (round: step.round + 1, ruling: text.substring(_ruledFix.length)),
      ];

  /// [unit]'s first line: its name, title, status and people.
  String _headOf(TeamUnit unit) => [
    'unit ${unit.name} · ${unit.title}',
    _statusOf(unit),
    '${unit.lane}: ${unit.member}'
        '${unit.reviewer == null ? ', at the coordinator\'s gate' : ', reviewed by ${unit.reviewer}'}',
    if (unit.overUnit case final over?) 'over $over',
    if (unit.item case final item?) 'item $item',
  ].join(' · ');

  /// Member [name]'s queue in team [teamId] after [unit], as `ruddr unit
  /// next` says it, from the rows (team/p7 C): a line for each, its name,
  /// its status and its title; none for none.
  List<String> _queueAfter(int teamId, String name, TeamUnit? unit) {
    final after = [
      for (final queued in _queueOf(teamId, name))
        if (queued.id != unit?.id)
          '  ${queued.name} · ${_statusOf(queued)} · ${queued.title}',
    ];
    return [
      if (after.isNotEmpty) ...[
        unit == null ? 'your queue:' : 'your queue after it:',
        ...after,
      ],
    ];
  }

  /// Where [unit] stands, in words.
  String _statusOf(TeamUnit unit) => switch (unit.status) {
    UnitStatus.queued when _waitsForLand(unit) =>
      'queued, after ${unit.afterLand}\'s land',
    UnitStatus.review => 'in review, round ${unit.round}',
    UnitStatus.fixing => 'fixing round ${unit.round}\'s findings',
    UnitStatus.passed => 'passed, round ${unit.round}',
    UnitStatus.parked => 'parked, round ${unit.round}',
    UnitStatus.held => 'held',
    final status => status.name,
  };

  static String _ordinal(int n) => switch (n % 100) {
    11 || 12 || 13 => '${n}th',
    _ => switch (n % 10) {
      1 => '${n}st',
      2 => '${n}nd',
      3 => '${n}rd',
      _ => '${n}th',
    },
  };

  static String _timeOf(DateTime at) {
    final local = at.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)} '
        '${two(local.hour)}:${two(local.minute)}';
  }

  static String _durationOf(Duration duration) =>
      duration.inHours > 0 && duration.inMinutes % 60 == 0
      ? '${duration.inHours}h'
      : duration.inMinutes > 0 && duration.inSeconds % 60 == 0
      ? '${duration.inMinutes}m'
      : '${duration.inSeconds}s';

  /// Forgets what's kept here of [chatIds], deleted (S101; agents.md,
  /// Delete), whose rows went with their chats': a coordinator's units and
  /// their files, each one's lines, and the timers and marks of them.
  Future<void> forgetChats(Iterable<int> chatIds) {
    final ids = chatIds.toSet();
    return _locked(() async {
      final units = [
        for (final unit in _units.values)
          if (ids.contains(unit.coordinatorChatId)) unit.id!,
      ];
      for (final id in units) {
        _units.remove(id);
        _asking.remove(id);
        _landedAs.remove(id);
        _landing.remove(id);
        _afterLand.remove(id);
      }
      _lines.removeWhere((_, line) => ids.contains(line.chatId));
      for (final chatId in ids) {
        _gathers.remove(chatId)?.cancel();
        _restingSince.remove(chatId);
        _handing.remove(chatId);
        _again.remove(chatId);
        final folder = Directory(files.folderOf(chatId));
        try {
          if (await folder.exists()) await folder.delete(recursive: true);
        } on FileSystemException catch (error) {
          _log('could not remove ${folder.path}: $error');
        }
      }
    });
  }

  /// Runs [write] under the units' lock, as their own writes do (S157):
  /// what the agents' asks to be woken write, so none comes between a
  /// land's check of its asks and its step.
  Future<T> locked<T>(Future<T> Function() write) => _locked(write);

  /// Team [teamId]'s unit [name] as it stands (S157).
  ///
  /// Throws [AgentException] `notFound` for a unit the team hasn't.
  TeamUnit unitNamed(int teamId, String name) => _unitIn(teamId, name);

  /// The commit [unit] landed as, as its landed step says; null for one
  /// that says none (S157).
  String? landedAs(TeamUnit unit) => _landedAs[unit.id];

  /// The words of [unit]'s last land, `not landed: its check failed with
  /// exit 3, …`, when it ended with nothing committed and no land of it was
  /// called since, as its row keeps them; else null (S157).
  String? landFailed(TeamUnit unit) =>
      _landing.contains(unit.id) ? null : _units[unit.id]?.landFailed;

  /// Whether chat [chatId]'s agent rests, as a member's next is handed
  /// once it does ([_rests]; S157).
  bool rests(int chatId) => _rests(chatId);

  /// Whether chat [chatId]'s wakes gather now, kept and not yet due: what
  /// comes for it meanwhile goes with them (S157).
  bool gathering(int chatId) {
    final lines = [
      for (final line in _lines.values)
        if (line.chatId == chatId) line,
    ];
    return lines.any((line) => line.wakes) &&
        _dueFor(chatId).length < lines.length;
  }

  Future<T> _locked<T>(Future<T> Function() write) => _writes.run(write);

  static AgentException _invalid(String message) =>
      AgentException(kind: AgentErrorKind.invalid, message: message);
}
