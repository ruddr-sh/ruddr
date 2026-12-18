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
import '../reviews/review_test_kind.dart' as _ieuqx1nk;
import '../reviews/review_test_status.dart' as _is9ya4om;
import '../reviews/review_test_word.dart' as _ixcftgwa;

/// A call of a review's test file (S518; review.md, *Tests as
/// sentences*): a test, a group or a label, at the head or removed, with
/// its sentence, its kind of change, and its lines at both ends.
abstract class ReviewTestCall
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewTestCall._({
    required this.key,
    this.parent,
    required this.kind,
    required this.status,
    required this.title,
    required this.sentence,
    this.was,
    this.words,
    this.leaves,
    this.expects,
    required this.setsUp,
    this.line,
    this.end,
    this.oldLine,
    this.oldEnd,
    required this.added,
    required this.removed,
    required this.ownAdded,
    required this.ownRemoved,
    required this.titleAdded,
    required this.titleRemoved,
    required this.parts,
  });

  factory ReviewTestCall({
    required String key,
    int? parent,
    required _ieuqx1nk.ReviewTestKind kind,
    required _is9ya4om.ReviewTestStatus status,
    required String title,
    required String sentence,
    String? was,
    List<_ixcftgwa.ReviewTestWord>? words,
    List<String>? leaves,
    int? expects,
    required bool setsUp,
    int? line,
    int? end,
    int? oldLine,
    int? oldEnd,
    required int added,
    required int removed,
    required int ownAdded,
    required int ownRemoved,
    required int titleAdded,
    required int titleRemoved,
    required List<String> parts,
  }) = _ReviewTestCallImpl;

  factory ReviewTestCall.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewTestCall(
      key: jsonSerialization['key'] as String,
      parent: jsonSerialization['parent'] as int?,
      kind: _ieuqx1nk.ReviewTestKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      status: _is9ya4om.ReviewTestStatus.fromJson(
        (jsonSerialization['status'] as String),
      ),
      title: jsonSerialization['title'] as String,
      sentence: jsonSerialization['sentence'] as String,
      was: jsonSerialization['was'] as String?,
      words: jsonSerialization['words'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_ixcftgwa.ReviewTestWord>>(
              jsonSerialization['words'],
            ),
      leaves: jsonSerialization['leaves'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['leaves'],
            ),
      expects: jsonSerialization['expects'] as int?,
      setsUp: _isc.BoolJsonExtension.fromJson(jsonSerialization['setsUp']),
      line: jsonSerialization['line'] as int?,
      end: jsonSerialization['end'] as int?,
      oldLine: jsonSerialization['oldLine'] as int?,
      oldEnd: jsonSerialization['oldEnd'] as int?,
      added: jsonSerialization['added'] as int,
      removed: jsonSerialization['removed'] as int,
      ownAdded: jsonSerialization['ownAdded'] as int,
      ownRemoved: jsonSerialization['ownRemoved'] as int,
      titleAdded: jsonSerialization['titleAdded'] as int,
      titleRemoved: jsonSerialization['titleRemoved'] as int,
      parts: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['parts'],
      ),
    );
  }

  /// What its mark names it by (`reviews.markTests`): its kind and its
  /// titles down from its file's top, numbered among calls read the same.
  String key;

  /// The index in its file's calls of the group or label that holds it;
  /// null for one at the top.
  int? parent;

  _ieuqx1nk.ReviewTestKind kind;

  _is9ya4om.ReviewTestStatus status;

  /// Its title, at the head, a removed one's at the base.
  String title;

  /// A test's sentence, its groups' titles down to it, a label's left
  /// out; a group's or a label's, the same down to its own title.
  String sentence;

  /// A reworded or regrouped test's sentence at the base, a renamed
  /// group's title there.
  String? was;

  /// A rewording's or a renaming's words, from [was] to now, each kept,
  /// added or removed.
  List<_ixcftgwa.ReviewTestWord>? words;

  /// A removed call's sentences: its own, a test's, or those of the
  /// tests it held.
  List<String>? leaves;

  /// A test's expects; null for a group or a label.
  int? expects;

  /// Whether a group or a label sets anything up itself, for the calls it
  /// holds.
  bool setsUp;

  /// Its range at the head, its title's first line to its last; null for
  /// a removed one.
  int? line;

  int? end;

  /// Its range at the base; null for a new one.
  int? oldLine;

  int? oldEnd;

  /// The lines its range adds and removes, at the head and at the base,
  /// those in its own lines (a group's setup, its title and the calls it
  /// holds aside), and those in its title. Lines that only close brackets
  /// don't count, nor blank ones.
  int added;

  int removed;

  int ownAdded;

  int ownRemoved;

  int titleAdded;

  int titleRemoved;

  /// The parts of the review's changes that are its own: a change's id
  /// for one wholly its, reviewed once marked; `<id>@<rows>` for its rows
  /// of one that runs across calls, reviewed once marked or once that
  /// part is ([ReviewState.parts]). A call is reviewed once each part of
  /// it and of every call it holds is.
  List<String> parts;

  /// Returns a shallow copy of this [ReviewTestCall]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewTestCall copyWith({
    String? key,
    int? parent,
    _ieuqx1nk.ReviewTestKind? kind,
    _is9ya4om.ReviewTestStatus? status,
    String? title,
    String? sentence,
    String? was,
    List<_ixcftgwa.ReviewTestWord>? words =
        const _isc.$UndefinedList<_ixcftgwa.ReviewTestWord>(),
    List<String>? leaves = const _isc.$UndefinedList<String>(),
    int? expects,
    bool? setsUp,
    int? line,
    int? end,
    int? oldLine,
    int? oldEnd,
    int? added,
    int? removed,
    int? ownAdded,
    int? ownRemoved,
    int? titleAdded,
    int? titleRemoved,
    List<String>? parts,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewTestCall',
      'key': key,
      if (parent != null) 'parent': parent,
      'kind': kind.toJson(),
      'status': status.toJson(),
      'title': title,
      'sentence': sentence,
      if (was != null) 'was': was,
      if (words != null) 'words': words?.toJson(valueToJson: (v) => v.toJson()),
      if (leaves != null) 'leaves': leaves?.toJson(),
      if (expects != null) 'expects': expects,
      'setsUp': setsUp,
      if (line != null) 'line': line,
      if (end != null) 'end': end,
      if (oldLine != null) 'oldLine': oldLine,
      if (oldEnd != null) 'oldEnd': oldEnd,
      'added': added,
      'removed': removed,
      'ownAdded': ownAdded,
      'ownRemoved': ownRemoved,
      'titleAdded': titleAdded,
      'titleRemoved': titleRemoved,
      'parts': parts.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewTestCall',
      'key': key,
      if (parent != null) 'parent': parent,
      'kind': kind.toJson(),
      'status': status.toJson(),
      'title': title,
      'sentence': sentence,
      if (was != null) 'was': was,
      if (words != null)
        'words': words?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (leaves != null) 'leaves': leaves?.toJson(),
      if (expects != null) 'expects': expects,
      'setsUp': setsUp,
      if (line != null) 'line': line,
      if (end != null) 'end': end,
      if (oldLine != null) 'oldLine': oldLine,
      if (oldEnd != null) 'oldEnd': oldEnd,
      'added': added,
      'removed': removed,
      'ownAdded': ownAdded,
      'ownRemoved': ownRemoved,
      'titleAdded': titleAdded,
      'titleRemoved': titleRemoved,
      'parts': parts.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewTestCallImpl extends ReviewTestCall {
  _ReviewTestCallImpl({
    required String key,
    int? parent,
    required _ieuqx1nk.ReviewTestKind kind,
    required _is9ya4om.ReviewTestStatus status,
    required String title,
    required String sentence,
    String? was,
    List<_ixcftgwa.ReviewTestWord>? words,
    List<String>? leaves,
    int? expects,
    required bool setsUp,
    int? line,
    int? end,
    int? oldLine,
    int? oldEnd,
    required int added,
    required int removed,
    required int ownAdded,
    required int ownRemoved,
    required int titleAdded,
    required int titleRemoved,
    required List<String> parts,
  }) : super._(
         key: key,
         parent: parent,
         kind: kind,
         status: status,
         title: title,
         sentence: sentence,
         was: was,
         words: words,
         leaves: leaves,
         expects: expects,
         setsUp: setsUp,
         line: line,
         end: end,
         oldLine: oldLine,
         oldEnd: oldEnd,
         added: added,
         removed: removed,
         ownAdded: ownAdded,
         ownRemoved: ownRemoved,
         titleAdded: titleAdded,
         titleRemoved: titleRemoved,
         parts: parts,
       );

  /// Returns a shallow copy of this [ReviewTestCall]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewTestCall copyWith({
    String? key,
    Object? parent = _Undefined,
    _ieuqx1nk.ReviewTestKind? kind,
    _is9ya4om.ReviewTestStatus? status,
    String? title,
    String? sentence,
    Object? was = _Undefined,
    List<_ixcftgwa.ReviewTestWord>? words =
        const _isc.$UndefinedList<_ixcftgwa.ReviewTestWord>(),
    List<String>? leaves = const _isc.$UndefinedList<String>(),
    Object? expects = _Undefined,
    bool? setsUp,
    Object? line = _Undefined,
    Object? end = _Undefined,
    Object? oldLine = _Undefined,
    Object? oldEnd = _Undefined,
    int? added,
    int? removed,
    int? ownAdded,
    int? ownRemoved,
    int? titleAdded,
    int? titleRemoved,
    List<String>? parts,
  }) {
    return ReviewTestCall(
      key: key ?? this.key,
      parent: parent is int? ? parent : this.parent,
      kind: kind ?? this.kind,
      status: status ?? this.status,
      title: title ?? this.title,
      sentence: sentence ?? this.sentence,
      was: was is String? ? was : this.was,
      words: words is _isc.UndefinedSentinel
          ? this.words?.map((e0) => e0.copyWith()).toList()
          : words,
      leaves: leaves is _isc.UndefinedSentinel
          ? this.leaves?.map((e0) => e0).toList()
          : leaves,
      expects: expects is int? ? expects : this.expects,
      setsUp: setsUp ?? this.setsUp,
      line: line is int? ? line : this.line,
      end: end is int? ? end : this.end,
      oldLine: oldLine is int? ? oldLine : this.oldLine,
      oldEnd: oldEnd is int? ? oldEnd : this.oldEnd,
      added: added ?? this.added,
      removed: removed ?? this.removed,
      ownAdded: ownAdded ?? this.ownAdded,
      ownRemoved: ownRemoved ?? this.ownRemoved,
      titleAdded: titleAdded ?? this.titleAdded,
      titleRemoved: titleRemoved ?? this.titleRemoved,
      parts: parts ?? this.parts.map((e0) => e0).toList(),
    );
  }
}
