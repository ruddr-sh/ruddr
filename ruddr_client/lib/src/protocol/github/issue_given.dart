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

/// An issue Start gave a chat, as its card there shows it (A688;
/// [ChatItem.issue]).
@_isc.immutable
abstract class IssueGiven
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  const IssueGiven._({
    required this.projectId,
    required this.repository,
    required this.number,
    required this.title,
  });

  const factory IssueGiven({
    required int projectId,
    required String repository,
    required int number,
    required String title,
  }) = _IssueGivenImpl;

  factory IssueGiven.fromJson(Map<String, dynamic> jsonSerialization) {
    return IssueGiven(
      projectId: jsonSerialization['projectId'] as int,
      repository: jsonSerialization['repository'] as String,
      number: jsonSerialization['number'] as int,
      title: jsonSerialization['title'] as String,
    );
  }

  /// The project whose issue it is, which opens it.
  final int projectId;

  /// The repository it's an issue of, as `owner/name` in lower case.
  final String repository;

  final int number;

  /// Its title as you pressed Start.
  final String title;

  /// Returns a shallow copy of this [IssueGiven]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  IssueGiven copyWith({
    int? projectId,
    String? repository,
    int? number,
    String? title,
  });
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is IssueGiven &&
            (identical(
                  other.projectId,
                  projectId,
                ) ||
                other.projectId == projectId) &&
            (identical(
                  other.repository,
                  repository,
                ) ||
                other.repository == repository) &&
            (identical(
                  other.number,
                  number,
                ) ||
                other.number == number) &&
            (identical(
                  other.title,
                  title,
                ) ||
                other.title == title);
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      projectId,
      repository,
      number,
      title,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'IssueGiven',
      'projectId': projectId,
      'repository': repository,
      'number': number,
      'title': title,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'IssueGiven',
      'projectId': projectId,
      'repository': repository,
      'number': number,
      'title': title,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _IssueGivenImpl extends IssueGiven {
  const _IssueGivenImpl({
    required int projectId,
    required String repository,
    required int number,
    required String title,
  }) : super._(
         projectId: projectId,
         repository: repository,
         number: number,
         title: title,
       );

  /// Returns a shallow copy of this [IssueGiven]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  IssueGiven copyWith({
    int? projectId,
    String? repository,
    int? number,
    String? title,
  }) {
    return IssueGiven(
      projectId: projectId ?? this.projectId,
      repository: repository ?? this.repository,
      number: number ?? this.number,
      title: title ?? this.title,
    );
  }
}
