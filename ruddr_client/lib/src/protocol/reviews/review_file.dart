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
import '../reviews/review_file_status.dart' as _idwncyza;

/// A changed file of a review (S115).
abstract class ReviewFile
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewFile._({
    required this.path,
    required this.status,
    this.from,
    required this.generated,
    required this.binary,
    required this.changes,
  });

  factory ReviewFile({
    required String path,
    required _idwncyza.ReviewFileStatus status,
    String? from,
    required bool generated,
    required bool binary,
    required List<_i3h7w6ml.ReviewChange> changes,
  }) = _ReviewFileImpl;

  factory ReviewFile.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewFile(
      path: jsonSerialization['path'] as String,
      status: _idwncyza.ReviewFileStatus.fromJson(
        (jsonSerialization['status'] as String),
      ),
      from: jsonSerialization['from'] as String?,
      generated: _isc.BoolJsonExtension.fromJson(
        jsonSerialization['generated'],
      ),
      binary: _isc.BoolJsonExtension.fromJson(jsonSerialization['binary']),
      changes: _iiuo4gst.Protocol().deserialize<List<_i3h7w6ml.ReviewChange>>(
        jsonSerialization['changes'],
      ),
    );
  }

  /// Its path at the head; a removed file's at the base.
  String path;

  _idwncyza.ReviewFileStatus status;

  /// A renamed file's path at the base.
  String? from;

  /// Whether it's generated (`generated/`, `*.g.dart`, `*.freezed.dart`):
  /// it stands apart, folded.
  bool generated;

  /// Whether git reads it as binary: its one change has no lines.
  bool binary;

  /// Its changes, in order: a hunk each, or one with no lines for a
  /// change git shows none of, as a binary file's or a bare rename's.
  List<_i3h7w6ml.ReviewChange> changes;

  /// Returns a shallow copy of this [ReviewFile]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewFile copyWith({
    String? path,
    _idwncyza.ReviewFileStatus? status,
    String? from,
    bool? generated,
    bool? binary,
    List<_i3h7w6ml.ReviewChange>? changes,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewFile',
      'path': path,
      'status': status.toJson(),
      if (from != null) 'from': from,
      'generated': generated,
      'binary': binary,
      'changes': changes.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewFile',
      'path': path,
      'status': status.toJson(),
      if (from != null) 'from': from,
      'generated': generated,
      'binary': binary,
      'changes': changes.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewFileImpl extends ReviewFile {
  _ReviewFileImpl({
    required String path,
    required _idwncyza.ReviewFileStatus status,
    String? from,
    required bool generated,
    required bool binary,
    required List<_i3h7w6ml.ReviewChange> changes,
  }) : super._(
         path: path,
         status: status,
         from: from,
         generated: generated,
         binary: binary,
         changes: changes,
       );

  /// Returns a shallow copy of this [ReviewFile]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewFile copyWith({
    String? path,
    _idwncyza.ReviewFileStatus? status,
    Object? from = _Undefined,
    bool? generated,
    bool? binary,
    List<_i3h7w6ml.ReviewChange>? changes,
  }) {
    return ReviewFile(
      path: path ?? this.path,
      status: status ?? this.status,
      from: from is String? ? from : this.from,
      generated: generated ?? this.generated,
      binary: binary ?? this.binary,
      changes: changes ?? this.changes.map((e0) => e0.copyWith()).toList(),
    );
  }
}
