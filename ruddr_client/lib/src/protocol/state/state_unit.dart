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
import 'package:ruddr_client/src/protocol/protocol.dart' as _iiuo4gst;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import '../state/state_item_kind.dart' as _id0ql02t;
import '../units/unit_status.dart' as _ix36hgqv;
import '../units/unit_step.dart' as _ij6871gh;

/// A unit of the team as its coordinator's state draws it (S102;
/// state.md, Today and Next): a bar on the lane of whoever took each of its
/// steps, from one step to the next, and a block in its member's Next while
/// it waits there; a rest on either shows its title and kind, where it
/// stands and its place in the order.
abstract class StateUnit
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  StateUnit._({
    required this.name,
    required this.title,
    required this.kind,
    required this.member,
    this.reviewer,
    required this.status,
    this.afterLand,
    this.heldUntil,
    this.goesInWith,
    this.reports,
    required this.place,
    this.item,
    this.turn,
    required this.steps,
  });

  factory StateUnit({
    required String name,
    required String title,
    required _id0ql02t.StateItemKind kind,
    required String member,
    String? reviewer,
    required _ix36hgqv.UnitStatus status,
    String? afterLand,
    String? heldUntil,
    String? goesInWith,
    bool? reports,
    required int place,
    String? item,
    int? turn,
    required List<_ij6871gh.UnitStep> steps,
  }) = _StateUnitImpl;

  factory StateUnit.fromJson(Map<String, dynamic> jsonSerialization) {
    return StateUnit(
      name: jsonSerialization['name'] as String,
      title: jsonSerialization['title'] as String,
      kind: _id0ql02t.StateItemKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      member: jsonSerialization['member'] as String,
      reviewer: jsonSerialization['reviewer'] as String?,
      status: _ix36hgqv.UnitStatus.fromJson(
        (jsonSerialization['status'] as String),
      ),
      afterLand: jsonSerialization['afterLand'] as String?,
      heldUntil: jsonSerialization['heldUntil'] as String?,
      goesInWith: jsonSerialization['goesInWith'] as String?,
      reports: jsonSerialization['reports'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['reports']),
      place: jsonSerialization['place'] as int,
      item: jsonSerialization['item'] as String?,
      turn: jsonSerialization['turn'] as int?,
      steps: _iiuo4gst.Protocol().deserialize<List<_ij6871gh.UnitStep>>(
        jsonSerialization['steps'],
      ),
    );
  }

  /// Its name, as `S79`.
  String name;

  String title;

  /// A feature or a fix.
  _id0ql02t.StateItemKind kind;

  /// The member who builds it, by its name in the team.
  String member;

  /// The member who reviews it; null for a light unit, which the
  /// coordinator's gate takes.
  String? reviewer;

  _ix36hgqv.UnitStatus status;

  /// The unit whose land it waits for (S407; state.md, Today and Next:
  /// "after another lands"), as `unit add --after-land` named it, while
  /// that one hasn't landed and it hasn't landed or been dropped itself;
  /// null for none, or from a server before S407.
  String? afterLand;

  /// The unit whose land ends its hold, as `unit hold --until-land` named
  /// it (S428), while it's held; null for a plain hold, a unit not held,
  /// or from a server before S407.
  String? heldUntil;

  /// What it goes in with, as `the seventh part` (S1031), while it's passed
  /// and waits to land with the others of a line of units; null for one that
  /// lands by itself, or from a server before S1031.
  String? goesInWith;

  /// Whether its result is a report and no patch (S794), as it last handed
  /// it in: it has nothing to review as code, and landed, it was reported;
  /// null from a server before S794.
  bool? reports;

  /// Its place in its member's order: the lower first.
  int place;

  /// The coordinator's state item it's under; null for none.
  String? item;

  /// Its turn among its team's units, in the order they were added, from 0
  /// (S924): the same for as long as it's kept, whichever of the others a
  /// state is sent with, so its colour in Today never moves. Null from a
  /// server before S924.
  int? turn;

  /// Its steps, the oldest first, each with its time and who took it,
  /// without the text a question, an answer, a done or findings keep.
  List<_ij6871gh.UnitStep> steps;

  /// Returns a shallow copy of this [StateUnit]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  StateUnit copyWith({
    String? name,
    String? title,
    _id0ql02t.StateItemKind? kind,
    String? member,
    String? reviewer,
    _ix36hgqv.UnitStatus? status,
    String? afterLand,
    String? heldUntil,
    String? goesInWith,
    bool? reports,
    int? place,
    String? item,
    int? turn,
    List<_ij6871gh.UnitStep>? steps,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'StateUnit',
      'name': name,
      'title': title,
      'kind': kind.toJson(),
      'member': member,
      if (reviewer != null) 'reviewer': reviewer,
      'status': status.toJson(),
      if (afterLand != null) 'afterLand': afterLand,
      if (heldUntil != null) 'heldUntil': heldUntil,
      if (goesInWith != null) 'goesInWith': goesInWith,
      if (reports != null) 'reports': reports,
      'place': place,
      if (item != null) 'item': item,
      if (turn != null) 'turn': turn,
      'steps': steps.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'StateUnit',
      'name': name,
      'title': title,
      'kind': kind.toJson(),
      'member': member,
      if (reviewer != null) 'reviewer': reviewer,
      'status': status.toJson(),
      if (afterLand != null) 'afterLand': afterLand,
      if (heldUntil != null) 'heldUntil': heldUntil,
      if (goesInWith != null) 'goesInWith': goesInWith,
      if (reports != null) 'reports': reports,
      'place': place,
      if (item != null) 'item': item,
      if (turn != null) 'turn': turn,
      'steps': steps.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _StateUnitImpl extends StateUnit {
  _StateUnitImpl({
    required String name,
    required String title,
    required _id0ql02t.StateItemKind kind,
    required String member,
    String? reviewer,
    required _ix36hgqv.UnitStatus status,
    String? afterLand,
    String? heldUntil,
    String? goesInWith,
    bool? reports,
    required int place,
    String? item,
    int? turn,
    required List<_ij6871gh.UnitStep> steps,
  }) : super._(
         name: name,
         title: title,
         kind: kind,
         member: member,
         reviewer: reviewer,
         status: status,
         afterLand: afterLand,
         heldUntil: heldUntil,
         goesInWith: goesInWith,
         reports: reports,
         place: place,
         item: item,
         turn: turn,
         steps: steps,
       );

  /// Returns a shallow copy of this [StateUnit]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  StateUnit copyWith({
    String? name,
    String? title,
    _id0ql02t.StateItemKind? kind,
    String? member,
    Object? reviewer = _Undefined,
    _ix36hgqv.UnitStatus? status,
    Object? afterLand = _Undefined,
    Object? heldUntil = _Undefined,
    Object? goesInWith = _Undefined,
    Object? reports = _Undefined,
    int? place,
    Object? item = _Undefined,
    Object? turn = _Undefined,
    List<_ij6871gh.UnitStep>? steps,
  }) {
    return StateUnit(
      name: name ?? this.name,
      title: title ?? this.title,
      kind: kind ?? this.kind,
      member: member ?? this.member,
      reviewer: reviewer is String? ? reviewer : this.reviewer,
      status: status ?? this.status,
      afterLand: afterLand is String? ? afterLand : this.afterLand,
      heldUntil: heldUntil is String? ? heldUntil : this.heldUntil,
      goesInWith: goesInWith is String? ? goesInWith : this.goesInWith,
      reports: reports is bool? ? reports : this.reports,
      place: place ?? this.place,
      item: item is String? ? item : this.item,
      turn: turn is int? ? turn : this.turn,
      steps: steps ?? this.steps.map((e0) => e0.copyWith()).toList(),
    );
  }
}
