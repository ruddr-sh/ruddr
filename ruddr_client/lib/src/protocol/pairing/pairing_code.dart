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

/// A code that pairs an app once (S269): its SHA-256 alone, never the
/// code. One the server pushed to a phone's push target, `device`, before
/// codes stopped being pushed (S449), lasts until it's claimed or the
/// pairing is reset; one a paired app made lasts until `expiresAt`.
abstract class PairingCode
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PairingCode._({
    this.id,
    required this.codeHash,
    this.deviceId,
    this.expiresAt,
  });

  factory PairingCode({
    int? id,
    required String codeHash,
    int? deviceId,
    DateTime? expiresAt,
  }) = _PairingCodeImpl;

  factory PairingCode.fromJson(Map<String, dynamic> jsonSerialization) {
    return PairingCode(
      id: jsonSerialization['id'] as int?,
      codeHash: jsonSerialization['codeHash'] as String,
      deviceId: jsonSerialization['deviceId'] as int?,
      expiresAt: jsonSerialization['expiresAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['expiresAt']),
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  /// The code's SHA-256, in hex.
  String codeHash;

  /// The push target it was pushed to (Device's id); null for one a paired
  /// app made.
  int? deviceId;

  /// When it stops pairing; null for a pushed one.
  DateTime? expiresAt;

  /// Returns a shallow copy of this [PairingCode]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  PairingCode copyWith({
    int? id,
    String? codeHash,
    int? deviceId,
    DateTime? expiresAt = const _isc.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PairingCode',
      if (id != null) 'id': id,
      'codeHash': codeHash,
      if (deviceId != null) 'deviceId': deviceId,
      if (expiresAt != null) 'expiresAt': expiresAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PairingCode',
      if (id != null) 'id': id,
      'codeHash': codeHash,
      if (deviceId != null) 'deviceId': deviceId,
      if (expiresAt != null) 'expiresAt': expiresAt?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _PairingCodeImpl extends PairingCode {
  _PairingCodeImpl({
    int? id,
    required String codeHash,
    int? deviceId,
    DateTime? expiresAt,
  }) : super._(
         id: id,
         codeHash: codeHash,
         deviceId: deviceId,
         expiresAt: expiresAt,
       );

  /// Returns a shallow copy of this [PairingCode]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PairingCode copyWith({
    Object? id = _Undefined,
    String? codeHash,
    Object? deviceId = _Undefined,
    DateTime? expiresAt = const _isc.$UndefinedDateTime(),
  }) {
    return PairingCode(
      id: id is int? ? id : this.id,
      codeHash: codeHash ?? this.codeHash,
      deviceId: deviceId is int? ? deviceId : this.deviceId,
      expiresAt: expiresAt is _isc.UndefinedSentinel
          ? this.expiresAt
          : expiresAt,
    );
  }
}
