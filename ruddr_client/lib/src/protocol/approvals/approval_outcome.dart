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

/// What became of an answer (SPEC §10).
enum ApprovalOutcome implements _isc.SerializableModel {
  /// The agent took it: the hook's ack named it, or the dialog's key went in.
  done,

  /// Too late: the hook gave up, the ask went, or the dialog moved on.
  expired,

  /// Another answer came first; [ApprovalAnswer.allow] is that one.
  alreadyAnswered,

  /// The reply is written and the hook hasn't taken it yet; the chat stream
  /// tells when it does.
  answering,
  unknown;

  static ApprovalOutcome fromJson(String name) {
    switch (name) {
      case 'done':
        return ApprovalOutcome.done;
      case 'expired':
        return ApprovalOutcome.expired;
      case 'alreadyAnswered':
        return ApprovalOutcome.alreadyAnswered;
      case 'answering':
        return ApprovalOutcome.answering;
      case 'unknown':
        return ApprovalOutcome.unknown;
      default:
        return ApprovalOutcome.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
