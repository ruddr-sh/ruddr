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
/// by its name in the team, the round it landed in, its title, whether
/// you landed it (S374), and its team's coordinator (L364).
abstract class ReviewLanded
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewLanded._({
    required this.unit,
    required this.member,
    required this.round,
    this.title,
    bool? byYou,
    this.coordinatorChatId,
  }) : byYou = byYou ?? false;

  factory ReviewLanded({
    required String unit,
    required String member,
    required int round,
    String? title,
    bool? byYou,
    int? coordinatorChatId,
  }) = _ReviewLandedImpl;

  factory ReviewLanded.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewLanded(
      unit: jsonSerialization['unit'] as String,
      member: jsonSerialization['member'] as String,
      round: jsonSerialization['round'] as int,
      title: jsonSerialization['title'] as String?,
      byYou: jsonSerialization['byYou'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['byYou']),
      coordinatorChatId: jsonSerialization['coordinatorChatId'] as int?,
    );
  }

  String unit;

  String member;

  int round;

  /// The rest of its brief's first line (TeamUnit.title); null from a
  /// server before S374.
  String? title;

  /// Whether its land's commit names you as its author: its author's
  /// email is the `user.email` git gives the folder it's read in (S374).
  /// A collaborator's names them, and a squash merge on GitHub keeps you
  /// as its author.
  bool byYou;

  /// The chat of the coordinator whose team it is (TeamUnit
  /// .coordinatorChatId; L364), whose members name its member's chat;
  /// null from a server before L364.
  int? coordinatorChatId;

  /// Returns a shallow copy of this [ReviewLanded]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewLanded copyWith({
    String? unit,
    String? member,
    int? round,
    String? title,
    bool? byYou,
    int? coordinatorChatId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewLanded',
      'unit': unit,
      'member': member,
      'round': round,
      if (title != null) 'title': title,
      'byYou': byYou,
      if (coordinatorChatId != null) 'coordinatorChatId': coordinatorChatId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewLanded',
      'unit': unit,
      'member': member,
      'round': round,
      if (title != null) 'title': title,
      'byYou': byYou,
      if (coordinatorChatId != null) 'coordinatorChatId': coordinatorChatId,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewLandedImpl extends ReviewLanded {
  _ReviewLandedImpl({
    required String unit,
    required String member,
    required int round,
    String? title,
    bool? byYou,
    int? coordinatorChatId,
  }) : super._(
         unit: unit,
         member: member,
         round: round,
         title: title,
         byYou: byYou,
         coordinatorChatId: coordinatorChatId,
       );

  /// Returns a shallow copy of this [ReviewLanded]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewLanded copyWith({
    String? unit,
    String? member,
    int? round,
    Object? title = _Undefined,
    bool? byYou,
    Object? coordinatorChatId = _Undefined,
  }) {
    return ReviewLanded(
      unit: unit ?? this.unit,
      member: member ?? this.member,
      round: round ?? this.round,
      title: title is String? ? title : this.title,
      byYou: byYou ?? this.byYou,
      coordinatorChatId: coordinatorChatId is int?
          ? coordinatorChatId
          : this.coordinatorChatId,
    );
  }
}
