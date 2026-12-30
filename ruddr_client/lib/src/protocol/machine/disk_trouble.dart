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
import '../machine/disk_trouble_kind.dart' as _il4jk1ms;

/// What's wrong with your PC's disk (S749; loading.md, A disk that takes no
/// writes): on the machine's stream while it lasts, and once it's over in
/// each chat something was lost in. The words are the client library's
/// (disk_words.dart).
@_isc.immutable
abstract class DiskTrouble
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  const DiskTrouble._({
    required this.kind,
    this.since,
    this.until,
    this.drive,
    this.left,
    this.growsHere,
  });

  const factory DiskTrouble({
    required _il4jk1ms.DiskTroubleKind kind,
    DateTime? since,
    DateTime? until,
    String? drive,
    int? left,
    bool? growsHere,
  }) = _DiskTroubleImpl;

  factory DiskTrouble.fromJson(Map<String, dynamic> jsonSerialization) {
    return DiskTrouble(
      kind: _il4jk1ms.DiskTroubleKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      since: jsonSerialization['since'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['since']),
      until: jsonSerialization['until'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['until']),
      drive: jsonSerialization['drive'] as String?,
      left: jsonSerialization['left'] as int?,
      growsHere: jsonSerialization['growsHere'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['growsHere']),
    );
  }

  final _il4jk1ms.DiskTroubleKind kind;

  /// When it began, as Ruddr knows: the first of its own writes that failed,
  /// or its first reading of 10 GB left at most.
  final DateTime? since;

  /// When it was over, in a chat's line; null on the machine's stream.
  final DateTime? until;

  /// The drive your agents' work stands on, as its system names it, "C:":
  /// where WSL runs inside Windows, the one WSL's disk grows on. Null while
  /// it isn't read, and in a chat's line.
  final String? drive;

  /// What that drive has left, in bytes; null as [drive] is.
  final int? left;

  /// Whether WSL's disk grows on [drive]; null as [drive] is.
  final bool? growsHere;

  /// Returns a shallow copy of this [DiskTrouble]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  DiskTrouble copyWith({
    _il4jk1ms.DiskTroubleKind? kind,
    DateTime? since = const _isc.$UndefinedDateTime(),
    DateTime? until = const _isc.$UndefinedDateTime(),
    String? drive,
    int? left,
    bool? growsHere,
  });
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is DiskTrouble &&
            (identical(
                  other.kind,
                  kind,
                ) ||
                other.kind == kind) &&
            (identical(
                  other.since,
                  since,
                ) ||
                other.since == since) &&
            (identical(
                  other.until,
                  until,
                ) ||
                other.until == until) &&
            (identical(
                  other.drive,
                  drive,
                ) ||
                other.drive == drive) &&
            (identical(
                  other.left,
                  left,
                ) ||
                other.left == left) &&
            (identical(
                  other.growsHere,
                  growsHere,
                ) ||
                other.growsHere == growsHere);
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      kind,
      since,
      until,
      drive,
      left,
      growsHere,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'DiskTrouble',
      'kind': kind.toJson(),
      if (since != null) 'since': since?.toJson(),
      if (until != null) 'until': until?.toJson(),
      if (drive != null) 'drive': drive,
      if (left != null) 'left': left,
      if (growsHere != null) 'growsHere': growsHere,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'DiskTrouble',
      'kind': kind.toJson(),
      if (since != null) 'since': since?.toJson(),
      if (until != null) 'until': until?.toJson(),
      if (drive != null) 'drive': drive,
      if (left != null) 'left': left,
      if (growsHere != null) 'growsHere': growsHere,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _DiskTroubleImpl extends DiskTrouble {
  const _DiskTroubleImpl({
    required _il4jk1ms.DiskTroubleKind kind,
    DateTime? since,
    DateTime? until,
    String? drive,
    int? left,
    bool? growsHere,
  }) : super._(
         kind: kind,
         since: since,
         until: until,
         drive: drive,
         left: left,
         growsHere: growsHere,
       );

  /// Returns a shallow copy of this [DiskTrouble]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  DiskTrouble copyWith({
    _il4jk1ms.DiskTroubleKind? kind,
    DateTime? since = const _isc.$UndefinedDateTime(),
    DateTime? until = const _isc.$UndefinedDateTime(),
    Object? drive = _Undefined,
    Object? left = _Undefined,
    Object? growsHere = _Undefined,
  }) {
    return DiskTrouble(
      kind: kind ?? this.kind,
      since: since is _isc.UndefinedSentinel ? this.since : since,
      until: until is _isc.UndefinedSentinel ? this.until : until,
      drive: drive is String? ? drive : this.drive,
      left: left is int? ? left : this.left,
      growsHere: growsHere is bool? ? growsHere : this.growsHere,
    );
  }
}
