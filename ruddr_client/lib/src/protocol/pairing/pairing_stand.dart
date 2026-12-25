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

/// Where an app stands with this server's pairing (S269; platform.md,
/// Answering as you): `paired`, the token it calls with is a paired app's;
/// else how it can pair. `open`: no app holds the open claim, which a
/// desktop takes at once. `waiting`: a phone, which pairs with a code a
/// paired app made, as Pair a phone's QR carries.
/// `held`: another holds the claim it would make, the open claim for a
/// desktop, its push target for a phone: Pair this app, on the server's own
/// computer (`PairingState.pairsHere`), pairs a desktop in its place, and
/// `ruddr pairing reset`, in your own terminal, clears every pairing.
enum PairingStand implements _isc.SerializableModel {
  paired,
  open,
  waiting,
  held,
  unknown;

  static PairingStand fromJson(String name) {
    switch (name) {
      case 'paired':
        return PairingStand.paired;
      case 'open':
        return PairingStand.open;
      case 'waiting':
        return PairingStand.waiting;
      case 'held':
        return PairingStand.held;
      case 'unknown':
        return PairingStand.unknown;
      default:
        return PairingStand.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
