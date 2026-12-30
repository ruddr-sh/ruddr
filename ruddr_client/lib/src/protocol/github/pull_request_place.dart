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

/// Which pull request a click is on (S1006): a review's, by its page's id; or
/// one of a project's list, by its project and its number. One or the other.
abstract class PullRequestPlace
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PullRequestPlace._({
    this.pageId,
    this.projectId,
    this.number,
  });

  factory PullRequestPlace({
    int? pageId,
    int? projectId,
    int? number,
  }) = _PullRequestPlaceImpl;

  factory PullRequestPlace.fromJson(Map<String, dynamic> jsonSerialization) {
    return PullRequestPlace(
      pageId: jsonSerialization['pageId'] as int?,
      projectId: jsonSerialization['projectId'] as int?,
      number: jsonSerialization['number'] as int?,
    );
  }

  int? pageId;

  int? projectId;

  int? number;

  /// Returns a shallow copy of this [PullRequestPlace]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  PullRequestPlace copyWith({
    int? pageId,
    int? projectId,
    int? number,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PullRequestPlace',
      if (pageId != null) 'pageId': pageId,
      if (projectId != null) 'projectId': projectId,
      if (number != null) 'number': number,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PullRequestPlace',
      if (pageId != null) 'pageId': pageId,
      if (projectId != null) 'projectId': projectId,
      if (number != null) 'number': number,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _PullRequestPlaceImpl extends PullRequestPlace {
  _PullRequestPlaceImpl({
    int? pageId,
    int? projectId,
    int? number,
  }) : super._(
         pageId: pageId,
         projectId: projectId,
         number: number,
       );

  /// Returns a shallow copy of this [PullRequestPlace]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PullRequestPlace copyWith({
    Object? pageId = _Undefined,
    Object? projectId = _Undefined,
    Object? number = _Undefined,
  }) {
    return PullRequestPlace(
      pageId: pageId is int? ? pageId : this.pageId,
      projectId: projectId is int? ? projectId : this.projectId,
      number: number is int? ? number : this.number,
    );
  }
}
