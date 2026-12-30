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
import '../chats/background_run_kind.dart' as _ikxrmle9;

/// One thing that runs under a chat's agent (S975; design page 150, *What
/// runs under an agent*): a command left running past its call, or a
/// subagent at work, whether a turn waits for it or not. What its agent
/// doesn't tell of it is null, never guessed.
@_isc.immutable
abstract class BackgroundRun
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  const BackgroundRun._({
    required this.id,
    required this.kind,
    this.words,
    this.code,
    required this.since,
    this.agentType,
    this.model,
    this.startedBy,
  });

  const factory BackgroundRun({
    required String id,
    required _ikxrmle9.BackgroundRunKind kind,
    String? words,
    bool? code,
    required DateTime since,
    String? agentType,
    String? model,
    String? startedBy,
  }) = _BackgroundRunImpl;

  factory BackgroundRun.fromJson(Map<String, dynamic> jsonSerialization) {
    return BackgroundRun(
      id: jsonSerialization['id'] as String,
      kind: _ikxrmle9.BackgroundRunKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      words: jsonSerialization['words'] as String?,
      code: jsonSerialization['code'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['code']),
      since: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['since']),
      agentType: jsonSerialization['agentType'] as String?,
      model: jsonSerialization['model'] as String?,
      startedBy: jsonSerialization['startedBy'] as String?,
    );
  }

  /// What it goes by its whole life, a later start of the same subagent
  /// included: its agent's own id for it, to compare, never to show.
  final String id;

  final _ikxrmle9.BackgroundRunKind kind;

  /// Its task, as its agent words it: a command's description or the
  /// command itself, a subagent's description, or its short name
  /// (`count_txt`) where its task isn't told, as Codex encrypts it. Null for
  /// a command nothing names yet.
  final String? words;

  /// Whether [words] are code, as ChatListRow.runningCommandCode is; null
  /// with no words.
  final bool? code;

  /// Since when: its call's time, or its latest start's.
  final DateTime since;

  /// A subagent's kind, as its agent names it (`Explore`).
  final String? agentType;

  /// A subagent's model, by the name a chat's card shows it by
  /// (ModelLists.nameOf), or its id when no list names it.
  final String? model;

  /// The [id] of the subagent that started it; null for the chat's agent.
  final String? startedBy;

  /// Returns a shallow copy of this [BackgroundRun]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  BackgroundRun copyWith({
    String? id,
    _ikxrmle9.BackgroundRunKind? kind,
    String? words,
    bool? code,
    DateTime? since,
    String? agentType,
    String? model,
    String? startedBy,
  });
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is BackgroundRun &&
            (identical(
                  other.id,
                  id,
                ) ||
                other.id == id) &&
            (identical(
                  other.kind,
                  kind,
                ) ||
                other.kind == kind) &&
            (identical(
                  other.words,
                  words,
                ) ||
                other.words == words) &&
            (identical(
                  other.code,
                  code,
                ) ||
                other.code == code) &&
            (identical(
                  other.since,
                  since,
                ) ||
                other.since == since) &&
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
                other.startedBy == startedBy);
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      id,
      kind,
      words,
      code,
      since,
      agentType,
      model,
      startedBy,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'BackgroundRun',
      'id': id,
      'kind': kind.toJson(),
      if (words != null) 'words': words,
      if (code != null) 'code': code,
      'since': since.toJson(),
      if (agentType != null) 'agentType': agentType,
      if (model != null) 'model': model,
      if (startedBy != null) 'startedBy': startedBy,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'BackgroundRun',
      'id': id,
      'kind': kind.toJson(),
      if (words != null) 'words': words,
      if (code != null) 'code': code,
      'since': since.toJson(),
      if (agentType != null) 'agentType': agentType,
      if (model != null) 'model': model,
      if (startedBy != null) 'startedBy': startedBy,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _BackgroundRunImpl extends BackgroundRun {
  const _BackgroundRunImpl({
    required String id,
    required _ikxrmle9.BackgroundRunKind kind,
    String? words,
    bool? code,
    required DateTime since,
    String? agentType,
    String? model,
    String? startedBy,
  }) : super._(
         id: id,
         kind: kind,
         words: words,
         code: code,
         since: since,
         agentType: agentType,
         model: model,
         startedBy: startedBy,
       );

  /// Returns a shallow copy of this [BackgroundRun]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  BackgroundRun copyWith({
    String? id,
    _ikxrmle9.BackgroundRunKind? kind,
    Object? words = _Undefined,
    Object? code = _Undefined,
    DateTime? since,
    Object? agentType = _Undefined,
    Object? model = _Undefined,
    Object? startedBy = _Undefined,
  }) {
    return BackgroundRun(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      words: words is String? ? words : this.words,
      code: code is bool? ? code : this.code,
      since: since ?? this.since,
      agentType: agentType is String? ? agentType : this.agentType,
      model: model is String? ? model : this.model,
      startedBy: startedBy is String? ? startedBy : this.startedBy,
    );
  }
}
