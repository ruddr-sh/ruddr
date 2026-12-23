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

/// A paired phone, as Pair a phone's panel lists it on your desktop (S574;
/// phone.md, On your own Wi-Fi).
abstract class PairedPhone
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PairedPhone._({
    required this.id,
    required this.platform,
    this.model,
    required this.here,
    this.lastHereAt,
  });

  factory PairedPhone({
    required int id,
    required _i8jthai3.DevicePlatform platform,
    String? model,
    required bool here,
    DateTime? lastHereAt,
  }) = _PairedPhoneImpl;

  factory PairedPhone.fromJson(Map<String, dynamic> jsonSerialization) {
    return PairedPhone(
      id: jsonSerialization['id'] as int,
      platform: _i8jthai3.DevicePlatform.fromJson(
        (jsonSerialization['platform'] as String),
      ),
      model: jsonSerialization['model'] as String?,
      here: _isc.BoolJsonExtension.fromJson(jsonSerialization['here']),
      lastHereAt: jsonSerialization['lastHereAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['lastHereAt'],
            ),
    );
  }

  /// What `pairing.unpair` ends it by, its paired app's id.
  int id;

  /// What it runs on, as it said when it claimed.
  _i8jthai3.DevicePlatform platform;

  /// Its model, as `Pixel 9`; null until its app tells it.
  String? model;

  /// Whether it's here now: its app holds the pairing's watch open.
  bool here;

  /// When it was last here; null for one paired before the server kept it
  /// that hasn't been here since.
  DateTime? lastHereAt;

  /// Returns a shallow copy of this [PairedPhone]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  PairedPhone copyWith({
    int? id,
    _i8jthai3.DevicePlatform? platform,
    String? model,
    bool? here,
    DateTime? lastHereAt = const _isc.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PairedPhone',
      'id': id,
      'platform': platform.toJson(),
      if (model != null) 'model': model,
      'here': here,
      if (lastHereAt != null) 'lastHereAt': lastHereAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PairedPhone',
      'id': id,
      'platform': platform.toJson(),
      if (model != null) 'model': model,
      'here': here,
      if (lastHereAt != null) 'lastHereAt': lastHereAt?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _PairedPhoneImpl extends PairedPhone {
  _PairedPhoneImpl({
    required int id,
    required _i8jthai3.DevicePlatform platform,
    String? model,
    required bool here,
    DateTime? lastHereAt,
  }) : super._(
         id: id,
         platform: platform,
         model: model,
         here: here,
         lastHereAt: lastHereAt,
       );

  /// Returns a shallow copy of this [PairedPhone]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PairedPhone copyWith({
    int? id,
    _i8jthai3.DevicePlatform? platform,
    Object? model = _Undefined,
    bool? here,
    DateTime? lastHereAt = const _isc.$UndefinedDateTime(),
  }) {
    return PairedPhone(
      id: id ?? this.id,
      platform: platform ?? this.platform,
      model: model is String? ? model : this.model,
      here: here ?? this.here,
      lastHereAt: lastHereAt is _isc.UndefinedSentinel
          ? this.lastHereAt
          : lastHereAt,
    );
  }
}
