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

/// A line on an item's timeline, its history (quiet.md, A block is its
/// title over a timeline; design page 8, An item open): the first line of
/// one of its versions.
abstract class StateLine
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  StateLine._({
    required this.version,
    required this.text,
    required this.at,
    this.unit,
  });

  factory StateLine({
    required int version,
    required String text,
    required DateTime at,
    String? unit,
  }) = _StateLineImpl;

  factory StateLine.fromJson(Map<String, dynamic> jsonSerialization) {
    return StateLine(
      version: jsonSerialization['version'] as int,
      text: jsonSerialization['text'] as String,
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      unit: jsonSerialization['unit'] as String?,
    );
  }

  /// The version it's the first line of.
  int version;

  String text;

  /// When that version was written, in UTC.
  DateTime at;

  /// What it's about (S331; state.md, An item's history): the unit whose
  /// step it tells, by its name, as `S317`; null for the item's own
  /// words, as its agent writes them.
  String? unit;

  /// Returns a shallow copy of this [StateLine]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  StateLine copyWith({
    int? version,
    String? text,
    DateTime? at,
    String? unit,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'StateLine',
      'version': version,
      'text': text,
      'at': at.toJson(),
      if (unit != null) 'unit': unit,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'StateLine',
      'version': version,
      'text': text,
      'at': at.toJson(),
      if (unit != null) 'unit': unit,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _StateLineImpl extends StateLine {
  _StateLineImpl({
    required int version,
    required String text,
    required DateTime at,
    String? unit,
  }) : super._(
         version: version,
         text: text,
         at: at,
         unit: unit,
       );

  /// Returns a shallow copy of this [StateLine]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  StateLine copyWith({
    int? version,
    String? text,
    DateTime? at,
    Object? unit = _Undefined,
  }) {
    return StateLine(
      version: version ?? this.version,
      text: text ?? this.text,
      at: at ?? this.at,
      unit: unit is String? ? unit : this.unit,
    );
  }
}
