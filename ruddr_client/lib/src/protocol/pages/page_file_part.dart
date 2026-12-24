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

/// A part of a file a page loads (L557), as `pages.filePart` and
/// `files.pageFilePart` give it: its bytes from where the range asked
/// starts, at most 1 MiB of them, none where that's past the file's end;
/// the whole file's size; and its mark, which changes as the file does.
abstract class PageFilePart
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PageFilePart._({
    required this.bytes,
    required this.size,
    required this.mark,
  });

  factory PageFilePart({
    required _idt.ByteData bytes,
    required int size,
    required String mark,
  }) = _PageFilePartImpl;

  factory PageFilePart.fromJson(Map<String, dynamic> jsonSerialization) {
    return PageFilePart(
      bytes: _isc.ByteDataJsonExtension.fromJson(jsonSerialization['bytes']),
      size: jsonSerialization['size'] as int,
      mark: jsonSerialization['mark'] as String,
    );
  }

  _idt.ByteData bytes;

  int size;

  String mark;

  /// Returns a shallow copy of this [PageFilePart]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  PageFilePart copyWith({
    _idt.ByteData? bytes,
    int? size,
    String? mark,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PageFilePart',
      'bytes': bytes.toJson(),
      'size': size,
      'mark': mark,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PageFilePart',
      'bytes': bytes.toJson(),
      'size': size,
      'mark': mark,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _PageFilePartImpl extends PageFilePart {
  _PageFilePartImpl({
    required _idt.ByteData bytes,
    required int size,
    required String mark,
  }) : super._(
         bytes: bytes,
         size: size,
         mark: mark,
       );

  /// Returns a shallow copy of this [PageFilePart]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PageFilePart copyWith({
    _idt.ByteData? bytes,
    int? size,
    String? mark,
  }) {
    return PageFilePart(
      bytes: bytes ?? this.bytes.clone(),
      size: size ?? this.size,
      mark: mark ?? this.mark,
    );
  }
}
