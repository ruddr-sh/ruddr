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
import '../../chats/model/chat_goal_state.dart' as _ipuow20d;
import '../../chats/model/goal_action.dart' as _ianq3yqc;
import '../../transcripts/goal_actor.dart' as _it6lkwh2;

/// A chat's goal as it stands (S531; goals.md, It stands on the box's
/// head), read from what its agent writes: Claude's last `goal_status`
/// line, Grok's goal as its session's store holds it, Codex's as its
/// thread's row does (S534). None once it's met or cleared.
abstract class ChatGoal
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatGoal._({
    required this.objective,
    required this.state,
    this.since,
    this.checks,
    this.reason,
    this.pausedBy,
    this.workedMs,
    this.tokens,
    this.budget,
    this.actions,
  });

  factory ChatGoal({
    required String objective,
    required _ipuow20d.ChatGoalState state,
    DateTime? since,
    int? checks,
    String? reason,
    _it6lkwh2.GoalActor? pausedBy,
    int? workedMs,
    int? tokens,
    int? budget,
    List<_ianq3yqc.GoalAction>? actions,
  }) = _ChatGoalImpl;

  factory ChatGoal.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatGoal(
      objective: jsonSerialization['objective'] as String,
      state: _ipuow20d.ChatGoalState.fromJson(
        (jsonSerialization['state'] as String),
      ),
      since: jsonSerialization['since'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['since']),
      checks: jsonSerialization['checks'] as int?,
      reason: jsonSerialization['reason'] as String?,
      pausedBy: jsonSerialization['pausedBy'] == null
          ? null
          : _it6lkwh2.GoalActor.fromJson(
              (jsonSerialization['pausedBy'] as String),
            ),
      workedMs: jsonSerialization['workedMs'] as int?,
      tokens: jsonSerialization['tokens'] as int?,
      budget: jsonSerialization['budget'] as int?,
      actions: jsonSerialization['actions'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_ianq3yqc.GoalAction>>(
              jsonSerialization['actions'],
            ),
    );
  }

  /// Its words: Claude's condition, Grok's objective.
  String objective;

  _ipuow20d.ChatGoalState state;

  /// When it was set; null where its agent doesn't tell.
  DateTime? since;

  /// Claude's: the checks not met since it was set, "Checked twice, not
  /// met"; null for the other agents'.
  int? checks;

  /// Claude's: why its last check wasn't met.
  String? reason;

  /// Paused: who paused it, where its agent tells; null otherwise.
  _it6lkwh2.GoalActor? pausedBy;

  /// The time its agent has worked toward it, in milliseconds, and the
  /// tokens it took, as Grok's and Codex's goals count them. Null where
  /// its agent counts none.
  int? workedMs;

  int? tokens;

  /// The tokens it may take, where it was given a budget, as Codex's may
  /// be (S534), against which its [tokens] stand once it went over; null
  /// for none.
  int? budget;

  /// What it takes from the strip as it stands, its agent's: Claude's
  /// clear; Grok's pause while it works, resume while it's paused, and
  /// no clear, which 2.0.25 refuses; Codex's each of them, but no resume
  /// past its budget (S534). Null from a server before S531.
  List<_ianq3yqc.GoalAction>? actions;

  /// Returns a shallow copy of this [ChatGoal]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatGoal copyWith({
    String? objective,
    _ipuow20d.ChatGoalState? state,
    DateTime? since = const _isc.$UndefinedDateTime(),
    int? checks,
    String? reason,
    _it6lkwh2.GoalActor? pausedBy,
    int? workedMs,
    int? tokens,
    int? budget,
    List<_ianq3yqc.GoalAction>? actions =
        const _isc.$UndefinedList<_ianq3yqc.GoalAction>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatGoal',
      'objective': objective,
      'state': state.toJson(),
      if (since != null) 'since': since?.toJson(),
      if (checks != null) 'checks': checks,
      if (reason != null) 'reason': reason,
      if (pausedBy != null) 'pausedBy': pausedBy?.toJson(),
      if (workedMs != null) 'workedMs': workedMs,
      if (tokens != null) 'tokens': tokens,
      if (budget != null) 'budget': budget,
      if (actions != null)
        'actions': actions?.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatGoal',
      'objective': objective,
      'state': state.toJson(),
      if (since != null) 'since': since?.toJson(),
      if (checks != null) 'checks': checks,
      if (reason != null) 'reason': reason,
      if (pausedBy != null) 'pausedBy': pausedBy?.toJson(),
      if (workedMs != null) 'workedMs': workedMs,
      if (tokens != null) 'tokens': tokens,
      if (budget != null) 'budget': budget,
      if (actions != null)
        'actions': actions?.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ChatGoalImpl extends ChatGoal {
  _ChatGoalImpl({
    required String objective,
    required _ipuow20d.ChatGoalState state,
    DateTime? since,
    int? checks,
    String? reason,
    _it6lkwh2.GoalActor? pausedBy,
    int? workedMs,
    int? tokens,
    int? budget,
    List<_ianq3yqc.GoalAction>? actions,
  }) : super._(
         objective: objective,
         state: state,
         since: since,
         checks: checks,
         reason: reason,
         pausedBy: pausedBy,
         workedMs: workedMs,
         tokens: tokens,
         budget: budget,
         actions: actions,
       );

  /// Returns a shallow copy of this [ChatGoal]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatGoal copyWith({
    String? objective,
    _ipuow20d.ChatGoalState? state,
    DateTime? since = const _isc.$UndefinedDateTime(),
    Object? checks = _Undefined,
    Object? reason = _Undefined,
    Object? pausedBy = _Undefined,
    Object? workedMs = _Undefined,
    Object? tokens = _Undefined,
    Object? budget = _Undefined,
    List<_ianq3yqc.GoalAction>? actions =
        const _isc.$UndefinedList<_ianq3yqc.GoalAction>(),
  }) {
    return ChatGoal(
      objective: objective ?? this.objective,
      state: state ?? this.state,
      since: since is _isc.UndefinedSentinel ? this.since : since,
      checks: checks is int? ? checks : this.checks,
      reason: reason is String? ? reason : this.reason,
      pausedBy: pausedBy is _it6lkwh2.GoalActor? ? pausedBy : this.pausedBy,
      workedMs: workedMs is int? ? workedMs : this.workedMs,
      tokens: tokens is int? ? tokens : this.tokens,
      budget: budget is int? ? budget : this.budget,
      actions: actions is _isc.UndefinedSentinel
          ? this.actions?.map((e0) => e0).toList()
          : actions,
    );
  }
}
