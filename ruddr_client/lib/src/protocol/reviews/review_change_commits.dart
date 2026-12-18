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
import '../reviews/review_change_writers.dart' as _id5tuqzh;

/// The commits that wrote the lines of a file's changes in a review (S517;
/// review.md, Code first), as `reviews.changeCommits` reads them for that
/// file alone once its lines came bare (`reviews.changes` with `bare`):
/// from the same blame a commit's lens reads.
abstract class ReviewChangeCommits
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewChangeCommits._({
    required this.base,
    required this.head,
    required this.path,
    required this.changes,
  });

  factory ReviewChangeCommits({
    required String base,
    required String head,
    required String path,
    required List<_id5tuqzh.ReviewChangeWriters> changes,
  }) = _ReviewChangeCommitsImpl;

  factory ReviewChangeCommits.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewChangeCommits(
      base: jsonSerialization['base'] as String,
      head: jsonSerialization['head'] as String,
      path: jsonSerialization['path'] as String,
      changes: _iiuo4gst.Protocol()
          .deserialize<List<_id5tuqzh.ReviewChangeWriters>>(
            jsonSerialization['changes'],
          ),
    );
  }

  /// The base and the head its folder was read at, as [ReviewChanges]':
  /// the lines they mark are of these ends alone.
  String base;

  String head;

  /// Its file, as the review's view names it ([ReviewFile.path]).
  String path;

  /// Its changes', as the view's, in order.
  List<_id5tuqzh.ReviewChangeWriters> changes;

  /// Returns a shallow copy of this [ReviewChangeCommits]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewChangeCommits copyWith({
    String? base,
    String? head,
    String? path,
    List<_id5tuqzh.ReviewChangeWriters>? changes,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewChangeCommits',
      'base': base,
      'head': head,
      'path': path,
      'changes': changes.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewChangeCommits',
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

class _ReviewChangeCommitsImpl extends ReviewChangeCommits {
  _ReviewChangeCommitsImpl({
    required String base,
    required String head,
    required String path,
    required List<_id5tuqzh.ReviewChangeWriters> changes,
  }) : super._(
         base: base,
         head: head,
         path: path,
         changes: changes,
       );

  /// Returns a shallow copy of this [ReviewChangeCommits]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewChangeCommits copyWith({
    String? base,
    String? head,
    String? path,
    List<_id5tuqzh.ReviewChangeWriters>? changes,
  }) {
    return ReviewChangeCommits(
      base: base ?? this.base,
      head: head ?? this.head,
      path: path ?? this.path,
      changes: changes ?? this.changes.map((e0) => e0.copyWith()).toList(),
    );
  }
}
