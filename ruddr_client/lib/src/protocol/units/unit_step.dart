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
import '../units/unit_step_kind.dart' as _iu6em1oa;

/// One step of a unit (S79), with its time: what `ruddr unit show` lists,
/// and what the state's items draw. A question, an answer, a done's note
/// and findings keep their text on the unit.
abstract class UnitStep
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  UnitStep._({
    this.id,
    required this.unitId,
    required this.at,
    required this.kind,
    required this.by,
    required this.round,
    this.text,
    this.patchSha,
    this.base,
    this.over,
  });

  factory UnitStep({
    int? id,
    required int unitId,
    required DateTime at,
    required _iu6em1oa.UnitStepKind kind,
    required String by,
    required int round,
    String? text,
    String? patchSha,
    String? base,
    List<String>? over,
  }) = _UnitStepImpl;

  factory UnitStep.fromJson(Map<String, dynamic> jsonSerialization) {
    return UnitStep(
      id: jsonSerialization['id'] as int?,
      unitId: jsonSerialization['unitId'] as int,
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      kind: _iu6em1oa.UnitStepKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      by: jsonSerialization['by'] as String,
      round: jsonSerialization['round'] as int,
      text: jsonSerialization['text'] as String?,
      patchSha: jsonSerialization['patchSha'] as String?,
      base: jsonSerialization['base'] as String?,
      over: jsonSerialization['over'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['over'],
            ),
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  int unitId;

  DateTime at;

  _iu6em1oa.UnitStepKind kind;

  /// Who took it: a member's name, or `coordinator`; `ruddr` for the
  /// server's own.
  String by;

  /// The unit's round then.
  int round;

  String? text;

  String? patchSha;

  /// A done's: the commit its patch was checked on as it was handed in,
  /// its place's HEAD then, where a team's review reads its round once
  /// HEAD moved on (S131); null for another step, and a done from before.
  String? base;

  /// A done's: the units it was checked over, the one on the branch
  /// first, each as `<unit>:<round>`, its round then (S131), and since
  /// S513 `:<sha256>`, that of the patch it was checked over then; null
  /// for another step, and a done from before.
  List<String>? over;

  /// Returns a shallow copy of this [UnitStep]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  UnitStep copyWith({
    int? id,
    int? unitId,
    DateTime? at,
    _iu6em1oa.UnitStepKind? kind,
    String? by,
    int? round,
    String? text,
    String? patchSha,
    String? base,
    List<String>? over = const _isc.$UndefinedList<String>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'UnitStep',
      if (id != null) 'id': id,
      'unitId': unitId,
      'at': at.toJson(),
      'kind': kind.toJson(),
      'by': by,
      'round': round,
      if (text != null) 'text': text,
      if (patchSha != null) 'patchSha': patchSha,
      if (base != null) 'base': base,
      if (over != null) 'over': over?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'UnitStep',
      if (id != null) 'id': id,
      'unitId': unitId,
      'at': at.toJson(),
      'kind': kind.toJson(),
      'by': by,
      'round': round,
      if (text != null) 'text': text,
      if (patchSha != null) 'patchSha': patchSha,
      if (base != null) 'base': base,
      if (over != null) 'over': over?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UnitStepImpl extends UnitStep {
  _UnitStepImpl({
    int? id,
    required int unitId,
    required DateTime at,
    required _iu6em1oa.UnitStepKind kind,
    required String by,
    required int round,
    String? text,
    String? patchSha,
    String? base,
    List<String>? over,
  }) : super._(
         id: id,
         unitId: unitId,
         at: at,
         kind: kind,
         by: by,
         round: round,
         text: text,
         patchSha: patchSha,
         base: base,
         over: over,
       );

  /// Returns a shallow copy of this [UnitStep]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  UnitStep copyWith({
    Object? id = _Undefined,
    int? unitId,
    DateTime? at,
    _iu6em1oa.UnitStepKind? kind,
    String? by,
    int? round,
    Object? text = _Undefined,
    Object? patchSha = _Undefined,
    Object? base = _Undefined,
    List<String>? over = const _isc.$UndefinedList<String>(),
  }) {
    return UnitStep(
      id: id is int? ? id : this.id,
      unitId: unitId ?? this.unitId,
      at: at ?? this.at,
      kind: kind ?? this.kind,
      by: by ?? this.by,
      round: round ?? this.round,
      text: text is String? ? text : this.text,
      patchSha: patchSha is String? ? patchSha : this.patchSha,
      base: base is String? ? base : this.base,
      over: over is _isc.UndefinedSentinel
          ? this.over?.map((e0) => e0).toList()
          : over,
    );
  }
}
