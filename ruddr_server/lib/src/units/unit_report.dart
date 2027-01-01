import 'package:ruddr_client/counts.dart' show withThousands;
import 'package:ruddr_client/review_moves.dart' show reviewMoveIn;

import '../generated/protocol.dart';
import '../team/team_service.dart' show TeamService;
import '../transcripts/chat_tokens.dart' show RequestTokens;
import 'finding_kinds.dart';

// `ruddr team report` (S357; SPEC §20; design page 46, items, rule 4):
// each unit's rounds, its findings by kind and each round's tokens by
// member, from what the server reads already: the units, their steps and
// findings, and each member's requests (ChatTokensReader).

/// A stretch a member held a unit (S357): it builds it from its start, or
/// a round's findings, to its done; it reviews it from a done to its
/// findings or its pass; a hold, a drop or a land ends either, and a
/// release gives back what its hold ended. [to] is null for one it holds
/// still; [fixing]
/// for one its findings, or its park's release, opened, which goes first
/// where a member holds two at once, as `ruddr unit next` hands it.
typedef _Hold = ({
  TeamUnit unit,
  int round,
  String member,
  bool reviews,
  bool fixing,
  DateTime from,
  DateTime? to,
});

/// The lines `ruddr team report` prints for [shown], its team's units
/// added since its start, the newest last: a line each, with its status
/// as [statusOf] words it, its rounds and its findings by kind; then a
/// line for each of its rounds, with its findings by kind and its tokens
/// by member, its builder first. A member's request goes to the unit it
/// held as it was made, among [held], every unit of the team whose holds
/// may take one, by their [steps], each unit's in order, a request outside
/// all of them to none. [requests] are each member's, by its name; [now]
/// ends the holds not ended yet.
List<String> reportLines({
  required List<TeamUnit> shown,
  required List<TeamUnit> held,
  required Map<int, List<UnitStep>> steps,
  required Map<String, List<RequestTokens>> requests,
  required DateTime now,
  required String Function(TeamUnit unit) statusOf,
}) {
  final holds = <String, List<_Hold>>{};
  for (final unit in held) {
    for (final hold in _holdsOf(unit, steps[unit.id] ?? const [])) {
      (holds[hold.member] ??= []).add(hold);
    }
  }
  // Each unit's tokens, by its round, then by member, with whether that
  // member reviewed it.
  final tokens = <int, Map<int, Map<String, ({bool reviews, int count})>>>{};
  for (final MapEntry(key: member, value: made) in requests.entries) {
    final its = holds[member];
    if (its == null) continue;
    for (final request in made) {
      final hold = _holdAt(its, request.at, now);
      if (hold == null) continue;
      final byMember = (tokens[hold.unit.id!] ??= {})[hold.round] ??= {};
      final before = byMember[member]?.count ?? 0;
      byMember[member] = (
        reviews: hold.reviews,
        count: before + request.tokens,
      );
    }
  }
  return [
    for (final unit in shown)
      ..._linesOf(
        unit,
        statusOf(unit),
        _findingsOf(steps[unit.id] ?? const []),
        tokens[unit.id] ?? const {},
      ),
  ];
}

/// [unit]'s holds, as its [steps], in order, tell them. A hold takes it
/// from whoever holds it then, to its release, which gives it back as it
/// was held; a drop or a land ends what's held of it then. A review is its
/// reviewer's of the time: one its review moved to takes it from the move
/// on (S395); the one it moved from held none of it, as a review moves only
/// before its reviewer takes it.
List<_Hold> _holdsOf(TeamUnit unit, List<UnitStep> steps) {
  final holds = <_Hold>[];
  ({DateTime from, int round, bool fixing})? building;
  ({DateTime from, int round})? reviewing;
  // What a hold took, which its release gives back.
  ({({int round, bool fixing})? building, int? reviewing})? taken;
  var parked = false;
  // Its reviewer as its steps go: the one its first review move moved it
  // from, till then.
  var reviewer =
      steps.map((step) => reviewMoveIn(step.text)).nonNulls.firstOrNull?.from ??
      unit.reviewer;
  void build(UnitStep step, {required bool fixing}) =>
      building = (from: step.at, round: step.round + 1, fixing: fixing);
  // Its build ends at [at], its member's.
  void built(DateTime at, String? member) {
    if ((building, member) case (final open?, final member?)) {
      holds.add((
        unit: unit,
        round: open.round,
        member: member,
        reviews: false,
        fixing: open.fixing,
        from: open.from,
        to: at,
      ));
    }
    building = null;
  }

  // Its review ends at [at], [by]'s: its reviewer's of the time when its
  // coordinator or Ruddr gave its step.
  void reviewed(DateTime at, String by) {
    final ended = switch (by) {
      TeamService.coordinator || 'ruddr' => reviewer,
      final member => member,
    };
    if ((reviewing, ended) case (final open?, final reviewer?)) {
      holds.add((
        unit: unit,
        round: open.round,
        member: reviewer,
        reviews: true,
        fixing: false,
        from: open.from,
        to: at,
      ));
    }
    reviewing = null;
  }

  for (final step in steps) {
    switch (step.kind) {
      case UnitStepKind.started:
        build(step, fixing: false);
      case UnitStepKind.findings:
        reviewed(step.at, step.by);
        build(step, fixing: true);
      case UnitStepKind.parked:
        // Its findings wait on its coordinator, or the owner: none builds.
        building = null;
        parked = true;
      case UnitStepKind.released when parked && taken == null:
        // Another round, or a pass with its flags, which ends it at once.
        build(step, fixing: true);
        parked = false;
      case UnitStepKind.held:
        taken = (
          building: switch (building) {
            final open? => (round: open.round, fixing: open.fixing),
            null => null,
          },
          reviewing: reviewing?.round,
        );
        built(step.at, unit.member);
        reviewed(step.at, TeamService.coordinator);
      // A hold's release, a parked unit's too, which stays parked.
      case UnitStepKind.released:
        if (taken?.building case final open?) {
          building = (from: step.at, round: open.round, fixing: open.fixing);
        }
        if (taken?.reviewing case final round?) {
          reviewing = (from: step.at, round: round);
        }
        taken = null;
      case UnitStepKind.done:
        built(step.at, step.by);
        reviewing = (from: step.at, round: step.round);
      // Passed to go in with others as it was worked on (S1031), its build
      // ends there, and what a hold took from it is over.
      case UnitStepKind.passed:
        reviewed(step.at, step.by);
        built(step.at, unit.member);
        taken = null;
      case UnitStepKind.landed || UnitStepKind.dropped:
        built(step.at, unit.member);
        reviewed(step.at, TeamService.coordinator);
      // Its review moved, waiting, which its old reviewer never took: it
      // goes on its new one's from the move.
      case UnitStepKind.moved:
        if (reviewMoveIn(step.text) case (from: _, :final to)) {
          if (reviewing case final open?) {
            reviewing = (from: step.at, round: open.round);
          }
          reviewer = to;
        }
      default:
        break;
    }
  }
  if (building case final open?) {
    holds.add((
      unit: unit,
      round: open.round,
      member: unit.member,
      reviews: false,
      fixing: open.fixing,
      from: open.from,
      to: null,
    ));
  }
  if ((reviewing, reviewer) case (final open?, final reviewer?)) {
    holds.add((
      unit: unit,
      round: open.round,
      member: reviewer,
      reviews: true,
      fixing: false,
      from: open.from,
      to: null,
    ));
  }
  return holds;
}

/// The hold of [holds], one member's, that a request at [at] goes to: of
/// those it falls in, a fixing one first, then the one held longest, then
/// the unit added first; null for none.
_Hold? _holdAt(List<_Hold> holds, DateTime at, DateTime now) {
  _Hold? chosen;
  for (final hold in holds) {
    final to = hold.to ?? now;
    if (at.isBefore(hold.from) || !at.isBefore(to)) continue;
    if (chosen == null || _before(hold, chosen)) chosen = hold;
  }
  return chosen;
}

bool _before(_Hold a, _Hold b) {
  if (a.fixing != b.fixing) return a.fixing;
  final from = a.from.compareTo(b.from);
  if (from != 0) return from < 0;
  return a.unit.id! < b.unit.id!;
}

/// The findings [steps] give each round, by kind: a round's findings and
/// its pass's note, its nits and flags (S310); words with no kind, as
/// findings before S310 had, count as none.
Map<int, Map<FindingKind, int>> _findingsOf(List<UnitStep> steps) {
  final byRound = <int, Map<FindingKind, int>>{};
  for (final step in steps) {
    if (step.kind != UnitStepKind.findings &&
        step.kind != UnitStepKind.passed) {
      continue;
    }
    for (final finding in findingsIn(step.text ?? '')) {
      final kinds = byRound[step.round] ??= {};
      kinds[finding.kind] = (kinds[finding.kind] ?? 0) + 1;
    }
  }
  return byRound;
}

/// [unit]'s lines: its own, then each round's.
List<String> _linesOf(
  TeamUnit unit,
  String status,
  Map<int, Map<FindingKind, int>> findings,
  Map<int, Map<String, ({bool reviews, int count})>> tokens,
) {
  final total = {
    for (final kind in FindingKind.values)
      kind: findings.values.fold(0, (sum, kinds) => sum + (kinds[kind] ?? 0)),
  };
  final rounds = [
    unit.round,
    ...findings.keys,
    ...tokens.keys,
  ].fold(0, (most, round) => round > most ? round : most);
  return [
    [
      unit.name,
      status,
      unit.round == 1 ? '1 round' : '${unit.round} rounds',
      for (final kind in FindingKind.values) '${kind.name} ${total[kind]}',
    ].join(' · '),
    for (var round = 1; round <= rounds; round++)
      _roundLine(round, findings[round] ?? const {}, tokens[round] ?? const {}),
  ];
}

/// Round [round]'s line: its findings by kind, those it has, then its
/// tokens by member, its builders first, each set by name.
String _roundLine(
  int round,
  Map<FindingKind, int> findings,
  Map<String, ({bool reviews, int count})> tokens,
) {
  final members = tokens.entries.toList()
    ..sort(
      (a, b) => a.value.reviews != b.value.reviews
          ? (a.value.reviews ? 1 : -1)
          : a.key.compareTo(b.key),
    );
  final parts = [
    for (final kind in FindingKind.values)
      if (findings[kind] case final count? when count > 0)
        '${kind.name} $count',
    for (final MapEntry(key: member, :value) in members)
      '$member ${withThousands(value.count)}',
  ];
  return '  r$round · ${parts.isEmpty ? 'none' : parts.join(' · ')}';
}

/// The start of the units `ruddr team report` gives, as its `--since`
/// names it, by [now]'s clock: a date, `2026-11-28`, or this year's,
/// `11-28`, the last one's when it's to come, from its first minute; a
/// date and time, `2026-11-28T09:00`, as `ruddr wake at` reads one
/// ([dateTimeOf]); the last day's without one. Null for one it can't
/// read, or one to come.
DateTime? reportSince(
  String? since,
  DateTime now, {
  required DateTime? Function(String text, DateTime now) dateTimeOf,
}) {
  if (since == null) return now.subtract(const Duration(days: 1));
  final text = since.trim();
  DateTime? dayOf(int year, int month, int day) {
    final made = now.isUtc
        ? DateTime.utc(year, month, day)
        : DateTime(year, month, day);
    return made.year == year && made.month == month && made.day == day
        ? made
        : null;
  }

  final DateTime? at;
  if (_date.firstMatch(text) case final match?) {
    at = dayOf(
      int.parse(match[1]!),
      int.parse(match[2]!),
      int.parse(match[3]!),
    );
  } else if (_monthDay.firstMatch(text) case final match?) {
    final (month, day) = (int.parse(match[1]!), int.parse(match[2]!));
    final thisYear = dayOf(now.year, month, day);
    at = thisYear != null && thisYear.isAfter(now)
        ? dayOf(now.year - 1, month, day)
        : thisYear;
  } else {
    at = dateTimeOf(text, now);
  }
  if (at == null || at.isAfter(now)) return null;
  return at;
}

/// A date, `2026-11-28`.
final _date = RegExp(r'^([0-9]{4})-([0-9]{2})-([0-9]{2})$');

/// A month's day, `11-28`.
final _monthDay = RegExp(r'^([0-9]{2})-([0-9]{2})$');
