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
    this.nextAt,
    required this.active,
  });

  factory Routine({
    int? id,
    required int chatId,
    required String name,
    required String instructions,
    String? runs,
    DateTime? nextAt,
    required bool active,
  }) = _RoutineImpl;

  factory Routine.fromJson(Map<String, dynamic> jsonSerialization) {
    return Routine(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      name: jsonSerialization['name'] as String,
      instructions: jsonSerialization['instructions'] as String,
      runs: jsonSerialization['runs'] as String?,
      nextAt: jsonSerialization['nextAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['nextAt']),
      active: _isc.BoolJsonExtension.fromJson(jsonSerialization['active']),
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

  /// When it runs next, in UTC; null while it's off.
  DateTime? nextAt;

  /// Whether it's on: its switch.
  bool active;

  /// Returns a shallow copy of this [Routine]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  Routine copyWith({
    int? id,
    int? chatId,
    String? name,
    String? instructions,
    String? runs,
    DateTime? nextAt = const _isc.$UndefinedDateTime(),
    bool? active,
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
      if (nextAt != null) 'nextAt': nextAt?.toJson(),
      'active': active,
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
      if (nextAt != null) 'nextAt': nextAt?.toJson(),
      'active': active,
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
    DateTime? nextAt,
    required bool active,
  }) : super._(
         id: id,
         chatId: chatId,
         name: name,
         instructions: instructions,
         runs: runs,
         nextAt: nextAt,
         active: active,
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
    DateTime? nextAt = const _isc.$UndefinedDateTime(),
    bool? active,
  }) {
    return Routine(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      name: name ?? this.name,
      instructions: instructions ?? this.instructions,
      runs: runs is String? ? runs : this.runs,
      nextAt: nextAt is _isc.UndefinedSentinel ? this.nextAt : nextAt,
      active: active ?? this.active,
    );
  }
}
