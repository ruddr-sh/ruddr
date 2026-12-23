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
import '../github/collaborator_place.dart' as _ixdn99xq;

/// A login on a project's Collaborators list, whose pull requests go to
/// its Collaborators lane (github.md, *PR lanes and a project's PRs*; the
/// GitHub page's Collaborators; design page 98's sheet): where it stands
/// on the list, and what its row draws. Its open pull requests, which its
/// row counts, are the project's PRs view's.
abstract class Collaborator
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  Collaborator._({
    required this.login,
    required this.avatarUrl,
    required this.you,
    required this.place,
  });

  factory Collaborator({
    required String login,
    required String avatarUrl,
    required bool you,
    required _ixdn99xq.CollaboratorPlace place,
  }) = _CollaboratorImpl;

  factory Collaborator.fromJson(Map<String, dynamic> jsonSerialization) {
    return Collaborator(
      login: jsonSerialization['login'] as String,
      avatarUrl: jsonSerialization['avatarUrl'] as String,
      you: _isc.BoolJsonExtension.fromJson(jsonSerialization['you']),
      place: _ixdn99xq.CollaboratorPlace.fromJson(
        (jsonSerialization['place'] as String),
      ),
    );
  }

  String login;

  /// The address of its avatar on GitHub, which opens its row
  /// (github-prs/p1 A).
  String avatarUrl;

  /// Whether it's yours, which its row says after its login as "you".
  bool you;

  _ixdn99xq.CollaboratorPlace place;

  /// Returns a shallow copy of this [Collaborator]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  Collaborator copyWith({
    String? login,
    String? avatarUrl,
    bool? you,
    _ixdn99xq.CollaboratorPlace? place,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'Collaborator',
      'login': login,
      'avatarUrl': avatarUrl,
      'you': you,
      'place': place.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'Collaborator',
      'login': login,
      'avatarUrl': avatarUrl,
      'you': you,
      'place': place.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _CollaboratorImpl extends Collaborator {
  _CollaboratorImpl({
    required String login,
    required String avatarUrl,
    required bool you,
    required _ixdn99xq.CollaboratorPlace place,
  }) : super._(
         login: login,
         avatarUrl: avatarUrl,
         you: you,
         place: place,
       );

  /// Returns a shallow copy of this [Collaborator]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  Collaborator copyWith({
    String? login,
    String? avatarUrl,
    bool? you,
    _ixdn99xq.CollaboratorPlace? place,
  }) {
    return Collaborator(
      login: login ?? this.login,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      you: you ?? this.you,
      place: place ?? this.place,
    );
  }
}
