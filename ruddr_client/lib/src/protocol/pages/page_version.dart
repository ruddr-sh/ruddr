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

/// One version of a page, as the app shows it (pages.get's snapshot and
/// each publish).
abstract class PageVersion
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PageVersion._({
    required this.pageId,
    required this.version,
    required this.file,
    required this.files,
    required this.missing,
  });

  factory PageVersion({
    required int pageId,
    required int version,
    required String file,
    required List<String> files,
    required List<String> missing,
  }) = _PageVersionImpl;

  factory PageVersion.fromJson(Map<String, dynamic> jsonSerialization) {
    return PageVersion(
      pageId: jsonSerialization['pageId'] as int,
      version: jsonSerialization['version'] as int,
      file: jsonSerialization['file'] as String,
      files: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['files'],
      ),
      missing: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['missing'],
      ),
    );
  }

  /// The page's row (Page.id).
  int pageId;

  /// Its number: 1 as opened, one more each publish.
  int version;

  /// The page's file, as its path from the repository's root, which the
  /// app opens: a Markdown page's is the page the server drew of it,
  /// beside it, as `docs/features/threads.md.html` (S93).
  String file;

  /// The files the version keeps, the page's own first, then each it
  /// loads by a relative address, as paths from the repository's root
  /// (pages.file).
  List<String> files;

  /// The files the page names that weren't there to keep.
  List<String> missing;

  /// Returns a shallow copy of this [PageVersion]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  PageVersion copyWith({
    int? pageId,
    int? version,
    String? file,
    List<String>? files,
    List<String>? missing,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PageVersion',
      'pageId': pageId,
      'version': version,
      'file': file,
      'files': files.toJson(),
      'missing': missing.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PageVersion',
      'pageId': pageId,
      'version': version,
      'file': file,
      'files': files.toJson(),
      'missing': missing.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _PageVersionImpl extends PageVersion {
  _PageVersionImpl({
    required int pageId,
    required int version,
    required String file,
    required List<String> files,
    required List<String> missing,
  }) : super._(
         pageId: pageId,
         version: version,
         file: file,
         files: files,
         missing: missing,
       );

  /// Returns a shallow copy of this [PageVersion]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PageVersion copyWith({
    int? pageId,
    int? version,
    String? file,
    List<String>? files,
    List<String>? missing,
  }) {
    return PageVersion(
      pageId: pageId ?? this.pageId,
      version: version ?? this.version,
      file: file ?? this.file,
      files: files ?? this.files.map((e0) => e0).toList(),
      missing: missing ?? this.missing.map((e0) => e0).toList(),
    );
  }
}
