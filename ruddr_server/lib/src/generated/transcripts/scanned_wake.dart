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

/// A wake a transcript's scan found its agent set for itself that hasn't
/// come (S452; KeptScan.wakes): Claude's ScheduleWakeup's, by when it's
/// due, or a cron's, by its id; Grok's loop's command, by its task (S541);
/// and when its call's result set it.
abstract class ScannedWake
    implements _is.SerializableModel, _is.ProtocolSerialization {
  ScannedWake._({
    this.cron,
    this.task,
    this.call,
    this.once,
    this.due,
    required this.since,
  });

  factory ScannedWake({
    String? cron,
    String? task,
    String? call,
    bool? once,
    DateTime? due,
    required DateTime since,
  }) = _ScannedWakeImpl;

  factory ScannedWake.fromJson(Map<String, dynamic> jsonSerialization) {
    return ScannedWake(
      cron: jsonSerialization['cron'] as String?,
      task: jsonSerialization['task'] as String?,
      call: jsonSerialization['call'] as String?,
      once: jsonSerialization['once'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['once']),
      due: jsonSerialization['due'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['due']),
      since: _is.DateTimeJsonExtension.fromJson(jsonSerialization['since']),
    );
  }

  /// Its cron's id, CronCreate's; none for a ScheduleWakeup's.
  String? cron;

  /// Grok's: the task its loop's command runs as, and the id of the line
  /// of the call that left it running (S541; GrokCommands); none for
  /// Claude's.
  String? task;

  String? call;

  /// Whether its cron fires once, and is gone once it fired.
  bool? once;

  /// When a ScheduleWakeup's is due, or Grok's loop's first firing; none
  /// for a cron's.
  DateTime? due;

  DateTime since;

  /// Returns a shallow copy of this [ScannedWake]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ScannedWake copyWith({
    String? cron,
    String? task,
    String? call,
    bool? once,
    DateTime? due = const _is.$UndefinedDateTime(),
    DateTime? since,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ScannedWake',
      if (cron != null) 'cron': cron,
      if (task != null) 'task': task,
      if (call != null) 'call': call,
      if (once != null) 'once': once,
      if (due != null) 'due': due?.toJson(),
      'since': since.toJson(),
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

class _ScannedWakeImpl extends ScannedWake {
  _ScannedWakeImpl({
    String? cron,
    String? task,
    String? call,
    bool? once,
    DateTime? due,
    required DateTime since,
  }) : super._(
         cron: cron,
         task: task,
         call: call,
         once: once,
         due: due,
         since: since,
       );

  /// Returns a shallow copy of this [ScannedWake]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ScannedWake copyWith({
    Object? cron = _Undefined,
    Object? task = _Undefined,
    Object? call = _Undefined,
    Object? once = _Undefined,
    DateTime? due = const _is.$UndefinedDateTime(),
    DateTime? since,
  }) {
    return ScannedWake(
      cron: cron is String? ? cron : this.cron,
      task: task is String? ? task : this.task,
      call: call is String? ? call : this.call,
      once: once is bool? ? once : this.once,
      due: due is _is.UndefinedSentinel ? this.due : due,
      since: since ?? this.since,
    );
  }
}
