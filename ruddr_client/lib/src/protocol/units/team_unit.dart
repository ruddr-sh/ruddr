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
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import '../state/state_item_kind.dart' as _id0ql02t;
import '../units/unit_status.dart' as _ix36hgqv;

/// A unit of a coordinator's team (S79; design page 10, The team through
/// Ruddr): who builds it and who reviews it, its place in its member's
/// queue, where it stands, its rounds and its patch. Its brief is a file in
/// the server's folder, units/<chat>/<name>.md, which the coordinator may
/// edit; its place and status are this row's alone.
abstract class TeamUnit
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  TeamUnit._({
    this.id,
    required this.coordinatorChatId,
    required this.name,
    required this.title,
    required this.member,
    this.reviewer,
    required this.lane,
    _id0ql02t.StateItemKind? kind,
    required this.status,
    this.heldFrom,
    this.heldUntil,
    this.goesInWith,
    required this.place,
    this.overUnit,
    this.afterLand,
    this.item,
    required this.round,
    this.patchSha,
    required this.addedAt,
    this.startedAt,
    this.doneAt,
    this.passedAt,
    this.landedAt,
    this.handedAt,
    required this.steppedAt,
    this.stalledAt,
  }) : kind = kind ?? _id0ql02t.StateItemKind.feature;

  factory TeamUnit({
    int? id,
    required int coordinatorChatId,
    required String name,
    required String title,
    required String member,
    String? reviewer,
    required String lane,
    _id0ql02t.StateItemKind? kind,
    required _ix36hgqv.UnitStatus status,
    _ix36hgqv.UnitStatus? heldFrom,
    String? heldUntil,
    String? goesInWith,
    required int place,
    String? overUnit,
    String? afterLand,
    String? item,
    required int round,
    String? patchSha,
    required DateTime addedAt,
    DateTime? startedAt,
    DateTime? doneAt,
    DateTime? passedAt,
    DateTime? landedAt,
    DateTime? handedAt,
    required DateTime steppedAt,
    DateTime? stalledAt,
  }) = _TeamUnitImpl;

  factory TeamUnit.fromJson(Map<String, dynamic> jsonSerialization) {
    return TeamUnit(
      id: jsonSerialization['id'] as int?,
      coordinatorChatId: jsonSerialization['coordinatorChatId'] as int,
      name: jsonSerialization['name'] as String,
      title: jsonSerialization['title'] as String,
      member: jsonSerialization['member'] as String,
      reviewer: jsonSerialization['reviewer'] as String?,
      lane: jsonSerialization['lane'] as String,
      kind: jsonSerialization['kind'] == null
          ? null
          : _id0ql02t.StateItemKind.fromJson(
              (jsonSerialization['kind'] as String),
            ),
      status: _ix36hgqv.UnitStatus.fromJson(
        (jsonSerialization['status'] as String),
      ),
      heldFrom: jsonSerialization['heldFrom'] == null
          ? null
          : _ix36hgqv.UnitStatus.fromJson(
              (jsonSerialization['heldFrom'] as String),
            ),
      heldUntil: jsonSerialization['heldUntil'] as String?,
      goesInWith: jsonSerialization['goesInWith'] as String?,
      place: jsonSerialization['place'] as int,
      overUnit: jsonSerialization['overUnit'] as String?,
      afterLand: jsonSerialization['afterLand'] as String?,
      item: jsonSerialization['item'] as String?,
      round: jsonSerialization['round'] as int,
      patchSha: jsonSerialization['patchSha'] as String?,
      addedAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['addedAt'],
      ),
      startedAt: jsonSerialization['startedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['startedAt']),
      doneAt: jsonSerialization['doneAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['doneAt']),
      passedAt: jsonSerialization['passedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['passedAt']),
      landedAt: jsonSerialization['landedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['landedAt']),
      handedAt: jsonSerialization['handedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['handedAt']),
      steppedAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['steppedAt'],
      ),
      stalledAt: jsonSerialization['stalledAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['stalledAt']),
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  /// The coordinator's chat, whose team it is.
  int coordinatorChatId;

  /// Its name, as its brief's first line gives it, as `S79`.
  String name;

  /// The rest of that line.
  String title;

  /// The member who builds it, by its name in the team.
  String member;

  /// The member who reviews it; null for a light unit, which the
  /// coordinator's gate takes.
  String? reviewer;

  /// Its lane in the team's settings: light, standard or shared.
  String lane;

  /// What it is (S102; state.md, Markers): a fix, added with `--fix`, or a
  /// feature without it, its marker's circle or diamond.
  _id0ql02t.StateItemKind kind;

  _ix36hgqv.UnitStatus status;

  /// What it was before it was held, which its release brings back.
  _ix36hgqv.UnitStatus? heldFrom;

  /// The unit whose land ends its hold, as `unit hold --until-land`
  /// names it (S428): that land hands it on as `unit release` does, and
  /// a release clears it. Null for a plain hold, which stays through any
  /// land, or for a unit not held.
  String? heldUntil;

  /// What it goes in with, as `the seventh part`, once `unit pass --in`
  /// passed it (S1031): read by mail and joined into a line of units, it
  /// waits to land there, with the others of that line, and no land of its
  /// own takes it. A hold keeps it; findings, a release, a land and a drop
  /// clear it. Null for one that lands by itself.
  String? goesInWith;

  /// Its place in its member's queue: the lower first.
  int place;

  /// The unit not landed yet it's built over, whose patch its review
  /// applies first.
  String? overUnit;

  /// The unit whose land it waits for before it starts.
  String? afterLand;

  /// The coordinator's state item that shows it.
  String? item;

  /// Its reviews so far: the round its last done began.
  int round;

  /// The sha256 of its last done's patch, as the server copied it; null
  /// for one that handed in a report alone (S794).
  String? patchSha;

  DateTime addedAt;

  DateTime? startedAt;

  DateTime? doneAt;

  DateTime? passedAt;

  DateTime? landedAt;

  /// When the one who holds it now was handed it: its member, its
  /// reviewer at a review, once its line was owed; null while it waits in
  /// a queue, or for the coordinator.
  DateTime? handedAt;

  /// Its last step's time, from which a stall counts.
  DateTime steppedAt;

  /// When its stall woke the coordinator, in its holder's hand or waiting
  /// for it (S360); cleared by its next step, or its hand.
  DateTime? stalledAt;

  /// Returns a shallow copy of this [TeamUnit]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  TeamUnit copyWith({
    int? id,
    int? coordinatorChatId,
    String? name,
    String? title,
    String? member,
    String? reviewer,
    String? lane,
    _id0ql02t.StateItemKind? kind,
    _ix36hgqv.UnitStatus? status,
    _ix36hgqv.UnitStatus? heldFrom,
    String? heldUntil,
    String? goesInWith,
    int? place,
    String? overUnit,
    String? afterLand,
    String? item,
    int? round,
    String? patchSha,
    DateTime? addedAt,
    DateTime? startedAt = const _isc.$UndefinedDateTime(),
    DateTime? doneAt = const _isc.$UndefinedDateTime(),
    DateTime? passedAt = const _isc.$UndefinedDateTime(),
    DateTime? landedAt = const _isc.$UndefinedDateTime(),
    DateTime? handedAt = const _isc.$UndefinedDateTime(),
    DateTime? steppedAt,
    DateTime? stalledAt = const _isc.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'TeamUnit',
      if (id != null) 'id': id,
      'coordinatorChatId': coordinatorChatId,
      'name': name,
      'title': title,
      'member': member,
      if (reviewer != null) 'reviewer': reviewer,
      'lane': lane,
      'kind': kind.toJson(),
      'status': status.toJson(),
      if (heldFrom != null) 'heldFrom': heldFrom?.toJson(),
      if (heldUntil != null) 'heldUntil': heldUntil,
      if (goesInWith != null) 'goesInWith': goesInWith,
      'place': place,
      if (overUnit != null) 'overUnit': overUnit,
      if (afterLand != null) 'afterLand': afterLand,
      if (item != null) 'item': item,
      'round': round,
      if (patchSha != null) 'patchSha': patchSha,
      'addedAt': addedAt.toJson(),
      if (startedAt != null) 'startedAt': startedAt?.toJson(),
      if (doneAt != null) 'doneAt': doneAt?.toJson(),
      if (passedAt != null) 'passedAt': passedAt?.toJson(),
      if (landedAt != null) 'landedAt': landedAt?.toJson(),
      if (handedAt != null) 'handedAt': handedAt?.toJson(),
      'steppedAt': steppedAt.toJson(),
      if (stalledAt != null) 'stalledAt': stalledAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'TeamUnit',
      if (id != null) 'id': id,
      'coordinatorChatId': coordinatorChatId,
      'name': name,
      'title': title,
      'member': member,
      if (reviewer != null) 'reviewer': reviewer,
      'lane': lane,
      'kind': kind.toJson(),
      'status': status.toJson(),
      if (heldFrom != null) 'heldFrom': heldFrom?.toJson(),
      if (heldUntil != null) 'heldUntil': heldUntil,
      if (goesInWith != null) 'goesInWith': goesInWith,
      'place': place,
      if (overUnit != null) 'overUnit': overUnit,
      if (afterLand != null) 'afterLand': afterLand,
      if (item != null) 'item': item,
      'round': round,
      if (patchSha != null) 'patchSha': patchSha,
      'addedAt': addedAt.toJson(),
      if (startedAt != null) 'startedAt': startedAt?.toJson(),
      if (doneAt != null) 'doneAt': doneAt?.toJson(),
      if (passedAt != null) 'passedAt': passedAt?.toJson(),
      if (landedAt != null) 'landedAt': landedAt?.toJson(),
      if (handedAt != null) 'handedAt': handedAt?.toJson(),
      'steppedAt': steppedAt.toJson(),
      if (stalledAt != null) 'stalledAt': stalledAt?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _TeamUnitImpl extends TeamUnit {
  _TeamUnitImpl({
    int? id,
    required int coordinatorChatId,
    required String name,
    required String title,
    required String member,
    String? reviewer,
    required String lane,
    _id0ql02t.StateItemKind? kind,
    required _ix36hgqv.UnitStatus status,
    _ix36hgqv.UnitStatus? heldFrom,
    String? heldUntil,
    String? goesInWith,
    required int place,
    String? overUnit,
    String? afterLand,
    String? item,
    required int round,
    String? patchSha,
    required DateTime addedAt,
    DateTime? startedAt,
    DateTime? doneAt,
    DateTime? passedAt,
    DateTime? landedAt,
    DateTime? handedAt,
    required DateTime steppedAt,
    DateTime? stalledAt,
  }) : super._(
         id: id,
         coordinatorChatId: coordinatorChatId,
         name: name,
         title: title,
         member: member,
         reviewer: reviewer,
         lane: lane,
         kind: kind,
         status: status,
         heldFrom: heldFrom,
         heldUntil: heldUntil,
         goesInWith: goesInWith,
         place: place,
         overUnit: overUnit,
         afterLand: afterLand,
         item: item,
         round: round,
         patchSha: patchSha,
         addedAt: addedAt,
         startedAt: startedAt,
         doneAt: doneAt,
         passedAt: passedAt,
         landedAt: landedAt,
         handedAt: handedAt,
         steppedAt: steppedAt,
         stalledAt: stalledAt,
       );

  /// Returns a shallow copy of this [TeamUnit]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  TeamUnit copyWith({
    Object? id = _Undefined,
    int? coordinatorChatId,
    String? name,
    String? title,
    String? member,
    Object? reviewer = _Undefined,
    String? lane,
    _id0ql02t.StateItemKind? kind,
    _ix36hgqv.UnitStatus? status,
    Object? heldFrom = _Undefined,
    Object? heldUntil = _Undefined,
    Object? goesInWith = _Undefined,
    int? place,
    Object? overUnit = _Undefined,
    Object? afterLand = _Undefined,
    Object? item = _Undefined,
    int? round,
    Object? patchSha = _Undefined,
    DateTime? addedAt,
    DateTime? startedAt = const _isc.$UndefinedDateTime(),
    DateTime? doneAt = const _isc.$UndefinedDateTime(),
    DateTime? passedAt = const _isc.$UndefinedDateTime(),
    DateTime? landedAt = const _isc.$UndefinedDateTime(),
    DateTime? handedAt = const _isc.$UndefinedDateTime(),
    DateTime? steppedAt,
    DateTime? stalledAt = const _isc.$UndefinedDateTime(),
  }) {
    return TeamUnit(
      id: id is int? ? id : this.id,
      coordinatorChatId: coordinatorChatId ?? this.coordinatorChatId,
      name: name ?? this.name,
      title: title ?? this.title,
      member: member ?? this.member,
      reviewer: reviewer is String? ? reviewer : this.reviewer,
      lane: lane ?? this.lane,
      kind: kind ?? this.kind,
      status: status ?? this.status,
      heldFrom: heldFrom is _ix36hgqv.UnitStatus? ? heldFrom : this.heldFrom,
      heldUntil: heldUntil is String? ? heldUntil : this.heldUntil,
      goesInWith: goesInWith is String? ? goesInWith : this.goesInWith,
      place: place ?? this.place,
      overUnit: overUnit is String? ? overUnit : this.overUnit,
      afterLand: afterLand is String? ? afterLand : this.afterLand,
      item: item is String? ? item : this.item,
      round: round ?? this.round,
      patchSha: patchSha is String? ? patchSha : this.patchSha,
      addedAt: addedAt ?? this.addedAt,
      startedAt: startedAt is _isc.UndefinedSentinel
          ? this.startedAt
          : startedAt,
      doneAt: doneAt is _isc.UndefinedSentinel ? this.doneAt : doneAt,
      passedAt: passedAt is _isc.UndefinedSentinel ? this.passedAt : passedAt,
      landedAt: landedAt is _isc.UndefinedSentinel ? this.landedAt : landedAt,
      handedAt: handedAt is _isc.UndefinedSentinel ? this.handedAt : handedAt,
      steppedAt: steppedAt ?? this.steppedAt,
      stalledAt: stalledAt is _isc.UndefinedSentinel
          ? this.stalledAt
          : stalledAt,
    );
  }
}
