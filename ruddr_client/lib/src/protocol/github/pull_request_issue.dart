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
import 'package:ruddr_client/src/protocol/protocol.dart' as _iiuo4gst;
import 'package:serverpod_client/serverpod_client.dart' as _isc;

/// An issue a pull request closes, as GitHub has it, as its badge's card
/// shows it (github-prs/p2 B; design page 98's lane-card).
abstract class PullRequestIssue
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PullRequestIssue._({
    this.repository,
    required this.number,
    required this.title,
    required this.open,
    required this.comments,
    required this.labels,
    required this.openedAt,
  });

  factory PullRequestIssue({
    String? repository,
    required int number,
    required String title,
    required bool open,
    required int comments,
    required List<String> labels,
    required DateTime openedAt,
  }) = _PullRequestIssueImpl;

  factory PullRequestIssue.fromJson(Map<String, dynamic> jsonSerialization) {
    return PullRequestIssue(
      repository: jsonSerialization['repository'] as String?,
      number: jsonSerialization['number'] as int,
      title: jsonSerialization['title'] as String,
      open: _isc.BoolJsonExtension.fromJson(jsonSerialization['open']),
      comments: jsonSerialization['comments'] as int,
      labels: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['labels'],
      ),
      openedAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['openedAt'],
      ),
    );
  }

  /// Its repository, as `owner/name`, where that's another than its pull
  /// request's (S1027), as a docs repository's closes the code's; null for its
  /// pull request's own, and from a server before S1027.
  String? repository;

  int number;

  String title;

  /// Whether it's still open, else closed.
  bool open;

  /// How many comments it has.
  int comments;

  /// Its labels' names, in GitHub's order.
  List<String> labels;

  /// When it was opened, which its age counts from.
  DateTime openedAt;

  /// Returns a shallow copy of this [PullRequestIssue]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  PullRequestIssue copyWith({
    String? repository,
    int? number,
    String? title,
    bool? open,
    int? comments,
    List<String>? labels,
    DateTime? openedAt,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PullRequestIssue',
      if (repository != null) 'repository': repository,
      'number': number,
      'title': title,
      'open': open,
      'comments': comments,
      'labels': labels.toJson(),
      'openedAt': openedAt.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PullRequestIssue',
      if (repository != null) 'repository': repository,
      'number': number,
      'title': title,
      'open': open,
      'comments': comments,
      'labels': labels.toJson(),
      'openedAt': openedAt.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _PullRequestIssueImpl extends PullRequestIssue {
  _PullRequestIssueImpl({
    String? repository,
    required int number,
    required String title,
    required bool open,
    required int comments,
    required List<String> labels,
    required DateTime openedAt,
  }) : super._(
         repository: repository,
         number: number,
         title: title,
         open: open,
         comments: comments,
         labels: labels,
         openedAt: openedAt,
       );

  /// Returns a shallow copy of this [PullRequestIssue]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PullRequestIssue copyWith({
    Object? repository = _Undefined,
    int? number,
    String? title,
    bool? open,
    int? comments,
    List<String>? labels,
    DateTime? openedAt,
  }) {
    return PullRequestIssue(
      repository: repository is String? ? repository : this.repository,
      number: number ?? this.number,
      title: title ?? this.title,
      open: open ?? this.open,
      comments: comments ?? this.comments,
      labels: labels ?? this.labels.map((e0) => e0).toList(),
      openedAt: openedAt ?? this.openedAt,
    );
  }
}
