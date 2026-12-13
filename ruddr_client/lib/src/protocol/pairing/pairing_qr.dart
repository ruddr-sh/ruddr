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

/// What a paired app's Pair a phone panel shows in its QR (S448;
/// phone.md, On your own Wi-Fi), the addresses aside, which the Windows
/// app reads itself: a code a paired app made, when it stops pairing, and
/// how the phone reaches this server and knows it.
abstract class PairingQr
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PairingQr._({
    required this.code,
    required this.endsAt,
    this.port,
    this.key,
    required this.name,
  });

  factory PairingQr({
    required String code,
    required DateTime endsAt,
    int? port,
    String? key,
    required String name,
  }) = _PairingQrImpl;

  factory PairingQr.fromJson(Map<String, dynamic> jsonSerialization) {
    return PairingQr(
      code: jsonSerialization['code'] as String,
      endsAt: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['endsAt']),
      port: jsonSerialization['port'] as int?,
      key: jsonSerialization['key'] as String?,
      name: jsonSerialization['name'] as String,
    );
  }

  /// The code, as `8Q3-M7T`.
  String code;

  /// When it stops pairing, five minutes after it was made.
  DateTime endsAt;

  /// The port of the server's Wi-Fi listener (SPEC §14), which Ruddr's
  /// Windows app listens on too; null where the server runs none, as a
  /// development run without one named.
  int? port;

  /// The SHA-256 of the listener's certificate, in hex: the key the phone
  /// pins its https to. Null where the server runs no listener.
  String? key;

  /// The machine's name, as the phone calls this PC (Machine.name).
  String name;

  /// Returns a shallow copy of this [PairingQr]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  PairingQr copyWith({
    String? code,
    DateTime? endsAt,
    int? port,
    String? key,
    String? name,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PairingQr',
      'code': code,
      'endsAt': endsAt.toJson(),
      if (port != null) 'port': port,
      if (key != null) 'key': key,
      'name': name,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PairingQr',
      'code': code,
      'endsAt': endsAt.toJson(),
      if (port != null) 'port': port,
      if (key != null) 'key': key,
      'name': name,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _PairingQrImpl extends PairingQr {
  _PairingQrImpl({
    required String code,
    required DateTime endsAt,
    int? port,
    String? key,
    required String name,
  }) : super._(
         code: code,
         endsAt: endsAt,
         port: port,
         key: key,
         name: name,
       );

  /// Returns a shallow copy of this [PairingQr]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PairingQr copyWith({
    String? code,
    DateTime? endsAt,
    Object? port = _Undefined,
    Object? key = _Undefined,
    String? name,
  }) {
    return PairingQr(
      code: code ?? this.code,
      endsAt: endsAt ?? this.endsAt,
      port: port is int? ? port : this.port,
      key: key is String? ? key : this.key,
      name: name ?? this.name,
    );
  }
}
