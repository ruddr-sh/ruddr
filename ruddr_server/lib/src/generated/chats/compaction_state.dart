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

/// Where a compaction the server keeps stands (S165): asked for, frozen
/// with what it types, handed to hc (or being handed), or done, completed
/// or closed. Every compaction from before S165 is done.
enum CompactionState implements _is.SerializableModel {
  asked,
  frozen,
  handing,
  done;

  static CompactionState fromJson(String name) {
    switch (name) {
      case 'asked':
        return CompactionState.asked;
      case 'frozen':
        return CompactionState.frozen;
      case 'handing':
        return CompactionState.handing;
      case 'done':
        return CompactionState.done;
      default:
        throw ArgumentError(
          'Value "$name" cannot be converted to "CompactionState"',
        );
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
