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
import 'package:ruddr_server/src/generated/protocol.dart' as _i9eg9cwp;
import 'package:serverpod/serverpod.dart' as _is;
import '../chats/run_end.dart' as _idoy3mpd;

/// One thing an agent ran beside its turn, from a start of it on, as its
/// transcript's scan keeps it (S976; KeptScan.ran): a subagent, or a command it
/// left running.
abstract class ScannedRun
    implements _is.SerializableModel, _is.ProtocolSerialization {
  ScannedRun._({
    this.id,
    this.call,
    required this.subagent,
    this.words,
    this.code,
    required this.since,
    this.agentType,
    this.model,
    this.command,
    this.printsTo,
    this.wrote,
    this.end,
    this.tokens,
    this.tookMs,
    this.overAt,
  });

  factory ScannedRun({
    String? id,
    String? call,
    required bool subagent,
    String? words,
    bool? code,
    required DateTime since,
    String? agentType,
    String? model,
    String? command,
    String? printsTo,
    bool? wrote,
    _idoy3mpd.RunEnd? end,
    int? tokens,
    int? tookMs,
    DateTime? overAt,
  }) = _ScannedRunImpl;

  factory ScannedRun.fromJson(Map<String, dynamic> jsonSerialization) {
    return ScannedRun(
      id: jsonSerialization['id'] as String?,
      call: jsonSerialization['call'] as String?,
      subagent: _is.BoolJsonExtension.fromJson(jsonSerialization['subagent']),
      words: jsonSerialization['words'] as String?,
      code: jsonSerialization['code'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['code']),
      since: _is.DateTimeJsonExtension.fromJson(jsonSerialization['since']),
      agentType: jsonSerialization['agentType'] as String?,
      model: jsonSerialization['model'] as String?,
      command: jsonSerialization['command'] as String?,
      printsTo: jsonSerialization['printsTo'] as String?,
      wrote: jsonSerialization['wrote'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['wrote']),
      end: jsonSerialization['end'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_idoy3mpd.RunEnd>(
              jsonSerialization['end'],
            ),
      tokens: jsonSerialization['tokens'] as int?,
      tookMs: jsonSerialization['tookMs'] as int?,
      overAt: jsonSerialization['overAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['overAt']),
    );
  }

  /// Its own id, null for a subagent its turn waits for, or waited for till an
  /// interrupt, and the id of the call that started it, null where none is told.
  String? id;

  String? call;

  bool subagent;

  /// Its words, as the chat shows them, and whether they're code.
  String? words;

  bool? code;

  DateTime since;

  /// A subagent's kind and its model's id, as its agent names them.
  String? agentType;

  String? model;

  /// A command itself, its first 2,000 characters, where [words] aren't it, and
  /// the file it prints to, as its agent's record names it.
  String? command;

  String? printsTo;

  /// Whether [call] only wrote to it, which starts no run of its; null for a
  /// start.
  bool? wrote;

  /// Its end, null for none told; the tokens it took and how long it ran, in
  /// milliseconds.
  _idoy3mpd.RunEnd? end;

  int? tokens;

  int? tookMs;

  /// When a subagent's own transcript told that its turn was over, where its
  /// agent's may tell none, as of one of Codex's that failed (S1016;
  /// RanRun.overAt): it isn't opened for that again. Null for none told.
  DateTime? overAt;

  /// Returns a shallow copy of this [ScannedRun]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ScannedRun copyWith({
    String? id,
    String? call,
    bool? subagent,
    String? words,
    bool? code,
    DateTime? since,
    String? agentType,
    String? model,
    String? command,
    String? printsTo,
    bool? wrote,
    _idoy3mpd.RunEnd? end = const _UndefinedScannedRun$end(),
    int? tokens,
    int? tookMs,
    DateTime? overAt = const _is.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ScannedRun',
      if (id != null) 'id': id,
      if (call != null) 'call': call,
      'subagent': subagent,
      if (words != null) 'words': words,
      if (code != null) 'code': code,
      'since': since.toJson(),
      if (agentType != null) 'agentType': agentType,
      if (model != null) 'model': model,
      if (command != null) 'command': command,
      if (printsTo != null) 'printsTo': printsTo,
      if (wrote != null) 'wrote': wrote,
      if (end != null) 'end': end?.toJson(),
      if (tokens != null) 'tokens': tokens,
      if (tookMs != null) 'tookMs': tookMs,
      if (overAt != null) 'overAt': overAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedScannedRun$end extends _is.UndefinedSentinel
    implements _idoy3mpd.RunEnd {
  const _UndefinedScannedRun$end();
}

class _ScannedRunImpl extends ScannedRun {
  _ScannedRunImpl({
    String? id,
    String? call,
    required bool subagent,
    String? words,
    bool? code,
    required DateTime since,
    String? agentType,
    String? model,
    String? command,
    String? printsTo,
    bool? wrote,
    _idoy3mpd.RunEnd? end,
    int? tokens,
    int? tookMs,
    DateTime? overAt,
  }) : super._(
         id: id,
         call: call,
         subagent: subagent,
         words: words,
         code: code,
         since: since,
         agentType: agentType,
         model: model,
         command: command,
         printsTo: printsTo,
         wrote: wrote,
         end: end,
         tokens: tokens,
         tookMs: tookMs,
         overAt: overAt,
       );

  /// Returns a shallow copy of this [ScannedRun]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ScannedRun copyWith({
    Object? id = _Undefined,
    Object? call = _Undefined,
    bool? subagent,
    Object? words = _Undefined,
    Object? code = _Undefined,
    DateTime? since,
    Object? agentType = _Undefined,
    Object? model = _Undefined,
    Object? command = _Undefined,
    Object? printsTo = _Undefined,
    Object? wrote = _Undefined,
    _idoy3mpd.RunEnd? end = const _UndefinedScannedRun$end(),
    Object? tokens = _Undefined,
    Object? tookMs = _Undefined,
    DateTime? overAt = const _is.$UndefinedDateTime(),
  }) {
    return ScannedRun(
      id: id is String? ? id : this.id,
      call: call is String? ? call : this.call,
      subagent: subagent ?? this.subagent,
      words: words is String? ? words : this.words,
      code: code is bool? ? code : this.code,
      since: since ?? this.since,
      agentType: agentType is String? ? agentType : this.agentType,
      model: model is String? ? model : this.model,
      command: command is String? ? command : this.command,
      printsTo: printsTo is String? ? printsTo : this.printsTo,
      wrote: wrote is bool? ? wrote : this.wrote,
      end: end is _is.UndefinedSentinel ? this.end?.copyWith() : end,
      tokens: tokens is int? ? tokens : this.tokens,
      tookMs: tookMs is int? ? tookMs : this.tookMs,
      overAt: overAt is _is.UndefinedSentinel ? this.overAt : overAt,
    );
  }
}
