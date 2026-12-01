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
import '../reviews/review_side.dart' as _ixl038y9;

/// Where a note on a review's lines stands now (S284; review.md, A
/// GitHub thread: "A file's outdated threads pile at the margin's foot"),
/// a unit's reviewer's finding too (S131): on the lines it was written on,
/// at its folder's head or base; carried there from an older commit while
/// those lines' text stands as it was, their numbers moved by what
/// changed above them and their file followed through a rename git finds;
/// else outdated, its lines changed or its file gone.
abstract class ReviewNoteLines
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewNoteLines._({
    required this.note,
    this.path,
    required this.side,
  });

  factory ReviewNoteLines({
    required String note,
    String? path,
    required _ixl038y9.ReviewSide side,
  }) = _ReviewNoteLinesImpl;

  factory ReviewNoteLines.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewNoteLines(
      note: jsonSerialization['note'] as String,
      path: jsonSerialization['path'] as String?,
      side: _ixl038y9.ReviewSide.fromJson(
        (jsonSerialization['side'] as String),
      ),
    );
  }

  /// Its id in its page's thread, as `n3`.
  String note;

  /// Its file and lines at [side]'s end now, as `lib/picker.dart:60-62`,
  /// or `:60` for one, its path carrying its folder as a note's does
  /// ([ReviewFile.path]); null when it's outdated. Its lines' text as
  /// they were stays its note's.
  String? path;

  /// The end its lines are at: the base's for a note on the base's
  /// lines, its folder's base now or an older one (L147); else the
  /// head's.
  _ixl038y9.ReviewSide side;

  /// Returns a shallow copy of this [ReviewNoteLines]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewNoteLines copyWith({
    String? note,
    String? path,
    _ixl038y9.ReviewSide? side,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewNoteLines',
      'note': note,
      if (path != null) 'path': path,
      'side': side.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewNoteLines',
      'note': note,
      if (path != null) 'path': path,
      'side': side.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewNoteLinesImpl extends ReviewNoteLines {
  _ReviewNoteLinesImpl({
    required String note,
    String? path,
    required _ixl038y9.ReviewSide side,
  }) : super._(
         note: note,
         path: path,
         side: side,
       );

  /// Returns a shallow copy of this [ReviewNoteLines]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewNoteLines copyWith({
    String? note,
    Object? path = _Undefined,
    _ixl038y9.ReviewSide? side,
  }) {
    return ReviewNoteLines(
      note: note ?? this.note,
      path: path is String? ? path : this.path,
      side: side ?? this.side,
    );
  }
}
