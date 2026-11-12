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

/// How a decision is answered (decisions.md, The CLI; quiet.md, A check).
enum DecisionKind implements _isc.SerializableModel {
  /// One option, of those lettered A, B…
  one,

  /// Any of the options, numbered 1, 2… (`--several`).
  several,

  /// A check: it has no options, and its one answer is Done, or Approve
  /// for a go (`--check`, `--answer`; S86).
  check,
  unknown;

  static DecisionKind fromJson(String name) {
    switch (name) {
      case 'one':
        return DecisionKind.one;
      case 'several':
        return DecisionKind.several;
      case 'check':
        return DecisionKind.check;
      case 'unknown':
        return DecisionKind.unknown;
      default:
        return DecisionKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
