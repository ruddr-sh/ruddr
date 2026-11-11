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
import 'dart:typed_data' as _idt;
import 'package:serverpod_client/serverpod_client.dart' as _isc;

/// An image you send with a message (S72; shell.md, The composer): the
/// name the app gave it, such as `pasted-1432.png`, and its bytes. The
/// server saves it under its data directory, in the chat's folder, and the
/// agent gets its path.
abstract class ChatImage
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatImage._({
    required this.name,
    required this.bytes,
  });

  factory ChatImage({
    required String name,
    required _idt.ByteData bytes,
  }) = _ChatImageImpl;

  factory ChatImage.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatImage(
      name: jsonSerialization['name'] as String,
      bytes: _isc.ByteDataJsonExtension.fromJson(jsonSerialization['bytes']),
    );
  }

  String name;

  _idt.ByteData bytes;

  /// Returns a shallow copy of this [ChatImage]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatImage copyWith({
    String? name,
    _idt.ByteData? bytes,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatImage',
      'name': name,
      'bytes': bytes.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatImage',
      'name': name,
      'bytes': bytes.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ChatImageImpl extends ChatImage {
  _ChatImageImpl({
    required String name,
    required _idt.ByteData bytes,
  }) : super._(
         name: name,
         bytes: bytes,
       );

  /// Returns a shallow copy of this [ChatImage]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatImage copyWith({
    String? name,
    _idt.ByteData? bytes,
  }) {
    return ChatImage(
      name: name ?? this.name,
      bytes: bytes ?? this.bytes.clone(),
    );
  }
}
