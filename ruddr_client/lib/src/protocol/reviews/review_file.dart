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
    String? folder,
    this.folderPath,
    bool? uncommitted,
    required this.status,
    this.from,
    required this.generated,
    bool? folded,
    required this.binary,
    this.oldBlob,
    this.newBlob,
    required this.changes,
  }) : folder = folder ?? '',
       uncommitted = uncommitted ?? false,
       folded = folded ?? false;

  factory ReviewFile({
    required String path,
    String? folder,
    String? folderPath,
    bool? uncommitted,
    required _idwncyza.ReviewFileStatus status,
    String? from,
    required bool generated,
    bool? folded,
    required bool binary,
    String? oldBlob,
    String? newBlob,
    required List<_i3h7w6ml.ReviewChange> changes,
  }) = _ReviewFileImpl;

  factory ReviewFile.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewFile(
      path: jsonSerialization['path'] as String,
      folder: jsonSerialization['folder'] as String?,
      folderPath: jsonSerialization['folderPath'] as String?,
      uncommitted: jsonSerialization['uncommitted'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['uncommitted']),
      status: _idwncyza.ReviewFileStatus.fromJson(
        (jsonSerialization['status'] as String),
      ),
      from: jsonSerialization['from'] as String?,
      generated: _isc.BoolJsonExtension.fromJson(
        jsonSerialization['generated'],
      ),
      folded: jsonSerialization['folded'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['folded']),
      binary: _isc.BoolJsonExtension.fromJson(jsonSerialization['binary']),
      oldBlob: jsonSerialization['oldBlob'] as String?,
      newBlob: jsonSerialization['newBlob'] as String?,
      changes: _iiuo4gst.Protocol().deserialize<List<_i3h7w6ml.ReviewChange>>(
        jsonSerialization['changes'],
      ),
    );
  }

  /// Its path at the head; a removed file's at the base. In a chat's
  /// work, from the folder the chat started in, carrying its folder's
  /// ([ReviewFolderView.key]), as `../kestrel-optimizer/lib/x.dart`: what
  /// its marks, notes and lines name it by.
  String path;

  /// Its folder's key, empty for where the chat started (S130).
  String folder;

  /// Its path in its folder, as its group lists it (S130): said once,
  /// null, where it's its [path], in the folder a chat started in, a PR's
  /// or a branch's (S626).
  String? folderPath;

  /// Whether it has changes not committed yet (S130): what isn't
  /// committed in its folder changed it, as `git log` lists it (S224).
  bool uncommitted;

  _idwncyza.ReviewFileStatus status;

  /// A renamed file's path at the base.
  String? from;

  /// Whether it's generated code (S160): by the patterns of the adapters
  /// its repository's files switch on, those every repository takes and
  /// its `.review.yaml`'s, or by the header its generator wrote in its
  /// first lines. It stands apart, folded and not counted, and its
  /// language's server is never asked about it. It's [folded].
  bool generated;

  /// Whether it shows folded, its one change's lines read as its fold
  /// opens (`reviews.changes`, as any file's; S202, S224), whatever the
  /// reason: generated code's (S160), or a change too long to show whole,
  /// past 20,000 changed lines or 1 MB of its lines' text, which counts
  /// as any change. Its one change is marked whole, keyed by its paths and
  /// blobs as a change with no lines is, counts the lines it removes and
  /// adds, as numstat does, and its commits are those that changed it. A
  /// too long one's lines, read, carry the commits that wrote them, and
  /// its code is read once its fold opens; generated code's never.
  bool folded;

  /// Whether git reads it as binary: its one change has no lines.
  bool binary;

  /// Its blobs at the base and at the head (S172), as `reviews.texts`
  /// gives their texts: null at an end it isn't at, and for a binary
  /// file. A renamed file's base blob is its old path's.
  String? oldBlob;

  String? newBlob;

  /// Its changes, in order: a hunk each, or one with no lines for a
  /// change git shows none of, as a binary file's or a bare rename's.
  List<_i3h7w6ml.ReviewChange> changes;

  /// Returns a shallow copy of this [ReviewFile]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewFile copyWith({
    String? path,
    String? folder,
    String? folderPath,
    bool? uncommitted,
    _idwncyza.ReviewFileStatus? status,
    String? from,
    bool? generated,
    bool? folded,
    bool? binary,
    String? oldBlob,
    String? newBlob,
    List<_i3h7w6ml.ReviewChange>? changes,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewFile',
      'path': path,
      'folder': folder,
      if (folderPath != null) 'folderPath': folderPath,
      'uncommitted': uncommitted,
      'status': status.toJson(),
      if (from != null) 'from': from,
      'generated': generated,
      'folded': folded,
      'binary': binary,
      if (oldBlob != null) 'oldBlob': oldBlob,
      if (newBlob != null) 'newBlob': newBlob,
      'changes': changes.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewFile',
      'path': path,
      'folder': folder,
      if (folderPath != null) 'folderPath': folderPath,
      'uncommitted': uncommitted,
      'status': status.toJson(),
      if (from != null) 'from': from,
      'generated': generated,
      'folded': folded,
      'binary': binary,
      if (oldBlob != null) 'oldBlob': oldBlob,
      if (newBlob != null) 'newBlob': newBlob,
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
    String? folder,
    String? folderPath,
    bool? uncommitted,
    required _idwncyza.ReviewFileStatus status,
    String? from,
    required bool generated,
    bool? folded,
    required bool binary,
    String? oldBlob,
    String? newBlob,
    required List<_i3h7w6ml.ReviewChange> changes,
  }) : super._(
         path: path,
         folder: folder,
         folderPath: folderPath,
         uncommitted: uncommitted,
         status: status,
         from: from,
         generated: generated,
         folded: folded,
         binary: binary,
         oldBlob: oldBlob,
         newBlob: newBlob,
         changes: changes,
       );

  /// Returns a shallow copy of this [ReviewFile]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewFile copyWith({
    String? path,
    String? folder,
    Object? folderPath = _Undefined,
    bool? uncommitted,
    _idwncyza.ReviewFileStatus? status,
    Object? from = _Undefined,
    bool? generated,
    bool? folded,
    bool? binary,
    Object? oldBlob = _Undefined,
    Object? newBlob = _Undefined,
    List<_i3h7w6ml.ReviewChange>? changes,
  }) {
    return ReviewFile(
      path: path ?? this.path,
      folder: folder ?? this.folder,
      folderPath: folderPath is String? ? folderPath : this.folderPath,
      uncommitted: uncommitted ?? this.uncommitted,
      status: status ?? this.status,
      from: from is String? ? from : this.from,
      generated: generated ?? this.generated,
      folded: folded ?? this.folded,
      binary: binary ?? this.binary,
      oldBlob: oldBlob is String? ? oldBlob : this.oldBlob,
      newBlob: newBlob is String? ? newBlob : this.newBlob,
      changes: changes ?? this.changes.map((e0) => e0.copyWith()).toList(),
    );
  }
}
