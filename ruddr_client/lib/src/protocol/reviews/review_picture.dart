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

/// A picture of a review's Markdown file, as `reviews.picture` reads it from
/// git (S946).
abstract class ReviewPicture
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewPicture._({
    required this.path,
    required this.blob,
    required this.type,
    required this.size,
    this.bytes,
  });

  factory ReviewPicture({
    required String path,
    required String blob,
    required String type,
    required int size,
    _idt.ByteData? bytes,
  }) = _ReviewPictureImpl;

  factory ReviewPicture.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewPicture(
      path: jsonSerialization['path'] as String,
      blob: jsonSerialization['blob'] as String,
      type: jsonSerialization['type'] as String,
      size: jsonSerialization['size'] as int,
      bytes: jsonSerialization['bytes'] == null
          ? null
          : _isc.ByteDataJsonExtension.fromJson(jsonSerialization['bytes']),
    );
  }

  /// Its path at that end, as [ReviewLinked.path] is one.
  String path;

  /// Its blob: the same one at both ends is a picture that didn't change.
  String blob;

  /// Its type by its name, as `image/png`.
  String type;

  /// How many bytes it has.
  int size;

  /// Its bytes; null for more than 4 MB of them, and for the blob the caller
  /// said it has.
  _idt.ByteData? bytes;

  /// Returns a shallow copy of this [ReviewPicture]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewPicture copyWith({
    String? path,
    String? blob,
    String? type,
    int? size,
    _idt.ByteData? bytes,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewPicture',
      'path': path,
      'blob': blob,
      'type': type,
      'size': size,
      if (bytes != null) 'bytes': bytes?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewPicture',
      'path': path,
      'blob': blob,
      'type': type,
      'size': size,
      if (bytes != null) 'bytes': bytes?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewPictureImpl extends ReviewPicture {
  _ReviewPictureImpl({
    required String path,
    required String blob,
    required String type,
    required int size,
    _idt.ByteData? bytes,
  }) : super._(
         path: path,
         blob: blob,
         type: type,
         size: size,
         bytes: bytes,
       );

  /// Returns a shallow copy of this [ReviewPicture]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewPicture copyWith({
    String? path,
    String? blob,
    String? type,
    int? size,
    Object? bytes = _Undefined,
  }) {
    return ReviewPicture(
      path: path ?? this.path,
      blob: blob ?? this.blob,
      type: type ?? this.type,
      size: size ?? this.size,
      bytes: bytes is _idt.ByteData? ? bytes : this.bytes?.clone(),
    );
  }
}
