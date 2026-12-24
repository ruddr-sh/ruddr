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
import '../github/unposted_event_kind.dart' as _ih87ibi1;
import '../github/unposted_row.dart' as _iaqe1oi5;

/// What `unposted.watch` streams of what you haven't posted, as
/// `pullRequests.watch` streams a project's PRs (SPEC §12.1; S709).
abstract class UnpostedEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  UnpostedEvent._({
    required this.kind,
    this.rows,
    this.row,
    this.key,
  });

  factory UnpostedEvent({
    required _ih87ibi1.UnpostedEventKind kind,
    List<_iaqe1oi5.UnpostedRow>? rows,
    _iaqe1oi5.UnpostedRow? row,
    String? key,
  }) = _UnpostedEventImpl;

  factory UnpostedEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return UnpostedEvent(
      kind: _ih87ibi1.UnpostedEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      rows: jsonSerialization['rows'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_iaqe1oi5.UnpostedRow>>(
              jsonSerialization['rows'],
            ),
      row: jsonSerialization['row'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_iaqe1oi5.UnpostedRow>(
              jsonSerialization['row'],
            ),
      key: jsonSerialization['key'] as String?,
    );
  }

  _ih87ibi1.UnpostedEventKind kind;

  /// A snapshot's: every row, in no order the app keeps.
  List<_iaqe1oi5.UnpostedRow>? rows;

  /// A change's: the row as it is now, a new one included.
  _iaqe1oi5.UnpostedRow? row;

  /// A removal's: the [UnpostedRow.key] of the row whose last words went.
  String? key;

  /// Returns a shallow copy of this [UnpostedEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  UnpostedEvent copyWith({
    _ih87ibi1.UnpostedEventKind? kind,
    List<_iaqe1oi5.UnpostedRow>? rows =
        const _isc.$UndefinedList<_iaqe1oi5.UnpostedRow>(),
    _iaqe1oi5.UnpostedRow? row = const _UndefinedUnpostedEvent$row(),
    String? key,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'UnpostedEvent',
      'kind': kind.toJson(),
      if (rows != null) 'rows': rows?.toJson(valueToJson: (v) => v.toJson()),
      if (row != null) 'row': row?.toJson(),
      if (key != null) 'key': key,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'UnpostedEvent',
      'kind': kind.toJson(),
      if (rows != null)
        'rows': rows?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (row != null) 'row': row?.toJsonForProtocol(),
      if (key != null) 'key': key,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedUnpostedEvent$row extends _isc.UndefinedSentinel
    implements _iaqe1oi5.UnpostedRow {
  const _UndefinedUnpostedEvent$row();
}

class _UnpostedEventImpl extends UnpostedEvent {
  _UnpostedEventImpl({
    required _ih87ibi1.UnpostedEventKind kind,
    List<_iaqe1oi5.UnpostedRow>? rows,
    _iaqe1oi5.UnpostedRow? row,
    String? key,
  }) : super._(
         kind: kind,
         rows: rows,
         row: row,
         key: key,
       );

  /// Returns a shallow copy of this [UnpostedEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  UnpostedEvent copyWith({
    _ih87ibi1.UnpostedEventKind? kind,
    List<_iaqe1oi5.UnpostedRow>? rows =
        const _isc.$UndefinedList<_iaqe1oi5.UnpostedRow>(),
    _iaqe1oi5.UnpostedRow? row = const _UndefinedUnpostedEvent$row(),
    Object? key = _Undefined,
  }) {
    return UnpostedEvent(
      kind: kind ?? this.kind,
      rows: rows is _isc.UndefinedSentinel
          ? this.rows?.map((e0) => e0.copyWith()).toList()
          : rows,
      row: row is _isc.UndefinedSentinel ? this.row?.copyWith() : row,
      key: key is String? ? key : this.key,
    );
  }
}
