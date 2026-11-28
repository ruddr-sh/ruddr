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

/// Where a land stands (S164; S80): queued behind the lands before it,
/// its check running, its commit and what follows it running, or ended,
/// landed or failed, or split, its check failed, into two lands of its
/// halves (S227).
enum LandPhase implements _is.SerializableModel {
  queued,
  checking,
  committing,
  landed,
  failed,
  split;

  static LandPhase fromJson(String name) {
    switch (name) {
      case 'queued':
        return LandPhase.queued;
      case 'checking':
        return LandPhase.checking;
      case 'committing':
        return LandPhase.committing;
      case 'landed':
        return LandPhase.landed;
      case 'failed':
        return LandPhase.failed;
      case 'split':
        return LandPhase.split;
      default:
        return LandPhase.queued;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
