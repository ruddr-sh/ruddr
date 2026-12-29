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

/// A picture you pasted into a box, as its draft keeps it (S748; chat.md,
/// Your draft follows you): put up as you pasted it (pictures.begin), so
/// that it stands on your other devices and goes as it is.
abstract class DraftImage
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  DraftImage._({
    required this.id,
    required this.name,
    this.at,
  });

  factory DraftImage({
    required String id,
    required String name,
    int? at,
  }) = _DraftImageImpl;

  factory DraftImage.fromJson(Map<String, dynamic> jsonSerialization) {
    return DraftImage(
      id: jsonSerialization['id'] as String,
      name: jsonSerialization['name'] as String,
      at: jsonSerialization['at'] as int?,
    );
  }

  /// The picture's id, as pictures.begin answered with it, or that of any
  /// picture a message or a note of yours has (S795).
  String id;

  /// The name you pasted it by, such as `pasted-1432.png`.
  String name;

  /// Its place in the draft's words: how many of their UTF-16 code units,
  /// as Dart counts them, stand before it; null for one that waits after
  /// them all. The words hold no mark of it, and those at one place stand
  /// in the list's order.
  int? at;

  /// Returns a shallow copy of this [DraftImage]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  DraftImage copyWith({
    String? id,
    String? name,
    int? at,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'DraftImage',
      'id': id,
      'name': name,
      if (at != null) 'at': at,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'DraftImage',
      'id': id,
      'name': name,
      if (at != null) 'at': at,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _DraftImageImpl extends DraftImage {
  _DraftImageImpl({
    required String id,
    required String name,
    int? at,
  }) : super._(
         id: id,
         name: name,
         at: at,
       );

  /// Returns a shallow copy of this [DraftImage]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  DraftImage copyWith({
    String? id,
    String? name,
    Object? at = _Undefined,
  }) {
    return DraftImage(
      id: id ?? this.id,
      name: name ?? this.name,
      at: at is int? ? at : this.at,
    );
  }
}
