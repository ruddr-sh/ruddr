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

/// Where a decision stands (decisions.md; shell.md, Needs you is what
/// blocks).
enum DecisionState implements _isc.SerializableModel {
  /// Its agent waits for your answer: it sits in Needs you.
  waiting,

  /// Its agent goes on meanwhile: it sits under Not blocking.
  notBlocking,

  /// Its agent settled it on your answer: it takes only notes, replies and
  /// links to commits from now on.
  settled,

  /// Settled, and one of the commits linked to it is on main.
  built,

  /// Its agent took it back, opened by mistake (`ruddr decision withdraw`,
  /// or its page's drop, S83): it waits on no one, and takes no answer,
  /// patch or settle from now on; never one you answered.
  withdrawn,
  unknown;

  static DecisionState fromJson(String name) {
    switch (name) {
      case 'waiting':
        return DecisionState.waiting;
      case 'notBlocking':
        return DecisionState.notBlocking;
      case 'settled':
        return DecisionState.settled;
      case 'built':
        return DecisionState.built;
      case 'withdrawn':
        return DecisionState.withdrawn;
      case 'unknown':
        return DecisionState.unknown;
      default:
        return DecisionState.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
