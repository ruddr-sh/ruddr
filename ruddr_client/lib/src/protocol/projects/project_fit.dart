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

/// How a folder fits a project whose own is gone (S837), as you name it.
abstract class ProjectFit
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ProjectFit._({
    required this.there,
    required this.same,
    this.asks,
    this.holds,
    this.refusal,
  });

  factory ProjectFit({
    required bool there,
    required bool same,
    String? asks,
    String? holds,
    String? refusal,
  }) = _ProjectFitImpl;

  factory ProjectFit.fromJson(Map<String, dynamic> jsonSerialization) {
    return ProjectFit(
      there: _isc.BoolJsonExtension.fromJson(jsonSerialization['there']),
      same: _isc.BoolJsonExtension.fromJson(jsonSerialization['same']),
      asks: jsonSerialization['asks'] as String?,
      holds: jsonSerialization['holds'] as String?,
      refusal: jsonSerialization['refusal'] as String?,
    );
  }

  /// Whether a folder is there.
  bool there;

  /// Whether it's known to hold the project's repository.
  bool same;

  /// What it holds instead, as a sentence, asked once before the project points
  /// there: `~/code/atlas is them/atlas, not acme/atlas.`; null for one that needs
  /// no yes.
  String? asks;

  /// What pointing it there takes back as your yes to [asks]: the folder is
  /// checked against it again; null with it.
  String? holds;

  /// Why the project can't point there, in words; null for one that can.
  String? refusal;

  /// Returns a shallow copy of this [ProjectFit]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ProjectFit copyWith({
    bool? there,
    bool? same,
    String? asks,
    String? holds,
    String? refusal,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ProjectFit',
      'there': there,
      'same': same,
      if (asks != null) 'asks': asks,
      if (holds != null) 'holds': holds,
      if (refusal != null) 'refusal': refusal,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ProjectFit',
      'there': there,
      'same': same,
      if (asks != null) 'asks': asks,
      if (holds != null) 'holds': holds,
      if (refusal != null) 'refusal': refusal,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ProjectFitImpl extends ProjectFit {
  _ProjectFitImpl({
    required bool there,
    required bool same,
    String? asks,
    String? holds,
    String? refusal,
  }) : super._(
         there: there,
         same: same,
         asks: asks,
         holds: holds,
         refusal: refusal,
       );

  /// Returns a shallow copy of this [ProjectFit]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ProjectFit copyWith({
    bool? there,
    bool? same,
    Object? asks = _Undefined,
    Object? holds = _Undefined,
    Object? refusal = _Undefined,
  }) {
    return ProjectFit(
      there: there ?? this.there,
      same: same ?? this.same,
      asks: asks is String? ? asks : this.asks,
      holds: holds is String? ? holds : this.holds,
      refusal: refusal is String? ? refusal : this.refusal,
    );
  }
}
