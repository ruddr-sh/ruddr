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
import 'dart:typed_data' as _idt;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import '../agents/terminal_event_kind.dart' as _i5t9o106;

/// The live terminal's stream's one envelope (SPEC §12.1; S142, shell.md,
/// The agent's live terminal; agents.terminal and agents.sizedTerminal),
/// and a new subscription's sign-in's (S351; machine.signInSubscription): its size
/// first, then its output from its current screen on, a new size before
/// the output drawn at it, and its end last when its program ends.
abstract class TerminalEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  TerminalEvent._({
    required this.kind,
    this.cols,
    this.rows,
    this.narrow,
    this.bytes,
    this.reason,
    this.exitCode,
    this.endedAt,
  });

  factory TerminalEvent({
    required _i5t9o106.TerminalEventKind kind,
    int? cols,
    int? rows,
    bool? narrow,
    _idt.ByteData? bytes,
    String? reason,
    int? exitCode,
    DateTime? endedAt,
  }) = _TerminalEventImpl;

  factory TerminalEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return TerminalEvent(
      kind: _i5t9o106.TerminalEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      cols: jsonSerialization['cols'] as int?,
      rows: jsonSerialization['rows'] as int?,
      narrow: jsonSerialization['narrow'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['narrow']),
      bytes: jsonSerialization['bytes'] == null
          ? null
          : _isc.ByteDataJsonExtension.fromJson(jsonSerialization['bytes']),
      reason: jsonSerialization['reason'] as String?,
      exitCode: jsonSerialization['exitCode'] as int?,
      endedAt: jsonSerialization['endedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['endedAt']),
    );
  }

  _i5t9o106.TerminalEventKind kind;

  /// size: its width and height in cells, which the output after it is
  /// drawn at.
  int? cols;

  int? rows;

  /// size: whether it's narrower than its screen's readers need
  /// (readersColumns, S228): the app says so.
  bool? narrow;

  /// output: the bytes for a terminal emulator, as its program printed
  /// them, colours and all. The first paints its screen; one that starts
  /// with CAN (0x18) paints it whole again, in place of what a slow app
  /// missed.
  _idt.ByteData? bytes;

  /// ended: why, as hc says it (`exited`, `killed`), and its exit code.
  String? reason;

  int? exitCode;

  /// ended: when, as hc keeps it, of a program that ended before this watch
  /// opened (A627); null for one that ends while it's watched, now.
  DateTime? endedAt;

  /// Returns a shallow copy of this [TerminalEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  TerminalEvent copyWith({
    _i5t9o106.TerminalEventKind? kind,
    int? cols,
    int? rows,
    bool? narrow,
    _idt.ByteData? bytes,
    String? reason,
    int? exitCode,
    DateTime? endedAt = const _isc.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'TerminalEvent',
      'kind': kind.toJson(),
      if (cols != null) 'cols': cols,
      if (rows != null) 'rows': rows,
      if (narrow != null) 'narrow': narrow,
      if (bytes != null) 'bytes': bytes?.toJson(),
      if (reason != null) 'reason': reason,
      if (exitCode != null) 'exitCode': exitCode,
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'TerminalEvent',
      'kind': kind.toJson(),
      if (cols != null) 'cols': cols,
      if (rows != null) 'rows': rows,
      if (narrow != null) 'narrow': narrow,
      if (bytes != null) 'bytes': bytes?.toJson(),
      if (reason != null) 'reason': reason,
      if (exitCode != null) 'exitCode': exitCode,
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _TerminalEventImpl extends TerminalEvent {
  _TerminalEventImpl({
    required _i5t9o106.TerminalEventKind kind,
    int? cols,
    int? rows,
    bool? narrow,
    _idt.ByteData? bytes,
    String? reason,
    int? exitCode,
    DateTime? endedAt,
  }) : super._(
         kind: kind,
         cols: cols,
         rows: rows,
         narrow: narrow,
         bytes: bytes,
         reason: reason,
         exitCode: exitCode,
         endedAt: endedAt,
       );

  /// Returns a shallow copy of this [TerminalEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  TerminalEvent copyWith({
    _i5t9o106.TerminalEventKind? kind,
    Object? cols = _Undefined,
    Object? rows = _Undefined,
    Object? narrow = _Undefined,
    Object? bytes = _Undefined,
    Object? reason = _Undefined,
    Object? exitCode = _Undefined,
    DateTime? endedAt = const _isc.$UndefinedDateTime(),
  }) {
    return TerminalEvent(
      kind: kind ?? this.kind,
      cols: cols is int? ? cols : this.cols,
      rows: rows is int? ? rows : this.rows,
      narrow: narrow is bool? ? narrow : this.narrow,
      bytes: bytes is _idt.ByteData? ? bytes : this.bytes?.clone(),
      reason: reason is String? ? reason : this.reason,
      exitCode: exitCode is int? ? exitCode : this.exitCode,
      endedAt: endedAt is _isc.UndefinedSentinel ? this.endedAt : endedAt,
    );
  }
}
