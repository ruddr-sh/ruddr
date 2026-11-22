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
import '../reviews/review_group.dart' as _ida7mh3n;

/// A file or a commit in a review's list (S115): its group, and how many
/// of its changes you marked.
abstract class ReviewRow
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewRow._({
    required this.key,
    required this.group,
    required this.changes,
    required this.marked,
  });

  factory ReviewRow({
    required String key,
    required _ida7mh3n.ReviewGroup group,
    required int changes,
    required int marked,
  }) = _ReviewRowImpl;

  factory ReviewRow.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewRow(
      key: jsonSerialization['key'] as String,
      group: _ida7mh3n.ReviewGroup.fromJson(
        (jsonSerialization['group'] as String),
      ),
      changes: jsonSerialization['changes'] as int,
      marked: jsonSerialization['marked'] as int,
    );
  }

  /// The file's path, or the commit's sha.
  String key;

  _ida7mh3n.ReviewGroup group;

  /// How many of its changes it counts, and of those how many you marked:
  /// a file's every change; a commit's, generated code's left out (S160).
  int changes;

  int marked;

  /// Returns a shallow copy of this [ReviewRow]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewRow copyWith({
    String? key,
    _ida7mh3n.ReviewGroup? group,
    int? changes,
    int? marked,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewRow',
      'key': key,
      'group': group.toJson(),
      'changes': changes,
      'marked': marked,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewRow',
      'key': key,
      'group': group.toJson(),
      'changes': changes,
      'marked': marked,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ReviewRowImpl extends ReviewRow {
  _ReviewRowImpl({
    required String key,
    required _ida7mh3n.ReviewGroup group,
    required int changes,
    required int marked,
  }) : super._(
         key: key,
         group: group,
         changes: changes,
         marked: marked,
       );

  /// Returns a shallow copy of this [ReviewRow]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewRow copyWith({
    String? key,
    _ida7mh3n.ReviewGroup? group,
    int? changes,
    int? marked,
  }) {
    return ReviewRow(
      key: key ?? this.key,
      group: group ?? this.group,
      changes: changes ?? this.changes,
      marked: marked ?? this.marked,
    );
  }
}
