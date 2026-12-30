import 'dart:async';

import 'package:serverpod/serverpod.dart'
    show ColumnOrderingOperations, Session, Transaction;

import '../agents/agent_service.dart' show WithSession;
import '../chats/chat_place.dart';
import '../generated/protocol.dart';
import '../raw_columns.dart';
import '../serial.dart';
import '../server_clock.dart';
import '../sleeps.dart';
import '../team/team_service.dart';
import 'rule_table.dart';

/// Writes [line], a wake owed to coordinator chat [chatId], with what
/// [write] writes, in one transaction, and keeps it to be told as the
/// units' wakes go: in the place of [over]'s, a wake written so before, as
/// [over]'s line says it, while that one is owed still. Returns its id, and
/// whether it went in that place (Units.wakeWith).
typedef WakeWith =
    Future<({int id, bool inPlace})> Function(
      int chatId,
      String line,
      Future<void> Function(Session session, Transaction transaction) write, {
      ({int id, String line})? over,
    });

/// A row's place and number in its doc, as its id names it,
/// `state.md#12`.
typedef RowId = ({String doc, int number});

/// The settled rules as rows (S372; checks.md, 1 · A settled rule stays
/// open until it's built, and 3 · A rule for every place is checked in
/// each), kept per project, as `ruddr rows` writes and lists them: the
/// navigator writes a doc's rows as its page settles, a brief names those
/// its unit builds in its `Builds:` line, which marks them building, its
/// land marks them landed and tells the navigator which to check at which
/// commit, and the navigator marks each built, a gap or changed on
/// purpose, with its evidence.
///
/// The coordinator who keeps a row hears of it once as it stands, a wake
/// of its own, never the owner: open with no unit a day after its
/// decision settled, or after it was written for one with none, and a
/// gap, which goes with those found since it was last told ([_look]).
final class RuleRows {
  RuleRows({
    required this.withSession,
    required this.team,
    required this.wake,
    required this.decisionIn,
    this.decisions,
    this.late = const Duration(days: 1),
    DateTime Function()? now,
    Timer Function(Duration duration, void Function() callback)? timer,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
       _timer = timer ?? serverTimer,
       _log = log ?? ((_) {});

  final WithSession withSession;

  /// Who calls, and their team.
  final TeamService team;

  /// The coordinator's wake ([WakeWith]).
  final WakeWith wake;

  /// A place's decision by its id, as `state-r3/p1`, as it stands now,
  /// its settle's time with it; null for none (DecisionService.decisionIn).
  final Decision? Function(int place, String id) decisionIn;

  /// How long a row stays open with no unit before its coordinator hears
  /// of it.
  final Duration late;

  /// Each decision's row as it changes, whose settle starts its rows'
  /// clocks (DecisionService.rowChanges).
  final Stream<Decision>? decisions;

  final DateTime Function() _now;
  final Timer Function(Duration duration, void Function() callback) _timer;
  final void Function(String message) _log;

  final _writes = Serial('rules');
  StreamSubscription<Decision>? _settles;
  Timer? _next;
  var _closed = false;

  /// Each coordinator chat's last wake of gaps found, by its id, and the
  /// rows it names: those found while it's owed still go with them (L535).
  /// It ends with the server: a wake owed across a restart goes as it is.
  final _gapsTold = <int, ({int wake, Set<int> rows})>{};

  /// A row's id, `<doc>#<number>`.
  static final _rowId = RegExp(r'^([^\s#,]+)#([1-9][0-9]*)$');

  /// A doc's name: no space, `#` or `/`, ending in `.md`.
  static final _docName = RegExp(r'^[^\s#/,]+\.md$');

  /// A decision's id at the start of a row's decision, as `state-r3/p1`.
  static final _decisionId = RegExp(r'^([a-z0-9-]+/[pc][1-9][0-9]*)(\s|$)');

  /// A brief's `Builds:` line, bold or not, as a list's item or not.
  static final _buildsLine = RegExp(
    r'^\s*(?:[-*+]\s+)?(?:\*\*Builds:\*\*|Builds:)(.*)$',
  );

  /// Looks at the rows, and again as decisions settle.
  Future<void> start() async {
    _settles = decisions?.listen((decision) {
      if (decision.settledAt != null) changed();
    });
    await _look();
  }

  Future<void> close() async {
    _closed = true;
    _next?.cancel();
    await _settles?.cancel();
    await _writes.idle;
  }

  /// Looks at the rows again, as one was written.
  void changed() {
    if (!_closed) unawaited(_look());
  }

  // `ruddr rows`.

  /// Writes doc [doc]'s rules from [table], as `ruddr rows add` does
  /// ([readRuleTable]): a row each, a row per place for a rule that names
  /// several, numbered on from the doc's last, in the caller's team's
  /// place, its coordinator keeping them, who hears of those it should
  /// at once ([_look]). Returns the CLI's line, as `state.md · 3 rows · #4
  /// to #6`.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `invalid` for a doc's name that isn't one, a table
  /// [readRuleTable] refuses, or a decision named that the place hasn't.
  Future<String> add(String token, String doc, String table) async {
    final caller = await team.callerOf(token);
    if (!_docName.hasMatch(doc)) {
      throw _invalid('name a doc as its file, as state.md');
    }
    final List<TableRule> rules;
    try {
      rules = readRuleTable(table);
    } on FormatException catch (error) {
      throw _invalid(error.message);
    }
    final keeper = caller.coordinatorChatId ?? caller.id!;
    final place = _placeOf(keeper);
    for (final rule in rules) {
      final decision = rule.decision;
      if (decision == null) continue;
      final id = _decisionId.firstMatch(decision)?[1];
      if (id == null) {
        throw _invalid(
          '${rule.where}: "$decision" names no decision\'s id, as '
          'state-r3/p1 A',
        );
      }
      if (decisionIn(place, id) == null) {
        throw _invalid('${rule.where}: no decision $id here');
      }
    }
    final at = _now().toUtc();
    final written = await _writes.run(
      () => withSession(
        (session) => session.db.transaction((transaction) async {
          final last = await RuleRow.db.findFirstRow(
            session,
            where: (t) => t.projectId.equals(place) & t.doc.equals(doc),
            orderBy: (t) => t.number.desc(),
            transaction: transaction,
          );
          var number = last?.number ?? 0;
          return RuleRow.db.insert(session, [
            for (final rule in rules)
              for (final named
                  in rule.places.isEmpty ? const <String?>[null] : rule.places)
                RuleRow(
                  projectId: place,
                  doc: doc,
                  number: ++number,
                  section: rule.section,
                  rule: rule.rule,
                  place: named,
                  decision: rule.decision,
                  status: rule.status,
                  coordinatorChatId: keeper,
                  evidence: rule.evidence,
                  addedAt: at,
                ),
          ], transaction: transaction);
        }),
      ),
    );
    await _look();
    final first = written.first.number;
    final last = written.last.number;
    return '$doc · ${written.length} row${written.length == 1 ? '' : 's'} · '
        '${first == last ? '#$first' : '#$first to #$last'}';
  }

  /// Forgets the rows of project [projectId], deleted (S837).
  Future<void> forgetProject(int projectId) => _writes.run(
    () => withSession(
      (session) => RuleRow.db.deleteWhere(
        session,
        where: (t) => t.projectId.equals(projectId),
      ),
    ),
  );

  /// Marks row [row] of the caller's team's place [status], built, a gap
  /// or changed on purpose, with its [evidence], as `ruddr rows mark`
  /// does. Its coordinator hears of a gap once, at once ([_look]).
  /// Returns the CLI's line, as `state.md#12 · built`.
  ///
  /// A row a unit builds is that unit's until its land or its drop
  /// ([building]), so a check of an earlier land, a gap found again among
  /// them, never takes it from the unit that builds it now.
  ///
  /// Throws [AgentException]: as [add] for the caller; `invalid` for a
  /// row's id that isn't one, a status other than those, no evidence, or a
  /// row a unit builds; `notFound` for a row the place hasn't.
  Future<String> mark(
    String token,
    String row,
    String status,
    String evidence,
  ) async {
    final caller = await team.callerOf(token);
    final id = _idOf(row);
    final marked = switch (status) {
      'built' => RuleRowStatus.built,
      'gap' => RuleRowStatus.gap,
      'changed' => RuleRowStatus.changed,
      _ => throw _invalid('mark a row built, gap or changed'),
    };
    final text = evidence.trim();
    if (text.isEmpty) {
      throw _invalid(
        "give its evidence: rows mark $row $status <<'MD'",
      );
    }
    final place = _placeOf(caller.coordinatorChatId ?? caller.id!);
    await _writes.run(
      () => withSession(
        (session) => session.db.transaction((transaction) async {
          final found =
              await _find(session, place, id, transaction: transaction) ??
              (throw _notFound('no row $row'));
          // A unit's until its land or its drop: a check comes of a land.
          if (found.status == RuleRowStatus.building) {
            throw _invalid(
              '$row is ${found.unit}\'s to build: mark it once ${found.unit} '
              'lands',
            );
          }
          await RuleRow.db.updateRow(
            session,
            _standing(found, marked).copyWith(evidence: text),
            transaction: transaction,
          );
        }),
      ),
    );
    await _look();
    return '$row · ${statusWord(marked)}';
  }

  /// The caller's team's place's rows, as `ruddr rows ls` lists them: with
  /// [doc], each of that doc's in its order, a line each ([lineOf]); else
  /// each doc's count by status, a line each, as `state.md · 30 rows: 20
  /// built, 3 gap, 7 open`.
  ///
  /// Throws [AgentException]: as [add] for the caller; `notFound` for a
  /// doc the place has no rows of.
  Future<String> list(String token, String? doc) async {
    final caller = await team.callerOf(token);
    final place = _placeOf(caller.coordinatorChatId ?? caller.id!);
    if (doc == null) return _counted(place);
    final rows = await withSession(
      (session) => RuleRow.db.find(
        session,
        where: (t) => t.projectId.equals(place) & t.doc.equals(doc),
        orderBy: (t) => t.number,
      ),
    );
    if (rows.isEmpty) throw _notFound('no rows of $doc');
    return [for (final row in rows) lineOf(row)].join('\n');
  }

  /// Each doc's rows in place [place], counted by status, a line each
  /// ([list]): the database counts them off their index, and none of their
  /// words is read (S859).
  Future<String> _counted(int place) async {
    final counted = await withSession((session) {
      final t = RuleRow.t;
      return session.db.unsafeQuery(
        'SELECT ${t.doc.quoted}, ${t.status.quoted}, COUNT(*) '
        'FROM "${t.tableName}" WHERE ${t.projectId.quoted} = $place '
        'GROUP BY ${t.doc.quoted}, ${t.status.quoted}',
      );
    });
    if (counted.isEmpty) return 'no rows';
    final byDoc = <String, Map<RuleRowStatus, int>>{};
    for (final [doc as String, status as String, count as int] in counted) {
      (byDoc[doc] ??= {})[RuleRowStatus.fromJson(status)] = count;
    }
    return [
      for (final name in byDoc.keys.toList()..sort())
        _countsOf(name, byDoc[name]!),
    ].join('\n');
  }

  /// Doc [name]'s line, its rows counted by status ([_counted]).
  static String _countsOf(String name, Map<RuleRowStatus, int> counts) {
    final all = counts.values.fold(0, (all, count) => all + count);
    final each = [
      for (final status in RuleRowStatus.values)
        if (counts[status] case final count?) '$count ${statusWord(status)}',
    ];
    return '$name · $all row${all == 1 ? '' : 's'}: ${each.join(', ')}';
  }

  /// [row] as `ruddr rows ls` lists it: its id, where it stands, its
  /// section and rule, its place, its decision, its unit and the commit it
  /// landed as, and its evidence, each that it has, as `state.md#12 ·
  /// landed · Strip: headline and count · desktop · state-r3/p1 A · S372
  /// as 1a2b3c4`.
  static String lineOf(RuleRow row) => [
    '${row.doc}#${row.number}',
    statusWord(row.status),
    row.section.isEmpty ? row.rule : '${row.section}: ${row.rule}',
    ?row.place,
    ?row.decision,
    if (row.unit case final unit?)
      row.commit == null ? unit : '$unit as ${row.commit}',
    if (row.evidence case final evidence?)
      evidence.replaceAll(RegExp(r'\s*\n\s*'), ' '),
  ].join(' · ');

  // The units'.

  /// The rows [brief] names in its `Builds:` lines, as `state.md#12`,
  /// each once, in their order.
  ///
  /// Throws [AgentException] `invalid` for a word of such a line that
  /// names no row.
  static List<RowId> buildsOf(String brief) {
    final named = <RowId>[];
    for (final line in brief.split('\n')) {
      final match = _buildsLine.firstMatch(line);
      if (match == null) continue;
      for (final word in match[1]!.split(RegExp(r'[\s,]+'))) {
        final id = word.endsWith('.') || word.endsWith(';')
            ? word.substring(0, word.length - 1)
            : word;
        if (id.isEmpty) continue;
        final row = _rowId.firstMatch(id);
        if (row == null) {
          throw _invalid(
            'Builds: names the rows the unit builds, as state.md#12: '
            '"$id" names none',
          );
        }
        final each = (doc: row[1]!, number: int.parse(row[2]!));
        if (!named.contains(each)) named.add(each);
      }
    }
    return named;
  }

  /// Refuses [ids] that team [teamId]'s place has no rows of.
  ///
  /// Throws [AgentException] `notFound` for the first.
  Future<void> mustHave(int teamId, List<RowId> ids) async {
    if (ids.isEmpty) return;
    final place = _placeOf(teamId);
    for (final id in ids) {
      await _rowIn(place, id);
    }
  }

  /// Marks [ids], rows of team [teamId]'s place, building by its unit
  /// [unit], in [transaction], the unit's add's: its coordinator keeps
  /// them from then.
  Future<void> building(
    Session session,
    Transaction transaction, {
    required int teamId,
    required String unit,
    required List<RowId> ids,
  }) async {
    final place = _placeOf(teamId);
    for (final id in ids) {
      final row = await _find(session, place, id, transaction: transaction);
      if (row == null) continue;
      await RuleRow.db.updateRow(
        session,
        _standing(
          row,
          RuleRowStatus.building,
        ).copyWith(unit: unit, coordinatorChatId: teamId, commit: null),
        transaction: transaction,
      );
    }
  }

  /// Marks the rows team [teamId]'s unit [unit] builds landed, as
  /// [commit], in [transaction], its land's; returns them.
  Future<List<RuleRow>> landed(
    Session session,
    Transaction transaction, {
    required int teamId,
    required String unit,
    required String? commit,
  }) async {
    final rows = await _buildingBy(session, transaction, teamId, unit);
    return [
      for (final row in rows)
        await RuleRow.db.updateRow(
          session,
          _standing(
            row,
            RuleRowStatus.landed,
          ).copyWith(commit: commit, evidence: null),
          transaction: transaction,
        ),
    ];
  }

  /// Opens again the rows team [teamId]'s unit [unit] builds, with no
  /// unit, in [transaction], its drop's.
  Future<void> dropped(
    Session session,
    Transaction transaction, {
    required int teamId,
    required String unit,
  }) async {
    for (final row in await _buildingBy(session, transaction, teamId, unit)) {
      await RuleRow.db.updateRow(
        session,
        _standing(row, RuleRowStatus.open).copyWith(unit: null),
        transaction: transaction,
      );
    }
  }

  /// The rows of team [teamId]'s place that its unit [unit] builds now.
  Future<List<RuleRow>> _buildingBy(
    Session session,
    Transaction transaction,
    int teamId,
    String unit,
  ) => RuleRow.db.find(
    session,
    where: (t) =>
        t.projectId.equals(_placeOf(teamId)) &
        t.coordinatorChatId.equals(teamId) &
        t.unit.equals(unit) &
        t.status.equals(RuleRowStatus.building),
    orderBy: (t) => t.id,
    transaction: transaction,
  );

  // The coordinator's.

  /// Tells each coordinator, once, of its rows open with no unit a day
  /// after they settled, and of its gaps, a wake each for all it has now
  /// (checks.md, 1), its rows marked told in its transaction; then times
  /// the next look, for the soonest open row still to come due. A row's
  /// clock starts at its decision's settle, one not settled yet starting
  /// none, or, for a row with no decision or one deleted since, at its
  /// writing. Gaps are marked one by one, as an audit finds them: those of
  /// a wake not told yet go again in the next, in its place, so a
  /// coordinator is told of all it wasn't yet in one ([gapsLine]; L535).
  Future<void> _look() => _writes.run(() async {
    _next?.cancel();
    _next = null;
    if (_closed) return;
    final rows = await withSession(
      (session) => RuleRow.db.find(
        session,
        where: (t) =>
            t.toldAt.equals(null) &
            t.status.inSet({RuleRowStatus.open, RuleRowStatus.gap}) &
            t.coordinatorChatId.notEquals(null),
        orderBy: (t) => t.id,
      ),
    );
    final now = _now().toUtc();
    final late = <int, List<RuleRow>>{};
    final gaps = <int, List<RuleRow>>{};
    DateTime? soonest;
    for (final row in rows) {
      final chatId = row.coordinatorChatId!;
      if (row.status == RuleRowStatus.gap) {
        gaps.putIfAbsent(chatId, () => []).add(row);
        continue;
      }
      final from = _clockOf(row);
      if (from == null) continue;
      final due = from.add(this.late);
      if (due.isAfter(now)) {
        if (soonest == null || due.isBefore(soonest)) soonest = due;
      } else {
        late.putIfAbsent(chatId, () => []).add(row);
      }
    }
    for (final MapEntry(key: chatId, value: open) in late.entries) {
      await _tell(
        chatId,
        'rows with no unit a day after they settled: ${_idsOf(open)} · '
        'a brief names the rows its unit builds in its Builds: line',
        open,
        at: now,
      );
    }
    for (final MapEntry(key: chatId, value: found) in gaps.entries) {
      final last = _gapsTold[chatId];
      final before = last == null
          ? const <RuleRow>[]
          : await withSession(
              (session) => RuleRow.db.find(
                session,
                where: (t) =>
                    t.id.inSet(last.rows) &
                    t.status.equals(RuleRowStatus.gap) &
                    t.coordinatorChatId.equals(chatId),
              ),
            );
      final all = {
        for (final row in [...before, ...found]) row.id!: row,
      };
      final told = await _tell(
        chatId,
        gapsLine(found),
        found,
        at: now,
        over: last == null
            ? null
            : (id: last.wake, line: gapsLine([...all.values])),
      );
      if (told != null) {
        _gapsTold[chatId] = (
          wake: told.id,
          rows: {
            if (told.inPlace) ...all.keys else for (final row in found) row.id!,
          },
        );
      }
    }
    // Rows closed while it read them time no look: close cancelled the
    // timer before this one, and waits for this look alone.
    if (soonest != null && !_closed) {
      _next = _timer(soonest.difference(now), changed);
    }
  });

  /// Wakes coordinator chat [chatId] with [line], in the place of
  /// [over]'s while that one is owed still ([WakeWith]), its [rows] told
  /// [at] in its transaction. Returns what [wake] does; null, logged, when
  /// it couldn't be written, its rows left to the next look.
  Future<({int id, bool inPlace})?> _tell(
    int chatId,
    String line,
    List<RuleRow> rows, {
    required DateTime at,
    ({int id, String line})? over,
  }) async {
    try {
      final told = await wake(chatId, line, (session, transaction) async {
        for (final row in rows) {
          await RuleRow.db.updateRow(
            session,
            row.copyWith(toldAt: at),
            columns: (t) => [t.toldAt],
            transaction: transaction,
          );
        }
      }, over: over);
      _log('chat $chatId hears of its rows ${_idsOf(rows)}');
      return told;
    } on Object catch (error) {
      _log('could not tell chat $chatId of its rows: $error');
      return null;
    }
  }

  /// What tells a coordinator of [gaps], rows found gaps (L535): one alone
  /// by its line ([lineOf]), its rule and its evidence in it; several by a
  /// line a doc, their numbers in ranges, and the call that lists them, as
  /// `startup.md: 24 gaps, #1 to #3, #12 to #32 · ruddr rows ls startup.md`:
  /// an audit's evidence is often the same for each, and its own mail says
  /// it.
  static String gapsLine(List<RuleRow> gaps) {
    if (gaps case [final gap]) {
      return 'rows found gaps: ${_idsOf(gaps)}\n${lineOf(gap)}';
    }
    final byDoc = <String, List<int>>{};
    for (final gap in gaps) {
      byDoc.putIfAbsent(gap.doc, () => []).add(gap.number);
    }
    return [
      'rows found gaps: ${gaps.length}',
      for (final doc in byDoc.keys.toList()..sort())
        '$doc: ${byDoc[doc]!.length} gap${byDoc[doc]!.length == 1 ? '' : 's'}, '
            '${_rangesOf(byDoc[doc]!)} · ruddr rows ls $doc',
    ].join('\n');
  }

  /// [numbers], a doc's rows', in their order, those that follow one
  /// another as one range: `#1 to #3, #7`.
  static String _rangesOf(List<int> numbers) {
    final ranges = <(int, int)>[];
    for (final number in [...numbers]..sort()) {
      if (ranges.lastOrNull case (
        final first,
        final last,
      ) when number == last + 1) {
        ranges.last = (first, number);
      } else {
        ranges.add((number, number));
      }
    }
    return [
      for (final (first, last) in ranges)
        first == last ? '#$first' : '#$first to #$last',
    ].join(', ');
  }

  /// When [row]'s clock started: its decision's settle, else, for a row
  /// with no decision or one gone, its writing; null for a decision not
  /// settled yet.
  DateTime? _clockOf(RuleRow row) {
    final id = switch (row.decision) {
      final decision? => _decisionId.firstMatch(decision)?[1],
      null => null,
    };
    final decision = id == null ? null : decisionIn(row.projectId, id);
    if (decision == null) return row.addedAt;
    return decision.settledAt;
  }

  static String _idsOf(List<RuleRow> rows) =>
      [for (final row in rows) '${row.doc}#${row.number}'].join(', ');

  /// [row] standing [status] from now: its coordinator hears of it again
  /// as it stands so; as it was, for the status it has.
  RuleRow _standing(RuleRow row, RuleRowStatus status) =>
      row.status == status ? row : row.copyWith(status: status, toldAt: null);

  /// The place of team [teamId]'s rows: its coordinator's chat's.
  int _placeOf(int teamId) => team.agents.chat(teamId)?.place ?? -teamId;

  static RowId _idOf(String row) {
    final match = _rowId.firstMatch(row);
    if (match == null) throw _invalid('name a row as state.md#12');
    return (doc: match[1]!, number: int.parse(match[2]!));
  }

  Future<RuleRow> _rowIn(int place, RowId id) async {
    final found = await withSession<RuleRow?>(
      (session) => _find(session, place, id),
    );
    return found ?? (throw _notFound('no row ${id.doc}#${id.number}'));
  }

  static Future<RuleRow?> _find(
    Session session,
    int place,
    RowId id, {
    Transaction? transaction,
  }) => RuleRow.db.findFirstRow(
    session,
    where: (t) =>
        t.projectId.equals(place) &
        t.doc.equals(id.doc) &
        t.number.equals(id.number),
    transaction: transaction,
  );

  static AgentException _invalid(String message) =>
      AgentException(kind: AgentErrorKind.invalid, message: message);

  static AgentException _notFound(String message) =>
      AgentException(kind: AgentErrorKind.notFound, message: message);
}
