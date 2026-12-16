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

/// How an app was paired (S269; platform.md, Answering as you): `open`, the
/// first app to claim with no code while no app had, a desktop's; `pushed`,
/// a phone by the code the server pushed to it alone, before codes stopped
/// being pushed (S449); `code`, by a code a paired app made.
enum PairingWay implements _isc.SerializableModel {
  open,
  pushed,
  code,
  unknown;

  static PairingWay fromJson(String name) {
    switch (name) {
      case 'open':
        return PairingWay.open;
      case 'pushed':
        return PairingWay.pushed;
      case 'code':
        return PairingWay.code;
      case 'unknown':
        return PairingWay.unknown;
      default:
        return PairingWay.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
