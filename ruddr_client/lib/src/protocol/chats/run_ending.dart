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

/// How one thing an agent ran beside its turn ended ([RunEnd.how]; S976).
enum RunEnding implements _isc.SerializableModel {
  done,
  failed,
  stopped,

  /// Its agent's program was gone before it ended, as at the PC's restart.
  restart,

  /// It ended, how isn't told.
  unknown;

  static RunEnding fromJson(String name) {
    switch (name) {
      case 'done':
        return RunEnding.done;
      case 'failed':
        return RunEnding.failed;
      case 'stopped':
        return RunEnding.stopped;
      case 'restart':
        return RunEnding.restart;
      case 'unknown':
        return RunEnding.unknown;
      default:
        return RunEnding.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
