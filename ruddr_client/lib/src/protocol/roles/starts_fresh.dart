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

/// When a role's agents start fresh (S125, SPEC §19; agents.md, Starts
/// fresh), as its file's `starts-fresh:` says: `never`, as an agent
/// starts, its session resuming as it ran (§8.6); `on-skills-change`, on
/// Codex, where its skills would be typed into it (S45), which reads as
/// never on Claude; or `between-units`, before a unit's first review
/// reaches it, or a unit it starts.
enum StartsFresh implements _isc.SerializableModel {
  never,
  onSkillsChange,
  betweenUnits,
  unknown;

  static StartsFresh fromJson(String name) {
    switch (name) {
      case 'never':
        return StartsFresh.never;
      case 'onSkillsChange':
        return StartsFresh.onSkillsChange;
      case 'betweenUnits':
        return StartsFresh.betweenUnits;
      case 'unknown':
        return StartsFresh.unknown;
      default:
        return StartsFresh.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
