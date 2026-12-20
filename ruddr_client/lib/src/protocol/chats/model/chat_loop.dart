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

/// A chat's loop as it stands (S531; goals.md, It stands on the box's
/// head), read from what its agent writes: Claude's newest CronCreate or
/// ScheduleWakeup that no CronDelete, stop or wake's turn without a next
/// ended; Grok's newest loop command still running. None once it stops.
abstract class ChatLoop
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatLoop._({
    required this.prompt,
    this.everySeconds,
    this.schedule,
    this.nextAt,
    required this.since,
    this.taskId,
  });

  factory ChatLoop({
    required String prompt,
    int? everySeconds,
    String? schedule,
    DateTime? nextAt,
    required DateTime since,
    String? taskId,
  }) = _ChatLoopImpl;

  factory ChatLoop.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatLoop(
      prompt: jsonSerialization['prompt'] as String,
      everySeconds: jsonSerialization['everySeconds'] as int?,
      schedule: jsonSerialization['schedule'] as String?,
      nextAt: jsonSerialization['nextAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['nextAt']),
      since: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['since']),
      taskId: jsonSerialization['taskId'] as String?,
    );
  }

  /// Its words, the prompt each firing runs.
  String prompt;

  /// How often it runs, in seconds; null for one at its agent's own pace,
  /// "When it sees fit".
  int? everySeconds;

  /// Its agent's own words for how often, Claude's "Every minute"; null
  /// where it gives none.
  String? schedule;

  /// When it fires next, as its agent tells or its interval gives; null
  /// where neither does.
  DateTime? nextAt;

  /// When it was set.
  DateTime since;

  /// Its agent's id of it: Claude's job's, Grok's task's; null where it
  /// has none.
  String? taskId;

  /// Returns a shallow copy of this [ChatLoop]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatLoop copyWith({
    String? prompt,
    int? everySeconds,
    String? schedule,
    DateTime? nextAt = const _isc.$UndefinedDateTime(),
    DateTime? since,
    String? taskId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatLoop',
      'prompt': prompt,
      if (everySeconds != null) 'everySeconds': everySeconds,
      if (schedule != null) 'schedule': schedule,
      if (nextAt != null) 'nextAt': nextAt?.toJson(),
      'since': since.toJson(),
      if (taskId != null) 'taskId': taskId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatLoop',
      'prompt': prompt,
      if (everySeconds != null) 'everySeconds': everySeconds,
      if (schedule != null) 'schedule': schedule,
      if (nextAt != null) 'nextAt': nextAt?.toJson(),
      'since': since.toJson(),
      if (taskId != null) 'taskId': taskId,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ChatLoopImpl extends ChatLoop {
  _ChatLoopImpl({
    required String prompt,
    int? everySeconds,
    String? schedule,
    DateTime? nextAt,
    required DateTime since,
    String? taskId,
  }) : super._(
         prompt: prompt,
         everySeconds: everySeconds,
         schedule: schedule,
         nextAt: nextAt,
         since: since,
         taskId: taskId,
       );

  /// Returns a shallow copy of this [ChatLoop]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatLoop copyWith({
    String? prompt,
    Object? everySeconds = _Undefined,
    Object? schedule = _Undefined,
    DateTime? nextAt = const _isc.$UndefinedDateTime(),
    DateTime? since,
    Object? taskId = _Undefined,
  }) {
    return ChatLoop(
      prompt: prompt ?? this.prompt,
      everySeconds: everySeconds is int? ? everySeconds : this.everySeconds,
      schedule: schedule is String? ? schedule : this.schedule,
      nextAt: nextAt is _isc.UndefinedSentinel ? this.nextAt : nextAt,
      since: since ?? this.since,
      taskId: taskId is String? ? taskId : this.taskId,
    );
  }
}
