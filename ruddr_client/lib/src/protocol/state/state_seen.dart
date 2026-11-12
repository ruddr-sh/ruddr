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

/// When you last read a chat's state whole (quiet.md, Since you looked;
/// design page 8, Mark all read): the time of the newest version the app
/// showed you, as its stream gave it, one row per chat for every device.
/// Every item's versions up to it count as read. It never moves back.
abstract class StateSeen
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  StateSeen._({
    this.id,
    required this.chatId,
    required this.seenAt,
  });

  factory StateSeen({
    int? id,
    required int chatId,
    required DateTime seenAt,
  }) = _StateSeenImpl;

  factory StateSeen.fromJson(Map<String, dynamic> jsonSerialization) {
    return StateSeen(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      seenAt: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['seenAt']),
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  int chatId;

  DateTime seenAt;

  /// Returns a shallow copy of this [StateSeen]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  StateSeen copyWith({
    int? id,
    int? chatId,
    DateTime? seenAt,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'StateSeen',
      if (id != null) 'id': id,
      'chatId': chatId,
      'seenAt': seenAt.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'StateSeen',
      if (id != null) 'id': id,
      'chatId': chatId,
      'seenAt': seenAt.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _StateSeenImpl extends StateSeen {
  _StateSeenImpl({
    int? id,
    required int chatId,
    required DateTime seenAt,
  }) : super._(
         id: id,
         chatId: chatId,
         seenAt: seenAt,
       );

  /// Returns a shallow copy of this [StateSeen]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  StateSeen copyWith({
    Object? id = _Undefined,
    int? chatId,
    DateTime? seenAt,
  }) {
    return StateSeen(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      seenAt: seenAt ?? this.seenAt,
    );
  }
}
