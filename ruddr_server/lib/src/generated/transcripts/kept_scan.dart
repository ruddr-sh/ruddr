/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'dart:async' as _ida;
import 'package:ruddr_server/src/generated/protocol.dart' as _i9eg9cwp;
import 'package:serverpod/serverpod.dart' as _is;
import '../transcripts/scanned_call.dart' as _i17a5imi;
import '../transcripts/scanned_command.dart' as _idt81obj;
import '../transcripts/scanned_runs.dart' as _iez8r6ol;
import '../transcripts/scanned_script.dart' as _ifvs5ddp;
import '../transcripts/scanned_skill.dart' as _igrhm170;
import '../transcripts/scanned_wake.dart' as _i1x50y1h;

/// A transcript's scan as it was last kept (S354; startup.md, *It keeps
/// each transcript's scan too*): where it stopped, the mark of the bytes
/// before, and what it found there, so a start reads the transcript on
/// from there, never from its first byte. Ids, commands as the chat shows
/// them, times and places alone: never a message, a reply or a tool's
/// output.
abstract class KeptScan
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  KeptScan._({
    this.id,
    required this.chatId,
    required this.path,
    required this.reading,
    required this.readTo,
    required this.mark,
    required this.commands,
    this.stopping,
    this.wakes,
    this.skills,
    this.told,
    this.place,
    this.pending,
    this.open,
    this.calls,
    this.polls,
    this.cells,
    this.ended,
    this.scriptEnds,
    this.ran,
    required this.at,
  });

  factory KeptScan({
    int? id,
    required int chatId,
    required String path,
    required String reading,
    required int readTo,
    required int mark,
    required List<_idt81obj.ScannedCommand> commands,
    List<String>? stopping,
    List<_i1x50y1h.ScannedWake>? wakes,
    List<_igrhm170.ScannedSkill>? skills,
    List<_igrhm170.ScannedSkill>? told,
    int? place,
    Map<String, _ifvs5ddp.ScannedScript>? pending,
    Map<String, int>? open,
    Map<String, _i17a5imi.ScannedCall>? calls,
    Map<String, int>? polls,
    Map<String, _ifvs5ddp.ScannedScript>? cells,
    Map<String, int>? ended,
    Map<String, String>? scriptEnds,
    _iez8r6ol.ScannedRuns? ran,
    required DateTime at,
  }) = _KeptScanImpl;

  factory KeptScan.fromJson(Map<String, dynamic> jsonSerialization) {
    return KeptScan(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      path: jsonSerialization['path'] as String,
      reading: jsonSerialization['reading'] as String,
      readTo: jsonSerialization['readTo'] as int,
      mark: jsonSerialization['mark'] as int,
      commands: _i9eg9cwp.Protocol()
          .deserialize<List<_idt81obj.ScannedCommand>>(
            jsonSerialization['commands'],
          ),
      stopping: jsonSerialization['stopping'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<String>>(
              jsonSerialization['stopping'],
            ),
      wakes: jsonSerialization['wakes'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_i1x50y1h.ScannedWake>>(
              jsonSerialization['wakes'],
            ),
      skills: jsonSerialization['skills'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_igrhm170.ScannedSkill>>(
              jsonSerialization['skills'],
            ),
      told: jsonSerialization['told'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_igrhm170.ScannedSkill>>(
              jsonSerialization['told'],
            ),
      place: jsonSerialization['place'] as int?,
      pending: jsonSerialization['pending'] == null
          ? null
          : _i9eg9cwp.Protocol()
                .deserialize<Map<String, _ifvs5ddp.ScannedScript>>(
                  jsonSerialization['pending'],
                ),
      open: jsonSerialization['open'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<Map<String, int>>(
              jsonSerialization['open'],
            ),
      calls: jsonSerialization['calls'] == null
          ? null
          : _i9eg9cwp.Protocol()
                .deserialize<Map<String, _i17a5imi.ScannedCall>>(
                  jsonSerialization['calls'],
                ),
      polls: jsonSerialization['polls'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<Map<String, int>>(
              jsonSerialization['polls'],
            ),
      cells: jsonSerialization['cells'] == null
          ? null
          : _i9eg9cwp.Protocol()
                .deserialize<Map<String, _ifvs5ddp.ScannedScript>>(
                  jsonSerialization['cells'],
                ),
      ended: jsonSerialization['ended'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<Map<String, int>>(
              jsonSerialization['ended'],
            ),
      scriptEnds: jsonSerialization['scriptEnds'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<Map<String, String>>(
              jsonSerialization['scriptEnds'],
            ),
      ran: jsonSerialization['ran'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_iez8r6ol.ScannedRuns>(
              jsonSerialization['ran'],
            ),
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
    );
  }

  static final t = KeptScanTable();

  static const db = KeptScanRepository._();

  @override
  int? id;

  /// The chat whose transcript it is.
  int chatId;

  /// The transcript's path.
  String path;

  /// What read it, and the version of that reading (TranscriptScan
  /// .reading): one kept by another is read again whole.
  String reading;

  /// Where it stopped: the start of the line it reads next.
  int readTo;

  /// The mark of the bytes before [readTo] (FileTail.markOf): a
  /// transcript whose bytes there changed was written anew, and is read
  /// again whole.
  int mark;

  /// The commands its agent left running, and the calls that may leave
  /// one, oldest first: Claude's background tasks and its newest Bash
  /// calls; each command Codex's ledger holds, once, which its links below
  /// name by their place here (CommandLedger).
  List<_idt81obj.ScannedCommand> commands;

  /// Claude's TaskStop and CronDelete calls whose result hasn't come, by
  /// their ids.
  List<String>? stopping;

  /// The wakes Claude's agent set for itself that haven't come, oldest
  /// first (S452): its ScheduleWakeup's and its crons.
  List<_i1x50y1h.ScannedWake>? wakes;

  /// The skills Claude's session holds, each its folder, the hash of its
  /// body and the place of the newest line that put that copy in its
  /// context (S289, L348).
  List<_igrhm170.ScannedSkill>? skills;

  /// The skills the server's notes told Claude's session changed, each
  /// its name and the place of the newest line that told it.
  List<_igrhm170.ScannedSkill>? told;

  /// The place the next line its skills' reads take gets: what [skills]
  /// and [told] compare by, across restarts too.
  int? place;

  /// Codex's calls whose output hasn't come, by their ids, oldest first:
  /// each its output's script, and the cell it waits on, a wait's (S360).
  Map<String, _ifvs5ddp.ScannedScript>? pending;

  /// Codex's commands running, by the sessions their calls' outputs
  /// named, oldest first: each its place in [commands].
  Map<String, int>? open;

  /// Codex's calls that left something running, by their ids: the
  /// commands their outputs named, and their own scripts run on as cells.
  Map<String, _i17a5imi.ScannedCall>? calls;

  /// Codex's polls, by their ids: each the place in [commands] of the
  /// command it waits on.
  Map<String, int>? polls;

  /// Codex's cells running past their yield, by their ids, oldest first:
  /// the script each runs (S360).
  Map<String, _ifvs5ddp.ScannedScript>? cells;

  /// Codex's sessions whose record landed, oldest first: each with where
  /// that record's line starts (S360).
  Map<String, int>? ended;

  /// The call whose own script each Codex wait's output said ended, by
  /// that wait's call id, oldest first (S360).
  Map<String, String>? scriptEnds;

  /// What its agent ran beside its turns, from each start on, oldest first
  /// (S976; RunLedger): every subagent, and the newest commands left running.
  /// One kept with another place than this scan's is older than it (S990).
  /// Null for a scan kept before S976, and for an agent whose transcript's
  /// scan keeps none.
  _iez8r6ol.ScannedRuns? ran;

  /// When it was kept, in UTC.
  DateTime at;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [KeptScan]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  KeptScan copyWith({
    int? id,
    int? chatId,
    String? path,
    String? reading,
    int? readTo,
    int? mark,
    List<_idt81obj.ScannedCommand>? commands,
    List<String>? stopping = const _is.$UndefinedList<String>(),
    List<_i1x50y1h.ScannedWake>? wakes =
        const _is.$UndefinedList<_i1x50y1h.ScannedWake>(),
    List<_igrhm170.ScannedSkill>? skills =
        const _is.$UndefinedList<_igrhm170.ScannedSkill>(),
    List<_igrhm170.ScannedSkill>? told =
        const _is.$UndefinedList<_igrhm170.ScannedSkill>(),
    int? place,
    Map<String, _ifvs5ddp.ScannedScript>? pending =
        const _is.$UndefinedMap<String, _ifvs5ddp.ScannedScript>(),
    Map<String, int>? open = const _is.$UndefinedMap<String, int>(),
    Map<String, _i17a5imi.ScannedCall>? calls =
        const _is.$UndefinedMap<String, _i17a5imi.ScannedCall>(),
    Map<String, int>? polls = const _is.$UndefinedMap<String, int>(),
    Map<String, _ifvs5ddp.ScannedScript>? cells =
        const _is.$UndefinedMap<String, _ifvs5ddp.ScannedScript>(),
    Map<String, int>? ended = const _is.$UndefinedMap<String, int>(),
    Map<String, String>? scriptEnds = const _is.$UndefinedMap<String, String>(),
    _iez8r6ol.ScannedRuns? ran = const _UndefinedKeptScan$ran(),
    DateTime? at,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'KeptScan',
      if (id != null) 'id': id,
      'chatId': chatId,
      'path': path,
      'reading': reading,
      'readTo': readTo,
      'mark': mark,
      'commands': commands.toJson(valueToJson: (v) => v.toJson()),
      if (stopping != null) 'stopping': stopping?.toJson(),
      if (wakes != null) 'wakes': wakes?.toJson(valueToJson: (v) => v.toJson()),
      if (skills != null)
        'skills': skills?.toJson(valueToJson: (v) => v.toJson()),
      if (told != null) 'told': told?.toJson(valueToJson: (v) => v.toJson()),
      if (place != null) 'place': place,
      if (pending != null)
        'pending': pending?.toJson(valueToJson: (v) => v.toJson()),
      if (open != null) 'open': open?.toJson(),
      if (calls != null) 'calls': calls?.toJson(valueToJson: (v) => v.toJson()),
      if (polls != null) 'polls': polls?.toJson(),
      if (cells != null) 'cells': cells?.toJson(valueToJson: (v) => v.toJson()),
      if (ended != null) 'ended': ended?.toJson(),
      if (scriptEnds != null) 'scriptEnds': scriptEnds?.toJson(),
      if (ran != null) 'ran': ran?.toJson(),
      'at': at.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static KeptScanInclude include() {
    return KeptScanInclude._();
  }

  static KeptScanIncludeList includeList({
    _is.WhereExpressionBuilder<KeptScanTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<KeptScanTable>? orderBy,
    _is.OrderByListBuilder<KeptScanTable>? orderByList,
    KeptScanInclude? include,
  }) {
    return KeptScanIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(KeptScan.t),
      orderByList: orderByList?.call(KeptScan.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedKeptScan$ran extends _is.UndefinedSentinel
    implements _iez8r6ol.ScannedRuns {
  const _UndefinedKeptScan$ran();
}

class _KeptScanImpl extends KeptScan {
  _KeptScanImpl({
    int? id,
    required int chatId,
    required String path,
    required String reading,
    required int readTo,
    required int mark,
    required List<_idt81obj.ScannedCommand> commands,
    List<String>? stopping,
    List<_i1x50y1h.ScannedWake>? wakes,
    List<_igrhm170.ScannedSkill>? skills,
    List<_igrhm170.ScannedSkill>? told,
    int? place,
    Map<String, _ifvs5ddp.ScannedScript>? pending,
    Map<String, int>? open,
    Map<String, _i17a5imi.ScannedCall>? calls,
    Map<String, int>? polls,
    Map<String, _ifvs5ddp.ScannedScript>? cells,
    Map<String, int>? ended,
    Map<String, String>? scriptEnds,
    _iez8r6ol.ScannedRuns? ran,
    required DateTime at,
  }) : super._(
         id: id,
         chatId: chatId,
         path: path,
         reading: reading,
         readTo: readTo,
         mark: mark,
         commands: commands,
         stopping: stopping,
         wakes: wakes,
         skills: skills,
         told: told,
         place: place,
         pending: pending,
         open: open,
         calls: calls,
         polls: polls,
         cells: cells,
         ended: ended,
         scriptEnds: scriptEnds,
         ran: ran,
         at: at,
       );

  /// Returns a shallow copy of this [KeptScan]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  KeptScan copyWith({
    Object? id = _Undefined,
    int? chatId,
    String? path,
    String? reading,
    int? readTo,
    int? mark,
    List<_idt81obj.ScannedCommand>? commands,
    List<String>? stopping = const _is.$UndefinedList<String>(),
    List<_i1x50y1h.ScannedWake>? wakes =
        const _is.$UndefinedList<_i1x50y1h.ScannedWake>(),
    List<_igrhm170.ScannedSkill>? skills =
        const _is.$UndefinedList<_igrhm170.ScannedSkill>(),
    List<_igrhm170.ScannedSkill>? told =
        const _is.$UndefinedList<_igrhm170.ScannedSkill>(),
    Object? place = _Undefined,
    Map<String, _ifvs5ddp.ScannedScript>? pending =
        const _is.$UndefinedMap<String, _ifvs5ddp.ScannedScript>(),
    Map<String, int>? open = const _is.$UndefinedMap<String, int>(),
    Map<String, _i17a5imi.ScannedCall>? calls =
        const _is.$UndefinedMap<String, _i17a5imi.ScannedCall>(),
    Map<String, int>? polls = const _is.$UndefinedMap<String, int>(),
    Map<String, _ifvs5ddp.ScannedScript>? cells =
        const _is.$UndefinedMap<String, _ifvs5ddp.ScannedScript>(),
    Map<String, int>? ended = const _is.$UndefinedMap<String, int>(),
    Map<String, String>? scriptEnds = const _is.$UndefinedMap<String, String>(),
    _iez8r6ol.ScannedRuns? ran = const _UndefinedKeptScan$ran(),
    DateTime? at,
  }) {
    return KeptScan(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      path: path ?? this.path,
      reading: reading ?? this.reading,
      readTo: readTo ?? this.readTo,
      mark: mark ?? this.mark,
      commands: commands ?? this.commands.map((e0) => e0.copyWith()).toList(),
      stopping: stopping is _is.UndefinedSentinel
          ? this.stopping?.map((e0) => e0).toList()
          : stopping,
      wakes: wakes is _is.UndefinedSentinel
          ? this.wakes?.map((e0) => e0.copyWith()).toList()
          : wakes,
      skills: skills is _is.UndefinedSentinel
          ? this.skills?.map((e0) => e0.copyWith()).toList()
          : skills,
      told: told is _is.UndefinedSentinel
          ? this.told?.map((e0) => e0.copyWith()).toList()
          : told,
      place: place is int? ? place : this.place,
      pending: pending is _is.UndefinedSentinel
          ? this.pending?.map(
              (
                key0,
                value0,
              ) => MapEntry(
                key0,
                value0.copyWith(),
              ),
            )
          : pending,
      open: open is _is.UndefinedSentinel
          ? this.open?.map(
              (
                key0,
                value0,
              ) => MapEntry(
                key0,
                value0,
              ),
            )
          : open,
      calls: calls is _is.UndefinedSentinel
          ? this.calls?.map(
              (
                key0,
                value0,
              ) => MapEntry(
                key0,
                value0.copyWith(),
              ),
            )
          : calls,
      polls: polls is _is.UndefinedSentinel
          ? this.polls?.map(
              (
                key0,
                value0,
              ) => MapEntry(
                key0,
                value0,
              ),
            )
          : polls,
      cells: cells is _is.UndefinedSentinel
          ? this.cells?.map(
              (
                key0,
                value0,
              ) => MapEntry(
                key0,
                value0.copyWith(),
              ),
            )
          : cells,
      ended: ended is _is.UndefinedSentinel
          ? this.ended?.map(
              (
                key0,
                value0,
              ) => MapEntry(
                key0,
                value0,
              ),
            )
          : ended,
      scriptEnds: scriptEnds is _is.UndefinedSentinel
          ? this.scriptEnds?.map(
              (
                key0,
                value0,
              ) => MapEntry(
                key0,
                value0,
              ),
            )
          : scriptEnds,
      ran: ran is _is.UndefinedSentinel ? this.ran?.copyWith() : ran,
      at: at ?? this.at,
    );
  }
}

class KeptScanUpdateTable extends _is.UpdateTable<KeptScanTable> {
  KeptScanUpdateTable(super.table);

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<String, String> path(String value) => _is.ColumnValue(
    table.path,
    value,
  );

  _is.ColumnValue<String, String> reading(String value) => _is.ColumnValue(
    table.reading,
    value,
  );

  _is.ColumnValue<int, int> readTo(int value) => _is.ColumnValue(
    table.readTo,
    value,
  );

  _is.ColumnValue<int, int> mark(int value) => _is.ColumnValue(
    table.mark,
    value,
  );

  _is.ColumnValue<
    List<_idt81obj.ScannedCommand>,
    List<_idt81obj.ScannedCommand>
  >
  commands(List<_idt81obj.ScannedCommand> value) => _is.ColumnValue(
    table.commands,
    value,
  );

  _is.ColumnValue<List<String>, List<String>> stopping(List<String>? value) =>
      _is.ColumnValue(
        table.stopping,
        value,
      );

  _is.ColumnValue<List<_i1x50y1h.ScannedWake>, List<_i1x50y1h.ScannedWake>>
  wakes(List<_i1x50y1h.ScannedWake>? value) => _is.ColumnValue(
    table.wakes,
    value,
  );

  _is.ColumnValue<List<_igrhm170.ScannedSkill>, List<_igrhm170.ScannedSkill>>
  skills(List<_igrhm170.ScannedSkill>? value) => _is.ColumnValue(
    table.skills,
    value,
  );

  _is.ColumnValue<List<_igrhm170.ScannedSkill>, List<_igrhm170.ScannedSkill>>
  told(List<_igrhm170.ScannedSkill>? value) => _is.ColumnValue(
    table.told,
    value,
  );

  _is.ColumnValue<int, int> place(int? value) => _is.ColumnValue(
    table.place,
    value,
  );

  _is.ColumnValue<
    Map<String, _ifvs5ddp.ScannedScript>,
    Map<String, _ifvs5ddp.ScannedScript>
  >
  pending(Map<String, _ifvs5ddp.ScannedScript>? value) => _is.ColumnValue(
    table.pending,
    value,
  );

  _is.ColumnValue<Map<String, int>, Map<String, int>> open(
    Map<String, int>? value,
  ) => _is.ColumnValue(
    table.open,
    value,
  );

  _is.ColumnValue<
    Map<String, _i17a5imi.ScannedCall>,
    Map<String, _i17a5imi.ScannedCall>
  >
  calls(Map<String, _i17a5imi.ScannedCall>? value) => _is.ColumnValue(
    table.calls,
    value,
  );

  _is.ColumnValue<Map<String, int>, Map<String, int>> polls(
    Map<String, int>? value,
  ) => _is.ColumnValue(
    table.polls,
    value,
  );

  _is.ColumnValue<
    Map<String, _ifvs5ddp.ScannedScript>,
    Map<String, _ifvs5ddp.ScannedScript>
  >
  cells(Map<String, _ifvs5ddp.ScannedScript>? value) => _is.ColumnValue(
    table.cells,
    value,
  );

  _is.ColumnValue<Map<String, int>, Map<String, int>> ended(
    Map<String, int>? value,
  ) => _is.ColumnValue(
    table.ended,
    value,
  );

  _is.ColumnValue<Map<String, String>, Map<String, String>> scriptEnds(
    Map<String, String>? value,
  ) => _is.ColumnValue(
    table.scriptEnds,
    value,
  );

  _is.ColumnValue<_iez8r6ol.ScannedRuns, _iez8r6ol.ScannedRuns> ran(
    _iez8r6ol.ScannedRuns? value,
  ) => _is.ColumnValue(
    table.ran,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );
}

class KeptScanTable extends _is.Table<int?> {
  KeptScanTable({super.tableRelation}) : super(tableName: 'transcript_scan') {
    updateTable = KeptScanUpdateTable(this);
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    path = _is.ColumnString(
      'path',
      this,
    );
    reading = _is.ColumnString(
      'reading',
      this,
    );
    readTo = _is.ColumnInt(
      'readTo',
      this,
    );
    mark = _is.ColumnInt(
      'mark',
      this,
    );
    commands = _is.ColumnSerializable<List<_idt81obj.ScannedCommand>>(
      'commands',
      this,
    );
    stopping = _is.ColumnSerializable<List<String>>(
      'stopping',
      this,
    );
    wakes = _is.ColumnSerializable<List<_i1x50y1h.ScannedWake>>(
      'wakes',
      this,
    );
    skills = _is.ColumnSerializable<List<_igrhm170.ScannedSkill>>(
      'skills',
      this,
    );
    told = _is.ColumnSerializable<List<_igrhm170.ScannedSkill>>(
      'told',
      this,
    );
    place = _is.ColumnInt(
      'place',
      this,
    );
    pending = _is.ColumnSerializable<Map<String, _ifvs5ddp.ScannedScript>>(
      'pending',
      this,
    );
    open = _is.ColumnSerializable<Map<String, int>>(
      'open',
      this,
    );
    calls = _is.ColumnSerializable<Map<String, _i17a5imi.ScannedCall>>(
      'calls',
      this,
    );
    polls = _is.ColumnSerializable<Map<String, int>>(
      'polls',
      this,
    );
    cells = _is.ColumnSerializable<Map<String, _ifvs5ddp.ScannedScript>>(
      'cells',
      this,
    );
    ended = _is.ColumnSerializable<Map<String, int>>(
      'ended',
      this,
    );
    scriptEnds = _is.ColumnSerializable<Map<String, String>>(
      'scriptEnds',
      this,
    );
    ran = _is.ColumnSerializable<_iez8r6ol.ScannedRuns>(
      'ran',
      this,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
  }

  late final KeptScanUpdateTable updateTable;

  /// The chat whose transcript it is.
  late final _is.ColumnInt chatId;

  /// The transcript's path.
  late final _is.ColumnString path;

  /// What read it, and the version of that reading (TranscriptScan
  /// .reading): one kept by another is read again whole.
  late final _is.ColumnString reading;

  /// Where it stopped: the start of the line it reads next.
  late final _is.ColumnInt readTo;

  /// The mark of the bytes before [readTo] (FileTail.markOf): a
  /// transcript whose bytes there changed was written anew, and is read
  /// again whole.
  late final _is.ColumnInt mark;

  /// The commands its agent left running, and the calls that may leave
  /// one, oldest first: Claude's background tasks and its newest Bash
  /// calls; each command Codex's ledger holds, once, which its links below
  /// name by their place here (CommandLedger).
  late final _is.ColumnSerializable<List<_idt81obj.ScannedCommand>> commands;

  /// Claude's TaskStop and CronDelete calls whose result hasn't come, by
  /// their ids.
  late final _is.ColumnSerializable<List<String>> stopping;

  /// The wakes Claude's agent set for itself that haven't come, oldest
  /// first (S452): its ScheduleWakeup's and its crons.
  late final _is.ColumnSerializable<List<_i1x50y1h.ScannedWake>> wakes;

  /// The skills Claude's session holds, each its folder, the hash of its
  /// body and the place of the newest line that put that copy in its
  /// context (S289, L348).
  late final _is.ColumnSerializable<List<_igrhm170.ScannedSkill>> skills;

  /// The skills the server's notes told Claude's session changed, each
  /// its name and the place of the newest line that told it.
  late final _is.ColumnSerializable<List<_igrhm170.ScannedSkill>> told;

  /// The place the next line its skills' reads take gets: what [skills]
  /// and [told] compare by, across restarts too.
  late final _is.ColumnInt place;

  /// Codex's calls whose output hasn't come, by their ids, oldest first:
  /// each its output's script, and the cell it waits on, a wait's (S360).
  late final _is.ColumnSerializable<Map<String, _ifvs5ddp.ScannedScript>>
  pending;

  /// Codex's commands running, by the sessions their calls' outputs
  /// named, oldest first: each its place in [commands].
  late final _is.ColumnSerializable<Map<String, int>> open;

  /// Codex's calls that left something running, by their ids: the
  /// commands their outputs named, and their own scripts run on as cells.
  late final _is.ColumnSerializable<Map<String, _i17a5imi.ScannedCall>> calls;

  /// Codex's polls, by their ids: each the place in [commands] of the
  /// command it waits on.
  late final _is.ColumnSerializable<Map<String, int>> polls;

  /// Codex's cells running past their yield, by their ids, oldest first:
  /// the script each runs (S360).
  late final _is.ColumnSerializable<Map<String, _ifvs5ddp.ScannedScript>> cells;

  /// Codex's sessions whose record landed, oldest first: each with where
  /// that record's line starts (S360).
  late final _is.ColumnSerializable<Map<String, int>> ended;

  /// The call whose own script each Codex wait's output said ended, by
  /// that wait's call id, oldest first (S360).
  late final _is.ColumnSerializable<Map<String, String>> scriptEnds;

  /// What its agent ran beside its turns, from each start on, oldest first
  /// (S976; RunLedger): every subagent, and the newest commands left running.
  /// One kept with another place than this scan's is older than it (S990).
  /// Null for a scan kept before S976, and for an agent whose transcript's
  /// scan keeps none.
  late final _is.ColumnSerializable<_iez8r6ol.ScannedRuns> ran;

  /// When it was kept, in UTC.
  late final _is.ColumnDateTime at;

  @override
  List<_is.Column> get columns => [
    id,
    chatId,
    path,
    reading,
    readTo,
    mark,
    commands,
    stopping,
    wakes,
    skills,
    told,
    place,
    pending,
    open,
    calls,
    polls,
    cells,
    ended,
    scriptEnds,
    ran,
    at,
  ];
}

class KeptScanInclude extends _is.IncludeObject {
  KeptScanInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => KeptScan.t;
}

class KeptScanIncludeList extends _is.IncludeList {
  KeptScanIncludeList._({
    _is.WhereExpressionBuilder<KeptScanTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(KeptScan.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => KeptScan.t;
}

class KeptScanRepository {
  const KeptScanRepository._();

  /// Returns a list of [KeptScan]s matching the given query parameters.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order of the items use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// The maximum number of items can be set by [limit]. If no limit is set,
  /// all items matching the query will be returned.
  ///
  /// [offset] defines how many items to skip, after which [limit] (or all)
  /// items are read from the database.
  ///
  /// ```dart
  /// var persons = await Persons.db.find(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.firstName,
  ///   limit: 100,
  /// );
  /// ```
  Future<List<KeptScan>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<KeptScanTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<KeptScanTable>? orderBy,
    _is.OrderByListBuilder<KeptScanTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<KeptScan>(
      where: where?.call(KeptScan.t),
      orderBy: orderBy?.call(KeptScan.t),
      orderByList: orderByList?.call(KeptScan.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [KeptScan]s matching the given query parameters every time the
  /// source tables are modified.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order of the items use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// The maximum number of items can be set by [limit]. If no limit is set,
  /// all items matching the query will be returned.
  ///
  /// [offset] defines how many items to skip, after which [limit] (or all)
  /// items are read from the database.
  ///
  /// Use [throttle] to specify the minimum interval between queries. It can
  /// also be set to `null`, in which case the stream will only be throttled
  /// when its subscription is paused.
  ///
  /// Source tables are collected from the queried table, [where], [orderBy],
  /// [orderByList], and the [include] graph. [alsoTriggerOnTables] is added
  /// to that set. Pass [Table] instances such as `KeptScan.t`.
  ///
  /// Raw [Expression] SQL is not inspected. Tables referenced only in raw
  /// SQL must be passed via [alsoTriggerOnTables].
  ///
  /// The stream always reads committed state and never joins an ambient
  /// [Transaction]. Emissions for a write fire after that write commits.
  ///
  /// Currently only supported on SQLite. Calling this method on PostgreSQL
  /// throws an [UnsupportedError].
  ///
  /// ```dart
  /// var subscription = Persons.db.watch(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.firstName,
  ///   limit: 100,
  /// ).listen((persons) {
  ///   // Handle the latest matching rows.
  /// });
  /// ```
  _ida.Stream<List<KeptScan>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<KeptScanTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<KeptScanTable>? orderBy,
    _is.OrderByListBuilder<KeptScanTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<KeptScan>(
      where: where?.call(KeptScan.t),
      orderBy: orderBy?.call(KeptScan.t),
      orderByList: orderByList?.call(KeptScan.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [KeptScan] matching the given query parameters.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// [offset] defines how many items to skip, after which the next one will be picked.
  ///
  /// ```dart
  /// var youngestPerson = await Persons.db.findFirstRow(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.age,
  /// );
  /// ```
  Future<KeptScan?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<KeptScanTable>? where,
    int? offset,
    _is.OrderByBuilder<KeptScanTable>? orderBy,
    _is.OrderByListBuilder<KeptScanTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<KeptScan>(
      where: where?.call(KeptScan.t),
      orderBy: orderBy?.call(KeptScan.t),
      orderByList: orderByList?.call(KeptScan.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [KeptScan] by its [id] or null if no such row exists.
  Future<KeptScan?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<KeptScan>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [KeptScan]s in the list and returns the inserted rows.
  ///
  /// The returned [KeptScan]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// insert, none of the rows will be inserted.
  ///
  /// If [ignoreConflicts] is set to `true`, rows that conflict with existing
  /// rows are silently skipped, and only the successfully inserted rows are
  /// returned.
  ///
  /// If [noReturn] is set to `true`, the inserted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<KeptScan>> insert(
    _is.DatabaseSession session,
    List<KeptScan> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<KeptScan>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [KeptScan] and returns the inserted row.
  ///
  /// The returned [KeptScan] will have its `id` field set.
  Future<KeptScan> insertRow(
    _is.DatabaseSession session,
    KeptScan row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<KeptScan>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [KeptScan]s in the list and returns the resulting rows.
  ///
  /// If a row conflicts on the given [conflictColumns], the existing row is
  /// updated with the new values. Otherwise, a new row is inserted.
  ///
  /// If [updateColumns] is provided, only those columns will be updated on
  /// conflict. If null, all non-conflict, non-id columns are updated.
  ///
  /// If [updateWhere] is provided, the update only applies to rows matching the
  /// given expression. Conflicting rows that don't match are skipped and not
  /// returned, so the resulting list may be shorter than [rows].
  ///
  /// The returned [KeptScan]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<KeptScan>> upsert(
    _is.DatabaseSession session,
    List<KeptScan> rows, {
    required _is.ColumnSelections<KeptScanTable> conflictColumns,
    _is.ColumnSelections<KeptScanTable>? updateColumns,
    _is.WhereExpressionBuilder<KeptScanTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<KeptScan>(
      rows,
      conflictColumns: conflictColumns(KeptScan.t),
      updateColumns: updateColumns?.call(KeptScan.t),
      updateWhere: updateWhere?.call(KeptScan.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [KeptScan] and returns the resulting row.
  ///
  /// If the row conflicts on the given [conflictColumns], the existing row is
  /// updated. Otherwise, a new row is inserted.
  ///
  /// If [updateColumns] is provided, only those columns will be updated on
  /// conflict. If null, all non-conflict, non-id columns are updated.
  ///
  /// If [updateWhere] is provided, the update only applies when the existing
  /// row matches the expression. Returns `null` if no row was affected — for
  /// example when [updateWhere] does not match the conflicting row.
  ///
  /// The returned [KeptScan] will have its `id` field set.
  Future<KeptScan?> upsertRow(
    _is.DatabaseSession session,
    KeptScan row, {
    required _is.ColumnSelections<KeptScanTable> conflictColumns,
    _is.ColumnSelections<KeptScanTable>? updateColumns,
    _is.WhereExpressionBuilder<KeptScanTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<KeptScan>(
      row,
      conflictColumns: conflictColumns(KeptScan.t),
      updateColumns: updateColumns?.call(KeptScan.t),
      updateWhere: updateWhere?.call(KeptScan.t),
      transaction: transaction,
    );
  }

  /// Updates all [KeptScan]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<KeptScan>> update(
    _is.DatabaseSession session,
    List<KeptScan> rows, {
    _is.ColumnSelections<KeptScanTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<KeptScan>(
      rows,
      columns: columns?.call(KeptScan.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [KeptScan]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<KeptScan> updateRow(
    _is.DatabaseSession session,
    KeptScan row, {
    _is.ColumnSelections<KeptScanTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<KeptScan>(
      row,
      columns: columns?.call(KeptScan.t),
      transaction: transaction,
    );
  }

  /// Updates a single [KeptScan] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<KeptScan?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<KeptScanUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<KeptScan>(
      id,
      columnValues: columnValues(KeptScan.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [KeptScan]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<KeptScan>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<KeptScanUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<KeptScanTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<KeptScanTable>? orderBy,
    _is.OrderByListBuilder<KeptScanTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<KeptScan>(
      columnValues: columnValues(KeptScan.t.updateTable),
      where: where(KeptScan.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(KeptScan.t),
      orderByList: orderByList?.call(KeptScan.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [KeptScan]s in the list and returns the deleted rows.
  ///
  /// To specify the order of the returned rows use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// This is an atomic operation, meaning that if one of the rows fail to
  /// be deleted, none of the rows will be deleted.
  ///
  /// If [noReturn] is set to `true`, the deleted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<KeptScan>> delete(
    _is.DatabaseSession session,
    List<KeptScan> rows, {
    _is.OrderByBuilder<KeptScanTable>? orderBy,
    _is.OrderByListBuilder<KeptScanTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<KeptScan>(
      rows,
      orderBy: orderBy?.call(KeptScan.t),
      orderByList: orderByList?.call(KeptScan.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [KeptScan].
  Future<KeptScan> deleteRow(
    _is.DatabaseSession session,
    KeptScan row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<KeptScan>(
      row,
      transaction: transaction,
    );
  }

  /// Deletes all rows matching the [where] expression.
  ///
  /// To specify the order of the returned rows use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// If [noReturn] is set to `true`, the deleted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<KeptScan>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<KeptScanTable> where,
    _is.OrderByBuilder<KeptScanTable>? orderBy,
    _is.OrderByListBuilder<KeptScanTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<KeptScan>(
      where: where(KeptScan.t),
      orderBy: orderBy?.call(KeptScan.t),
      orderByList: orderByList?.call(KeptScan.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<KeptScanTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<KeptScan>(
      where: where?.call(KeptScan.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [KeptScan] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<KeptScanTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<KeptScan>(
      where: where(KeptScan.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
