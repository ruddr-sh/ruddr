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
import '../pairing/pairing_stand.dart' as _ikvv4e5q;

/// Where an app stands with this server's pairing (S269), for its watch.
abstract class PairingState
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PairingState._({required this.stand});

  factory PairingState({required _ikvv4e5q.PairingStand stand}) =
      _PairingStateImpl;

  factory PairingState.fromJson(Map<String, dynamic> jsonSerialization) {
    return PairingState(
      stand: _ikvv4e5q.PairingStand.fromJson(
        (jsonSerialization['stand'] as String),
      ),
    );
  }

  _ikvv4e5q.PairingStand stand;

  /// Returns a shallow copy of this [PairingState]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  PairingState copyWith({_ikvv4e5q.PairingStand? stand});
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PairingState',
      'stand': stand.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PairingState',
      'stand': stand.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _PairingStateImpl extends PairingState {
  _PairingStateImpl({required _ikvv4e5q.PairingStand stand})
    : super._(stand: stand);

  /// Returns a shallow copy of this [PairingState]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PairingState copyWith({_ikvv4e5q.PairingStand? stand}) {
    return PairingState(stand: stand ?? this.stand);
  }
}
