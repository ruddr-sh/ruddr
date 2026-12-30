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
import '../chats/run_end.dart' as _idoy3mpd;

/// The subagent a call started, or wrote to, as its line has it (S976): what
/// opens its run (`chat.watchSubagent`), and once it ended, how, its tokens and
/// its time.
@_isc.immutable
abstract class CallRun
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  const CallRun._({
    required this.id,
    this.agentType,
    this.end,
    this.tokens,
    this.took,
  });

  const factory CallRun({
    required String id,
    String? agentType,
    _idoy3mpd.RunEnd? end,
    int? tokens,
    Duration? took,
  }) = _CallRunImpl;

  factory CallRun.fromJson(Map<String, dynamic> jsonSerialization) {
    return CallRun(
      id: jsonSerialization['id'] as String,
      agentType: jsonSerialization['agentType'] as String?,
      end: jsonSerialization['end'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_idoy3mpd.RunEnd>(
              jsonSerialization['end'],
            ),
      tokens: jsonSerialization['tokens'] as int?,
      took: jsonSerialization['took'] == null
          ? null
          : _isc.DurationJsonExtension.fromJson(jsonSerialization['took']),
    );
  }

  /// The subagent's own id ([BackgroundRun.id]).
  final String id;

  /// Its kind, as its agent names it (`Explore`).
  final String? agentType;

  /// Null while it runs, where its end isn't known, and for a call that only
  /// wrote to it.
  final _idoy3mpd.RunEnd? end;

  /// Its tokens at that end, and how long it ran; each null where it isn't
  /// told.
  final int? tokens;

  final Duration? took;

  /// Returns a shallow copy of this [CallRun]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  CallRun copyWith({
    String? id,
    String? agentType,
    _idoy3mpd.RunEnd? end = const _UndefinedCallRun$end(),
    int? tokens,
    Duration? took = const _isc.$UndefinedDuration(),
  });
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is CallRun &&
            (identical(
                  other.id,
                  id,
                ) ||
                other.id == id) &&
            (identical(
                  other.agentType,
                  agentType,
                ) ||
                other.agentType == agentType) &&
            (identical(
                  other.end,
                  end,
                ) ||
                other.end == end) &&
            (identical(
                  other.tokens,
                  tokens,
                ) ||
                other.tokens == tokens) &&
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
      agentType,
      end,
      tokens,
      took,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'CallRun',
      'id': id,
      if (agentType != null) 'agentType': agentType,
      if (end != null) 'end': end?.toJson(),
      if (tokens != null) 'tokens': tokens,
      if (took != null) 'took': took?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'CallRun',
      'id': id,
      if (agentType != null) 'agentType': agentType,
      if (end != null) 'end': end?.toJsonForProtocol(),
      if (tokens != null) 'tokens': tokens,
      if (took != null) 'took': took?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedCallRun$end extends _isc.UndefinedSentinel
    implements _idoy3mpd.RunEnd {
  const _UndefinedCallRun$end();
}

class _CallRunImpl extends CallRun {
  const _CallRunImpl({
    required String id,
    String? agentType,
    _idoy3mpd.RunEnd? end,
    int? tokens,
    Duration? took,
  }) : super._(
         id: id,
         agentType: agentType,
         end: end,
         tokens: tokens,
         took: took,
       );

  /// Returns a shallow copy of this [CallRun]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  CallRun copyWith({
    String? id,
    Object? agentType = _Undefined,
    _idoy3mpd.RunEnd? end = const _UndefinedCallRun$end(),
    Object? tokens = _Undefined,
    Duration? took = const _isc.$UndefinedDuration(),
  }) {
    return CallRun(
      id: id ?? this.id,
      agentType: agentType is String? ? agentType : this.agentType,
      end: end is _isc.UndefinedSentinel ? this.end?.copyWith() : end,
      tokens: tokens is int? ? tokens : this.tokens,
      took: took is _isc.UndefinedSentinel ? this.took : took,
    );
  }
}
