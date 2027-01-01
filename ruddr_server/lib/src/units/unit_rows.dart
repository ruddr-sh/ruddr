import 'dart:collection';

import '../generated/protocol.dart';
import '../ids_by.dart';

/// A member of a team as its units name it: the chat that coordinates its
/// team, and its name there.
typedef UnitMember = ({int teamId, String name});

/// The teams' units ([Units]), by their rows' ids, and beside each other by
/// the ways they're looked for (S711): by their names, by their team and by
/// each member that builds or reviews them. A member's row moves several
/// times a line its agent writes, and what follows looks at that member's
/// units alone, however many ended.
///
/// Every write of a unit's row goes through here, so none of these can come
/// apart from the rows: there's nothing to rebuild.
class UnitRows extends MapBase<int, TeamUnit> {
  /// In the order they were added, their ids' own, [joined] or not.
  final _rows = <int, TeamUnit>{};

  /// Each name's units, by their team and that name, its case aside: one,
  /// or none.
  final _byName = IdsBy<UnitMember>();

  /// Each team's units neither landed nor dropped, by its coordinator's
  /// chat.
  final _byTeam = IdsBy<int>();

  /// The units neither landed nor dropped of each member that builds or
  /// reviews them.
  final _byMember = IdsBy<UnitMember>();

  final _moved = <UnitMember>{};

  /// Whether [unit] is over, landed or dropped: it moves no more.
  static bool isOver(TeamUnit unit) =>
      unit.status == UnitStatus.landed || unit.status == UnitStatus.dropped;

  /// Whether [unit]'s result is a report and no patch, as its last done
  /// handed it in (S794): nothing of it lands, so its pass ends it, its
  /// status landed, and it reads as reported.
  static bool isReport(TeamUnit unit) =>
      unit.reportSha != null && unit.patchSha == null;

  /// Team [teamId]'s unit named [name], its case aside; null for none.
  TeamUnit? named(int teamId, String name) =>
      _of(_byName, (teamId: teamId, name: name.toLowerCase())).firstOrNull;

  /// Team [teamId]'s units neither landed nor dropped, in the order they
  /// were added.
  List<TeamUnit> openIn(int teamId) => _of(_byTeam, teamId);

  /// The units neither landed nor dropped that [member] builds or reviews,
  /// in the order they were added.
  List<TeamUnit> of(UnitMember member) => _of(_byMember, member);

  /// Every member that builds or reviews a unit neither landed nor dropped.
  Iterable<UnitMember> get members => _byMember.keys;

  /// The members whose units moved since they were last taken
  /// ([takeMoved]): each that builds or reviews one written since, before
  /// its write or after it, those whose next waited for its land, and those
  /// [touch]ed.
  Set<UnitMember> takeMoved() {
    final moved = {..._moved};
    _moved.clear();
    return moved;
  }

  /// Counts [member] among those whose units moved ([takeMoved]).
  void touch(UnitMember member) => _moved.add(member);

  /// Counts each member of team [teamId] with a unit that starts after
  /// another's land among those whose units moved, of [name]'s land alone
  /// when given.
  void touchWaiting(int teamId, {String? name}) {
    final first = name?.toLowerCase();
    for (final unit in openIn(teamId)) {
      final after = unit.afterLand?.toLowerCase();
      if (after == null || (first != null && after != first)) continue;
      touch((teamId: teamId, name: unit.member));
    }
  }

  List<TeamUnit> _of<K>(IdsBy<K> ids, K key) => [
    for (final id in ids.of(key)) _rows[id]!,
  ];

  @override
  TeamUnit? operator [](Object? key) => _rows[key];

  @override
  void operator []=(int key, TeamUnit value) {
    final before = _rows[key];
    _rows[key] = value;
    _written(key, before, value);
  }

  /// Adds each of [units] that isn't here yet, those landed or dropped that a
  /// start reads after the rest (S1040), each in its place by its id.
  void joined(Iterable<TeamUnit> units) {
    final came = [
      for (final unit in units)
        if (!_rows.containsKey(unit.id)) unit,
    ];
    if (came.isEmpty) return;
    for (final unit in came) {
      this[unit.id!] = unit;
    }
    final all = _rows.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    _rows
      ..clear()
      ..addEntries(all);
  }

  @override
  TeamUnit? remove(Object? key) {
    final before = _rows.remove(key);
    if (before != null) _written(key! as int, before, null);
    return before;
  }

  @override
  void clear() {
    _rows.clear();
    _moved.addAll(members);
    _byName.clear();
    _byTeam.clear();
    _byMember.clear();
  }

  @override
  Iterable<int> get keys => _rows.keys;

  @override
  Iterable<TeamUnit> get values => _rows.values;

  @override
  bool containsKey(Object? key) => _rows.containsKey(key);

  @override
  int get length => _rows.length;

  /// Keeps unit [id] where it's looked for, [before] as it was, null for a
  /// new one, and [now] as it is, null for one removed.
  void _written(int id, TeamUnit? before, TeamUnit? now) {
    _byName.moved(id, {?_nameOf(before)}, {?_nameOf(now)});
    _byTeam.moved(id, {?_teamOf(before)}, {?_teamOf(now)});
    final (had, has) = (_membersOf(before), _membersOf(now));
    _byMember.moved(id, had, has);
    _moved
      ..addAll(had)
      ..addAll(has);
    if (now != null && _landed(now) && !_landed(before)) {
      touchWaiting(now.coordinatorChatId, name: now.name);
    }
  }

  static bool _landed(TeamUnit? unit) => unit?.status == UnitStatus.landed;

  static UnitMember? _nameOf(TeamUnit? unit) => unit == null
      ? null
      : (teamId: unit.coordinatorChatId, name: unit.name.toLowerCase());

  static int? _teamOf(TeamUnit? unit) =>
      unit == null || isOver(unit) ? null : unit.coordinatorChatId;

  static Set<UnitMember> _membersOf(TeamUnit? unit) =>
      unit == null || isOver(unit)
      ? const {}
      : {
          for (final name in [unit.member, ?unit.reviewer])
            (teamId: unit.coordinatorChatId, name: name),
        };
}
