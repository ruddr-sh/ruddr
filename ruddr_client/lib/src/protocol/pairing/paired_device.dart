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
import '../calls/device_platform.dart' as _i8jthai3;
import '../pairing/pairing_way.dart' as _irc0ls7y;

/// An app paired with this server (S269; platform.md, Answering as you):
/// the SHA-256 of the token it was given at pairing, never the token, which
/// the app keeps in its own keychain and sends with each call. A call in
/// your voice is taken only with a token one of these rows holds.
abstract class PairedDevice
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PairedDevice._({
    this.id,
    required this.tokenHash,
    required this.way,
    required this.platform,
    required this.pairedAt,
    this.endpointId,
  });

  factory PairedDevice({
    int? id,
    required String tokenHash,
    required _irc0ls7y.PairingWay way,
    required _i8jthai3.DevicePlatform platform,
    required DateTime pairedAt,
    String? endpointId,
  }) = _PairedDeviceImpl;

  factory PairedDevice.fromJson(Map<String, dynamic> jsonSerialization) {
    return PairedDevice(
      id: jsonSerialization['id'] as int?,
      tokenHash: jsonSerialization['tokenHash'] as String,
      way: _irc0ls7y.PairingWay.fromJson((jsonSerialization['way'] as String)),
      platform: _i8jthai3.DevicePlatform.fromJson(
        (jsonSerialization['platform'] as String),
      ),
      pairedAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['pairedAt'],
      ),
      endpointId: jsonSerialization['endpointId'] as String?,
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  /// Its token's SHA-256, in hex.
  String tokenHash;

  /// How it was paired.
  _irc0ls7y.PairingWay way;

  /// What its app runs on, as it said when it claimed.
  _i8jthai3.DevicePlatform platform;

  DateTime pairedAt;

  /// Its EndpointId, as it said when it claimed (S477; anywhere.md, How
  /// the two meet): its own Anywhere key's Ed25519 public key, as
  /// base64url, which a phone has and a desktop doesn't. Null for one
  /// that named none.
  String? endpointId;

  /// Returns a shallow copy of this [PairedDevice]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  PairedDevice copyWith({
    int? id,
    String? tokenHash,
    _irc0ls7y.PairingWay? way,
    _i8jthai3.DevicePlatform? platform,
    DateTime? pairedAt,
    String? endpointId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PairedDevice',
      if (id != null) 'id': id,
      'tokenHash': tokenHash,
      'way': way.toJson(),
      'platform': platform.toJson(),
      'pairedAt': pairedAt.toJson(),
      if (endpointId != null) 'endpointId': endpointId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PairedDevice',
      if (id != null) 'id': id,
      'tokenHash': tokenHash,
      'way': way.toJson(),
      'platform': platform.toJson(),
      'pairedAt': pairedAt.toJson(),
      if (endpointId != null) 'endpointId': endpointId,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _PairedDeviceImpl extends PairedDevice {
  _PairedDeviceImpl({
    int? id,
    required String tokenHash,
    required _irc0ls7y.PairingWay way,
    required _i8jthai3.DevicePlatform platform,
    required DateTime pairedAt,
    String? endpointId,
  }) : super._(
         id: id,
         tokenHash: tokenHash,
         way: way,
         platform: platform,
         pairedAt: pairedAt,
         endpointId: endpointId,
       );

  /// Returns a shallow copy of this [PairedDevice]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PairedDevice copyWith({
    Object? id = _Undefined,
    String? tokenHash,
    _irc0ls7y.PairingWay? way,
    _i8jthai3.DevicePlatform? platform,
    DateTime? pairedAt,
    Object? endpointId = _Undefined,
  }) {
    return PairedDevice(
      id: id is int? ? id : this.id,
      tokenHash: tokenHash ?? this.tokenHash,
      way: way ?? this.way,
      platform: platform ?? this.platform,
      pairedAt: pairedAt ?? this.pairedAt,
      endpointId: endpointId is String? ? endpointId : this.endpointId,
    );
  }
}
