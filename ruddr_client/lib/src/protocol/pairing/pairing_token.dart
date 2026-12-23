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

/// What a claim answers (S269; S477): the token it pairs the app with,
/// this once, for the app to keep in its own keychain and send with each
/// call, the server's EndpointId, which a phone checks against the one its
/// pairing's QR names, and where Anywhere's endpoint stands now (S610),
/// which a phone dials first from another network, before it asks
/// ruddr.sh (anywhere.md, How the two meet, What ruddr.sh does).
abstract class PairingToken
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PairingToken._({
    required this.token,
    this.endpointId,
    this.homeRelay,
    this.directs,
  });

  factory PairingToken({
    required String token,
    String? endpointId,
    String? homeRelay,
    List<String>? directs,
  }) = _PairingTokenImpl;

  factory PairingToken.fromJson(Map<String, dynamic> jsonSerialization) {
    return PairingToken(
      token: jsonSerialization['token'] as String,
      endpointId: jsonSerialization['endpointId'] as String?,
      homeRelay: jsonSerialization['homeRelay'] as String?,
      directs: jsonSerialization['directs'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['directs'],
            ),
    );
  }

  /// The app's token, which the server keeps only the SHA-256 of.
  String token;

  /// The server's EndpointId, as its pairing's QR names it
  /// (PairingQr.endpointId); null where the server holds no such key.
  String? endpointId;

  /// The home relay of the server's Anywhere endpoint, its URL as iroh
  /// writes it (S610): null until the endpoint took one, as while it
  /// dials no relay, or where Anywhere doesn't run.
  String? homeRelay;

  /// The direct addresses of the server's Anywhere endpoint, each
  /// `host:port`, as iroh gives them (S610): null while the endpoint
  /// isn't bound, as where Anywhere doesn't run.
  List<String>? directs;

  /// Returns a shallow copy of this [PairingToken]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  PairingToken copyWith({
    String? token,
    String? endpointId,
    String? homeRelay,
    List<String>? directs = const _isc.$UndefinedList<String>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PairingToken',
      'token': token,
      if (endpointId != null) 'endpointId': endpointId,
      if (homeRelay != null) 'homeRelay': homeRelay,
      if (directs != null) 'directs': directs?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PairingToken',
      'token': token,
      if (endpointId != null) 'endpointId': endpointId,
      if (homeRelay != null) 'homeRelay': homeRelay,
      if (directs != null) 'directs': directs?.toJson(),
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
    String? homeRelay,
    List<String>? directs,
  }) : super._(
         token: token,
         endpointId: endpointId,
         homeRelay: homeRelay,
         directs: directs,
       );

  /// Returns a shallow copy of this [PairingToken]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PairingToken copyWith({
    String? token,
    Object? endpointId = _Undefined,
    Object? homeRelay = _Undefined,
    List<String>? directs = const _isc.$UndefinedList<String>(),
  }) {
    return PairingToken(
      token: token ?? this.token,
      endpointId: endpointId is String? ? endpointId : this.endpointId,
      homeRelay: homeRelay is String? ? homeRelay : this.homeRelay,
      directs: directs is _isc.UndefinedSentinel
          ? this.directs?.map((e0) => e0).toList()
          : directs,
    );
  }
}
