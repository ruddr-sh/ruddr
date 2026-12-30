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
@_isc.immutable
abstract class RunsOn
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  const RunsOn._({
    this.id,
    required this.model,
    required this.effort,
  });

  const factory RunsOn({
    String? id,
    required String model,
    required String effort,
  }) = _RunsOnImpl;

  factory RunsOn.fromJson(Map<String, dynamic> jsonSerialization) {
    return RunsOn(
      id: jsonSerialization['id'] as String?,
      model: jsonSerialization['model'] as String,
      effort: jsonSerialization['effort'] as String,
    );
  }

  final String model;

  final String effort;

  /// The id of the model it is, against its agent's lists as they stand
  /// ([ModelLists.modelIdOf]): a model is its id (L428), so a card marks
  /// and a pick compares by it, never by [model], its label. Null from a
  /// server before L428, whose app compares by [model].
  final String? id;

  /// Returns a shallow copy of this [RunsOn]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  RunsOn copyWith({
    String? id,
    String? model,
    String? effort,
  });
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is RunsOn &&
            (identical(
                  other.id,
                  id,
                ) ||
                other.id == id) &&
            (identical(
                  other.model,
                  model,
                ) ||
                other.model == model) &&
            (identical(
                  other.effort,
                  effort,
                ) ||
                other.effort == effort);
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      id,
      model,
      effort,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'RunsOn',
      if (id != null) 'id': id,
      'model': model,
      'effort': effort,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'RunsOn',
      if (id != null) 'id': id,
      'model': model,
      'effort': effort,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _RunsOnImpl extends RunsOn {
  const _RunsOnImpl({
    String? id,
    required String model,
    required String effort,
  }) : super._(
         id: id,
         model: model,
         effort: effort,
       );

  /// Returns a shallow copy of this [RunsOn]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  RunsOn copyWith({
    Object? id = _Undefined,
    String? model,
    String? effort,
  }) {
    return RunsOn(
      id: id is String? ? id : this.id,
      model: model ?? this.model,
      effort: effort ?? this.effort,
    );
  }
}
