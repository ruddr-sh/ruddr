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
import '../github/pull_request_event_kind.dart' as _io8ay6y0;
import '../github/pull_request_row.dart' as _id6pmqjy;

/// What `pullRequests.watch` streams of a project's open pull requests
/// (S556; SPEC §12.1; github.md, *PR lanes and a project's PRs*): a
/// snapshot of the rows in the server's copy, kept over a restart (S672),
/// or none, then each row that changes, comes or goes as they're read
/// again from GitHub, and `read` once the first reading ends. Once the
/// project's folder names another repository on GitHub, that one's
/// snapshot, and its `read` in turn.
abstract class PullRequestEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PullRequestEvent._({
    required this.kind,
    this.repository,
    this.rows,
    this.row,
    this.number,
    this.readAt,
    this.reached,
  });

  factory PullRequestEvent({
    required _io8ay6y0.PullRequestEventKind kind,
    String? repository,
    List<_id6pmqjy.PullRequestRow>? rows,
    _id6pmqjy.PullRequestRow? row,
    int? number,
    DateTime? readAt,
    bool? reached,
  }) = _PullRequestEventImpl;

  factory PullRequestEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return PullRequestEvent(
      kind: _io8ay6y0.PullRequestEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      repository: jsonSerialization['repository'] as String?,
      rows: jsonSerialization['rows'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_id6pmqjy.PullRequestRow>>(
              jsonSerialization['rows'],
            ),
      row: jsonSerialization['row'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_id6pmqjy.PullRequestRow>(
              jsonSerialization['row'],
            ),
      number: jsonSerialization['number'] as int?,
      readAt: jsonSerialization['readAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['readAt']),
      reached: jsonSerialization['reached'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['reached']),
    );
  }

  _io8ay6y0.PullRequestEventKind kind;

  /// A snapshot's: the repository its rows are of, and each event's after
  /// it until the next, as `owner/name` (S673), as [ProjectView.gitHub]
  /// names it: the project's change and this one come on two streams, in
  /// either order. Null on every other kind, and from a server before
  /// S673.
  String? repository;

  /// A snapshot's: every row, in no order the app keeps.
  List<_id6pmqjy.PullRequestRow>? rows;

  /// A change's: the row as it is now, a new one included.
  _id6pmqjy.PullRequestRow? row;

  /// A removal's: the number of the PR that closed, or left the project.
  int? number;

  /// A snapshot's, and a reach's: when the copy last matched GitHub, null
  /// before its first reading ended (S672).
  DateTime? readAt;

  /// A snapshot's, and a reach's: whether GitHub was reached the last time
  /// it was read; null on a snapshot before a read since the server
  /// started. While it isn't, the rows stand as they were at `readAt`, and
  /// the view says since when, as the issues' list does (S672).
  bool? reached;

  /// Returns a shallow copy of this [PullRequestEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  PullRequestEvent copyWith({
    _io8ay6y0.PullRequestEventKind? kind,
    String? repository,
    List<_id6pmqjy.PullRequestRow>? rows =
        const _isc.$UndefinedList<_id6pmqjy.PullRequestRow>(),
    _id6pmqjy.PullRequestRow? row = const _UndefinedPullRequestEvent$row(),
    int? number,
    DateTime? readAt = const _isc.$UndefinedDateTime(),
    bool? reached,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PullRequestEvent',
      'kind': kind.toJson(),
      if (repository != null) 'repository': repository,
      if (rows != null) 'rows': rows?.toJson(valueToJson: (v) => v.toJson()),
      if (row != null) 'row': row?.toJson(),
      if (number != null) 'number': number,
      if (readAt != null) 'readAt': readAt?.toJson(),
      if (reached != null) 'reached': reached,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PullRequestEvent',
      'kind': kind.toJson(),
      if (repository != null) 'repository': repository,
      if (rows != null)
        'rows': rows?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (row != null) 'row': row?.toJsonForProtocol(),
      if (number != null) 'number': number,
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

class _UndefinedPullRequestEvent$row extends _isc.UndefinedSentinel
    implements _id6pmqjy.PullRequestRow {
  const _UndefinedPullRequestEvent$row();
}

class _PullRequestEventImpl extends PullRequestEvent {
  _PullRequestEventImpl({
    required _io8ay6y0.PullRequestEventKind kind,
    String? repository,
    List<_id6pmqjy.PullRequestRow>? rows,
    _id6pmqjy.PullRequestRow? row,
    int? number,
    DateTime? readAt,
    bool? reached,
  }) : super._(
         kind: kind,
         repository: repository,
         rows: rows,
         row: row,
         number: number,
         readAt: readAt,
         reached: reached,
       );

  /// Returns a shallow copy of this [PullRequestEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PullRequestEvent copyWith({
    _io8ay6y0.PullRequestEventKind? kind,
    Object? repository = _Undefined,
    List<_id6pmqjy.PullRequestRow>? rows =
        const _isc.$UndefinedList<_id6pmqjy.PullRequestRow>(),
    _id6pmqjy.PullRequestRow? row = const _UndefinedPullRequestEvent$row(),
    Object? number = _Undefined,
    DateTime? readAt = const _isc.$UndefinedDateTime(),
    Object? reached = _Undefined,
  }) {
    return PullRequestEvent(
      kind: kind ?? this.kind,
      repository: repository is String? ? repository : this.repository,
      rows: rows is _isc.UndefinedSentinel
          ? this.rows?.map((e0) => e0.copyWith()).toList()
          : rows,
      row: row is _isc.UndefinedSentinel ? this.row?.copyWith() : row,
      number: number is int? ? number : this.number,
      readAt: readAt is _isc.UndefinedSentinel ? this.readAt : readAt,
      reached: reached is bool? ? reached : this.reached,
    );
  }
}
