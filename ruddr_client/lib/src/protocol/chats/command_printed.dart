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
import '../chats/run_record.dart' as _ibm02gro;

/// A command an agent left running, and what it printed so far (S976;
/// `chat.watchCommand`).
abstract class CommandPrinted
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  CommandPrinted._({
    required this.id,
    this.words,
    this.code,
    this.command,
    this.since,
    this.startedBy,
    required this.printed,
    required this.from,
    this.end,
    required this.record,
  });

  factory CommandPrinted({
    required String id,
    String? words,
    bool? code,
    String? command,
    DateTime? since,
    String? startedBy,
    required String printed,
    required int from,
    _idoy3mpd.RunEnd? end,
    required _ibm02gro.RunRecord record,
  }) = _CommandPrintedImpl;

  factory CommandPrinted.fromJson(Map<String, dynamic> jsonSerialization) {
    return CommandPrinted(
      id: jsonSerialization['id'] as String,
      words: jsonSerialization['words'] as String?,
      code: jsonSerialization['code'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['code']),
      command: jsonSerialization['command'] as String?,
      since: jsonSerialization['since'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['since']),
      startedBy: jsonSerialization['startedBy'] as String?,
      printed: jsonSerialization['printed'] as String,
      from: jsonSerialization['from'] as int,
      end: jsonSerialization['end'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_idoy3mpd.RunEnd>(
              jsonSerialization['end'],
            ),
      record: _ibm02gro.RunRecord.fromJson(
        (jsonSerialization['record'] as String),
      ),
    );
  }

  /// Its own id ([BackgroundRun.id]).
  String id;

  /// Its words, as [BackgroundRun.words] has them, and whether they're code.
  String? words;

  bool? code;

  /// The command itself, where [words] are its agent's own for it; null where
  /// that isn't told.
  String? command;

  DateTime? since;

  /// The id of the subagent that left it running; null for the chat's agent.
  String? startedBy;

  /// The end of what it printed, as its file holds it, its escape codes and
  /// carriage returns left in: its last 64 KB at most, from the start of a
  /// line, or of a character where one line is longer.
  String printed;

  /// The byte of its file, or of its agent's record of it, that [printed]
  /// begins at: 0 for all of it.
  int from;

  /// Null while it runs.
  _idoy3mpd.RunEnd? end;

  _ibm02gro.RunRecord record;

  /// Returns a shallow copy of this [CommandPrinted]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  CommandPrinted copyWith({
    String? id,
    String? words,
    bool? code,
    String? command,
    DateTime? since = const _isc.$UndefinedDateTime(),
    String? startedBy,
    String? printed,
    int? from,
    _idoy3mpd.RunEnd? end = const _UndefinedCommandPrinted$end(),
    _ibm02gro.RunRecord? record,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'CommandPrinted',
      'id': id,
      if (words != null) 'words': words,
      if (code != null) 'code': code,
      if (command != null) 'command': command,
      if (since != null) 'since': since?.toJson(),
      if (startedBy != null) 'startedBy': startedBy,
      'printed': printed,
      'from': from,
      if (end != null) 'end': end?.toJson(),
      'record': record.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'CommandPrinted',
      'id': id,
      if (words != null) 'words': words,
      if (code != null) 'code': code,
      if (command != null) 'command': command,
      if (since != null) 'since': since?.toJson(),
      if (startedBy != null) 'startedBy': startedBy,
      'printed': printed,
      'from': from,
      if (end != null) 'end': end?.toJsonForProtocol(),
      'record': record.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedCommandPrinted$end extends _isc.UndefinedSentinel
    implements _idoy3mpd.RunEnd {
  const _UndefinedCommandPrinted$end();
}

class _CommandPrintedImpl extends CommandPrinted {
  _CommandPrintedImpl({
    required String id,
    String? words,
    bool? code,
    String? command,
    DateTime? since,
    String? startedBy,
    required String printed,
    required int from,
    _idoy3mpd.RunEnd? end,
    required _ibm02gro.RunRecord record,
  }) : super._(
         id: id,
         words: words,
         code: code,
         command: command,
         since: since,
         startedBy: startedBy,
         printed: printed,
         from: from,
         end: end,
         record: record,
       );

  /// Returns a shallow copy of this [CommandPrinted]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  CommandPrinted copyWith({
    String? id,
    Object? words = _Undefined,
    Object? code = _Undefined,
    Object? command = _Undefined,
    DateTime? since = const _isc.$UndefinedDateTime(),
    Object? startedBy = _Undefined,
    String? printed,
    int? from,
    _idoy3mpd.RunEnd? end = const _UndefinedCommandPrinted$end(),
    _ibm02gro.RunRecord? record,
  }) {
    return CommandPrinted(
      id: id ?? this.id,
      words: words is String? ? words : this.words,
      code: code is bool? ? code : this.code,
      command: command is String? ? command : this.command,
      since: since is _isc.UndefinedSentinel ? this.since : since,
      startedBy: startedBy is String? ? startedBy : this.startedBy,
      printed: printed ?? this.printed,
      from: from ?? this.from,
      end: end is _isc.UndefinedSentinel ? this.end?.copyWith() : end,
      record: record ?? this.record,
    );
  }
}
