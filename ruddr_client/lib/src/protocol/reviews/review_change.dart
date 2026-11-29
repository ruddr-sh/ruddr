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
import '../reviews/review_line.dart' as _ixywch6w;

/// One change of a review's file (S115): a hunk of its diff, with three
/// lines around it, both ends' line numbers on each line.
abstract class ReviewChange
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewChange._({
    required this.id,
    required this.oldStart,
    required this.oldCount,
    required this.newStart,
    required this.newCount,
    required this.lines,
    required this.commits,
    int? removed,
    int? added,
    this.same,
  }) : removed = removed ?? 0,
       added = added ?? 0;

  factory ReviewChange({
    required String id,
    required int oldStart,
    required int oldCount,
    required int newStart,
    required int newCount,
    required List<_ixywch6w.ReviewLine> lines,
    required List<String> commits,
    int? removed,
    int? added,
    String? same,
  }) = _ReviewChangeImpl;

  factory ReviewChange.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewChange(
      id: jsonSerialization['id'] as String,
      oldStart: jsonSerialization['oldStart'] as int,
      oldCount: jsonSerialization['oldCount'] as int,
      newStart: jsonSerialization['newStart'] as int,
      newCount: jsonSerialization['newCount'] as int,
      lines: _iiuo4gst.Protocol().deserialize<List<_ixywch6w.ReviewLine>>(
        jsonSerialization['lines'],
      ),
      commits: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['commits'],
      ),
      removed: jsonSerialization['removed'] as int?,
      added: jsonSerialization['added'] as int?,
      same: jsonSerialization['same'] as String?,
    );
  }

  /// Its id, from its file and its lines, those around it too, never
  /// their numbers: a mark's ([ReviewMark.change]), so a head that
  /// didn't touch it keeps it, wherever its lines moved to; two changes
  /// alike in those too take as many lines above them as tell them apart.
  String id;

  /// Where it starts at the base and at the head, and how many lines it
  /// holds at each, as its hunk's head says; 0 and 0 for one with no
  /// lines. A folded file's one change ([ReviewFile.folded]; S160, S202)
  /// starts at 0 and 0, and counts the lines it removes and adds, as
  /// numstat does.
  int oldStart;

  int oldCount;

  int newStart;

  int newCount;

  /// Its lines: none in the review's view (S224; review.md, Code first),
  /// read with its file's, for that file alone, as `reviews.changes`
  /// gives them as the file shows, a folded file's as its fold opens
  /// ([ReviewFile.folded]).
  List<_ixywch6w.ReviewLine> lines;

  /// The commits that wrote its lines, oldest first: its own commits'
  /// lens, by blame over the review's commits, of its file alone; a
  /// folded file's, those that changed it. None in the review's view,
  /// read with its lines (S224).
  List<String> commits;

  /// How many lines it removes and adds (S224): what the review's list
  /// counts of it before its lines are read, a folded file's one change's
  /// as numstat counts them.
  int removed;

  int added;

  /// The same change it makes, which another change of the review makes
  /// too (S201; review.md, Round 4: "The same change in several places
  /// counts as one, as the first design's "same change ×3""): the key every one
  /// of them shares, their edits' words changed the same way, by the same
  /// tokens, in a file of the same language. Marking one marks them all,
  /// and what's left counts them once. Null for a change made once, and
  /// for one whose edits are punctuation alone, which is never the same
  /// change.
  String? same;

  /// Returns a shallow copy of this [ReviewChange]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewChange copyWith({
    String? id,
    int? oldStart,
    int? oldCount,
    int? newStart,
    int? newCount,
    List<_ixywch6w.ReviewLine>? lines,
    List<String>? commits,
    int? removed,
    int? added,
    String? same,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewChange',
      'id': id,
      'oldStart': oldStart,
      'oldCount': oldCount,
      'newStart': newStart,
      'newCount': newCount,
      'lines': lines.toJson(valueToJson: (v) => v.toJson()),
      'commits': commits.toJson(),
      'removed': removed,
      'added': added,
      if (same != null) 'same': same,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewChange',
      'id': id,
      'oldStart': oldStart,
      'oldCount': oldCount,
      'newStart': newStart,
      'newCount': newCount,
      'lines': lines.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'commits': commits.toJson(),
      'removed': removed,
      'added': added,
      if (same != null) 'same': same,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewChangeImpl extends ReviewChange {
  _ReviewChangeImpl({
    required String id,
    required int oldStart,
    required int oldCount,
    required int newStart,
    required int newCount,
    required List<_ixywch6w.ReviewLine> lines,
    required List<String> commits,
    int? removed,
    int? added,
    String? same,
  }) : super._(
         id: id,
         oldStart: oldStart,
         oldCount: oldCount,
         newStart: newStart,
         newCount: newCount,
         lines: lines,
         commits: commits,
         removed: removed,
         added: added,
         same: same,
       );

  /// Returns a shallow copy of this [ReviewChange]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewChange copyWith({
    String? id,
    int? oldStart,
    int? oldCount,
    int? newStart,
    int? newCount,
    List<_ixywch6w.ReviewLine>? lines,
    List<String>? commits,
    int? removed,
    int? added,
    Object? same = _Undefined,
  }) {
    return ReviewChange(
      id: id ?? this.id,
      oldStart: oldStart ?? this.oldStart,
      oldCount: oldCount ?? this.oldCount,
      newStart: newStart ?? this.newStart,
      newCount: newCount ?? this.newCount,
      lines: lines ?? this.lines.map((e0) => e0.copyWith()).toList(),
      commits: commits ?? this.commits.map((e0) => e0).toList(),
      removed: removed ?? this.removed,
      added: added ?? this.added,
      same: same is String? ? same : this.same,
    );
  }
}
