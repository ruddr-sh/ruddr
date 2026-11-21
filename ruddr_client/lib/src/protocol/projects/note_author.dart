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

/// The chat that left a note, a flag (S150; flags.md, A flag is a note an
/// agent left): the chat, and the unit the flag came from.
abstract class NoteAuthor
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  NoteAuthor._({
    required this.chatId,
    this.name,
    this.unit,
  });

  factory NoteAuthor({
    required int chatId,
    String? name,
    String? unit,
  }) = _NoteAuthorImpl;

  factory NoteAuthor.fromJson(Map<String, dynamic> jsonSerialization) {
    return NoteAuthor(
      chatId: jsonSerialization['chatId'] as int,
      name: jsonSerialization['name'] as String?,
      unit: jsonSerialization['unit'] as String?,
    );
  }

  int chatId;

  /// The chat's name as the rail shows it; null when it shows none, or
  /// for a chat deleted since.
  String? name;

  /// The unit it came from, as `L179`, read from the flag's id; null for
  /// none.
  String? unit;

  /// Returns a shallow copy of this [NoteAuthor]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  NoteAuthor copyWith({
    int? chatId,
    String? name,
    String? unit,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'NoteAuthor',
      'chatId': chatId,
      if (name != null) 'name': name,
      if (unit != null) 'unit': unit,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'NoteAuthor',
      'chatId': chatId,
      if (name != null) 'name': name,
      if (unit != null) 'unit': unit,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _NoteAuthorImpl extends NoteAuthor {
  _NoteAuthorImpl({
    required int chatId,
    String? name,
    String? unit,
  }) : super._(
         chatId: chatId,
         name: name,
         unit: unit,
       );

  /// Returns a shallow copy of this [NoteAuthor]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  NoteAuthor copyWith({
    int? chatId,
    Object? name = _Undefined,
    Object? unit = _Undefined,
  }) {
    return NoteAuthor(
      chatId: chatId ?? this.chatId,
      name: name is String? ? name : this.name,
      unit: unit is String? ? unit : this.unit,
    );
  }
}
