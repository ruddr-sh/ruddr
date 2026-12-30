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
import '../reviews/review_box.dart' as _iag1cq9h;
import '../reviews/review_note_lines.dart' as _ii5wahqj;
import '../reviews/review_row.dart' as _ioryf38l;
import '../reviews/review_seen.dart' as _ihazdymi;

/// Where a review stands (S115): what you marked, what came since your
/// review, and its list's groups, by file and by commit, told again as
/// any of them moves.
abstract class ReviewState
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewState._({
    required this.pageId,
    required this.head,
    this.seenHead,
    this.seenAt,
    this.seen,
    this.box,
    this.ask,
    this.gitHubSeenAt,
    required this.marked,
    this.parts,
    required this.since,
    this.notOnGitHub,
    required this.files,
    required this.commits,
    required this.changed,
    this.lines,
    this.resolvedBases,
  });

  factory ReviewState({
    required int pageId,
    required String head,
    String? seenHead,
    DateTime? seenAt,
    List<_ihazdymi.ReviewSeen>? seen,
    _iag1cq9h.ReviewBox? box,
    String? ask,
    DateTime? gitHubSeenAt,
    required List<String> marked,
    List<String>? parts,
    required List<String> since,
    List<String>? notOnGitHub,
    required List<_ioryf38l.ReviewRow> files,
    required List<_ioryf38l.ReviewRow> commits,
    required List<String> changed,
    List<_ii5wahqj.ReviewNoteLines>? lines,
    List<String>? resolvedBases,
  }) = _ReviewStateImpl;

  factory ReviewState.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewState(
      pageId: jsonSerialization['pageId'] as int,
      head: jsonSerialization['head'] as String,
      seenHead: jsonSerialization['seenHead'] as String?,
      seenAt: jsonSerialization['seenAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['seenAt']),
      seen: jsonSerialization['seen'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_ihazdymi.ReviewSeen>>(
              jsonSerialization['seen'],
            ),
      box: jsonSerialization['box'] == null
          ? null
          : _iag1cq9h.ReviewBox.fromJson((jsonSerialization['box'] as String)),
      ask: jsonSerialization['ask'] as String?,
      gitHubSeenAt: jsonSerialization['gitHubSeenAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['gitHubSeenAt'],
            ),
      marked: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['marked'],
      ),
      parts: jsonSerialization['parts'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['parts'],
            ),
      since: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['since'],
      ),
      notOnGitHub: jsonSerialization['notOnGitHub'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['notOnGitHub'],
            ),
      files: _iiuo4gst.Protocol().deserialize<List<_ioryf38l.ReviewRow>>(
        jsonSerialization['files'],
      ),
      commits: _iiuo4gst.Protocol().deserialize<List<_ioryf38l.ReviewRow>>(
        jsonSerialization['commits'],
      ),
      changed: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['changed'],
      ),
      lines: jsonSerialization['lines'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_ii5wahqj.ReviewNoteLines>>(
              jsonSerialization['lines'],
            ),
      resolvedBases: jsonSerialization['resolvedBases'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['resolvedBases'],
            ),
    );
  }

  int pageId;

  /// The head it stands at.
  String head;

  /// The head you last looked at (Seen); null before your first Seen.
  String? seenHead;

  /// When you last looked (S200), as History's flag says it; null before
  /// your first Seen, and for one before S200.
  DateTime? seenAt;

  /// Where your last review stood on each folder's line (S200;
  /// review.md, Round 4, Commits): History's flags, of the folders you
  /// looked at, in the review's order. Null from a server before S200.
  List<_ihazdymi.ReviewSeen>? seen;

  /// What its GitHub threads' boxes write, Note or Comment, as you last
  /// chose (S492; gh-reply/p1 A), told again as you choose. Null from a
  /// server before S492, as Note.
  _iag1cq9h.ReviewBox? box;

  /// The ask its box holds for the agent it's given to (S567;
  /// github-prs/p3 A), as you last wrote it, told again as you write it.
  /// Null for none written, as the app's box starts from its own words,
  /// and from a server before S567.
  String? ask;

  /// When the newest of GitHub's comments on its PR's lines that you've had in
  /// front of you came, on any device (A763): one that came since is new to
  /// you. The epoch for none yet; null for a review of no PR, and from a server
  /// before A763, as none new.
  DateTime? gitHubSeenAt;

  /// The ids of the changes you marked reviewed, of those at the head.
  List<String> marked;

  /// The parts you marked reviewed of changes at the head not marked
  /// whole, through a test call's mark (S518; [ReviewTestCall.parts]), as
  /// `<id>@<rows>`. Null from a server before S518, as none.
  List<String>? parts;

  /// The commits since your review, oldest first: those the head you
  /// last looked at doesn't hold; none before your first Seen.
  List<String> since;

  /// The commits no branch on GitHub holds (S793; review.md, *Commits as
  /// they land*), oldest first, by their keys as [since]'s: a chat's work's
  /// and a local branch's, told again as a push or a fetch moves what the
  /// repository keeps of its GitHub remotes. None for a branch not there
  /// itself, for a PR's own review, read from GitHub, and for a team's.
  /// Null from a server before S793, as none.
  List<String>? notOnGitHub;

  /// Each file, in the review's order, with its group.
  List<_ioryf38l.ReviewRow> files;

  /// Each commit, oldest first, with its group.
  List<_ioryf38l.ReviewRow> commits;

  /// Your notes on lines whose lines a later head changed, by id, as
  /// `n3`: each says changed since its commit. For an app before S284:
  /// those [lines] holds outdated, or carried to another file.
  List<String> changed;

  /// Where each of your notes on lines stands now (S284), in its thread's
  /// order, then each finding: at its folder's head or base, its lines'
  /// numbers there, or outdated. One written on an older commit is in it
  /// once its read over its folder's base and head lands, in a state told
  /// after the first that holds them. Null from a server before S284.
  List<_ii5wahqj.ReviewNoteLines>? lines;

  /// The bases exported now, each by its folder's commit key, as
  /// [since]'s are (`<folder>@<sha>`, or the sha alone in the first
  /// folder), read from the disk (S161, rule A): a file's code read with
  /// its base unresolved goes stale once its base is named here. Null
  /// from a server before S161, as none.
  List<String>? resolvedBases;

  /// Returns a shallow copy of this [ReviewState]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewState copyWith({
    int? pageId,
    String? head,
    String? seenHead,
    DateTime? seenAt = const _isc.$UndefinedDateTime(),
    List<_ihazdymi.ReviewSeen>? seen =
        const _isc.$UndefinedList<_ihazdymi.ReviewSeen>(),
    _iag1cq9h.ReviewBox? box,
    String? ask,
    DateTime? gitHubSeenAt = const _isc.$UndefinedDateTime(),
    List<String>? marked,
    List<String>? parts = const _isc.$UndefinedList<String>(),
    List<String>? since,
    List<String>? notOnGitHub = const _isc.$UndefinedList<String>(),
    List<_ioryf38l.ReviewRow>? files,
    List<_ioryf38l.ReviewRow>? commits,
    List<String>? changed,
    List<_ii5wahqj.ReviewNoteLines>? lines =
        const _isc.$UndefinedList<_ii5wahqj.ReviewNoteLines>(),
    List<String>? resolvedBases = const _isc.$UndefinedList<String>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewState',
      'pageId': pageId,
      'head': head,
      if (seenHead != null) 'seenHead': seenHead,
      if (seenAt != null) 'seenAt': seenAt?.toJson(),
      if (seen != null) 'seen': seen?.toJson(valueToJson: (v) => v.toJson()),
      if (box != null) 'box': box?.toJson(),
      if (ask != null) 'ask': ask,
      if (gitHubSeenAt != null) 'gitHubSeenAt': gitHubSeenAt?.toJson(),
      'marked': marked.toJson(),
      if (parts != null) 'parts': parts?.toJson(),
      'since': since.toJson(),
      if (notOnGitHub != null) 'notOnGitHub': notOnGitHub?.toJson(),
      'files': files.toJson(valueToJson: (v) => v.toJson()),
      'commits': commits.toJson(valueToJson: (v) => v.toJson()),
      'changed': changed.toJson(),
      if (lines != null) 'lines': lines?.toJson(valueToJson: (v) => v.toJson()),
      if (resolvedBases != null) 'resolvedBases': resolvedBases?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewState',
      'pageId': pageId,
      'head': head,
      if (seenHead != null) 'seenHead': seenHead,
      if (seenAt != null) 'seenAt': seenAt?.toJson(),
      if (seen != null)
        'seen': seen?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (box != null) 'box': box?.toJson(),
      if (ask != null) 'ask': ask,
      if (gitHubSeenAt != null) 'gitHubSeenAt': gitHubSeenAt?.toJson(),
      'marked': marked.toJson(),
      if (parts != null) 'parts': parts?.toJson(),
      'since': since.toJson(),
      if (notOnGitHub != null) 'notOnGitHub': notOnGitHub?.toJson(),
      'files': files.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'commits': commits.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'changed': changed.toJson(),
      if (lines != null)
        'lines': lines?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (resolvedBases != null) 'resolvedBases': resolvedBases?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewStateImpl extends ReviewState {
  _ReviewStateImpl({
    required int pageId,
    required String head,
    String? seenHead,
    DateTime? seenAt,
    List<_ihazdymi.ReviewSeen>? seen,
    _iag1cq9h.ReviewBox? box,
    String? ask,
    DateTime? gitHubSeenAt,
    required List<String> marked,
    List<String>? parts,
    required List<String> since,
    List<String>? notOnGitHub,
    required List<_ioryf38l.ReviewRow> files,
    required List<_ioryf38l.ReviewRow> commits,
    required List<String> changed,
    List<_ii5wahqj.ReviewNoteLines>? lines,
    List<String>? resolvedBases,
  }) : super._(
         pageId: pageId,
         head: head,
         seenHead: seenHead,
         seenAt: seenAt,
         seen: seen,
         box: box,
         ask: ask,
         gitHubSeenAt: gitHubSeenAt,
         marked: marked,
         parts: parts,
         since: since,
         notOnGitHub: notOnGitHub,
         files: files,
         commits: commits,
         changed: changed,
         lines: lines,
         resolvedBases: resolvedBases,
       );

  /// Returns a shallow copy of this [ReviewState]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewState copyWith({
    int? pageId,
    String? head,
    Object? seenHead = _Undefined,
    DateTime? seenAt = const _isc.$UndefinedDateTime(),
    List<_ihazdymi.ReviewSeen>? seen =
        const _isc.$UndefinedList<_ihazdymi.ReviewSeen>(),
    Object? box = _Undefined,
    Object? ask = _Undefined,
    DateTime? gitHubSeenAt = const _isc.$UndefinedDateTime(),
    List<String>? marked,
    List<String>? parts = const _isc.$UndefinedList<String>(),
    List<String>? since,
    List<String>? notOnGitHub = const _isc.$UndefinedList<String>(),
    List<_ioryf38l.ReviewRow>? files,
    List<_ioryf38l.ReviewRow>? commits,
    List<String>? changed,
    List<_ii5wahqj.ReviewNoteLines>? lines =
        const _isc.$UndefinedList<_ii5wahqj.ReviewNoteLines>(),
    List<String>? resolvedBases = const _isc.$UndefinedList<String>(),
  }) {
    return ReviewState(
      pageId: pageId ?? this.pageId,
      head: head ?? this.head,
      seenHead: seenHead is String? ? seenHead : this.seenHead,
      seenAt: seenAt is _isc.UndefinedSentinel ? this.seenAt : seenAt,
      seen: seen is _isc.UndefinedSentinel
          ? this.seen?.map((e0) => e0.copyWith()).toList()
          : seen,
      box: box is _iag1cq9h.ReviewBox? ? box : this.box,
      ask: ask is String? ? ask : this.ask,
      gitHubSeenAt: gitHubSeenAt is _isc.UndefinedSentinel
          ? this.gitHubSeenAt
          : gitHubSeenAt,
      marked: marked ?? this.marked.map((e0) => e0).toList(),
      parts: parts is _isc.UndefinedSentinel
          ? this.parts?.map((e0) => e0).toList()
          : parts,
      since: since ?? this.since.map((e0) => e0).toList(),
      notOnGitHub: notOnGitHub is _isc.UndefinedSentinel
          ? this.notOnGitHub?.map((e0) => e0).toList()
          : notOnGitHub,
      files: files ?? this.files.map((e0) => e0.copyWith()).toList(),
      commits: commits ?? this.commits.map((e0) => e0.copyWith()).toList(),
      changed: changed ?? this.changed.map((e0) => e0).toList(),
      lines: lines is _isc.UndefinedSentinel
          ? this.lines?.map((e0) => e0.copyWith()).toList()
          : lines,
      resolvedBases: resolvedBases is _isc.UndefinedSentinel
          ? this.resolvedBases?.map((e0) => e0).toList()
          : resolvedBases,
    );
  }
}
