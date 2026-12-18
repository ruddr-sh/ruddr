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
import '../reviews/review_test_call.dart' as _i58yv1xc;

/// A test file of a review read as sentences (S518): its calls' tree at
/// the head, each with its kind of change, then the calls it removed, and
/// what it adds and changes.
abstract class ReviewTestFile
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewTestFile._({
    required this.path,
    required this.added,
    required this.reworded,
    required this.regrouped,
    required this.removed,
    required this.calls,
    required this.outside,
  });

  factory ReviewTestFile({
    required String path,
    required int added,
    required int reworded,
    required int regrouped,
    required int removed,
    required List<_i58yv1xc.ReviewTestCall> calls,
    required List<String> outside,
  }) = _ReviewTestFileImpl;

  factory ReviewTestFile.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewTestFile(
      path: jsonSerialization['path'] as String,
      added: jsonSerialization['added'] as int,
      reworded: jsonSerialization['reworded'] as int,
      regrouped: jsonSerialization['regrouped'] as int,
      removed: jsonSerialization['removed'] as int,
      calls: _iiuo4gst.Protocol().deserialize<List<_i58yv1xc.ReviewTestCall>>(
        jsonSerialization['calls'],
      ),
      outside: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['outside'],
      ),
    );
  }

  /// Its path in the review ([ReviewFile.path]).
  String path;

  /// Its tests that are new, reworded, regrouped, and the sentences of
  /// those it removed.
  int added;

  int reworded;

  int regrouped;

  int removed;

  /// Its calls: those at the head, each before the calls it holds, as
  /// they nest, then each it removed, at its highest removed level.
  List<_i58yv1xc.ReviewTestCall> calls;

  /// Its changes' rows outside every call, as an import or a helper, as a
  /// call's parts are ([ReviewTestCall.parts]): a change wholly outside
  /// by its id, else `<id>@<rows>`. No call's mark reaches them; a file's
  /// or a change's does, and taking a call's mark back from a change
  /// marked whole leaves them marked.
  List<String> outside;

  /// Returns a shallow copy of this [ReviewTestFile]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewTestFile copyWith({
    String? path,
    int? added,
    int? reworded,
    int? regrouped,
    int? removed,
    List<_i58yv1xc.ReviewTestCall>? calls,
    List<String>? outside,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewTestFile',
      'path': path,
      'added': added,
      'reworded': reworded,
      'regrouped': regrouped,
      'removed': removed,
      'calls': calls.toJson(valueToJson: (v) => v.toJson()),
      'outside': outside.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewTestFile',
      'path': path,
      'added': added,
      'reworded': reworded,
      'regrouped': regrouped,
      'removed': removed,
      'calls': calls.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'outside': outside.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ReviewTestFileImpl extends ReviewTestFile {
  _ReviewTestFileImpl({
    required String path,
    required int added,
    required int reworded,
    required int regrouped,
    required int removed,
    required List<_i58yv1xc.ReviewTestCall> calls,
    required List<String> outside,
  }) : super._(
         path: path,
         added: added,
         reworded: reworded,
         regrouped: regrouped,
         removed: removed,
         calls: calls,
         outside: outside,
       );

  /// Returns a shallow copy of this [ReviewTestFile]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewTestFile copyWith({
    String? path,
    int? added,
    int? reworded,
    int? regrouped,
    int? removed,
    List<_i58yv1xc.ReviewTestCall>? calls,
    List<String>? outside,
  }) {
    return ReviewTestFile(
      path: path ?? this.path,
      added: added ?? this.added,
      reworded: reworded ?? this.reworded,
      regrouped: regrouped ?? this.regrouped,
      removed: removed ?? this.removed,
      calls: calls ?? this.calls.map((e0) => e0.copyWith()).toList(),
      outside: outside ?? this.outside.map((e0) => e0).toList(),
    );
  }
}
