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

/// Where one of a chat's subagents is (S976), as `chat.watchSubagents` tells
/// it: while it runs, its step and its tokens so far; then its end.
@_isc.immutable
abstract class SubagentAt
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  const SubagentAt._({
    required this.id,
    this.call,
    this.step,
    this.tokens,
    this.end,
    this.took,
  });

  const factory SubagentAt({
    required String id,
    String? call,
    _ig7xoirr.ChatStep? step,
    int? tokens,
    _idoy3mpd.RunEnd? end,
    Duration? took,
  }) = _SubagentAtImpl;

  factory SubagentAt.fromJson(Map<String, dynamic> jsonSerialization) {
    return SubagentAt(
      id: jsonSerialization['id'] as String,
      call: jsonSerialization['call'] as String?,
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
      took: jsonSerialization['took'] == null
          ? null
          : _isc.DurationJsonExtension.fromJson(jsonSerialization['took']),
    );
  }

  /// Its own id ([BackgroundRun.id]).
  final String id;

  /// The call that started this run of its ([ChatItem.toolCallId]): one that
  /// ended can start again, by another. Null where none is told.
  final String? call;

  /// What it's at now, as a chat's own line is named. Null once it ended,
  /// before it took a step, and where its agent doesn't tell it.
  final _ig7xoirr.ChatStep? step;

  /// Its context's tokens, as a chat's are counted; at its end, what its agent
  /// says it took. Null where that isn't told.
  final int? tokens;

  /// Null while it runs.
  final _idoy3mpd.RunEnd? end;

  /// How long it ran, once it ended; null where that isn't told.
  final Duration? took;

  /// Returns a shallow copy of this [SubagentAt]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  SubagentAt copyWith({
    String? id,
    String? call,
    _ig7xoirr.ChatStep? step = const _UndefinedSubagentAt$step(),
    int? tokens,
    _idoy3mpd.RunEnd? end = const _UndefinedSubagentAt$end(),
    Duration? took = const _isc.$UndefinedDuration(),
  });
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is SubagentAt &&
            (identical(
                  other.id,
                  id,
                ) ||
                other.id == id) &&
            (identical(
                  other.call,
                  call,
                ) ||
                other.call == call) &&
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
                  other.took,
                  took,
                ) ||
                other.took == took);
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      id,
      call,
      step,
      tokens,
      end,
      took,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'SubagentAt',
      'id': id,
      if (call != null) 'call': call,
      if (step != null) 'step': step?.toJson(),
      if (tokens != null) 'tokens': tokens,
      if (end != null) 'end': end?.toJson(),
      if (took != null) 'took': took?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'SubagentAt',
      'id': id,
      if (call != null) 'call': call,
      if (step != null) 'step': step?.toJsonForProtocol(),
      if (tokens != null) 'tokens': tokens,
      if (end != null) 'end': end?.toJsonForProtocol(),
      if (took != null) 'took': took?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedSubagentAt$step extends _isc.UndefinedSentinel
    implements _ig7xoirr.ChatStep {
  const _UndefinedSubagentAt$step();
}

class _UndefinedSubagentAt$end extends _isc.UndefinedSentinel
    implements _idoy3mpd.RunEnd {
  const _UndefinedSubagentAt$end();
}

class _SubagentAtImpl extends SubagentAt {
  const _SubagentAtImpl({
    required String id,
    String? call,
    _ig7xoirr.ChatStep? step,
    int? tokens,
    _idoy3mpd.RunEnd? end,
    Duration? took,
  }) : super._(
         id: id,
         call: call,
         step: step,
         tokens: tokens,
         end: end,
         took: took,
       );

  /// Returns a shallow copy of this [SubagentAt]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  SubagentAt copyWith({
    String? id,
    Object? call = _Undefined,
    _ig7xoirr.ChatStep? step = const _UndefinedSubagentAt$step(),
    Object? tokens = _Undefined,
    _idoy3mpd.RunEnd? end = const _UndefinedSubagentAt$end(),
    Duration? took = const _isc.$UndefinedDuration(),
  }) {
    return SubagentAt(
      id: id ?? this.id,
      call: call is String? ? call : this.call,
      step: step is _isc.UndefinedSentinel ? this.step?.copyWith() : step,
      tokens: tokens is int? ? tokens : this.tokens,
      end: end is _isc.UndefinedSentinel ? this.end?.copyWith() : end,
      took: took is _isc.UndefinedSentinel ? this.took : took,
    );
  }
}
