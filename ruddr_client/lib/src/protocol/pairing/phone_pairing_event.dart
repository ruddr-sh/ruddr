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
import '../calls/device_platform.dart' as _i8jthai3;
import '../pairing/pairing_qr.dart' as _ii5tfiqd;
import '../pairing/phone_pairing_event_kind.dart' as _iwy1mqze;

/// The one envelope of `pairing.pairPhone` (S448; SPEC §12.1), the stream
/// a paired app's Pair a phone panel holds while it's open: each code it
/// shows, then the phone that paired.
abstract class PhonePairingEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PhonePairingEvent._({
    required this.kind,
    this.code,
    this.platform,
  });

  factory PhonePairingEvent({
    required _iwy1mqze.PhonePairingEventKind kind,
    _ii5tfiqd.PairingQr? code,
    _i8jthai3.DevicePlatform? platform,
  }) = _PhonePairingEventImpl;

  factory PhonePairingEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return PhonePairingEvent(
      kind: _iwy1mqze.PhonePairingEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      code: jsonSerialization['code'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ii5tfiqd.PairingQr>(
              jsonSerialization['code'],
            ),
      platform: jsonSerialization['platform'] == null
          ? null
          : _i8jthai3.DevicePlatform.fromJson(
              (jsonSerialization['platform'] as String),
            ),
    );
  }

  _iwy1mqze.PhonePairingEventKind kind;

  /// What the panel's QR carries now: with `code`.
  _ii5tfiqd.PairingQr? code;

  /// What the phone that paired runs on: with `paired`.
  _i8jthai3.DevicePlatform? platform;

  /// Returns a shallow copy of this [PhonePairingEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  PhonePairingEvent copyWith({
    _iwy1mqze.PhonePairingEventKind? kind,
    _ii5tfiqd.PairingQr? code = const _UndefinedPhonePairingEvent$code(),
    _i8jthai3.DevicePlatform? platform,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PhonePairingEvent',
      'kind': kind.toJson(),
      if (code != null) 'code': code?.toJson(),
      if (platform != null) 'platform': platform?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PhonePairingEvent',
      'kind': kind.toJson(),
      if (code != null) 'code': code?.toJsonForProtocol(),
      if (platform != null) 'platform': platform?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedPhonePairingEvent$code extends _isc.UndefinedSentinel
    implements _ii5tfiqd.PairingQr {
  const _UndefinedPhonePairingEvent$code();
}

class _PhonePairingEventImpl extends PhonePairingEvent {
  _PhonePairingEventImpl({
    required _iwy1mqze.PhonePairingEventKind kind,
    _ii5tfiqd.PairingQr? code,
    _i8jthai3.DevicePlatform? platform,
  }) : super._(
         kind: kind,
         code: code,
         platform: platform,
       );

  /// Returns a shallow copy of this [PhonePairingEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PhonePairingEvent copyWith({
    _iwy1mqze.PhonePairingEventKind? kind,
    _ii5tfiqd.PairingQr? code = const _UndefinedPhonePairingEvent$code(),
    Object? platform = _Undefined,
  }) {
    return PhonePairingEvent(
      kind: kind ?? this.kind,
      code: code is _isc.UndefinedSentinel ? this.code?.copyWith() : code,
      platform: platform is _i8jthai3.DevicePlatform?
          ? platform
          : this.platform,
    );
  }
}
