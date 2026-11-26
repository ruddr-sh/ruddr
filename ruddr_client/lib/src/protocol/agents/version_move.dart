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

/// One move of a chat's agent onto a newer Claude Code or Codex (S147;
/// agents.md, Onto a new Claude Code or Codex), kept as its record's
/// version move goes: begun once it starts, over once it settled or was
/// kept failed. Its chat's line comes from it once it's over: "Now on
/// Claude Code 2.1.330", or "Couldn't move to Claude Code 2.1.330" with
/// why. The move itself is its agent's record's (AgentRecord.versionMoves).
abstract class VersionMove
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  VersionMove._({
    this.id,
    required this.chatId,
    required this.version,
    this.terminal,
    required this.startedAt,
    this.at,
    this.failure,
  });

  factory VersionMove({
    int? id,
    required int chatId,
    required String version,
    String? terminal,
    required DateTime startedAt,
    DateTime? at,
    String? failure,
  }) = _VersionMoveImpl;

  factory VersionMove.fromJson(Map<String, dynamic> jsonSerialization) {
    return VersionMove(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      version: jsonSerialization['version'] as String,
      terminal: jsonSerialization['terminal'] as String?,
      startedAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['startedAt'],
      ),
      at: jsonSerialization['at'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      failure: jsonSerialization['failure'] as String?,
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  int chatId;

  /// The version its line names: the one its move launched, as its new
  /// terminal's label has it, until that terminal's own transcript names
  /// its own, then that one; the one it moves to while it's under way, and
  /// the one it couldn't move to, for one kept failed.
  String version;

  /// The terminal it came back on, by its hc address, whose own version
  /// the line takes once it's read; null while it's under way, and for one
  /// kept failed.
  String? terminal;

  /// When it began, its old terminal stopped for it, by the fleet's clock,
  /// in UTC, as its record keeps it.
  DateTime startedAt;

  /// When its agent came back on it, or couldn't, in UTC: the line's time.
  /// Null while it's under way.
  DateTime? at;

  /// Why its agent couldn't come back; null for one that came back, and
  /// while it's under way.
  String? failure;

  /// Returns a shallow copy of this [VersionMove]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  VersionMove copyWith({
    int? id,
    int? chatId,
    String? version,
    String? terminal,
    DateTime? startedAt,
    DateTime? at = const _isc.$UndefinedDateTime(),
    String? failure,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'VersionMove',
      if (id != null) 'id': id,
      'chatId': chatId,
      'version': version,
      if (terminal != null) 'terminal': terminal,
      'startedAt': startedAt.toJson(),
      if (at != null) 'at': at?.toJson(),
      if (failure != null) 'failure': failure,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'VersionMove',
      if (id != null) 'id': id,
      'chatId': chatId,
      'version': version,
      if (terminal != null) 'terminal': terminal,
      'startedAt': startedAt.toJson(),
      if (at != null) 'at': at?.toJson(),
      if (failure != null) 'failure': failure,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _VersionMoveImpl extends VersionMove {
  _VersionMoveImpl({
    int? id,
    required int chatId,
    required String version,
    String? terminal,
    required DateTime startedAt,
    DateTime? at,
    String? failure,
  }) : super._(
         id: id,
         chatId: chatId,
         version: version,
         terminal: terminal,
         startedAt: startedAt,
         at: at,
         failure: failure,
       );

  /// Returns a shallow copy of this [VersionMove]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  VersionMove copyWith({
    Object? id = _Undefined,
    int? chatId,
    String? version,
    Object? terminal = _Undefined,
    DateTime? startedAt,
    DateTime? at = const _isc.$UndefinedDateTime(),
    Object? failure = _Undefined,
  }) {
    return VersionMove(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      version: version ?? this.version,
      terminal: terminal is String? ? terminal : this.terminal,
      startedAt: startedAt ?? this.startedAt,
      at: at is _isc.UndefinedSentinel ? this.at : at,
      failure: failure is String? ? failure : this.failure,
    );
  }
}
