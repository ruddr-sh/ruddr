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

/// What a test call is (S518): a test, a group, whose title is part of
/// each sentence under it, or a label, a call titled first that holds
/// calls but whose title isn't a clause, as a framework's wrapper is.
enum ReviewTestKind implements _isc.SerializableModel {
  test,
  group,
  label,
  unknown;

  static ReviewTestKind fromJson(String name) {
    switch (name) {
      case 'test':
        return ReviewTestKind.test;
      case 'group':
        return ReviewTestKind.group;
      case 'label':
        return ReviewTestKind.label;
      case 'unknown':
        return ReviewTestKind.unknown;
      default:
        return ReviewTestKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
