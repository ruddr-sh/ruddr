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
import 'package:ruddr_client/src/protocol/protocol.dart' as _iiuo4gst;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import '../agents/agent_kind.dart' as _i36msw6e;

/// An agent's models and efforts, as a chat's card lists them to pick
/// (picker.md, The lists; S85's agents.models): the server's settings'
/// (config/models.yaml), in their order, each model by its name, then
/// any model a role's file names that none of them is, by that name.
abstract class AgentModels
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  AgentModels._({
    required this.agent,
    required this.models,
    required this.efforts,
  });

  factory AgentModels({
    required _i36msw6e.AgentKind agent,
    required List<String> models,
    required List<String> efforts,
  }) = _AgentModelsImpl;

  factory AgentModels.fromJson(Map<String, dynamic> jsonSerialization) {
    return AgentModels(
      agent: _i36msw6e.AgentKind.fromJson(
        (jsonSerialization['agent'] as String),
      ),
      models: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['models'],
      ),
      efforts: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['efforts'],
      ),
    );
  }

  _i36msw6e.AgentKind agent;

  List<String> models;

  List<String> efforts;

  /// Returns a shallow copy of this [AgentModels]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  AgentModels copyWith({
    _i36msw6e.AgentKind? agent,
    List<String>? models,
    List<String>? efforts,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AgentModels',
      'agent': agent.toJson(),
      'models': models.toJson(),
      'efforts': efforts.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'AgentModels',
      'agent': agent.toJson(),
      'models': models.toJson(),
      'efforts': efforts.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _AgentModelsImpl extends AgentModels {
  _AgentModelsImpl({
    required _i36msw6e.AgentKind agent,
    required List<String> models,
    required List<String> efforts,
  }) : super._(
         agent: agent,
         models: models,
         efforts: efforts,
       );

  /// Returns a shallow copy of this [AgentModels]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  AgentModels copyWith({
    _i36msw6e.AgentKind? agent,
    List<String>? models,
    List<String>? efforts,
  }) {
    return AgentModels(
      agent: agent ?? this.agent,
      models: models ?? this.models.map((e0) => e0).toList(),
      efforts: efforts ?? this.efforts.map((e0) => e0).toList(),
    );
  }
}
