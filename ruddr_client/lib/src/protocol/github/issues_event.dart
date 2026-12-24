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
import '../github/issue_looks.dart' as _iyz8mv6s;
import '../github/issue_row.dart' as _il0vxw1b;
import '../github/issues_event_kind.dart' as _iz8m8cf7;

/// What `issues.watchOpen` streams of a project's open issues, as
/// `pullRequests.watch` streams its PRs (SPEC §12.1).
abstract class IssuesEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  IssuesEvent._({
    required this.kind,
    this.repository,
    this.rows,
    this.row,
    this.number,
    this.looks,
    this.readAt,
    this.reached,
  });

  factory IssuesEvent({
    required _iz8m8cf7.IssuesEventKind kind,
    String? repository,
    List<_il0vxw1b.IssueRow>? rows,
    _il0vxw1b.IssueRow? row,
    int? number,
    _iyz8mv6s.IssueLooks? looks,
    DateTime? readAt,
    bool? reached,
  }) = _IssuesEventImpl;

  factory IssuesEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return IssuesEvent(
      kind: _iz8m8cf7.IssuesEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      repository: jsonSerialization['repository'] as String?,
      rows: jsonSerialization['rows'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_il0vxw1b.IssueRow>>(
              jsonSerialization['rows'],
            ),
      row: jsonSerialization['row'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_il0vxw1b.IssueRow>(
              jsonSerialization['row'],
            ),
      number: jsonSerialization['number'] as int?,
      looks: jsonSerialization['looks'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_iyz8mv6s.IssueLooks>(
              jsonSerialization['looks'],
            ),
      readAt: jsonSerialization['readAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['readAt']),
      reached: jsonSerialization['reached'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['reached']),
    );
  }

  _iz8m8cf7.IssuesEventKind kind;

  /// A snapshot's: the repository its rows are of, and each event's after
  /// it until the next, as `owner/name` (A493), as [ProjectView.gitHub]
  /// names it, letter for letter: the project's change and this one come on
  /// two streams, in either order. Null on every other kind, and from a
  /// server before A493.
  String? repository;

  /// A snapshot's: every open issue in the copy, in no order the app keeps.
  List<_il0vxw1b.IssueRow>? rows;

  /// A change's: the row as it is now, a new one included.
  _il0vxw1b.IssueRow? row;

  /// A removal's: the number of the issue that closed, or left.
  int? number;

  /// A snapshot's, and a look's: each tab's look as it stands.
  _iyz8mv6s.IssueLooks? looks;

  /// A snapshot's, and a reach's: when the copy last matched GitHub, null
  /// before its first read ended.
  DateTime? readAt;

  /// A snapshot's, and a reach's: whether GitHub was reached the last time
  /// it was read; null on a snapshot before a read since the server
  /// started, and from a server before L584. While it isn't, the copy
  /// stands as it was at `readAt`, and the list says since when.
  bool? reached;

  /// Returns a shallow copy of this [IssuesEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  IssuesEvent copyWith({
    _iz8m8cf7.IssuesEventKind? kind,
    String? repository,
    List<_il0vxw1b.IssueRow>? rows =
        const _isc.$UndefinedList<_il0vxw1b.IssueRow>(),
    _il0vxw1b.IssueRow? row = const _UndefinedIssuesEvent$row(),
    int? number,
    _iyz8mv6s.IssueLooks? looks = const _UndefinedIssuesEvent$looks(),
    DateTime? readAt = const _isc.$UndefinedDateTime(),
    bool? reached,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'IssuesEvent',
      'kind': kind.toJson(),
      if (repository != null) 'repository': repository,
      if (rows != null) 'rows': rows?.toJson(valueToJson: (v) => v.toJson()),
      if (row != null) 'row': row?.toJson(),
      if (number != null) 'number': number,
      if (looks != null) 'looks': looks?.toJson(),
      if (readAt != null) 'readAt': readAt?.toJson(),
      if (reached != null) 'reached': reached,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'IssuesEvent',
      'kind': kind.toJson(),
      if (repository != null) 'repository': repository,
      if (rows != null)
        'rows': rows?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (row != null) 'row': row?.toJsonForProtocol(),
      if (number != null) 'number': number,
      if (looks != null) 'looks': looks?.toJsonForProtocol(),
      if (readAt != null) 'readAt': readAt?.toJson(),
      if (reached != null) 'reached': reached,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedIssuesEvent$row extends _isc.UndefinedSentinel
    implements _il0vxw1b.IssueRow {
  const _UndefinedIssuesEvent$row();
}

class _UndefinedIssuesEvent$looks extends _isc.UndefinedSentinel
    implements _iyz8mv6s.IssueLooks {
  const _UndefinedIssuesEvent$looks();
}

class _IssuesEventImpl extends IssuesEvent {
  _IssuesEventImpl({
    required _iz8m8cf7.IssuesEventKind kind,
    String? repository,
    List<_il0vxw1b.IssueRow>? rows,
    _il0vxw1b.IssueRow? row,
    int? number,
    _iyz8mv6s.IssueLooks? looks,
    DateTime? readAt,
    bool? reached,
  }) : super._(
         kind: kind,
         repository: repository,
         rows: rows,
         row: row,
         number: number,
         looks: looks,
         readAt: readAt,
         reached: reached,
       );

  /// Returns a shallow copy of this [IssuesEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  IssuesEvent copyWith({
    _iz8m8cf7.IssuesEventKind? kind,
    Object? repository = _Undefined,
    List<_il0vxw1b.IssueRow>? rows =
        const _isc.$UndefinedList<_il0vxw1b.IssueRow>(),
    _il0vxw1b.IssueRow? row = const _UndefinedIssuesEvent$row(),
    Object? number = _Undefined,
    _iyz8mv6s.IssueLooks? looks = const _UndefinedIssuesEvent$looks(),
    DateTime? readAt = const _isc.$UndefinedDateTime(),
    Object? reached = _Undefined,
  }) {
    return IssuesEvent(
      kind: kind ?? this.kind,
      repository: repository is String? ? repository : this.repository,
      rows: rows is _isc.UndefinedSentinel
          ? this.rows?.map((e0) => e0.copyWith()).toList()
          : rows,
      row: row is _isc.UndefinedSentinel ? this.row?.copyWith() : row,
      number: number is int? ? number : this.number,
      looks: looks is _isc.UndefinedSentinel ? this.looks?.copyWith() : looks,
      readAt: readAt is _isc.UndefinedSentinel ? this.readAt : readAt,
      reached: reached is bool? ? reached : this.reached,
    );
  }
}
