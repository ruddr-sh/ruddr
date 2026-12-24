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
import '../reviews/review_commit.dart' as _iahb1qze;
import '../reviews/review_file.dart' as _im9tu9vl;
import '../reviews/review_folder_view.dart' as _irpfd8bc;
import '../reviews/review_push_view.dart' as _i4sgusbj;
import '../reviews/review_source.dart' as _ip9be2jv;
import '../reviews/review_unit_view.dart' as _ipug0z23;

/// What moved of a review's view at a new head (S665), as `reviews.get`
/// tells it to an app that reads the view's moves
/// ([ReviewEventKind.headMoved]): since the view its stream told before,
/// whole in its snapshot. That view with this applied is the whole view
/// an app before it is told at that moment: the files of [filesGone]
/// left out, then each of [files] at its place of [filesAt], in place of
/// the entry of its path or, one that came, put in there; its commits the
/// same way, by their keys; its scalars as told here; and [folders],
/// [units] and [pushes] where they aren't null. Told whole instead, as
/// [ReviewEventKind.head], where places can't say it: the files or the
/// commits that stay aren't in their order, or a list of those three
/// went to none.
abstract class ReviewViewMove
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewViewMove._({
    required this.pageId,
    required this.source,
    this.url,
    this.title,
    required this.branch,
    required this.baseBranch,
    required this.base,
    required this.head,
    this.path,
    this.wslDistro,
    required this.files,
    required this.filesAt,
    required this.filesGone,
    required this.commits,
    required this.commitsAt,
    required this.commitsGone,
    this.folders,
    this.units,
    this.pushes,
  });

  factory ReviewViewMove({
    required int pageId,
    required _ip9be2jv.ReviewSource source,
    String? url,
    String? title,
    required String branch,
    required String baseBranch,
    required String base,
    required String head,
    String? path,
    String? wslDistro,
    required List<_im9tu9vl.ReviewFile> files,
    required List<int> filesAt,
    required List<String> filesGone,
    required List<_iahb1qze.ReviewCommit> commits,
    required List<int> commitsAt,
    required List<String> commitsGone,
    List<_irpfd8bc.ReviewFolderView>? folders,
    List<_ipug0z23.ReviewUnitView>? units,
    List<_i4sgusbj.ReviewPushView>? pushes,
  }) = _ReviewViewMoveImpl;

  factory ReviewViewMove.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewViewMove(
      pageId: jsonSerialization['pageId'] as int,
      source: _ip9be2jv.ReviewSource.fromJson(
        (jsonSerialization['source'] as String),
      ),
      url: jsonSerialization['url'] as String?,
      title: jsonSerialization['title'] as String?,
      branch: jsonSerialization['branch'] as String,
      baseBranch: jsonSerialization['baseBranch'] as String,
      base: jsonSerialization['base'] as String,
      head: jsonSerialization['head'] as String,
      path: jsonSerialization['path'] as String?,
      wslDistro: jsonSerialization['wslDistro'] as String?,
      files: _iiuo4gst.Protocol().deserialize<List<_im9tu9vl.ReviewFile>>(
        jsonSerialization['files'],
      ),
      filesAt: _iiuo4gst.Protocol().deserialize<List<int>>(
        jsonSerialization['filesAt'],
      ),
      filesGone: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['filesGone'],
      ),
      commits: _iiuo4gst.Protocol().deserialize<List<_iahb1qze.ReviewCommit>>(
        jsonSerialization['commits'],
      ),
      commitsAt: _iiuo4gst.Protocol().deserialize<List<int>>(
        jsonSerialization['commitsAt'],
      ),
      commitsGone: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['commitsGone'],
      ),
      folders: jsonSerialization['folders'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_irpfd8bc.ReviewFolderView>>(
              jsonSerialization['folders'],
            ),
      units: jsonSerialization['units'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_ipug0z23.ReviewUnitView>>(
              jsonSerialization['units'],
            ),
      pushes: jsonSerialization['pushes'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_i4sgusbj.ReviewPushView>>(
              jsonSerialization['pushes'],
            ),
    );
  }

  int pageId;

  /// As [ReviewView]'s, told always.
  _ip9be2jv.ReviewSource source;

  String? url;

  String? title;

  String branch;

  String baseBranch;

  String base;

  String head;

  String? path;

  String? wslDistro;

  /// The file entries that moved or came, each whole, in the new view's
  /// order, and each one's place in it.
  List<_im9tu9vl.ReviewFile> files;

  List<int> filesAt;

  /// The paths of the files no longer in it.
  List<String> filesGone;

  /// The commits that moved or came, each whole, in the new view's order,
  /// and each one's place in it.
  List<_iahb1qze.ReviewCommit> commits;

  List<int> commitsAt;

  /// The keys of the commits no longer in it, as a commit's row is keyed:
  /// [ReviewCommit.key], else its sha.
  List<String> commitsGone;

  /// As [ReviewView]'s, each whole where it moved, null where it didn't.
  List<_irpfd8bc.ReviewFolderView>? folders;

  List<_ipug0z23.ReviewUnitView>? units;

  List<_i4sgusbj.ReviewPushView>? pushes;

  /// Returns a shallow copy of this [ReviewViewMove]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewViewMove copyWith({
    int? pageId,
    _ip9be2jv.ReviewSource? source,
    String? url,
    String? title,
    String? branch,
    String? baseBranch,
    String? base,
    String? head,
    String? path,
    String? wslDistro,
    List<_im9tu9vl.ReviewFile>? files,
    List<int>? filesAt,
    List<String>? filesGone,
    List<_iahb1qze.ReviewCommit>? commits,
    List<int>? commitsAt,
    List<String>? commitsGone,
    List<_irpfd8bc.ReviewFolderView>? folders =
        const _isc.$UndefinedList<_irpfd8bc.ReviewFolderView>(),
    List<_ipug0z23.ReviewUnitView>? units =
        const _isc.$UndefinedList<_ipug0z23.ReviewUnitView>(),
    List<_i4sgusbj.ReviewPushView>? pushes =
        const _isc.$UndefinedList<_i4sgusbj.ReviewPushView>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewViewMove',
      'pageId': pageId,
      'source': source.toJson(),
      if (url != null) 'url': url,
      if (title != null) 'title': title,
      'branch': branch,
      'baseBranch': baseBranch,
      'base': base,
      'head': head,
      if (path != null) 'path': path,
      if (wslDistro != null) 'wslDistro': wslDistro,
      'files': files.toJson(valueToJson: (v) => v.toJson()),
      'filesAt': filesAt.toJson(),
      'filesGone': filesGone.toJson(),
      'commits': commits.toJson(valueToJson: (v) => v.toJson()),
      'commitsAt': commitsAt.toJson(),
      'commitsGone': commitsGone.toJson(),
      if (folders != null)
        'folders': folders?.toJson(valueToJson: (v) => v.toJson()),
      if (units != null) 'units': units?.toJson(valueToJson: (v) => v.toJson()),
      if (pushes != null)
        'pushes': pushes?.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewViewMove',
      'pageId': pageId,
      'source': source.toJson(),
      if (url != null) 'url': url,
      if (title != null) 'title': title,
      'branch': branch,
      'baseBranch': baseBranch,
      'base': base,
      'head': head,
      if (path != null) 'path': path,
      if (wslDistro != null) 'wslDistro': wslDistro,
      'files': files.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'filesAt': filesAt.toJson(),
      'filesGone': filesGone.toJson(),
      'commits': commits.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'commitsAt': commitsAt.toJson(),
      'commitsGone': commitsGone.toJson(),
      if (folders != null)
        'folders': folders?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (units != null)
        'units': units?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (pushes != null)
        'pushes': pushes?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewViewMoveImpl extends ReviewViewMove {
  _ReviewViewMoveImpl({
    required int pageId,
    required _ip9be2jv.ReviewSource source,
    String? url,
    String? title,
    required String branch,
    required String baseBranch,
    required String base,
    required String head,
    String? path,
    String? wslDistro,
    required List<_im9tu9vl.ReviewFile> files,
    required List<int> filesAt,
    required List<String> filesGone,
    required List<_iahb1qze.ReviewCommit> commits,
    required List<int> commitsAt,
    required List<String> commitsGone,
    List<_irpfd8bc.ReviewFolderView>? folders,
    List<_ipug0z23.ReviewUnitView>? units,
    List<_i4sgusbj.ReviewPushView>? pushes,
  }) : super._(
         pageId: pageId,
         source: source,
         url: url,
         title: title,
         branch: branch,
         baseBranch: baseBranch,
         base: base,
         head: head,
         path: path,
         wslDistro: wslDistro,
         files: files,
         filesAt: filesAt,
         filesGone: filesGone,
         commits: commits,
         commitsAt: commitsAt,
         commitsGone: commitsGone,
         folders: folders,
         units: units,
         pushes: pushes,
       );

  /// Returns a shallow copy of this [ReviewViewMove]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewViewMove copyWith({
    int? pageId,
    _ip9be2jv.ReviewSource? source,
    Object? url = _Undefined,
    Object? title = _Undefined,
    String? branch,
    String? baseBranch,
    String? base,
    String? head,
    Object? path = _Undefined,
    Object? wslDistro = _Undefined,
    List<_im9tu9vl.ReviewFile>? files,
    List<int>? filesAt,
    List<String>? filesGone,
    List<_iahb1qze.ReviewCommit>? commits,
    List<int>? commitsAt,
    List<String>? commitsGone,
    List<_irpfd8bc.ReviewFolderView>? folders =
        const _isc.$UndefinedList<_irpfd8bc.ReviewFolderView>(),
    List<_ipug0z23.ReviewUnitView>? units =
        const _isc.$UndefinedList<_ipug0z23.ReviewUnitView>(),
    List<_i4sgusbj.ReviewPushView>? pushes =
        const _isc.$UndefinedList<_i4sgusbj.ReviewPushView>(),
  }) {
    return ReviewViewMove(
      pageId: pageId ?? this.pageId,
      source: source ?? this.source,
      url: url is String? ? url : this.url,
      title: title is String? ? title : this.title,
      branch: branch ?? this.branch,
      baseBranch: baseBranch ?? this.baseBranch,
      base: base ?? this.base,
      head: head ?? this.head,
      path: path is String? ? path : this.path,
      wslDistro: wslDistro is String? ? wslDistro : this.wslDistro,
      files: files ?? this.files.map((e0) => e0.copyWith()).toList(),
      filesAt: filesAt ?? this.filesAt.map((e0) => e0).toList(),
      filesGone: filesGone ?? this.filesGone.map((e0) => e0).toList(),
      commits: commits ?? this.commits.map((e0) => e0.copyWith()).toList(),
      commitsAt: commitsAt ?? this.commitsAt.map((e0) => e0).toList(),
      commitsGone: commitsGone ?? this.commitsGone.map((e0) => e0).toList(),
      folders: folders is _isc.UndefinedSentinel
          ? this.folders?.map((e0) => e0.copyWith()).toList()
          : folders,
      units: units is _isc.UndefinedSentinel
          ? this.units?.map((e0) => e0.copyWith()).toList()
          : units,
      pushes: pushes is _isc.UndefinedSentinel
          ? this.pushes?.map((e0) => e0.copyWith()).toList()
          : pushes,
    );
  }
}
