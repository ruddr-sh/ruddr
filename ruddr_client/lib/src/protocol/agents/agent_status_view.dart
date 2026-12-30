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
import '../agents/agent_state.dart' as _iz3n5u8f;

/// What the agent says it is doing (SPEC §12.2).
@_isc.immutable
abstract class AgentStatusView
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  const AgentStatusView._({
    required this.state,
    required this.word,
    this.blockKind,
    this.message,
    this.progress,
    this.since,
  });

  const factory AgentStatusView({
    required _iz3n5u8f.AgentState state,
    required String word,
    String? blockKind,
    String? message,
    int? progress,
    DateTime? since,
  }) = _AgentStatusViewImpl;

  factory AgentStatusView.fromJson(Map<String, dynamic> jsonSerialization) {
    return AgentStatusView(
      state: _iz3n5u8f.AgentState.fromJson(
        (jsonSerialization['state'] as String),
      ),
      word: jsonSerialization['word'] as String,
      blockKind: jsonSerialization['blockKind'] as String?,
      message: jsonSerialization['message'] as String?,
      progress: jsonSerialization['progress'] as int?,
      since: jsonSerialization['since'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['since']),
    );
  }

  final _iz3n5u8f.AgentState state;

  /// The agent's own word.
  final String word;

  /// permission, question or auth, when blocked says why.
  final String? blockKind;

  final String? message;

  final int? progress;

  /// When the word last changed.
  final DateTime? since;

  /// Returns a shallow copy of this [AgentStatusView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  AgentStatusView copyWith({
    _iz3n5u8f.AgentState? state,
    String? word,
    String? blockKind,
    String? message,
    int? progress,
    DateTime? since = const _isc.$UndefinedDateTime(),
  });
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is AgentStatusView &&
            (identical(
                  other.state,
                  state,
                ) ||
                other.state == state) &&
            (identical(
                  other.word,
                  word,
                ) ||
                other.word == word) &&
            (identical(
                  other.blockKind,
                  blockKind,
                ) ||
                other.blockKind == blockKind) &&
            (identical(
                  other.message,
                  message,
                ) ||
                other.message == message) &&
            (identical(
                  other.progress,
                  progress,
                ) ||
                other.progress == progress) &&
            (identical(
                  other.since,
                  since,
                ) ||
                other.since == since);
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      state,
      word,
      blockKind,
      message,
      progress,
      since,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AgentStatusView',
      'state': state.toJson(),
      'word': word,
      if (blockKind != null) 'blockKind': blockKind,
      if (message != null) 'message': message,
      if (progress != null) 'progress': progress,
      if (since != null) 'since': since?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'AgentStatusView',
      'state': state.toJson(),
      'word': word,
      if (blockKind != null) 'blockKind': blockKind,
      if (message != null) 'message': message,
      if (progress != null) 'progress': progress,
      if (since != null) 'since': since?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _AgentStatusViewImpl extends AgentStatusView {
  const _AgentStatusViewImpl({
    required _iz3n5u8f.AgentState state,
    required String word,
    String? blockKind,
    String? message,
    int? progress,
    DateTime? since,
  }) : super._(
         state: state,
         word: word,
         blockKind: blockKind,
         message: message,
         progress: progress,
         since: since,
       );

  /// Returns a shallow copy of this [AgentStatusView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  AgentStatusView copyWith({
    _iz3n5u8f.AgentState? state,
    String? word,
    Object? blockKind = _Undefined,
    Object? message = _Undefined,
    Object? progress = _Undefined,
    DateTime? since = const _isc.$UndefinedDateTime(),
  }) {
    return AgentStatusView(
      state: state ?? this.state,
      word: word ?? this.word,
      blockKind: blockKind is String? ? blockKind : this.blockKind,
      message: message is String? ? message : this.message,
      progress: progress is int? ? progress : this.progress,
      since: since is _isc.UndefinedSentinel ? this.since : since,
    );
  }
}
