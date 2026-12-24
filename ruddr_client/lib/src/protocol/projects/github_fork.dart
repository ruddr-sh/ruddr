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

/// A project's repository on GitHub beside the other one its folder holds
/// (S673; github.md, Which repository a project reads): your fork and its
/// source, both among the folder's remotes, as GitHub named the fork's
/// parent. The door in the view's head opens these two.
abstract class GitHubFork
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  GitHubFork._({
    required this.source,
    required this.fork,
    required this.ghDefault,
  });

  factory GitHubFork({
    required String source,
    required String fork,
    required String ghDefault,
  }) = _GitHubForkImpl;

  factory GitHubFork.fromJson(Map<String, dynamic> jsonSerialization) {
    return GitHubFork(
      source: jsonSerialization['source'] as String,
      fork: jsonSerialization['fork'] as String,
      ghDefault: jsonSerialization['ghDefault'] as String,
    );
  }

  /// The source of your fork, as `owner/name`.
  String source;

  /// Your fork, as `owner/name`.
  String fork;

  /// Which of the two gh reads in this folder, as `owner/name`: [source]
  /// or [fork]. gh keeps its own default; nothing is written there.
  String ghDefault;

  /// Returns a shallow copy of this [GitHubFork]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  GitHubFork copyWith({
    String? source,
    String? fork,
    String? ghDefault,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'GitHubFork',
      'source': source,
      'fork': fork,
      'ghDefault': ghDefault,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'GitHubFork',
      'source': source,
      'fork': fork,
      'ghDefault': ghDefault,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _GitHubForkImpl extends GitHubFork {
  _GitHubForkImpl({
    required String source,
    required String fork,
    required String ghDefault,
  }) : super._(
         source: source,
         fork: fork,
         ghDefault: ghDefault,
       );

  /// Returns a shallow copy of this [GitHubFork]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  GitHubFork copyWith({
    String? source,
    String? fork,
    String? ghDefault,
  }) {
    return GitHubFork(
      source: source ?? this.source,
      fork: fork ?? this.fork,
      ghDefault: ghDefault ?? this.ghDefault,
    );
  }
}
