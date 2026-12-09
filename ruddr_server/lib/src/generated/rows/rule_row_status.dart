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
import 'package:serverpod/serverpod.dart' as _is;

/// Where a settled rule's row stands (S372; checks.md, 1 · A settled
/// rule stays open until it's built): open, with no unit; building, a
/// unit's brief naming it in its `Builds:` line; landed, that unit landed,
/// for the navigator to check; built, a gap, or changed on purpose, as the
/// navigator found it.
enum RuleRowStatus implements _is.SerializableModel {
  open,
  building,
  landed,
  built,
  gap,
  changed;

  static RuleRowStatus fromJson(String name) {
    switch (name) {
      case 'open':
        return RuleRowStatus.open;
      case 'building':
        return RuleRowStatus.building;
      case 'landed':
        return RuleRowStatus.landed;
      case 'built':
        return RuleRowStatus.built;
      case 'gap':
        return RuleRowStatus.gap;
      case 'changed':
        return RuleRowStatus.changed;
      default:
        return RuleRowStatus.open;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
