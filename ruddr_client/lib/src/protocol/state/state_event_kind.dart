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

/// What a state event tells.
enum StateEventKind implements _isc.SerializableModel {
  snapshot,
  changed,
  gone,
  seen,

  /// A unit of the chat's team stepped or moved (S102).
  unit,

  /// The land queue of the chat's team changed (S367): a land queued,
  /// started, ended, split or moved.
  lands,

  /// You closed the chat's State panel, on either device (S367).
  closed,
  unknown;

  static StateEventKind fromJson(String name) {
    switch (name) {
      case 'snapshot':
        return StateEventKind.snapshot;
      case 'changed':
        return StateEventKind.changed;
      case 'gone':
        return StateEventKind.gone;
      case 'seen':
        return StateEventKind.seen;
      case 'unit':
        return StateEventKind.unit;
      case 'lands':
        return StateEventKind.lands;
      case 'closed':
        return StateEventKind.closed;
      case 'unknown':
        return StateEventKind.unknown;
      default:
        return StateEventKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
