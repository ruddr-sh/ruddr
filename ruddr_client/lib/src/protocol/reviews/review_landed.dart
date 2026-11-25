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

/// A unit of Ruddr's team that landed a commit (S199; review.md, Round
/// 4, Blame on the cursor's line): its name, its member, who built it,
/// by its name in the team, and the round it landed in.
abstract class ReviewLanded
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewLanded._({
    required this.unit,
    required this.member,
    required this.round,
  });

  factory ReviewLanded({
    required String unit,
    required String member,
    required int round,
  }) = _ReviewLandedImpl;

  factory ReviewLanded.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewLanded(
      unit: jsonSerialization['unit'] as String,
      member: jsonSerialization['member'] as String,
      round: jsonSerialization['round'] as int,
    );
  }

  String unit;

  String member;

  int round;

  /// Returns a shallow copy of this [ReviewLanded]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewLanded copyWith({
    String? unit,
    String? member,
    int? round,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewLanded',
      'unit': unit,
      'member': member,
      'round': round,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewLanded',
      'unit': unit,
      'member': member,
      'round': round,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ReviewLandedImpl extends ReviewLanded {
  _ReviewLandedImpl({
    required String unit,
    required String member,
    required int round,
  }) : super._(
         unit: unit,
         member: member,
         round: round,
       );

  /// Returns a shallow copy of this [ReviewLanded]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewLanded copyWith({
    String? unit,
    String? member,
    int? round,
  }) {
    return ReviewLanded(
      unit: unit ?? this.unit,
      member: member ?? this.member,
      round: round ?? this.round,
    );
  }
}
