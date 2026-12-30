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
import '../chats/interruption_cause.dart' as _ip0x67ji;
import '../transcripts/lost_connection_end.dart' as _ij9x8tw6;

/// A chat's line of a lost connection or capacity (S244; agents.md, Auto
/// resume, In the chat, once), from the server's records
/// (ChatLostConnection): one run of Ruddr's tries, where the turn
/// stopped. It stands for what each try drew, the agent's own error and
/// Ruddr's "Continue where you stopped.", and is told again in place as
/// each try goes in or fails: "Lost connection at 03:31 · 5 tries",
/// "Claude is at capacity at 03:31 · 5 tries"; once a try got through,
/// "Lost connection from 03:31 to 05:49 · back on the 12th try". Every
/// field is nullable (SPEC §12.1).
@_isc.immutable
abstract class LostConnectionLine
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  const LostConnectionLine._({
    this.cause,
    this.since,
    this.tries,
    this.words,
    this.wordsAt,
    this.backAt,
    this.backOn,
    this.endedAt,
    this.endedFor,
  });

  const factory LostConnectionLine({
    _ip0x67ji.InterruptionCause? cause,
    DateTime? since,
    int? tries,
    String? words,
    DateTime? wordsAt,
    DateTime? backAt,
    int? backOn,
    DateTime? endedAt,
    _ij9x8tw6.LostConnectionEnd? endedFor,
  }) = _LostConnectionLineImpl;

  factory LostConnectionLine.fromJson(Map<String, dynamic> jsonSerialization) {
    return LostConnectionLine(
      cause: jsonSerialization['cause'] == null
          ? null
          : _ip0x67ji.InterruptionCause.fromJson(
              (jsonSerialization['cause'] as String),
            ),
      since: jsonSerialization['since'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['since']),
      tries: jsonSerialization['tries'] as int?,
      words: jsonSerialization['words'] as String?,
      wordsAt: jsonSerialization['wordsAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['wordsAt']),
      backAt: jsonSerialization['backAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['backAt']),
      backOn: jsonSerialization['backOn'] as int?,
      endedAt: jsonSerialization['endedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['endedAt']),
      endedFor: jsonSerialization['endedFor'] == null
          ? null
          : _ij9x8tw6.LostConnectionEnd.fromJson(
              (jsonSerialization['endedFor'] as String),
            ),
    );
  }

  /// Why its turn stopped, as its latest failure tells it: a lost
  /// connection or capacity.
  final _ip0x67ji.InterruptionCause? cause;

  /// When the turn stopped: the first failure of the run.
  final DateTime? since;

  /// How many tries Ruddr made so far.
  final int? tries;

  /// The agent's own words of the run's latest failure, whole: its tip.
  /// Null for none told.
  final String? words;

  /// When the agent told them.
  final DateTime? wordsAt;

  /// Once a try got through: when that try went in, and which try it was.
  final DateTime? backAt;

  final int? backOn;

  /// When the run ended, a try that got through included; null while
  /// Ruddr tries.
  final DateTime? endedAt;

  /// Why it ended: `back` for a try that got through; null while Ruddr
  /// tries.
  final _ij9x8tw6.LostConnectionEnd? endedFor;

  /// Returns a shallow copy of this [LostConnectionLine]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  LostConnectionLine copyWith({
    _ip0x67ji.InterruptionCause? cause,
    DateTime? since = const _isc.$UndefinedDateTime(),
    int? tries,
    String? words,
    DateTime? wordsAt = const _isc.$UndefinedDateTime(),
    DateTime? backAt = const _isc.$UndefinedDateTime(),
    int? backOn,
    DateTime? endedAt = const _isc.$UndefinedDateTime(),
    _ij9x8tw6.LostConnectionEnd? endedFor,
  });
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is LostConnectionLine &&
            (identical(
                  other.cause,
                  cause,
                ) ||
                other.cause == cause) &&
            (identical(
                  other.since,
                  since,
                ) ||
                other.since == since) &&
            (identical(
                  other.tries,
                  tries,
                ) ||
                other.tries == tries) &&
            (identical(
                  other.words,
                  words,
                ) ||
                other.words == words) &&
            (identical(
                  other.wordsAt,
                  wordsAt,
                ) ||
                other.wordsAt == wordsAt) &&
            (identical(
                  other.backAt,
                  backAt,
                ) ||
                other.backAt == backAt) &&
            (identical(
                  other.backOn,
                  backOn,
                ) ||
                other.backOn == backOn) &&
            (identical(
                  other.endedAt,
                  endedAt,
                ) ||
                other.endedAt == endedAt) &&
            (identical(
                  other.endedFor,
                  endedFor,
                ) ||
                other.endedFor == endedFor);
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      cause,
      since,
      tries,
      words,
      wordsAt,
      backAt,
      backOn,
      endedAt,
      endedFor,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'LostConnectionLine',
      if (cause != null) 'cause': cause?.toJson(),
      if (since != null) 'since': since?.toJson(),
      if (tries != null) 'tries': tries,
      if (words != null) 'words': words,
      if (wordsAt != null) 'wordsAt': wordsAt?.toJson(),
      if (backAt != null) 'backAt': backAt?.toJson(),
      if (backOn != null) 'backOn': backOn,
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
      if (endedFor != null) 'endedFor': endedFor?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'LostConnectionLine',
      if (cause != null) 'cause': cause?.toJson(),
      if (since != null) 'since': since?.toJson(),
      if (tries != null) 'tries': tries,
      if (words != null) 'words': words,
      if (wordsAt != null) 'wordsAt': wordsAt?.toJson(),
      if (backAt != null) 'backAt': backAt?.toJson(),
      if (backOn != null) 'backOn': backOn,
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
      if (endedFor != null) 'endedFor': endedFor?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _LostConnectionLineImpl extends LostConnectionLine {
  const _LostConnectionLineImpl({
    _ip0x67ji.InterruptionCause? cause,
    DateTime? since,
    int? tries,
    String? words,
    DateTime? wordsAt,
    DateTime? backAt,
    int? backOn,
    DateTime? endedAt,
    _ij9x8tw6.LostConnectionEnd? endedFor,
  }) : super._(
         cause: cause,
         since: since,
         tries: tries,
         words: words,
         wordsAt: wordsAt,
         backAt: backAt,
         backOn: backOn,
         endedAt: endedAt,
         endedFor: endedFor,
       );

  /// Returns a shallow copy of this [LostConnectionLine]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  LostConnectionLine copyWith({
    Object? cause = _Undefined,
    DateTime? since = const _isc.$UndefinedDateTime(),
    Object? tries = _Undefined,
    Object? words = _Undefined,
    DateTime? wordsAt = const _isc.$UndefinedDateTime(),
    DateTime? backAt = const _isc.$UndefinedDateTime(),
    Object? backOn = _Undefined,
    DateTime? endedAt = const _isc.$UndefinedDateTime(),
    Object? endedFor = _Undefined,
  }) {
    return LostConnectionLine(
      cause: cause is _ip0x67ji.InterruptionCause? ? cause : this.cause,
      since: since is _isc.UndefinedSentinel ? this.since : since,
      tries: tries is int? ? tries : this.tries,
      words: words is String? ? words : this.words,
      wordsAt: wordsAt is _isc.UndefinedSentinel ? this.wordsAt : wordsAt,
      backAt: backAt is _isc.UndefinedSentinel ? this.backAt : backAt,
      backOn: backOn is int? ? backOn : this.backOn,
      endedAt: endedAt is _isc.UndefinedSentinel ? this.endedAt : endedAt,
      endedFor: endedFor is _ij9x8tw6.LostConnectionEnd?
          ? endedFor
          : this.endedFor,
    );
  }
}
