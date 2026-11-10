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

/// What became of an Allow? that went (S31): the answer its agent took,
/// or none.
enum ApprovalEnd implements _isc.SerializableModel {
  /// The agent took Allow: the hook's ack named it, or terminal.keys
  /// returned for the Enter pressed on Claude's own dialog.
  allowed,

  /// The agent took Deny: the hook's ack, or the dialog's Esc.
  denied,

  /// It went with no answer the agent took: the hook gave up, the agent
  /// moved on (an answer in its TUI, an interrupt), its terminal ended, or
  /// the dialog went before its key had.
  noAnswer,
  unknown;

  static ApprovalEnd fromJson(String name) {
    switch (name) {
      case 'allowed':
        return ApprovalEnd.allowed;
      case 'denied':
        return ApprovalEnd.denied;
      case 'noAnswer':
        return ApprovalEnd.noAnswer;
      case 'unknown':
        return ApprovalEnd.unknown;
      default:
        return ApprovalEnd.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
