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

/// What a call is about (SPEC §24): its item's kind, as its push's `type`
/// names it.
enum CallType implements _isc.SerializableModel {
  /// A decision or a check that waits for you.
  decision,

  /// A turn you started that ended, an output for you.
  finished,

  /// An Allow? card.
  approval,

  /// An agent stopped by a failure.
  stopped,

  /// A reply to your note on a decision that waits.
  reply,

  /// A review's notes that wait for you.
  review,

  /// The inbox's badge growing.
  github,

  /// Your PC's disk takes no writes, is full, or has 10 GB left at most
  /// (S749): your phone's alone, of no chat, its words its push's.
  disk,
  unknown;

  static CallType fromJson(String name) {
    switch (name) {
      case 'decision':
        return CallType.decision;
      case 'finished':
        return CallType.finished;
      case 'approval':
        return CallType.approval;
      case 'stopped':
        return CallType.stopped;
      case 'reply':
        return CallType.reply;
      case 'review':
        return CallType.review;
      case 'github':
        return CallType.github;
      case 'disk':
        return CallType.disk;
      case 'unknown':
        return CallType.unknown;
      default:
        return CallType.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
