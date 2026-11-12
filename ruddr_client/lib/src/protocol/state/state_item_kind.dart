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

/// What an item of a chat's state is (design page 8, What the agent
/// writes; quiet.md, The state).
enum StateItemKind implements _isc.SerializableModel {
  /// `now`, the headline.
  headline,

  /// A feature: its steps, and the one it's at.
  feature,

  /// A fix: a stage, and no steps. A block of `ruddr state set` is one,
  /// with no stage until a `ruddr state item` names it.
  fix,

  /// A fact of the routine, which the agent keeps current rather than
  /// works on: its label, as `Released`, and its value as its line.
  fact,

  /// A flag for you: a case you'd rarely meet, left as it is.
  flag,
  unknown;

  static StateItemKind fromJson(String name) {
    switch (name) {
      case 'headline':
        return StateItemKind.headline;
      case 'feature':
        return StateItemKind.feature;
      case 'fix':
        return StateItemKind.fix;
      case 'fact':
        return StateItemKind.fact;
      case 'flag':
        return StateItemKind.flag;
      case 'unknown':
        return StateItemKind.unknown;
      default:
        return StateItemKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
