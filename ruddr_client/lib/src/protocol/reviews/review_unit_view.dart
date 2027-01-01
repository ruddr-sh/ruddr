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
import '../units/unit_status.dart' as _ix36hgqv;

/// A unit of a team's review as the app draws it (S131; review.md, Round
/// 3): its row on the Units key, and its files' group.
abstract class ReviewUnitView
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewUnitView._({
    required this.key,
    required this.name,
    required this.title,
    required this.member,
    this.reviewer,
    required this.status,
    this.goesInWith,
    required this.round,
    required this.unitRound,
    required this.base,
    required this.head,
  });

  factory ReviewUnitView({
    required String key,
    required String name,
    required String title,
    required String member,
    String? reviewer,
    required _ix36hgqv.UnitStatus status,
    String? goesInWith,
    required int round,
    required int unitRound,
    required String base,
    required String head,
  }) = _ReviewUnitViewImpl;

  factory ReviewUnitView.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewUnitView(
      key: jsonSerialization['key'] as String,
      name: jsonSerialization['name'] as String,
      title: jsonSerialization['title'] as String,
      member: jsonSerialization['member'] as String,
      reviewer: jsonSerialization['reviewer'] as String?,
      status: _ix36hgqv.UnitStatus.fromJson(
        (jsonSerialization['status'] as String),
      ),
      goesInWith: jsonSerialization['goesInWith'] as String?,
      round: jsonSerialization['round'] as int,
      unitRound: jsonSerialization['unitRound'] as int,
      base: jsonSerialization['base'] as String,
      head: jsonSerialization['head'] as String,
    );
  }

  /// What its files' paths start with ([ReviewFile.path]): its name.
  String key;

  /// Its name, as `S131`, and its title.
  String name;

  String title;

  /// Its member, and its reviewer; null for a light unit, the
  /// coordinator's gate.
  String member;

  String? reviewer;

  /// Where it stands now.
  _ix36hgqv.UnitStatus status;

  /// What it goes in with, as `the seventh part` (S1031), while it's passed
  /// and waits to land with the others of a line of units; null for one that
  /// lands by itself, or from a server before S1031.
  String? goesInWith;

  /// The round whose patch the review reads, and the unit's own now,
  /// later while its next round is worked on.
  int round;

  int unitRound;

  /// Where its changes start, and its patch's commit.
  String base;

  String head;

  /// Returns a shallow copy of this [ReviewUnitView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewUnitView copyWith({
    String? key,
    String? name,
    String? title,
    String? member,
    String? reviewer,
    _ix36hgqv.UnitStatus? status,
    String? goesInWith,
    int? round,
    int? unitRound,
    String? base,
    String? head,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewUnitView',
      'key': key,
      'name': name,
      'title': title,
      'member': member,
      if (reviewer != null) 'reviewer': reviewer,
      'status': status.toJson(),
      if (goesInWith != null) 'goesInWith': goesInWith,
      'round': round,
      'unitRound': unitRound,
      'base': base,
      'head': head,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewUnitView',
      'key': key,
      'name': name,
      'title': title,
      'member': member,
      if (reviewer != null) 'reviewer': reviewer,
      'status': status.toJson(),
      if (goesInWith != null) 'goesInWith': goesInWith,
      'round': round,
      'unitRound': unitRound,
      'base': base,
      'head': head,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewUnitViewImpl extends ReviewUnitView {
  _ReviewUnitViewImpl({
    required String key,
    required String name,
    required String title,
    required String member,
    String? reviewer,
    required _ix36hgqv.UnitStatus status,
    String? goesInWith,
    required int round,
    required int unitRound,
    required String base,
    required String head,
  }) : super._(
         key: key,
         name: name,
         title: title,
         member: member,
         reviewer: reviewer,
         status: status,
         goesInWith: goesInWith,
         round: round,
         unitRound: unitRound,
         base: base,
         head: head,
       );

  /// Returns a shallow copy of this [ReviewUnitView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewUnitView copyWith({
    String? key,
    String? name,
    String? title,
    String? member,
    Object? reviewer = _Undefined,
    _ix36hgqv.UnitStatus? status,
    Object? goesInWith = _Undefined,
    int? round,
    int? unitRound,
    String? base,
    String? head,
  }) {
    return ReviewUnitView(
      key: key ?? this.key,
      name: name ?? this.name,
      title: title ?? this.title,
      member: member ?? this.member,
      reviewer: reviewer is String? ? reviewer : this.reviewer,
      status: status ?? this.status,
      goesInWith: goesInWith is String? ? goesInWith : this.goesInWith,
      round: round ?? this.round,
      unitRound: unitRound ?? this.unitRound,
      base: base ?? this.base,
      head: head ?? this.head,
    );
  }
}
