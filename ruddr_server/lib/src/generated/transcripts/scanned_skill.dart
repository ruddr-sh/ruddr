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
import 'package:serverpod/serverpod.dart' as _is;

/// A skill a Claude transcript's scan found (S354; KeptScan.skills and
/// KeptScan.told): one its session holds, by its folder, with its body's
/// hash, or one the server's note told it changed, by its name; and the
/// place of the newest line that did.
abstract class ScannedSkill
    implements _is.SerializableModel, _is.ProtocolSerialization {
  ScannedSkill._({
    required this.skill,
    this.hash,
    required this.at,
  });

  factory ScannedSkill({
    required String skill,
    String? hash,
    required int at,
  }) = _ScannedSkillImpl;

  factory ScannedSkill.fromJson(Map<String, dynamic> jsonSerialization) {
    return ScannedSkill(
      skill: jsonSerialization['skill'] as String,
      hash: jsonSerialization['hash'] as String?,
      at: jsonSerialization['at'] as int,
    );
  }

  /// Its folder, held; its name, told.
  String skill;

  /// The hash of its body, held (TaughtSkills.hashOf).
  String? hash;

  int at;

  /// Returns a shallow copy of this [ScannedSkill]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ScannedSkill copyWith({
    String? skill,
    String? hash,
    int? at,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ScannedSkill',
      'skill': skill,
      if (hash != null) 'hash': hash,
      'at': at,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ScannedSkillImpl extends ScannedSkill {
  _ScannedSkillImpl({
    required String skill,
    String? hash,
    required int at,
  }) : super._(
         skill: skill,
         hash: hash,
         at: at,
       );

  /// Returns a shallow copy of this [ScannedSkill]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ScannedSkill copyWith({
    String? skill,
    Object? hash = _Undefined,
    int? at,
  }) {
    return ScannedSkill(
      skill: skill ?? this.skill,
      hash: hash is String? ? hash : this.hash,
      at: at ?? this.at,
    );
  }
}
