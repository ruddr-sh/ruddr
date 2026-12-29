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
import '../agents/listed_agent_model.dart' as _i16fh2sw;
import '../agents/runs_on.dart' as _iqoq7scq;

/// An agent's models and efforts, as a chat's card lists them to pick
/// (picker.md, The lists; S85's agents.models): its main models, the
/// tabs, models.yaml's, in its order and by its names, those its agent
/// still lists where its list was read (L274), then any model a role's
/// file names that none of them is, by that name; and the efforts they
/// take, together.
abstract class AgentModels
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  AgentModels._({
    required this.agent,
    required this.models,
    this.ids,
    required this.efforts,
    this.listed,
    this.own,
    this.ownModel,
    this.ownModelId,
  });

  factory AgentModels({
    required _i36msw6e.AgentKind agent,
    required List<String> models,
    List<String>? ids,
    required List<String> efforts,
    List<_i16fh2sw.ListedAgentModel>? listed,
    _iqoq7scq.RunsOn? own,
    String? ownModel,
    String? ownModelId,
  }) = _AgentModelsImpl;

  factory AgentModels.fromJson(Map<String, dynamic> jsonSerialization) {
    return AgentModels(
      agent: _i36msw6e.AgentKind.fromJson(
        (jsonSerialization['agent'] as String),
      ),
      models: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['models'],
      ),
      ids: jsonSerialization['ids'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['ids'],
            ),
      efforts: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['efforts'],
      ),
      listed: jsonSerialization['listed'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_i16fh2sw.ListedAgentModel>>(
              jsonSerialization['listed'],
            ),
      own: jsonSerialization['own'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_iqoq7scq.RunsOn>(
              jsonSerialization['own'],
            ),
      ownModel: jsonSerialization['ownModel'] as String?,
      ownModelId: jsonSerialization['ownModelId'] as String?,
    );
  }

  _i36msw6e.AgentKind agent;

  List<String> models;

  /// Each of [models]' ids, in its order, which a pick of a tab carries
  /// and the card marks by (L428): a tab named with no version is its
  /// family's latest. Null from a server before L428, whose app picks a
  /// tab by its name.
  List<String>? ids;

  List<String> efforts;

  /// Every model the agent lists (L274; other-agents.md, *Models from the
  /// agent*), in its order, each by its name, models.yaml's where it
  /// renames it, with its own efforts, those models.yaml hides left out:
  /// the tabs among them, and the rest for ⋯. Null while its list was
  /// never read.
  List<_i16fh2sw.ListedAgentModel>? listed;

  /// The agent's own default (S98; picker.md, A new chat, p2): what a
  /// session started with no model or effort named runs on, its model by
  /// its name as the card shows it. Each of the two is what the agent's
  /// own settings name, else what the latest such session first named, as
  /// its own words told the server, else what the agent's list says
  /// (S743); null while either is unknown.
  _iqoq7scq.RunsOn? own;

  /// The model of its own default, by its name as the card shows it and by
  /// its id (S743), also while nothing says its effort there, [own] then
  /// null, as Claude's and Grok's lists name their default model alone: the
  /// card marks it, and no effort. Null while it's unknown, and for a model
  /// no card marks as a default: one models.yaml hides, or one the agent's
  /// plan is known to leave out.
  String? ownModel;

  String? ownModelId;

  /// Returns a shallow copy of this [AgentModels]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  AgentModels copyWith({
    _i36msw6e.AgentKind? agent,
    List<String>? models,
    List<String>? ids = const _isc.$UndefinedList<String>(),
    List<String>? efforts,
    List<_i16fh2sw.ListedAgentModel>? listed =
        const _isc.$UndefinedList<_i16fh2sw.ListedAgentModel>(),
    _iqoq7scq.RunsOn? own = const _UndefinedAgentModels$own(),
    String? ownModel,
    String? ownModelId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AgentModels',
      'agent': agent.toJson(),
      'models': models.toJson(),
      if (ids != null) 'ids': ids?.toJson(),
      'efforts': efforts.toJson(),
      if (listed != null)
        'listed': listed?.toJson(valueToJson: (v) => v.toJson()),
      if (own != null) 'own': own?.toJson(),
      if (ownModel != null) 'ownModel': ownModel,
      if (ownModelId != null) 'ownModelId': ownModelId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'AgentModels',
      'agent': agent.toJson(),
      'models': models.toJson(),
      if (ids != null) 'ids': ids?.toJson(),
      'efforts': efforts.toJson(),
      if (listed != null)
        'listed': listed?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (own != null) 'own': own?.toJsonForProtocol(),
      if (ownModel != null) 'ownModel': ownModel,
      if (ownModelId != null) 'ownModelId': ownModelId,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedAgentModels$own extends _isc.UndefinedSentinel
    implements _iqoq7scq.RunsOn {
  const _UndefinedAgentModels$own();
}

class _AgentModelsImpl extends AgentModels {
  _AgentModelsImpl({
    required _i36msw6e.AgentKind agent,
    required List<String> models,
    List<String>? ids,
    required List<String> efforts,
    List<_i16fh2sw.ListedAgentModel>? listed,
    _iqoq7scq.RunsOn? own,
    String? ownModel,
    String? ownModelId,
  }) : super._(
         agent: agent,
         models: models,
         ids: ids,
         efforts: efforts,
         listed: listed,
         own: own,
         ownModel: ownModel,
         ownModelId: ownModelId,
       );

  /// Returns a shallow copy of this [AgentModels]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  AgentModels copyWith({
    _i36msw6e.AgentKind? agent,
    List<String>? models,
    List<String>? ids = const _isc.$UndefinedList<String>(),
    List<String>? efforts,
    List<_i16fh2sw.ListedAgentModel>? listed =
        const _isc.$UndefinedList<_i16fh2sw.ListedAgentModel>(),
    _iqoq7scq.RunsOn? own = const _UndefinedAgentModels$own(),
    Object? ownModel = _Undefined,
    Object? ownModelId = _Undefined,
  }) {
    return AgentModels(
      agent: agent ?? this.agent,
      models: models ?? this.models.map((e0) => e0).toList(),
      ids: ids is _isc.UndefinedSentinel
          ? this.ids?.map((e0) => e0).toList()
          : ids,
      efforts: efforts ?? this.efforts.map((e0) => e0).toList(),
      listed: listed is _isc.UndefinedSentinel
          ? this.listed?.map((e0) => e0.copyWith()).toList()
          : listed,
      own: own is _isc.UndefinedSentinel ? this.own?.copyWith() : own,
      ownModel: ownModel is String? ? ownModel : this.ownModel,
      ownModelId: ownModelId is String? ? ownModelId : this.ownModelId,
    );
  }
}
