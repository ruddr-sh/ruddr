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

/// A chat's draft (SPEC §6, §12.2): what you're writing in its composer,
/// as the server last stored it, from any device.
abstract class ChatDraft
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatDraft._({
    required this.text,
    required this.at,
    required this.version,
  });

  factory ChatDraft({
    required String text,
    required DateTime at,
    required int version,
  }) = _ChatDraftImpl;

  factory ChatDraft.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatDraft(
      text: jsonSerialization['text'] as String,
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      version: jsonSerialization['version'] as int,
    );
  }

  /// Its text; empty when there's none.
  String text;

  /// When the server stored it (the chat's draftAt), by its own clock; for
  /// a chat never written to, when the chat was created.
  DateTime at;

  /// Its number (the chat's draftVersion): one more each write or clear,
  /// 0 for a chat never written to.
  int version;

  /// Returns a shallow copy of this [ChatDraft]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatDraft copyWith({
    String? text,
    DateTime? at,
    int? version,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatDraft',
      'text': text,
      'at': at.toJson(),
      'version': version,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatDraft',
      'text': text,
      'at': at.toJson(),
      'version': version,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ChatDraftImpl extends ChatDraft {
  _ChatDraftImpl({
    required String text,
    required DateTime at,
    required int version,
  }) : super._(
         text: text,
         at: at,
         version: version,
       );

  /// Returns a shallow copy of this [ChatDraft]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatDraft copyWith({
    String? text,
    DateTime? at,
    int? version,
  }) {
    return ChatDraft(
      text: text ?? this.text,
      at: at ?? this.at,
      version: version ?? this.version,
    );
  }
}
