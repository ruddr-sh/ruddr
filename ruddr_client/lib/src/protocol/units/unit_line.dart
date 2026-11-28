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

/// A line a unit's step owes a chat (S79): the work handed on to a member,
/// or what wakes the coordinator. It goes once, as a line of the chat's
/// watch, or typed in as one when no watch waits, as your notes do.
abstract class UnitLine
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  UnitLine._({
    this.id,
    required this.chatId,
    this.unitId,
    required this.at,
    required this.line,
    required this.wakes,
    this.toldAt,
  });

  factory UnitLine({
    int? id,
    required int chatId,
    int? unitId,
    required DateTime at,
    required String line,
    required bool wakes,
    DateTime? toldAt,
  }) = _UnitLineImpl;

  factory UnitLine.fromJson(Map<String, dynamic> jsonSerialization) {
    return UnitLine(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      unitId: jsonSerialization['unitId'] as int?,
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      line: jsonSerialization['line'] as String,
      wakes: _isc.BoolJsonExtension.fromJson(jsonSerialization['wakes']),
      toldAt: jsonSerialization['toldAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['toldAt']),
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  int chatId;

  /// The unit whose step owes it; null for a line of the coordinator's
  /// own commit's land, which is no unit's (S227).
  int? unitId;

  DateTime at;

  /// The line, its first line, and any text it carries under it.
  String line;

  /// Whether it wakes the coordinator: such lines wait a minute for those
  /// that come with them, and go as one.
  bool wakes;

  /// When it went in: typed in and taken by hc. Null while it's owed.
  DateTime? toldAt;

  /// Returns a shallow copy of this [UnitLine]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  UnitLine copyWith({
    int? id,
    int? chatId,
    int? unitId,
    DateTime? at,
    String? line,
    bool? wakes,
    DateTime? toldAt = const _isc.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'UnitLine',
      if (id != null) 'id': id,
      'chatId': chatId,
      if (unitId != null) 'unitId': unitId,
      'at': at.toJson(),
      'line': line,
      'wakes': wakes,
      if (toldAt != null) 'toldAt': toldAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'UnitLine',
      if (id != null) 'id': id,
      'chatId': chatId,
      if (unitId != null) 'unitId': unitId,
      'at': at.toJson(),
      'line': line,
      'wakes': wakes,
      if (toldAt != null) 'toldAt': toldAt?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UnitLineImpl extends UnitLine {
  _UnitLineImpl({
    int? id,
    required int chatId,
    int? unitId,
    required DateTime at,
    required String line,
    required bool wakes,
    DateTime? toldAt,
  }) : super._(
         id: id,
         chatId: chatId,
         unitId: unitId,
         at: at,
         line: line,
         wakes: wakes,
         toldAt: toldAt,
       );

  /// Returns a shallow copy of this [UnitLine]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  UnitLine copyWith({
    Object? id = _Undefined,
    int? chatId,
    Object? unitId = _Undefined,
    DateTime? at,
    String? line,
    bool? wakes,
    DateTime? toldAt = const _isc.$UndefinedDateTime(),
  }) {
    return UnitLine(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      unitId: unitId is int? ? unitId : this.unitId,
      at: at ?? this.at,
      line: line ?? this.line,
      wakes: wakes ?? this.wakes,
      toldAt: toldAt is _isc.UndefinedSentinel ? this.toldAt : toldAt,
    );
  }
}
