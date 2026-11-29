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
import 'package:ruddr_client/src/protocol/protocol.dart' as _iiuo4gst;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import '../reviews/review_change.dart' as _i3h7w6ml;

/// A file's changes in a review, with their lines and the commits that
/// wrote them (S224; review.md, Code first), as `reviews.changes` reads
/// them for that file alone as it shows, or as its fold opens.
abstract class ReviewChanges
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewChanges._({
    required this.base,
    required this.head,
    required this.path,
    required this.changes,
  });

  factory ReviewChanges({
    required String base,
    required String head,
    required String path,
    required List<_i3h7w6ml.ReviewChange> changes,
  }) = _ReviewChangesImpl;

  factory ReviewChanges.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewChanges(
      base: jsonSerialization['base'] as String,
      head: jsonSerialization['head'] as String,
      path: jsonSerialization['path'] as String,
      changes: _iiuo4gst.Protocol().deserialize<List<_i3h7w6ml.ReviewChange>>(
        jsonSerialization['changes'],
      ),
    );
  }

  /// The base and the head its folder was read at, as [ReviewLines]': one
  /// of another base's or head's is stale.
  String base;

  String head;

  /// Its file, as the review's view names it ([ReviewFile.path]).
  String path;

  /// Its changes, as the view's, in order, each with its lines and its
  /// commits.
  List<_i3h7w6ml.ReviewChange> changes;

  /// Returns a shallow copy of this [ReviewChanges]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewChanges copyWith({
    String? base,
    String? head,
    String? path,
    List<_i3h7w6ml.ReviewChange>? changes,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewChanges',
      'base': base,
      'head': head,
      'path': path,
      'changes': changes.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewChanges',
      'base': base,
      'head': head,
      'path': path,
      'changes': changes.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ReviewChangesImpl extends ReviewChanges {
  _ReviewChangesImpl({
    required String base,
    required String head,
    required String path,
    required List<_i3h7w6ml.ReviewChange> changes,
  }) : super._(
         base: base,
         head: head,
         path: path,
         changes: changes,
       );

  /// Returns a shallow copy of this [ReviewChanges]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewChanges copyWith({
    String? base,
    String? head,
    String? path,
    List<_i3h7w6ml.ReviewChange>? changes,
  }) {
    return ReviewChanges(
      base: base ?? this.base,
      head: head ?? this.head,
      path: path ?? this.path,
      changes: changes ?? this.changes.map((e0) => e0.copyWith()).toList(),
    );
  }
}
