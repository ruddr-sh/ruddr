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

/// How a check of a PR stands (S698).
enum ReviewChecksState implements _isc.SerializableModel {
  /// It failed, timed out or never started: what a PR's row counts as
  /// failed.
  failed,

  /// It was cancelled before it ended (S897): counted apart from what
  /// failed. An app from before it reads one as neutral.
  cancelled,

  /// It runs, or waits its turn.
  running,
  passed,
  skipped,

  /// It ended and is none of those: neutral, stale, or waiting
  /// for someone's action.
  neutral,
  unknown;

  static ReviewChecksState fromJson(String name) {
    switch (name) {
      case 'failed':
        return ReviewChecksState.failed;
      case 'cancelled':
        return ReviewChecksState.cancelled;
      case 'running':
        return ReviewChecksState.running;
      case 'passed':
        return ReviewChecksState.passed;
      case 'skipped':
        return ReviewChecksState.skipped;
      case 'neutral':
        return ReviewChecksState.neutral;
      case 'unknown':
        return ReviewChecksState.unknown;
      default:
        return ReviewChecksState.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
