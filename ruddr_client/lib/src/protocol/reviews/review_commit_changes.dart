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

/// A commit's lens in a review (S224; review.md, Code first): the ids of
/// the review's changes it wrote lines in, as `reviews.commitChanges`
/// reads them from the blame of its files alone.
abstract class ReviewCommitChanges
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewCommitChanges._({
    required this.commit,
    required this.base,
    required this.head,
    required this.changes,
  });

  factory ReviewCommitChanges({
    required String commit,
    required String base,
    required String head,
    required List<String> changes,
  }) = _ReviewCommitChangesImpl;

  factory ReviewCommitChanges.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewCommitChanges(
      commit: jsonSerialization['commit'] as String,
      base: jsonSerialization['base'] as String,
      head: jsonSerialization['head'] as String,
      changes: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['changes'],
      ),
    );
  }

  /// Its key ([ReviewCommit.key]), its sha's in the folder the chat
  /// started in.
  String commit;

  /// The base and the head its folder was read at, as [ReviewLines]': one
  /// of another base's or head's is stale.
  String base;

  String head;

  /// The ids of its changes, in the review's order.
  List<String> changes;

  /// Returns a shallow copy of this [ReviewCommitChanges]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewCommitChanges copyWith({
    String? commit,
    String? base,
    String? head,
    List<String>? changes,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewCommitChanges',
      'commit': commit,
      'base': base,
      'head': head,
      'changes': changes.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewCommitChanges',
      'commit': commit,
      'base': base,
      'head': head,
      'changes': changes.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ReviewCommitChangesImpl extends ReviewCommitChanges {
  _ReviewCommitChangesImpl({
    required String commit,
    required String base,
    required String head,
    required List<String> changes,
  }) : super._(
         commit: commit,
         base: base,
         head: head,
         changes: changes,
       );

  /// Returns a shallow copy of this [ReviewCommitChanges]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewCommitChanges copyWith({
    String? commit,
    String? base,
    String? head,
    List<String>? changes,
  }) {
    return ReviewCommitChanges(
      commit: commit ?? this.commit,
      base: base ?? this.base,
      head: head ?? this.head,
      changes: changes ?? this.changes.map((e0) => e0).toList(),
    );
  }
}
