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

/// Someone whose review of a pull request you can ask for (S1006;
/// `pullRequests.people`): whom GitHub suggests, or who your words find.
abstract class PullRequestPerson
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PullRequestPerson._({
    required this.name,
    required this.team,
    this.called,
    this.avatarUrl,
    required this.changedFiles,
    required this.commented,
  });

  factory PullRequestPerson({
    required String name,
    required bool team,
    String? called,
    String? avatarUrl,
    required bool changedFiles,
    required bool commented,
  }) = _PullRequestPersonImpl;

  factory PullRequestPerson.fromJson(Map<String, dynamic> jsonSerialization) {
    return PullRequestPerson(
      name: jsonSerialization['name'] as String,
      team: _isc.BoolJsonExtension.fromJson(jsonSerialization['team']),
      called: jsonSerialization['called'] as String?,
      avatarUrl: jsonSerialization['avatarUrl'] as String?,
      changedFiles: _isc.BoolJsonExtension.fromJson(
        jsonSerialization['changedFiles'],
      ),
      commented: _isc.BoolJsonExtension.fromJson(
        jsonSerialization['commented'],
      ),
    );
  }

  /// Their GitHub login, or a team's slug, as `pullRequests.ask` takes it.
  String name;

  bool team;

  /// Their name, or the team's; null for none.
  String? called;

  String? avatarUrl;

  /// Why GitHub suggests them: they changed these files before, or they
  /// commented on them; neither for one your words found.
  bool changedFiles;

  bool commented;

  /// Returns a shallow copy of this [PullRequestPerson]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  PullRequestPerson copyWith({
    String? name,
    bool? team,
    String? called,
    String? avatarUrl,
    bool? changedFiles,
    bool? commented,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PullRequestPerson',
      'name': name,
      'team': team,
      if (called != null) 'called': called,
      if (avatarUrl != null) 'avatarUrl': avatarUrl,
      'changedFiles': changedFiles,
      'commented': commented,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PullRequestPerson',
      'name': name,
      'team': team,
      if (called != null) 'called': called,
      if (avatarUrl != null) 'avatarUrl': avatarUrl,
      'changedFiles': changedFiles,
      'commented': commented,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _PullRequestPersonImpl extends PullRequestPerson {
  _PullRequestPersonImpl({
    required String name,
    required bool team,
    String? called,
    String? avatarUrl,
    required bool changedFiles,
    required bool commented,
  }) : super._(
         name: name,
         team: team,
         called: called,
         avatarUrl: avatarUrl,
         changedFiles: changedFiles,
         commented: commented,
       );

  /// Returns a shallow copy of this [PullRequestPerson]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PullRequestPerson copyWith({
    String? name,
    bool? team,
    Object? called = _Undefined,
    Object? avatarUrl = _Undefined,
    bool? changedFiles,
    bool? commented,
  }) {
    return PullRequestPerson(
      name: name ?? this.name,
      team: team ?? this.team,
      called: called is String? ? called : this.called,
      avatarUrl: avatarUrl is String? ? avatarUrl : this.avatarUrl,
      changedFiles: changedFiles ?? this.changedFiles,
      commented: commented ?? this.commented,
    );
  }
}
