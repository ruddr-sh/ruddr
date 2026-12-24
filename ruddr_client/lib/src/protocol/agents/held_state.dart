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

/// Where a waiting message is (SPEC §21, What waits goes in first, once).
enum HeldState implements _isc.SerializableModel {
  /// In the database only: Cancel deletes it.
  waiting,

  /// Marked before hc types it, until hc answers: a lost answer leaves it
  /// so, until it is settled.
  going,

  /// Typed into its agent's box, its Enter not pressed yet: its agent asked
  /// for a permission as it went in, and that Enter waits for its answer
  /// (S661).
  inBox,

  /// Typed, hc answered: kept until the transcript holds it.
  typed;

  static HeldState fromJson(String name) {
    switch (name) {
      case 'waiting':
        return HeldState.waiting;
      case 'going':
        return HeldState.going;
      case 'inBox':
        return HeldState.inBox;
      case 'typed':
        return HeldState.typed;
      default:
        return HeldState.waiting;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
