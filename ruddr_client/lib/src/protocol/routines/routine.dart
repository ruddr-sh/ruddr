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

/// What a chat's agent does by itself at a time that comes back, as the
/// week's posts every Sunday at 10:00 (S682; routines.md): its agent set
/// it with `ruddr routine set`, for its own chat alone. The app lists it,
/// switches it off and on, and deletes it (`routines.watch`).
abstract class Routine
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  Routine._({
    this.id,
    required this.chatId,
    required this.name,
    required this.instructions,
    this.runs,
    this.days,
    this.times,
    this.clockOffset,
    this.nextAt,
    required this.active,
    this.startsFresh,
  });

  factory Routine({
    int? id,
    required int chatId,
    required String name,
    required String instructions,
    String? runs,
    String? days,
    List<int>? times,
    int? clockOffset,
    DateTime? nextAt,
    required bool active,
    bool? startsFresh,
  }) = _RoutineImpl;

  factory Routine.fromJson(Map<String, dynamic> jsonSerialization) {
    return Routine(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      name: jsonSerialization['name'] as String,
      instructions: jsonSerialization['instructions'] as String,
      runs: jsonSerialization['runs'] as String?,
      days: jsonSerialization['days'] as String?,
      times: jsonSerialization['times'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<int>>(
              jsonSerialization['times'],
            ),
      clockOffset: jsonSerialization['clockOffset'] as int?,
      nextAt: jsonSerialization['nextAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['nextAt']),
      active: _isc.BoolJsonExtension.fromJson(jsonSerialization['active']),
      startsFresh: jsonSerialization['startsFresh'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['startsFresh']),
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  /// The chat whose agent set it, which its runs open turns in: it goes
  /// with the chat, stops while it's archived, and stays through a fresh
  /// start and a move to another agent.
  int chatId;

  /// Its name, which names it in its chat's thread, its lists and its
  /// agent's calls: one routine's in its chat, and never changed.
  String name;

  /// What its agent gets at each run, whole, in Markdown.
  String instructions;

  /// When it runs, in words, on the PC's clock: "Sundays at 10:00". Made
  /// from its cron each time it's read; null for a cron Ruddr has no words
  /// for, whose next run alone says it.
  String? runs;

  /// The days its words name, "Sundays", where they name times of day too:
  /// the app says them with [times], written as its own device writes the
  /// hour, in its words' place. Null where they name none, and from a server
  /// before it, whose words stand as they come.
  String? days;

  /// Those times of day, each in minutes after midnight on the PC's clock;
  /// null with [days].
  List<int>? times;

  /// How many minutes the PC's clock, which its words' time of day is on,
  /// stands from UTC at its next run, so that a phone in another zone says
  /// whose time it is. Null where its words name no time of day, and from a
  /// server before it.
  int? clockOffset;

  /// When it runs next, in UTC; null while it's off.
  DateTime? nextAt;

  /// Whether it's on: its switch.
  bool active;

  /// Whether each of its runs starts its chat fresh first, as its agent
  /// set it with `--fresh` (S705): a run then reads its own instructions,
  /// and not the whole conversation. A run goes on in the conversation where
  /// a fresh start would end what its agent left running. Null for one whose
  /// runs all do, and from a server before it.
  bool? startsFresh;

  /// Returns a shallow copy of this [Routine]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  Routine copyWith({
    int? id,
    int? chatId,
    String? name,
    String? instructions,
    String? runs,
    String? days,
    List<int>? times = const _isc.$UndefinedList<int>(),
    int? clockOffset,
    DateTime? nextAt = const _isc.$UndefinedDateTime(),
    bool? active,
    bool? startsFresh,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'Routine',
      if (id != null) 'id': id,
      'chatId': chatId,
      'name': name,
      'instructions': instructions,
      if (runs != null) 'runs': runs,
      if (days != null) 'days': days,
      if (times != null) 'times': times?.toJson(),
      if (clockOffset != null) 'clockOffset': clockOffset,
      if (nextAt != null) 'nextAt': nextAt?.toJson(),
      'active': active,
      if (startsFresh != null) 'startsFresh': startsFresh,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'Routine',
      if (id != null) 'id': id,
      'chatId': chatId,
      'name': name,
      'instructions': instructions,
      if (runs != null) 'runs': runs,
      if (days != null) 'days': days,
      if (times != null) 'times': times?.toJson(),
      if (clockOffset != null) 'clockOffset': clockOffset,
      if (nextAt != null) 'nextAt': nextAt?.toJson(),
      'active': active,
      if (startsFresh != null) 'startsFresh': startsFresh,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _RoutineImpl extends Routine {
  _RoutineImpl({
    int? id,
    required int chatId,
    required String name,
    required String instructions,
    String? runs,
    String? days,
    List<int>? times,
    int? clockOffset,
    DateTime? nextAt,
    required bool active,
    bool? startsFresh,
  }) : super._(
         id: id,
         chatId: chatId,
         name: name,
         instructions: instructions,
         runs: runs,
         days: days,
         times: times,
         clockOffset: clockOffset,
         nextAt: nextAt,
         active: active,
         startsFresh: startsFresh,
       );

  /// Returns a shallow copy of this [Routine]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  Routine copyWith({
    Object? id = _Undefined,
    int? chatId,
    String? name,
    String? instructions,
    Object? runs = _Undefined,
    Object? days = _Undefined,
    List<int>? times = const _isc.$UndefinedList<int>(),
    Object? clockOffset = _Undefined,
    DateTime? nextAt = const _isc.$UndefinedDateTime(),
    bool? active,
    Object? startsFresh = _Undefined,
  }) {
    return Routine(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      name: name ?? this.name,
      instructions: instructions ?? this.instructions,
      runs: runs is String? ? runs : this.runs,
      days: days is String? ? days : this.days,
      times: times is _isc.UndefinedSentinel
          ? this.times?.map((e0) => e0).toList()
          : times,
      clockOffset: clockOffset is int? ? clockOffset : this.clockOffset,
      nextAt: nextAt is _isc.UndefinedSentinel ? this.nextAt : nextAt,
      active: active ?? this.active,
      startsFresh: startsFresh is bool? ? startsFresh : this.startsFresh,
    );
  }
}
