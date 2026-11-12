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

/// Whom an open decision waits on (design page 2's round 2; decisions.md):
/// you, or its agent. A settled one waits on no one.
enum DecisionWaitsOn implements _isc.SerializableModel {
  /// You: as it opens, and again once its agent replies to your note or
  /// answer. It sits in Needs you, or under Not blocking.
  you,

  /// Its agent: once you answer it or write a note, until it replies. It
  /// shows as answered, out of Needs you, with your answer when you gave
  /// one; it takes no other answer until the reply.
  agent,
  unknown;

  static DecisionWaitsOn fromJson(String name) {
    switch (name) {
      case 'you':
        return DecisionWaitsOn.you;
      case 'agent':
        return DecisionWaitsOn.agent;
      case 'unknown':
        return DecisionWaitsOn.unknown;
      default:
        return DecisionWaitsOn.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
