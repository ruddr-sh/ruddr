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

/// What the server has of a picture you put up (S795; pictures.begin): its
/// [id] once it's all there, or how much of it came before its connection
/// was cut.
abstract class PictureUp
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PictureUp._({
    this.id,
    required this.got,
  });

  factory PictureUp({
    String? id,
    required int got,
  }) = _PictureUpImpl;

  factory PictureUp.fromJson(Map<String, dynamic> jsonSerialization) {
    return PictureUp(
      id: jsonSerialization['id'] as String?,
      got: jsonSerialization['got'] as int,
    );
  }

  /// What a draft, a staged message and a message name it by
  /// ([DraftImage.id], [ChatImage.id]); null while it isn't all there.
  String? id;

  /// How many of its bytes are there: the rest go from this one on.
  int got;

  /// Returns a shallow copy of this [PictureUp]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  PictureUp copyWith({
    String? id,
    int? got,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PictureUp',
      if (id != null) 'id': id,
      'got': got,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PictureUp',
      if (id != null) 'id': id,
      'got': got,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _PictureUpImpl extends PictureUp {
  _PictureUpImpl({
    String? id,
    required int got,
  }) : super._(
         id: id,
         got: got,
       );

  /// Returns a shallow copy of this [PictureUp]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PictureUp copyWith({
    Object? id = _Undefined,
    int? got,
  }) {
    return PictureUp(
      id: id is String? ? id : this.id,
      got: got ?? this.got,
    );
  }
}
