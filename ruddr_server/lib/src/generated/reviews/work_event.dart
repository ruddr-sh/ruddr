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
import 'package:ruddr_server/src/generated/protocol.dart' as _i9eg9cwp;
import 'package:serverpod/serverpod.dart' as _is;
import '../reviews/work_event_kind.dart' as _i9b8ep7f;
import '../reviews/work_row.dart' as _id1jn0x8;

/// What `reviews.work` streams of a project's work (S130; SPEC §12.1): a
/// snapshot of its rows first, the ones the server holds, stale or none
/// (S159), then each row that changes or goes as they're read again, and
/// `read` once that reading ends.
abstract class WorkEvent
    implements _is.SerializableModel, _is.ProtocolSerialization {
  WorkEvent._({
    required this.kind,
    this.rows,
    this.row,
    this.key,
  });

  factory WorkEvent({
    required _i9b8ep7f.WorkEventKind kind,
    List<_id1jn0x8.WorkRow>? rows,
    _id1jn0x8.WorkRow? row,
    String? key,
  }) = _WorkEventImpl;

  factory WorkEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return WorkEvent(
      kind: _i9b8ep7f.WorkEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      rows: jsonSerialization['rows'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_id1jn0x8.WorkRow>>(
              jsonSerialization['rows'],
            ),
      row: jsonSerialization['row'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_id1jn0x8.WorkRow>(
              jsonSerialization['row'],
            ),
      key: jsonSerialization['key'] as String?,
    );
  }

  _i9b8ep7f.WorkEventKind kind;

  /// A snapshot's: every row, in no order the app keeps.
  List<_id1jn0x8.WorkRow>? rows;

  /// A change's: the row as it is now, a new one included.
  _id1jn0x8.WorkRow? row;

  /// A removal's: the key of the row that went.
  String? key;

  /// Returns a shallow copy of this [WorkEvent]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  WorkEvent copyWith({
    _i9b8ep7f.WorkEventKind? kind,
    List<_id1jn0x8.WorkRow>? rows =
        const _is.$UndefinedList<_id1jn0x8.WorkRow>(),
    _id1jn0x8.WorkRow? row = const _UndefinedWorkEvent$row(),
    String? key,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'WorkEvent',
      'kind': kind.toJson(),
      if (rows != null) 'rows': rows?.toJson(valueToJson: (v) => v.toJson()),
      if (row != null) 'row': row?.toJson(),
      if (key != null) 'key': key,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'WorkEvent',
      'kind': kind.toJson(),
      if (rows != null)
        'rows': rows?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (row != null) 'row': row?.toJsonForProtocol(),
      if (key != null) 'key': key,
    };
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedWorkEvent$row extends _is.UndefinedSentinel
    implements _id1jn0x8.WorkRow {
  const _UndefinedWorkEvent$row();
}

class _WorkEventImpl extends WorkEvent {
  _WorkEventImpl({
    required _i9b8ep7f.WorkEventKind kind,
    List<_id1jn0x8.WorkRow>? rows,
    _id1jn0x8.WorkRow? row,
    String? key,
  }) : super._(
         kind: kind,
         rows: rows,
         row: row,
         key: key,
       );

  /// Returns a shallow copy of this [WorkEvent]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  WorkEvent copyWith({
    _i9b8ep7f.WorkEventKind? kind,
    List<_id1jn0x8.WorkRow>? rows =
        const _is.$UndefinedList<_id1jn0x8.WorkRow>(),
    _id1jn0x8.WorkRow? row = const _UndefinedWorkEvent$row(),
    Object? key = _Undefined,
  }) {
    return WorkEvent(
      kind: kind ?? this.kind,
      rows: rows is _is.UndefinedSentinel
          ? this.rows?.map((e0) => e0.copyWith()).toList()
          : rows,
      row: row is _is.UndefinedSentinel ? this.row?.copyWith() : row,
      key: key is String? ? key : this.key,
    );
  }
}
