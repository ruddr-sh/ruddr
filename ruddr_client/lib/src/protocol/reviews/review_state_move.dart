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

/// What moved of a review's state (S626), as `reviews.get` tells it to an
/// app that reads moves ([ReviewEventKind.moved]): since the state its
/// stream told before it, whole in its snapshot, at each new head, and
/// where its rows' keys moved. That state with this applied, marks and
/// parts as sets, each row in place of its key's, a list that's null
/// kept, is the whole state an app before it is told at that moment.
/// At a new head told by what moved (S665; [ReviewEventKind.headMoved]),
/// its rows are its view's new ones, in their order: each row here is
/// that one, and every other the one told before of its key.
abstract class ReviewStateMove
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewStateMove._({
    required this.pageId,
    required this.head,
    this.seenHead,
    this.seenAt,
    this.box,
    this.ask,
    this.gitHubSeenAt,
    required this.marked,
    required this.unmarked,
    required this.parts,
    required this.partsGone,
    required this.files,
    required this.commits,
    this.seen,
    this.since,
    this.notOnGitHub,
    this.changed,
    this.lines,
    this.resolvedBases,
  });

  factory ReviewStateMove({
    required int pageId,
    required String head,
    String? seenHead,
    DateTime? seenAt,
    _iag1cq9h.ReviewBox? box,
    String? ask,
    DateTime? gitHubSeenAt,
    required List<String> marked,
    required List<String> unmarked,
    required List<String> parts,
    required List<String> partsGone,
    required List<_ioryf38l.ReviewRow> files,
    required List<_ioryf38l.ReviewRow> commits,
    List<_ihazdymi.ReviewSeen>? seen,
    List<String>? since,
    List<String>? notOnGitHub,
    List<String>? changed,
    List<_ii5wahqj.ReviewNoteLines>? lines,
    List<String>? resolvedBases,
  }) = _ReviewStateMoveImpl;

  factory ReviewStateMove.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewStateMove(
      pageId: jsonSerialization['pageId'] as int,
      head: jsonSerialization['head'] as String,
      seenHead: jsonSerialization['seenHead'] as String?,
      seenAt: jsonSerialization['seenAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['seenAt']),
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
      unmarked: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['unmarked'],
      ),
      parts: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['parts'],
      ),
      partsGone: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['partsGone'],
      ),
      files: _iiuo4gst.Protocol().deserialize<List<_ioryf38l.ReviewRow>>(
        jsonSerialization['files'],
      ),
      commits: _iiuo4gst.Protocol().deserialize<List<_ioryf38l.ReviewRow>>(
        jsonSerialization['commits'],
      ),
      seen: jsonSerialization['seen'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_ihazdymi.ReviewSeen>>(
              jsonSerialization['seen'],
            ),
      since: jsonSerialization['since'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['since'],
            ),
      notOnGitHub: jsonSerialization['notOnGitHub'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['notOnGitHub'],
            ),
      changed: jsonSerialization['changed'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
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

  /// As [ReviewState]'s, told always.
  String head;

  String? seenHead;

  DateTime? seenAt;

  _iag1cq9h.ReviewBox? box;

  String? ask;

  DateTime? gitHubSeenAt;

  /// The ids of the changes marked since, and of those no longer marked.
  List<String> marked;

  List<String> unmarked;

  /// The parts marked since, as [ReviewState.parts] says them, and those
  /// no longer in it: unmarked, or their change marked whole.
  List<String> parts;

  List<String> partsGone;

  /// The rows of its files and of its commits that moved, each whole, in
  /// place of the row of its key; at a moved head, those that came too.
  List<_ioryf38l.ReviewRow> files;

  List<_ioryf38l.ReviewRow> commits;

  /// As [ReviewState]'s, each whole where it moved, null where it didn't.
  List<_ihazdymi.ReviewSeen>? seen;

  List<String>? since;

  List<String>? notOnGitHub;

  List<String>? changed;

  List<_ii5wahqj.ReviewNoteLines>? lines;

  List<String>? resolvedBases;

  /// Returns a shallow copy of this [ReviewStateMove]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewStateMove copyWith({
    int? pageId,
    String? head,
    String? seenHead,
    DateTime? seenAt = const _isc.$UndefinedDateTime(),
    _iag1cq9h.ReviewBox? box,
    String? ask,
    DateTime? gitHubSeenAt = const _isc.$UndefinedDateTime(),
    List<String>? marked,
    List<String>? unmarked,
    List<String>? parts,
    List<String>? partsGone,
    List<_ioryf38l.ReviewRow>? files,
    List<_ioryf38l.ReviewRow>? commits,
    List<_ihazdymi.ReviewSeen>? seen =
        const _isc.$UndefinedList<_ihazdymi.ReviewSeen>(),
    List<String>? since = const _isc.$UndefinedList<String>(),
    List<String>? notOnGitHub = const _isc.$UndefinedList<String>(),
    List<String>? changed = const _isc.$UndefinedList<String>(),
    List<_ii5wahqj.ReviewNoteLines>? lines =
        const _isc.$UndefinedList<_ii5wahqj.ReviewNoteLines>(),
    List<String>? resolvedBases = const _isc.$UndefinedList<String>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewStateMove',
      'pageId': pageId,
      'head': head,
      if (seenHead != null) 'seenHead': seenHead,
      if (seenAt != null) 'seenAt': seenAt?.toJson(),
      if (box != null) 'box': box?.toJson(),
      if (ask != null) 'ask': ask,
      if (gitHubSeenAt != null) 'gitHubSeenAt': gitHubSeenAt?.toJson(),
      'marked': marked.toJson(),
      'unmarked': unmarked.toJson(),
      'parts': parts.toJson(),
      'partsGone': partsGone.toJson(),
      'files': files.toJson(valueToJson: (v) => v.toJson()),
      'commits': commits.toJson(valueToJson: (v) => v.toJson()),
      if (seen != null) 'seen': seen?.toJson(valueToJson: (v) => v.toJson()),
      if (since != null) 'since': since?.toJson(),
      if (notOnGitHub != null) 'notOnGitHub': notOnGitHub?.toJson(),
      if (changed != null) 'changed': changed?.toJson(),
      if (lines != null) 'lines': lines?.toJson(valueToJson: (v) => v.toJson()),
      if (resolvedBases != null) 'resolvedBases': resolvedBases?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewStateMove',
      'pageId': pageId,
      'head': head,
      if (seenHead != null) 'seenHead': seenHead,
      if (seenAt != null) 'seenAt': seenAt?.toJson(),
      if (box != null) 'box': box?.toJson(),
      if (ask != null) 'ask': ask,
      if (gitHubSeenAt != null) 'gitHubSeenAt': gitHubSeenAt?.toJson(),
      'marked': marked.toJson(),
      'unmarked': unmarked.toJson(),
      'parts': parts.toJson(),
      'partsGone': partsGone.toJson(),
      'files': files.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'commits': commits.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (seen != null)
        'seen': seen?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (since != null) 'since': since?.toJson(),
      if (notOnGitHub != null) 'notOnGitHub': notOnGitHub?.toJson(),
      if (changed != null) 'changed': changed?.toJson(),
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

class _ReviewStateMoveImpl extends ReviewStateMove {
  _ReviewStateMoveImpl({
    required int pageId,
    required String head,
    String? seenHead,
    DateTime? seenAt,
    _iag1cq9h.ReviewBox? box,
    String? ask,
    DateTime? gitHubSeenAt,
    required List<String> marked,
    required List<String> unmarked,
    required List<String> parts,
    required List<String> partsGone,
    required List<_ioryf38l.ReviewRow> files,
    required List<_ioryf38l.ReviewRow> commits,
    List<_ihazdymi.ReviewSeen>? seen,
    List<String>? since,
    List<String>? notOnGitHub,
    List<String>? changed,
    List<_ii5wahqj.ReviewNoteLines>? lines,
    List<String>? resolvedBases,
  }) : super._(
         pageId: pageId,
         head: head,
         seenHead: seenHead,
         seenAt: seenAt,
         box: box,
         ask: ask,
         gitHubSeenAt: gitHubSeenAt,
         marked: marked,
         unmarked: unmarked,
         parts: parts,
         partsGone: partsGone,
         files: files,
         commits: commits,
         seen: seen,
         since: since,
         notOnGitHub: notOnGitHub,
         changed: changed,
         lines: lines,
         resolvedBases: resolvedBases,
       );

  /// Returns a shallow copy of this [ReviewStateMove]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewStateMove copyWith({
    int? pageId,
    String? head,
    Object? seenHead = _Undefined,
    DateTime? seenAt = const _isc.$UndefinedDateTime(),
    Object? box = _Undefined,
    Object? ask = _Undefined,
    DateTime? gitHubSeenAt = const _isc.$UndefinedDateTime(),
    List<String>? marked,
    List<String>? unmarked,
    List<String>? parts,
    List<String>? partsGone,
    List<_ioryf38l.ReviewRow>? files,
    List<_ioryf38l.ReviewRow>? commits,
    List<_ihazdymi.ReviewSeen>? seen =
        const _isc.$UndefinedList<_ihazdymi.ReviewSeen>(),
    List<String>? since = const _isc.$UndefinedList<String>(),
    List<String>? notOnGitHub = const _isc.$UndefinedList<String>(),
    List<String>? changed = const _isc.$UndefinedList<String>(),
    List<_ii5wahqj.ReviewNoteLines>? lines =
        const _isc.$UndefinedList<_ii5wahqj.ReviewNoteLines>(),
    List<String>? resolvedBases = const _isc.$UndefinedList<String>(),
  }) {
    return ReviewStateMove(
      pageId: pageId ?? this.pageId,
      head: head ?? this.head,
      seenHead: seenHead is String? ? seenHead : this.seenHead,
      seenAt: seenAt is _isc.UndefinedSentinel ? this.seenAt : seenAt,
      box: box is _iag1cq9h.ReviewBox? ? box : this.box,
      ask: ask is String? ? ask : this.ask,
      gitHubSeenAt: gitHubSeenAt is _isc.UndefinedSentinel
          ? this.gitHubSeenAt
          : gitHubSeenAt,
      marked: marked ?? this.marked.map((e0) => e0).toList(),
      unmarked: unmarked ?? this.unmarked.map((e0) => e0).toList(),
      parts: parts ?? this.parts.map((e0) => e0).toList(),
      partsGone: partsGone ?? this.partsGone.map((e0) => e0).toList(),
      files: files ?? this.files.map((e0) => e0.copyWith()).toList(),
      commits: commits ?? this.commits.map((e0) => e0.copyWith()).toList(),
      seen: seen is _isc.UndefinedSentinel
          ? this.seen?.map((e0) => e0.copyWith()).toList()
          : seen,
      since: since is _isc.UndefinedSentinel
          ? this.since?.map((e0) => e0).toList()
          : since,
      notOnGitHub: notOnGitHub is _isc.UndefinedSentinel
          ? this.notOnGitHub?.map((e0) => e0).toList()
          : notOnGitHub,
      changed: changed is _isc.UndefinedSentinel
          ? this.changed?.map((e0) => e0).toList()
          : changed,
      lines: lines is _isc.UndefinedSentinel
          ? this.lines?.map((e0) => e0.copyWith()).toList()
          : lines,
      resolvedBases: resolvedBases is _isc.UndefinedSentinel
          ? this.resolvedBases?.map((e0) => e0).toList()
          : resolvedBases,
    );
  }
}
