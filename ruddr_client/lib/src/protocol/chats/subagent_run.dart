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
import '../chats/chat_step.dart' as _ig7xoirr;
import '../chats/run_end.dart' as _idoy3mpd;
import '../chats/run_record.dart' as _ibm02gro;

/// What a subagent's run says of itself (S976; design page 150, *What a click
/// opens*). What its agent doesn't tell is null, never guessed.
@_isc.immutable
abstract class SubagentRun
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  const SubagentRun._({
    required this.id,
    this.words,
    this.agentType,
    this.model,
    this.startedBy,
    this.since,
    this.step,
    this.tokens,
    this.end,
    required this.record,
  });

  const factory SubagentRun({
    required String id,
    String? words,
    String? agentType,
    String? model,
    String? startedBy,
    DateTime? since,
    _ig7xoirr.ChatStep? step,
    int? tokens,
    _idoy3mpd.RunEnd? end,
    required _ibm02gro.RunRecord record,
  }) = _SubagentRunImpl;

  factory SubagentRun.fromJson(Map<String, dynamic> jsonSerialization) {
    return SubagentRun(
      id: jsonSerialization['id'] as String,
      words: jsonSerialization['words'] as String?,
      agentType: jsonSerialization['agentType'] as String?,
      model: jsonSerialization['model'] as String?,
      startedBy: jsonSerialization['startedBy'] as String?,
      since: jsonSerialization['since'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['since']),
      step: jsonSerialization['step'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ig7xoirr.ChatStep>(
              jsonSerialization['step'],
            ),
      tokens: jsonSerialization['tokens'] as int?,
      end: jsonSerialization['end'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_idoy3mpd.RunEnd>(
              jsonSerialization['end'],
            ),
      record: _ibm02gro.RunRecord.fromJson(
        (jsonSerialization['record'] as String),
      ),
    );
  }

  /// Its own id ([BackgroundRun.id]).
  final String id;

  /// Its task, as [BackgroundRun.words] has it.
  final String? words;

  /// Its kind, as its agent names it (`Explore`), and its model by its name
  /// ([BackgroundRun.model]).
  final String? agentType;

  final String? model;

  /// The id of the subagent that started it; null for the chat's agent.
  final String? startedBy;

  /// Since its latest start.
  final DateTime? since;

  /// Where it is ([SubagentAt.step], [SubagentAt.tokens]).
  final _ig7xoirr.ChatStep? step;

  final int? tokens;

  /// Null while it runs. One that ended can go on again, under its id.
  final _idoy3mpd.RunEnd? end;

  /// Whether what it wrote can be read.
  final _ibm02gro.RunRecord record;

  /// Returns a shallow copy of this [SubagentRun]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  SubagentRun copyWith({
    String? id,
    String? words,
    String? agentType,
    String? model,
    String? startedBy,
    DateTime? since = const _isc.$UndefinedDateTime(),
    _ig7xoirr.ChatStep? step = const _UndefinedSubagentRun$step(),
    int? tokens,
    _idoy3mpd.RunEnd? end = const _UndefinedSubagentRun$end(),
    _ibm02gro.RunRecord? record,
  });
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is SubagentRun &&
            (identical(
                  other.id,
                  id,
                ) ||
                other.id == id) &&
            (identical(
                  other.words,
                  words,
                ) ||
                other.words == words) &&
            (identical(
                  other.agentType,
                  agentType,
                ) ||
                other.agentType == agentType) &&
            (identical(
                  other.model,
                  model,
                ) ||
                other.model == model) &&
            (identical(
                  other.startedBy,
                  startedBy,
                ) ||
                other.startedBy == startedBy) &&
            (identical(
                  other.since,
                  since,
                ) ||
                other.since == since) &&
            (identical(
                  other.step,
                  step,
                ) ||
                other.step == step) &&
            (identical(
                  other.tokens,
                  tokens,
                ) ||
                other.tokens == tokens) &&
            (identical(
                  other.end,
                  end,
                ) ||
                other.end == end) &&
            (identical(
                  other.record,
                  record,
                ) ||
                other.record == record);
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      id,
      words,
      agentType,
      model,
      startedBy,
      since,
      step,
      tokens,
      end,
      record,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'SubagentRun',
      'id': id,
      if (words != null) 'words': words,
      if (agentType != null) 'agentType': agentType,
      if (model != null) 'model': model,
      if (startedBy != null) 'startedBy': startedBy,
      if (since != null) 'since': since?.toJson(),
      if (step != null) 'step': step?.toJson(),
      if (tokens != null) 'tokens': tokens,
      if (end != null) 'end': end?.toJson(),
      'record': record.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'SubagentRun',
      'id': id,
      if (words != null) 'words': words,
      if (agentType != null) 'agentType': agentType,
      if (model != null) 'model': model,
      if (startedBy != null) 'startedBy': startedBy,
      if (since != null) 'since': since?.toJson(),
      if (step != null) 'step': step?.toJsonForProtocol(),
      if (tokens != null) 'tokens': tokens,
      if (end != null) 'end': end?.toJsonForProtocol(),
      'record': record.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedSubagentRun$step extends _isc.UndefinedSentinel
    implements _ig7xoirr.ChatStep {
  const _UndefinedSubagentRun$step();
}

class _UndefinedSubagentRun$end extends _isc.UndefinedSentinel
    implements _idoy3mpd.RunEnd {
  const _UndefinedSubagentRun$end();
}

class _SubagentRunImpl extends SubagentRun {
  const _SubagentRunImpl({
    required String id,
    String? words,
    String? agentType,
    String? model,
    String? startedBy,
    DateTime? since,
    _ig7xoirr.ChatStep? step,
    int? tokens,
    _idoy3mpd.RunEnd? end,
    required _ibm02gro.RunRecord record,
  }) : super._(
         id: id,
         words: words,
         agentType: agentType,
         model: model,
         startedBy: startedBy,
         since: since,
         step: step,
         tokens: tokens,
         end: end,
         record: record,
       );

  /// Returns a shallow copy of this [SubagentRun]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  SubagentRun copyWith({
    String? id,
    Object? words = _Undefined,
    Object? agentType = _Undefined,
    Object? model = _Undefined,
    Object? startedBy = _Undefined,
    DateTime? since = const _isc.$UndefinedDateTime(),
    _ig7xoirr.ChatStep? step = const _UndefinedSubagentRun$step(),
    Object? tokens = _Undefined,
    _idoy3mpd.RunEnd? end = const _UndefinedSubagentRun$end(),
    _ibm02gro.RunRecord? record,
  }) {
    return SubagentRun(
      id: id ?? this.id,
      words: words is String? ? words : this.words,
      agentType: agentType is String? ? agentType : this.agentType,
      model: model is String? ? model : this.model,
      startedBy: startedBy is String? ? startedBy : this.startedBy,
      since: since is _isc.UndefinedSentinel ? this.since : since,
      step: step is _isc.UndefinedSentinel ? this.step?.copyWith() : step,
      tokens: tokens is int? ? tokens : this.tokens,
      end: end is _isc.UndefinedSentinel ? this.end?.copyWith() : end,
      record: record ?? this.record,
    );
  }
}
