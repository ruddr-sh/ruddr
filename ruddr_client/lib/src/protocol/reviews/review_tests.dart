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
import '../reviews/review_test_file.dart' as _i2hejdsm;

/// A review's tests as sentences (S518; review.md, *Tests as sentences*;
/// review-tests/p1 A), as `reviews.tests` gives them: each file of the
/// review a language's reader reads that holds a test or a group at
/// either end, in the review's order, its calls compared at both ends.
/// None for a review whose files no reader reads, which shows no Tests.
abstract class ReviewTests
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewTests._({
    required this.head,
    required this.files,
  });

  factory ReviewTests({
    required String head,
    required List<_i2hejdsm.ReviewTestFile> files,
  }) = _ReviewTestsImpl;

  factory ReviewTests.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewTests(
      head: jsonSerialization['head'] as String,
      files: _iiuo4gst.Protocol().deserialize<List<_i2hejdsm.ReviewTestFile>>(
        jsonSerialization['files'],
      ),
    );
  }

  /// The review's head it was read at, as [ReviewState.head] names it.
  String head;

  List<_i2hejdsm.ReviewTestFile> files;

  /// Returns a shallow copy of this [ReviewTests]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewTests copyWith({
    String? head,
    List<_i2hejdsm.ReviewTestFile>? files,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewTests',
      'head': head,
      'files': files.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewTests',
      'head': head,
      'files': files.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ReviewTestsImpl extends ReviewTests {
  _ReviewTestsImpl({
    required String head,
    required List<_i2hejdsm.ReviewTestFile> files,
  }) : super._(
         head: head,
         files: files,
       );

  /// Returns a shallow copy of this [ReviewTests]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewTests copyWith({
    String? head,
    List<_i2hejdsm.ReviewTestFile>? files,
  }) {
    return ReviewTests(
      head: head ?? this.head,
      files: files ?? this.files.map((e0) => e0.copyWith()).toList(),
    );
  }
}
