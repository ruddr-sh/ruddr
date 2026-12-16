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

/// A phone a call is pushed to (SPEC §11, §24): its FCM token, registered
/// through devices.register, until FCM says it's unregistered. No user yet:
/// one comes with sign-in (D18).
abstract class Device
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  Device._({
    this.id,
    required this.platform,
    required this.fcmToken,
    required this.registeredAt,
    this.pairedDeviceId,
    this.noteKey,
  });

  factory Device({
    int? id,
    required _i8jthai3.DevicePlatform platform,
    required String fcmToken,
    required DateTime registeredAt,
    int? pairedDeviceId,
    String? noteKey,
  }) = _DeviceImpl;

  factory Device.fromJson(Map<String, dynamic> jsonSerialization) {
    return Device(
      id: jsonSerialization['id'] as int?,
      platform: _i8jthai3.DevicePlatform.fromJson(
        (jsonSerialization['platform'] as String),
      ),
      fcmToken: jsonSerialization['fcmToken'] as String,
      registeredAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['registeredAt'],
      ),
      pairedDeviceId: jsonSerialization['pairedDeviceId'] as int?,
      noteKey: jsonSerialization['noteKey'] as String?,
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  _i8jthai3.DevicePlatform platform;

  String fcmToken;

  /// When it last registered.
  DateTime registeredAt;

  /// The paired app that registered it (PairedDevice's id, S269); null for
  /// one registered before any pairing, or before the pairing was reset.
  int? pairedDeviceId;

  /// The public half of its phone's note key (S449; SPEC §24): the key
  /// each push, through Anywhere's relay, is sealed to, as unpadded
  /// base64url; null for an app that sends none, which gets no push, and
  /// once the pairing was reset.
  String? noteKey;

  /// Returns a shallow copy of this [Device]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  Device copyWith({
    int? id,
    _i8jthai3.DevicePlatform? platform,
    String? fcmToken,
    DateTime? registeredAt,
    int? pairedDeviceId,
    String? noteKey,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'Device',
      if (id != null) 'id': id,
      'platform': platform.toJson(),
      'fcmToken': fcmToken,
      'registeredAt': registeredAt.toJson(),
      if (pairedDeviceId != null) 'pairedDeviceId': pairedDeviceId,
      if (noteKey != null) 'noteKey': noteKey,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'Device',
      if (id != null) 'id': id,
      'platform': platform.toJson(),
      'fcmToken': fcmToken,
      'registeredAt': registeredAt.toJson(),
      if (pairedDeviceId != null) 'pairedDeviceId': pairedDeviceId,
      if (noteKey != null) 'noteKey': noteKey,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _DeviceImpl extends Device {
  _DeviceImpl({
    int? id,
    required _i8jthai3.DevicePlatform platform,
    required String fcmToken,
    required DateTime registeredAt,
    int? pairedDeviceId,
    String? noteKey,
  }) : super._(
         id: id,
         platform: platform,
         fcmToken: fcmToken,
         registeredAt: registeredAt,
         pairedDeviceId: pairedDeviceId,
         noteKey: noteKey,
       );

  /// Returns a shallow copy of this [Device]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  Device copyWith({
    Object? id = _Undefined,
    _i8jthai3.DevicePlatform? platform,
    String? fcmToken,
    DateTime? registeredAt,
    Object? pairedDeviceId = _Undefined,
    Object? noteKey = _Undefined,
  }) {
    return Device(
      id: id is int? ? id : this.id,
      platform: platform ?? this.platform,
      fcmToken: fcmToken ?? this.fcmToken,
      registeredAt: registeredAt ?? this.registeredAt,
      pairedDeviceId: pairedDeviceId is int?
          ? pairedDeviceId
          : this.pairedDeviceId,
      noteKey: noteKey is String? ? noteKey : this.noteKey,
    );
  }
}
