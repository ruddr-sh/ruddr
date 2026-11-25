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

/// A review as the app draws it (S115; review.md, Built in Ruddr): its
/// files and their changes, its commits, read from git between its base
/// and its head. What moves without a new head, marks and groups, is its
/// [ReviewState].
abstract class ReviewView
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewView._({
    required this.pageId,
    required this.source,
    this.url,
    this.title,
    required this.branch,
    required this.baseBranch,
    required this.base,
    required this.head,
    this.folders,
    this.units,
    required this.files,
    required this.commits,
    this.pushes,
    this.path,
    this.wslDistro,
  });

  factory ReviewView({
    required int pageId,
    required _ip9be2jv.ReviewSource source,
    String? url,
    String? title,
    required String branch,
    required String baseBranch,
    required String base,
    required String head,
    List<_irpfd8bc.ReviewFolderView>? folders,
    List<_ipug0z23.ReviewUnitView>? units,
    required List<_im9tu9vl.ReviewFile> files,
    required List<_iahb1qze.ReviewCommit> commits,
    List<_i4sgusbj.ReviewPushView>? pushes,
    String? path,
    String? wslDistro,
  }) = _ReviewViewImpl;

  factory ReviewView.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewView(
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
      files: _iiuo4gst.Protocol().deserialize<List<_im9tu9vl.ReviewFile>>(
        jsonSerialization['files'],
      ),
      commits: _iiuo4gst.Protocol().deserialize<List<_iahb1qze.ReviewCommit>>(
        jsonSerialization['commits'],
      ),
      pushes: jsonSerialization['pushes'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_i4sgusbj.ReviewPushView>>(
              jsonSerialization['pushes'],
            ),
      path: jsonSerialization['path'] as String?,
      wslDistro: jsonSerialization['wslDistro'] as String?,
    );
  }

  /// Its page's row.
  int pageId;

  _ip9be2jv.ReviewSource source;

  /// A PR's URL; null for a chat's branch.
  String? url;

  /// A PR's title; a team's, The team's work (S131); null for a chat's
  /// work.
  String? title;

  /// The branch it follows, and the one it's against: a chat's work's,
  /// its first folder's.
  String branch;

  String baseBranch;

  /// The commits its changes run between: where its branch left the one
  /// it's against, and its head; a chat's work's, its first folder's,
  /// its uncommitted commit when there is that.
  String base;

  String head;

  /// A chat's work's folders (S130), in order, the one it started in
  /// first, each its files' group; a PR's one, its clone. A team's
  /// (S131): its coordinator's folder first, key empty, what landed on
  /// its branch beyond its default branch, Landed since main's lens; then
  /// each unit's, keyed by its name ([units]).
  List<_irpfd8bc.ReviewFolderView>? folders;

  /// A team's units (S131), each with a patch and not landed, in the
  /// order they were added: the Units key's rows.
  List<_ipug0z23.ReviewUnitView>? units;

  /// Each changed file, in git's order, the generated ones among them,
  /// marked so.
  List<_im9tu9vl.ReviewFile> files;

  /// Its commits, oldest first.
  List<_iahb1qze.ReviewCommit> commits;

  /// The force pushes its folders took (S200; review.md, Round 4,
  /// Commits), oldest first: each head that moved to a commit that
  /// doesn't hold the one before, with the commits it replaced, as
  /// History draws them. Null from a server before S200.
  List<_i4sgusbj.ReviewPushView>? pushes;

  /// Where its code lives on disk (S184), for Open in VS Code: the full
  /// path its files' paths run from, a chat's or a team's folder, the one
  /// it started in, or a PR's worktree at its head. Null when that folder
  /// isn't on disk, and from a server before it.
  String? path;

  /// The WSL distro the server runs in, so that Open in VS Code on
  /// Windows reaches [path] there, as [FilesFile.wslDistro] does (S141);
  /// null outside WSL, with no [path], and from a server before it.
  String? wslDistro;

  /// Returns a shallow copy of this [ReviewView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewView copyWith({
    int? pageId,
    _ip9be2jv.ReviewSource? source,
    String? url,
    String? title,
    String? branch,
    String? baseBranch,
    String? base,
    String? head,
    List<_irpfd8bc.ReviewFolderView>? folders =
        const _isc.$UndefinedList<_irpfd8bc.ReviewFolderView>(),
    List<_ipug0z23.ReviewUnitView>? units =
        const _isc.$UndefinedList<_ipug0z23.ReviewUnitView>(),
    List<_im9tu9vl.ReviewFile>? files,
    List<_iahb1qze.ReviewCommit>? commits,
    List<_i4sgusbj.ReviewPushView>? pushes =
        const _isc.$UndefinedList<_i4sgusbj.ReviewPushView>(),
    String? path,
    String? wslDistro,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewView',
      'pageId': pageId,
      'source': source.toJson(),
      if (url != null) 'url': url,
      if (title != null) 'title': title,
      'branch': branch,
      'baseBranch': baseBranch,
      'base': base,
      'head': head,
      if (folders != null)
        'folders': folders?.toJson(valueToJson: (v) => v.toJson()),
      if (units != null) 'units': units?.toJson(valueToJson: (v) => v.toJson()),
      'files': files.toJson(valueToJson: (v) => v.toJson()),
      'commits': commits.toJson(valueToJson: (v) => v.toJson()),
      if (pushes != null)
        'pushes': pushes?.toJson(valueToJson: (v) => v.toJson()),
      if (path != null) 'path': path,
      if (wslDistro != null) 'wslDistro': wslDistro,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewView',
      'pageId': pageId,
      'source': source.toJson(),
      if (url != null) 'url': url,
      if (title != null) 'title': title,
      'branch': branch,
      'baseBranch': baseBranch,
      'base': base,
      'head': head,
      if (folders != null)
        'folders': folders?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (units != null)
        'units': units?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'files': files.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'commits': commits.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (pushes != null)
        'pushes': pushes?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (path != null) 'path': path,
      if (wslDistro != null) 'wslDistro': wslDistro,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewViewImpl extends ReviewView {
  _ReviewViewImpl({
    required int pageId,
    required _ip9be2jv.ReviewSource source,
    String? url,
    String? title,
    required String branch,
    required String baseBranch,
    required String base,
    required String head,
    List<_irpfd8bc.ReviewFolderView>? folders,
    List<_ipug0z23.ReviewUnitView>? units,
    required List<_im9tu9vl.ReviewFile> files,
    required List<_iahb1qze.ReviewCommit> commits,
    List<_i4sgusbj.ReviewPushView>? pushes,
    String? path,
    String? wslDistro,
  }) : super._(
         pageId: pageId,
         source: source,
         url: url,
         title: title,
         branch: branch,
         baseBranch: baseBranch,
         base: base,
         head: head,
         folders: folders,
         units: units,
         files: files,
         commits: commits,
         pushes: pushes,
         path: path,
         wslDistro: wslDistro,
       );

  /// Returns a shallow copy of this [ReviewView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewView copyWith({
    int? pageId,
    _ip9be2jv.ReviewSource? source,
    Object? url = _Undefined,
    Object? title = _Undefined,
    String? branch,
    String? baseBranch,
    String? base,
    String? head,
    List<_irpfd8bc.ReviewFolderView>? folders =
        const _isc.$UndefinedList<_irpfd8bc.ReviewFolderView>(),
    List<_ipug0z23.ReviewUnitView>? units =
        const _isc.$UndefinedList<_ipug0z23.ReviewUnitView>(),
    List<_im9tu9vl.ReviewFile>? files,
    List<_iahb1qze.ReviewCommit>? commits,
    List<_i4sgusbj.ReviewPushView>? pushes =
        const _isc.$UndefinedList<_i4sgusbj.ReviewPushView>(),
    Object? path = _Undefined,
    Object? wslDistro = _Undefined,
  }) {
    return ReviewView(
      pageId: pageId ?? this.pageId,
      source: source ?? this.source,
      url: url is String? ? url : this.url,
      title: title is String? ? title : this.title,
      branch: branch ?? this.branch,
      baseBranch: baseBranch ?? this.baseBranch,
      base: base ?? this.base,
      head: head ?? this.head,
      folders: folders is _isc.UndefinedSentinel
          ? this.folders?.map((e0) => e0.copyWith()).toList()
          : folders,
      units: units is _isc.UndefinedSentinel
          ? this.units?.map((e0) => e0.copyWith()).toList()
          : units,
      files: files ?? this.files.map((e0) => e0.copyWith()).toList(),
      commits: commits ?? this.commits.map((e0) => e0.copyWith()).toList(),
      pushes: pushes is _isc.UndefinedSentinel
          ? this.pushes?.map((e0) => e0.copyWith()).toList()
          : pushes,
      path: path is String? ? path : this.path,
      wslDistro: wslDistro is String? ? wslDistro : this.wslDistro,
    );
  }
}
