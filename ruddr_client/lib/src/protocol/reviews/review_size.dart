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

/// How much a review changes, as Code's Work counts it (S1022; review.md, *A
/// PR's card in the chat says how it stands*): generated code left out, so its
/// card and its row in Work say one number.
abstract class ReviewSize
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewSize._({
    required this.files,
    required this.added,
    required this.removed,
  });

  factory ReviewSize({
    required int files,
    required int added,
    required int removed,
  }) = _ReviewSizeImpl;

  factory ReviewSize.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewSize(
      files: jsonSerialization['files'] as int,
      added: jsonSerialization['added'] as int,
      removed: jsonSerialization['removed'] as int,
    );
  }

  int files;

  /// Their lines added and removed.
  int added;

  int removed;

  /// Returns a shallow copy of this [ReviewSize]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewSize copyWith({
    int? files,
    int? added,
    int? removed,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewSize',
      'files': files,
      'added': added,
      'removed': removed,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewSize',
      'files': files,
      'added': added,
      'removed': removed,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ReviewSizeImpl extends ReviewSize {
  _ReviewSizeImpl({
    required int files,
    required int added,
    required int removed,
  }) : super._(
         files: files,
         added: added,
         removed: removed,
       );

  /// Returns a shallow copy of this [ReviewSize]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewSize copyWith({
    int? files,
    int? added,
    int? removed,
  }) {
    return ReviewSize(
      files: files ?? this.files,
      added: added ?? this.added,
      removed: removed ?? this.removed,
    );
  }
}
