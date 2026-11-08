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

/// What bringing a session in did (SPEC §8.5).
enum BringInOutcome implements _isc.SerializableModel {
  /// A new chat resumes it.
  broughtIn,

  /// The chat that holds it runs its agent already: nothing else was done.
  alreadyIn,

  /// The chat's launch, which hc never answered and shows nothing of, went
  /// again, in that chat.
  replayed,
  unknown;

  static BringInOutcome fromJson(String name) {
    switch (name) {
      case 'broughtIn':
        return BringInOutcome.broughtIn;
      case 'alreadyIn':
        return BringInOutcome.alreadyIn;
      case 'replayed':
        return BringInOutcome.replayed;
      case 'unknown':
        return BringInOutcome.unknown;
      default:
        return BringInOutcome.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
