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

/// What GitHub marks a line of a check's log as (S970).
enum ReviewCheckMark implements _isc.SerializableModel {
  /// It names the group of the lines after it, down to its [groupEnd].
  group,

  /// A group ends here; it has no words.
  groupEnd,
  error,
  warning,
  notice,
  debug,

  /// A command that a step ran.
  command,

  /// A step of a composite action starts, named by the line's words: the lines
  /// after it are its own, down to its [actionEnd]. Such a step may hold
  /// others.
  action,

  /// It ends here; it has no words.
  actionEnd,
  unknown;

  static ReviewCheckMark fromJson(String name) {
    switch (name) {
      case 'group':
        return ReviewCheckMark.group;
      case 'groupEnd':
        return ReviewCheckMark.groupEnd;
      case 'error':
        return ReviewCheckMark.error;
      case 'warning':
        return ReviewCheckMark.warning;
      case 'notice':
        return ReviewCheckMark.notice;
      case 'debug':
        return ReviewCheckMark.debug;
      case 'command':
        return ReviewCheckMark.command;
      case 'action':
        return ReviewCheckMark.action;
      case 'actionEnd':
        return ReviewCheckMark.actionEnd;
      case 'unknown':
        return ReviewCheckMark.unknown;
      default:
        return ReviewCheckMark.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
