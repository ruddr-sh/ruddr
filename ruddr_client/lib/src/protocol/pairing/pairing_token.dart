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

/// What a claim answers (S269; S477): the token it pairs the app with,
/// this once, for the app to keep in its own keychain and send with each
/// call, and the server's EndpointId, which a phone checks against the
/// one its pairing's QR names (anywhere.md, How the two meet).
abstract class PairingToken
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PairingToken._({
    required this.token,
    this.endpointId,
  });

  factory PairingToken({
    required String token,
    String? endpointId,
  }) = _PairingTokenImpl;

  factory PairingToken.fromJson(Map<String, dynamic> jsonSerialization) {
    return PairingToken(
      token: jsonSerialization['token'] as String,
      endpointId: jsonSerialization['endpointId'] as String?,
    );
  }

  /// The app's token, which the server keeps only the SHA-256 of.
  String token;

  /// The server's EndpointId, as its pairing's QR names it
  /// (PairingQr.endpointId); null where the server holds no such key.
  String? endpointId;

  /// Returns a shallow copy of this [PairingToken]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  PairingToken copyWith({
    String? token,
    String? endpointId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PairingToken',
      'token': token,
      if (endpointId != null) 'endpointId': endpointId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PairingToken',
      'token': token,
      if (endpointId != null) 'endpointId': endpointId,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _PairingTokenImpl extends PairingToken {
  _PairingTokenImpl({
    required String token,
    String? endpointId,
  }) : super._(
         token: token,
         endpointId: endpointId,
       );

  /// Returns a shallow copy of this [PairingToken]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PairingToken copyWith({
    String? token,
    Object? endpointId = _Undefined,
  }) {
    return PairingToken(
      token: token ?? this.token,
      endpointId: endpointId is String? ? endpointId : this.endpointId,
    );
  }
}
