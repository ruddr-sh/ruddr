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

/// What an agent runs on (picker.md): one of its agent's models, by the
/// name its card shows (`Opus`, `terra`), its version the server's
/// settings' (config/models.yaml), or the id a role's file or its session
/// names when no listed model is it; and an effort (`high`).
@_is.immutable
abstract class RunsOn
    implements _is.SerializableModel, _is.ProtocolSerialization {
  const RunsOn._({
    this.id,
    required this.model,
    required this.effort,
    this.tab,
  });

  const factory RunsOn({
    String? id,
    required String model,
    required String effort,
    String? tab,
  }) = _RunsOnImpl;

  factory RunsOn.fromJson(Map<String, dynamic> jsonSerialization) {
    return RunsOn(
      id: jsonSerialization['id'] as String?,
      model: jsonSerialization['model'] as String,
      effort: jsonSerialization['effort'] as String,
      tab: jsonSerialization['tab'] as String?,
    );
  }

  final String model;

  final String effort;

  /// The id of the model it is, against its agent's lists as they stand
  /// ([ModelLists.modelIdOf]): a model is its id (L428), so a card marks
  /// and a pick compares by it, never by [model], its label. Null from a
  /// server before L428, whose app compares by [model].
  final String? id;

  /// For your pick, the tab it stood for as you made it (S568;
  /// ModelLists.tabOf): the main model named with no version whose latest
  /// it was then, which its chat follows once its agent takes it, though
  /// that tab's latest moved meanwhile; null for any other model, which
  /// its chat holds to. Kept with the pick that waits, by the server
  /// alone.
  final String? tab;

  /// Returns a shallow copy of this [RunsOn]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  RunsOn copyWith({
    String? id,
    String? model,
    String? effort,
    String? tab,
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
                other.effort == effort) &&
            (identical(
                  other.tab,
                  tab,
                ) ||
                other.tab == tab);
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      id,
      model,
      effort,
      tab,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'RunsOn',
      if (id != null) 'id': id,
      'model': model,
      'effort': effort,
      if (tab != null) 'tab': tab,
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
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _RunsOnImpl extends RunsOn {
  const _RunsOnImpl({
    String? id,
    required String model,
    required String effort,
    String? tab,
  }) : super._(
         id: id,
         model: model,
         effort: effort,
         tab: tab,
       );

  /// Returns a shallow copy of this [RunsOn]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  RunsOn copyWith({
    Object? id = _Undefined,
    String? model,
    String? effort,
    Object? tab = _Undefined,
  }) {
    return RunsOn(
      id: id is String? ? id : this.id,
      model: model ?? this.model,
      effort: effort ?? this.effort,
      tab: tab is String? ? tab : this.tab,
    );
  }
}
