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

/// What an agent runs on (picker.md): one of its agent's models, by the
/// name its card shows (`Opus`, `terra`), its version the server's
/// settings' (config/models.yaml), or the id a role's file or its session
/// names when no listed model is it; and an effort (`high`).
abstract class RunsOn
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  RunsOn._({
    required this.model,
    required this.effort,
  });

  factory RunsOn({
    required String model,
    required String effort,
  }) = _RunsOnImpl;

  factory RunsOn.fromJson(Map<String, dynamic> jsonSerialization) {
    return RunsOn(
      model: jsonSerialization['model'] as String,
      effort: jsonSerialization['effort'] as String,
    );
  }

  String model;

  String effort;

  /// Returns a shallow copy of this [RunsOn]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  RunsOn copyWith({
    String? model,
    String? effort,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'RunsOn',
      'model': model,
      'effort': effort,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'RunsOn',
      'model': model,
      'effort': effort,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _RunsOnImpl extends RunsOn {
  _RunsOnImpl({
    required String model,
    required String effort,
  }) : super._(
         model: model,
         effort: effort,
       );

  /// Returns a shallow copy of this [RunsOn]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  RunsOn copyWith({
    String? model,
    String? effort,
  }) {
    return RunsOn(
      model: model ?? this.model,
      effort: effort ?? this.effort,
    );
  }
}
