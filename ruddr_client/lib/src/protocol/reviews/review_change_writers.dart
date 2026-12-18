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

/// The commits that wrote the lines of one change of a review's file
/// (S517), as [ReviewChangeCommits] gives them.
abstract class ReviewChangeWriters
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewChangeWriters._({
    required this.id,
    required this.lines,
  });

  factory ReviewChangeWriters({
    required String id,
    required List<String?> lines,
  }) = _ReviewChangeWritersImpl;

  factory ReviewChangeWriters.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewChangeWriters(
      id: jsonSerialization['id'] as String,
      lines: _iiuo4gst.Protocol().deserialize<List<String?>>(
        jsonSerialization['lines'],
      ),
    );
  }

  /// The change's id ([ReviewChange.id]).
  String id;

  /// Each of its lines' commit, in its lines' order ([ReviewLine.commit]):
  /// null for a line around the change, or one blame gives to none of the
  /// review's commits.
  List<String?> lines;

  /// Returns a shallow copy of this [ReviewChangeWriters]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewChangeWriters copyWith({
    String? id,
    List<String?>? lines,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewChangeWriters',
      'id': id,
      'lines': lines.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewChangeWriters',
      'id': id,
      'lines': lines.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ReviewChangeWritersImpl extends ReviewChangeWriters {
  _ReviewChangeWritersImpl({
    required String id,
    required List<String?> lines,
  }) : super._(
         id: id,
         lines: lines,
       );

  /// Returns a shallow copy of this [ReviewChangeWriters]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewChangeWriters copyWith({
    String? id,
    List<String?>? lines,
  }) {
    return ReviewChangeWriters(
      id: id ?? this.id,
      lines: lines ?? this.lines.map((e0) => e0).toList(),
    );
  }
}
