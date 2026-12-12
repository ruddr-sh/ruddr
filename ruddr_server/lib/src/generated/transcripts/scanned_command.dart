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

/// A command a transcript's scan found its agent left running, or a call
/// that may leave one (S354; KeptScan.commands): its ids, its command as
/// the chat shows it and when it started, and for Codex's where its call
/// is and its record.
abstract class ScannedCommand
    implements _is.SerializableModel, _is.ProtocolSerialization {
  ScannedCommand._({
    this.call,
    this.task,
    this.command,
    this.code,
    required this.since,
    this.callAt,
    this.record,
    this.recordAt,
    this.passed,
    this.late,
  });

  factory ScannedCommand({
    String? call,
    String? task,
    String? command,
    bool? code,
    required DateTime since,
    int? callAt,
    String? record,
    int? recordAt,
    bool? passed,
    bool? late,
  }) = _ScannedCommandImpl;

  factory ScannedCommand.fromJson(Map<String, dynamic> jsonSerialization) {
    return ScannedCommand(
      call: jsonSerialization['call'] as String?,
      task: jsonSerialization['task'] as String?,
      command: jsonSerialization['command'] as String?,
      code: jsonSerialization['code'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['code']),
      since: _is.DateTimeJsonExtension.fromJson(jsonSerialization['since']),
      callAt: jsonSerialization['callAt'] as int?,
      record: jsonSerialization['record'] as String?,
      recordAt: jsonSerialization['recordAt'] as int?,
      passed: jsonSerialization['passed'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['passed']),
      late: jsonSerialization['late'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['late']),
    );
  }

  /// The id of the call that started it; none for a Claude task, which
  /// its scan holds by its task alone.
  String? call;

  /// The task its call's result named, Claude's, or the session its
  /// call's output named, Codex's; none for a call whose result or
  /// output hasn't named one yet.
  String? task;

  /// Its command as the chat shows it, its call's one-line summary; none
  /// for a script that names none.
  String? command;

  /// Whether [command] is code, as its call's adapter marks its words
  /// (S426; ChatItem.toolSummaryCode); none for a scan kept before S426.
  bool? code;

  /// When its call was made.
  DateTime since;

  /// Codex's: where its call's line starts.
  int? callAt;

  /// Codex's: the id of its record once it ended, and where that
  /// record's line starts.
  String? record;

  int? recordAt;

  /// Codex's: whether a step of its agent's came since its call's
  /// output or its latest poll, and whether its record landed late.
  bool? passed;

  bool? late;

  /// Returns a shallow copy of this [ScannedCommand]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ScannedCommand copyWith({
    String? call,
    String? task,
    String? command,
    bool? code,
    DateTime? since,
    int? callAt,
    String? record,
    int? recordAt,
    bool? passed,
    bool? late,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ScannedCommand',
      if (call != null) 'call': call,
      if (task != null) 'task': task,
      if (command != null) 'command': command,
      if (code != null) 'code': code,
      'since': since.toJson(),
      if (callAt != null) 'callAt': callAt,
      if (record != null) 'record': record,
      if (recordAt != null) 'recordAt': recordAt,
      if (passed != null) 'passed': passed,
      if (late != null) 'late': late,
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

class _ScannedCommandImpl extends ScannedCommand {
  _ScannedCommandImpl({
    String? call,
    String? task,
    String? command,
    bool? code,
    required DateTime since,
    int? callAt,
    String? record,
    int? recordAt,
    bool? passed,
    bool? late,
  }) : super._(
         call: call,
         task: task,
         command: command,
         code: code,
         since: since,
         callAt: callAt,
         record: record,
         recordAt: recordAt,
         passed: passed,
         late: late,
       );

  /// Returns a shallow copy of this [ScannedCommand]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ScannedCommand copyWith({
    Object? call = _Undefined,
    Object? task = _Undefined,
    Object? command = _Undefined,
    Object? code = _Undefined,
    DateTime? since,
    Object? callAt = _Undefined,
    Object? record = _Undefined,
    Object? recordAt = _Undefined,
    Object? passed = _Undefined,
    Object? late = _Undefined,
  }) {
    return ScannedCommand(
      call: call is String? ? call : this.call,
      task: task is String? ? task : this.task,
      command: command is String? ? command : this.command,
      code: code is bool? ? code : this.code,
      since: since ?? this.since,
      callAt: callAt is int? ? callAt : this.callAt,
      record: record is String? ? record : this.record,
      recordAt: recordAt is int? ? recordAt : this.recordAt,
      passed: passed is bool? ? passed : this.passed,
      late: late is bool? ? late : this.late,
    );
  }
}
