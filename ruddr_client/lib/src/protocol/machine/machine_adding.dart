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

/// What Ruddr adds to this machine now, or couldn't add (S580; startup.md,
/// The first minutes): hc, or an agent's own program, with its maker's own
/// installer, one at a time (`machine.add`).
abstract class MachineAdding
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  MachineAdding._({
    required this.what,
    this.failed,
    this.attempt,
  });

  factory MachineAdding({
    required String what,
    String? failed,
    int? attempt,
  }) = _MachineAddingImpl;

  factory MachineAdding.fromJson(Map<String, dynamic> jsonSerialization) {
    return MachineAdding(
      what: jsonSerialization['what'] as String,
      failed: jsonSerialization['failed'] as String?,
      attempt: jsonSerialization['attempt'] as int?,
    );
  }

  /// What it adds, as Machine's `missing` names it: `hc`, or an agent's
  /// own program, such as `claude` or `agy`.
  String what;

  /// That it didn't go in, and what to do then, its installer's own last words
  /// in the server's log (S839); null while it's under way. `machine.add` of
  /// [what] tries again.
  String? failed;

  /// Which try of [what] it is, in the server's run, from 1, under way
  /// and failed alike, so a failure in the same words as the one tried
  /// again is new to the app; null from a server before it.
  int? attempt;

  /// Returns a shallow copy of this [MachineAdding]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  MachineAdding copyWith({
    String? what,
    String? failed,
    int? attempt,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'MachineAdding',
      'what': what,
      if (failed != null) 'failed': failed,
      if (attempt != null) 'attempt': attempt,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'MachineAdding',
      'what': what,
      if (failed != null) 'failed': failed,
      if (attempt != null) 'attempt': attempt,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _MachineAddingImpl extends MachineAdding {
  _MachineAddingImpl({
    required String what,
    String? failed,
    int? attempt,
  }) : super._(
         what: what,
         failed: failed,
         attempt: attempt,
       );

  /// Returns a shallow copy of this [MachineAdding]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  MachineAdding copyWith({
    String? what,
    Object? failed = _Undefined,
    Object? attempt = _Undefined,
  }) {
    return MachineAdding(
      what: what ?? this.what,
      failed: failed is String? ? failed : this.failed,
      attempt: attempt is int? ? attempt : this.attempt,
    );
  }
}
