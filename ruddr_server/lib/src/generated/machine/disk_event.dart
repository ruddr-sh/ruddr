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
import '../machine/disk_event_kind.dart' as _iq7z680s;
import '../machine/disk_reading.dart' as _i2fl7vtu;

/// The disk's stream's one envelope (SPEC §12.1; machine.watchDisk): the
/// last reading of where the disk goes, first, then each new one (S144),
/// each saying whether a measure runs (S363).
abstract class DiskEvent
    implements _is.SerializableModel, _is.ProtocolSerialization {
  DiskEvent._({
    required this.kind,
    this.disk,
    this.measuring,
  });

  factory DiskEvent({
    required _iq7z680s.DiskEventKind kind,
    _i2fl7vtu.DiskReading? disk,
    bool? measuring,
  }) = _DiskEventImpl;

  factory DiskEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return DiskEvent(
      kind: _iq7z680s.DiskEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      disk: jsonSerialization['disk'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_i2fl7vtu.DiskReading>(
              jsonSerialization['disk'],
            ),
      measuring: jsonSerialization['measuring'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['measuring']),
    );
  }

  _iq7z680s.DiskEventKind kind;

  _i2fl7vtu.DiskReading? disk;

  /// Whether a measure runs now, whatever started it: ↻, the hour's, or
  /// Disk opened on an old reading (S363; machine.md, Where it's kept).
  /// True from its start, told with the last reading, until it ends, its
  /// event false, with its reading, or the last one when it failed. Null
  /// from a server before S363.
  bool? measuring;

  /// Returns a shallow copy of this [DiskEvent]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  DiskEvent copyWith({
    _iq7z680s.DiskEventKind? kind,
    _i2fl7vtu.DiskReading? disk = const _UndefinedDiskEvent$disk(),
    bool? measuring,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'DiskEvent',
      'kind': kind.toJson(),
      if (disk != null) 'disk': disk?.toJson(),
      if (measuring != null) 'measuring': measuring,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'DiskEvent',
      'kind': kind.toJson(),
      if (disk != null) 'disk': disk?.toJsonForProtocol(),
      if (measuring != null) 'measuring': measuring,
    };
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedDiskEvent$disk extends _is.UndefinedSentinel
    implements _i2fl7vtu.DiskReading {
  const _UndefinedDiskEvent$disk();
}

class _DiskEventImpl extends DiskEvent {
  _DiskEventImpl({
    required _iq7z680s.DiskEventKind kind,
    _i2fl7vtu.DiskReading? disk,
    bool? measuring,
  }) : super._(
         kind: kind,
         disk: disk,
         measuring: measuring,
       );

  /// Returns a shallow copy of this [DiskEvent]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  DiskEvent copyWith({
    _iq7z680s.DiskEventKind? kind,
    _i2fl7vtu.DiskReading? disk = const _UndefinedDiskEvent$disk(),
    Object? measuring = _Undefined,
  }) {
    return DiskEvent(
      kind: kind ?? this.kind,
      disk: disk is _is.UndefinedSentinel ? this.disk?.copyWith() : disk,
      measuring: measuring is bool? ? measuring : this.measuring,
    );
  }
}
