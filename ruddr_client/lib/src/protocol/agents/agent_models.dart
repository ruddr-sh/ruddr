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
import '../agents/runs_on.dart' as _iqoq7scq;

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
    this.own,
  });

  factory AgentModels({
    required _i36msw6e.AgentKind agent,
    required List<String> models,
    required List<String> efforts,
    _iqoq7scq.RunsOn? own,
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
      own: jsonSerialization['own'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_iqoq7scq.RunsOn>(
              jsonSerialization['own'],
            ),
    );
  }

  _i36msw6e.AgentKind agent;

  List<String> models;

  List<String> efforts;

  /// The agent's own default (S98; picker.md, A new chat, p2): what a
  /// session started with no model or effort named runs on, its model by
  /// its name as the card shows it. Each of the two is what the agent's
  /// own settings name, else what the latest such session first named, as
  /// its own words told the server; null while either is unknown.
  _iqoq7scq.RunsOn? own;

  /// Returns a shallow copy of this [AgentModels]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  AgentModels copyWith({
    _i36msw6e.AgentKind? agent,
    List<String>? models,
    List<String>? efforts,
    _iqoq7scq.RunsOn? own = const _UndefinedAgentModels$own(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AgentModels',
      'agent': agent.toJson(),
      'models': models.toJson(),
      'efforts': efforts.toJson(),
      if (own != null) 'own': own?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'AgentModels',
      'agent': agent.toJson(),
      'models': models.toJson(),
      'efforts': efforts.toJson(),
      if (own != null) 'own': own?.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _UndefinedAgentModels$own extends _isc.UndefinedSentinel
    implements _iqoq7scq.RunsOn {
  const _UndefinedAgentModels$own();
}

class _AgentModelsImpl extends AgentModels {
  _AgentModelsImpl({
    required _i36msw6e.AgentKind agent,
    required List<String> models,
    required List<String> efforts,
    _iqoq7scq.RunsOn? own,
  }) : super._(
         agent: agent,
         models: models,
         efforts: efforts,
         own: own,
       );

  /// Returns a shallow copy of this [AgentModels]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  AgentModels copyWith({
    _i36msw6e.AgentKind? agent,
    List<String>? models,
    List<String>? efforts,
    _iqoq7scq.RunsOn? own = const _UndefinedAgentModels$own(),
  }) {
    return AgentModels(
      agent: agent ?? this.agent,
      models: models ?? this.models.map((e0) => e0).toList(),
      efforts: efforts ?? this.efforts.map((e0) => e0).toList(),
      own: own is _isc.UndefinedSentinel ? this.own?.copyWith() : own,
    );
  }
}
