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
import 'package:serverpod/serverpod.dart' as _is;
import '../transcripts/goal_actor.dart' as _igggh86p;
import '../transcripts/goal_step.dart' as _ipnzcrqv;

/// A line of a goal's or a loop's in its chat's thread (S531; goals.md,
/// The thread tells each step), as its agent's transcript tells it: on
/// your message that set it ([ChatItemKind.userText]), its kind, and a
/// loop's interval, for its time line, "Goal · 14:30", "Every 5 minutes
/// · 14:30"; on each other step's line, an information line
/// ([ChatItemKind.notice]), what step it is and who took it, an app from
/// before it drawing the line's text alone. Every field but its step and
/// whether it's a loop's is nullable (SPEC §12.1).
@_is.immutable
abstract class GoalLine
    implements _is.SerializableModel, _is.ProtocolSerialization {
  const GoalLine._({
    required this.step,
    required this.loop,
    this.by,
    this.everySeconds,
    this.reason,
    this.checks,
    this.durationMs,
    this.tokens,
    this.typedAs,
  });

  const factory GoalLine({
    required _ipnzcrqv.GoalStep step,
    required bool loop,
    _igggh86p.GoalActor? by,
    int? everySeconds,
    String? reason,
    int? checks,
    int? durationMs,
    int? tokens,
    String? typedAs,
  }) = _GoalLineImpl;

  factory GoalLine.fromJson(Map<String, dynamic> jsonSerialization) {
    return GoalLine(
      step: _ipnzcrqv.GoalStep.fromJson((jsonSerialization['step'] as String)),
      loop: _is.BoolJsonExtension.fromJson(jsonSerialization['loop']),
      by: jsonSerialization['by'] == null
          ? null
          : _igggh86p.GoalActor.fromJson((jsonSerialization['by'] as String)),
      everySeconds: jsonSerialization['everySeconds'] as int?,
      reason: jsonSerialization['reason'] as String?,
      checks: jsonSerialization['checks'] as int?,
      durationMs: jsonSerialization['durationMs'] as int?,
      tokens: jsonSerialization['tokens'] as int?,
      typedAs: jsonSerialization['typedAs'] as String?,
    );
  }

  final _ipnzcrqv.GoalStep step;

  /// A loop's line; false for a goal's.
  final bool loop;

  /// Who took it: a pause's, a resume's, a clear's, a stop's or a met's;
  /// null where its agent's record doesn't tell.
  final _igggh86p.GoalActor? by;

  /// Your loop's: how often you set it to run, in seconds; null for one
  /// at its agent's own pace, "When it sees fit".
  final int? everySeconds;

  /// A check not met: why, as Claude's check says it.
  final String? reason;

  /// Met: the checks it took, its time and its tokens, as its agent
  /// tells them; null for what it doesn't.
  final int? checks;

  final int? durationMs;

  final int? tokens;

  /// The command its line stands for, as the box types it: `/goal …`,
  /// `/goal pause`, `/goal resume`, `/goal clear`, `/loop …`. A send of
  /// it is proven typed by this line (S529, D2), as a message is by its
  /// own. Null for a step no command takes.
  final String? typedAs;

  /// Returns a shallow copy of this [GoalLine]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  GoalLine copyWith({
    _ipnzcrqv.GoalStep? step,
    bool? loop,
    _igggh86p.GoalActor? by,
    int? everySeconds,
    String? reason,
    int? checks,
    int? durationMs,
    int? tokens,
    String? typedAs,
  });
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is GoalLine &&
            (identical(
                  other.step,
                  step,
                ) ||
                other.step == step) &&
            (identical(
                  other.loop,
                  loop,
                ) ||
                other.loop == loop) &&
            (identical(
                  other.by,
                  by,
                ) ||
                other.by == by) &&
            (identical(
                  other.everySeconds,
                  everySeconds,
                ) ||
                other.everySeconds == everySeconds) &&
            (identical(
                  other.reason,
                  reason,
                ) ||
                other.reason == reason) &&
            (identical(
                  other.checks,
                  checks,
                ) ||
                other.checks == checks) &&
            (identical(
                  other.durationMs,
                  durationMs,
                ) ||
                other.durationMs == durationMs) &&
            (identical(
                  other.tokens,
                  tokens,
                ) ||
                other.tokens == tokens) &&
            (identical(
                  other.typedAs,
                  typedAs,
                ) ||
                other.typedAs == typedAs);
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      step,
      loop,
      by,
      everySeconds,
      reason,
      checks,
      durationMs,
      tokens,
      typedAs,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'GoalLine',
      'step': step.toJson(),
      'loop': loop,
      if (by != null) 'by': by?.toJson(),
      if (everySeconds != null) 'everySeconds': everySeconds,
      if (reason != null) 'reason': reason,
      if (checks != null) 'checks': checks,
      if (durationMs != null) 'durationMs': durationMs,
      if (tokens != null) 'tokens': tokens,
      if (typedAs != null) 'typedAs': typedAs,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'GoalLine',
      'step': step.toJson(),
      'loop': loop,
      if (by != null) 'by': by?.toJson(),
      if (everySeconds != null) 'everySeconds': everySeconds,
      if (reason != null) 'reason': reason,
      if (checks != null) 'checks': checks,
      if (durationMs != null) 'durationMs': durationMs,
      if (tokens != null) 'tokens': tokens,
    };
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _GoalLineImpl extends GoalLine {
  const _GoalLineImpl({
    required _ipnzcrqv.GoalStep step,
    required bool loop,
    _igggh86p.GoalActor? by,
    int? everySeconds,
    String? reason,
    int? checks,
    int? durationMs,
    int? tokens,
    String? typedAs,
  }) : super._(
         step: step,
         loop: loop,
         by: by,
         everySeconds: everySeconds,
         reason: reason,
         checks: checks,
         durationMs: durationMs,
         tokens: tokens,
         typedAs: typedAs,
       );

  /// Returns a shallow copy of this [GoalLine]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  GoalLine copyWith({
    _ipnzcrqv.GoalStep? step,
    bool? loop,
    Object? by = _Undefined,
    Object? everySeconds = _Undefined,
    Object? reason = _Undefined,
    Object? checks = _Undefined,
    Object? durationMs = _Undefined,
    Object? tokens = _Undefined,
    Object? typedAs = _Undefined,
  }) {
    return GoalLine(
      step: step ?? this.step,
      loop: loop ?? this.loop,
      by: by is _igggh86p.GoalActor? ? by : this.by,
      everySeconds: everySeconds is int? ? everySeconds : this.everySeconds,
      reason: reason is String? ? reason : this.reason,
      checks: checks is int? ? checks : this.checks,
      durationMs: durationMs is int? ? durationMs : this.durationMs,
      tokens: tokens is int? ? tokens : this.tokens,
      typedAs: typedAs is String? ? typedAs : this.typedAs,
    );
  }
}
