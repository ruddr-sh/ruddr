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

/// Who spoke last in an issue, as its row's Last word draws it.
abstract class IssueWord
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  IssueWord._({
    required this.login,
    required this.avatarUrl,
    required this.at,
    required this.byYou,
  });

  factory IssueWord({
    required String login,
    required String avatarUrl,
    required DateTime at,
    required bool byYou,
  }) = _IssueWordImpl;

  factory IssueWord.fromJson(Map<String, dynamic> jsonSerialization) {
    return IssueWord(
      login: jsonSerialization['login'] as String,
      avatarUrl: jsonSerialization['avatarUrl'] as String,
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      byYou: _isc.BoolJsonExtension.fromJson(jsonSerialization['byYou']),
    );
  }

  String login;

  String avatarUrl;

  DateTime at;

  /// Whether it's yours, which the row says as "you".
  bool byYou;

  /// Returns a shallow copy of this [IssueWord]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  IssueWord copyWith({
    String? login,
    String? avatarUrl,
    DateTime? at,
    bool? byYou,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'IssueWord',
      'login': login,
      'avatarUrl': avatarUrl,
      'at': at.toJson(),
      'byYou': byYou,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'IssueWord',
      'login': login,
      'avatarUrl': avatarUrl,
      'at': at.toJson(),
      'byYou': byYou,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _IssueWordImpl extends IssueWord {
  _IssueWordImpl({
    required String login,
    required String avatarUrl,
    required DateTime at,
    required bool byYou,
  }) : super._(
         login: login,
         avatarUrl: avatarUrl,
         at: at,
         byYou: byYou,
       );

  /// Returns a shallow copy of this [IssueWord]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  IssueWord copyWith({
    String? login,
    String? avatarUrl,
    DateTime? at,
    bool? byYou,
  }) {
    return IssueWord(
      login: login ?? this.login,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      at: at ?? this.at,
      byYou: byYou ?? this.byYou,
    );
  }
}
