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
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import '../decisions/answered_thread_kind.dart' as _idj7mpz9;

/// A thread where a chat's agent answered words of yours, and you haven't
/// read its answer (S356; threads.md, A reply to your note says where it
/// is): a note's on its review or one of its pages, or a decision's. The
/// chat's row names the newest in its line until you read it, and a bar
/// over its box a chip each, which opens its answer where it stands. It
/// goes once you've read that answer, by the read that takes its dot: a
/// page's or a review's note's (pages.read), a decision's
/// (decisions.seen).
@_isc.immutable
abstract class AnsweredThread
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  const AnsweredThread._({
    required this.kind,
    required this.title,
    required this.at,
    this.pageId,
    this.decisionId,
    required this.note,
  });

  const factory AnsweredThread({
    required _idj7mpz9.AnsweredThreadKind kind,
    required String title,
    required DateTime at,
    int? pageId,
    int? decisionId,
    required String note,
  }) = _AnsweredThreadImpl;

  factory AnsweredThread.fromJson(Map<String, dynamic> jsonSerialization) {
    return AnsweredThread(
      kind: _idj7mpz9.AnsweredThreadKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      title: jsonSerialization['title'] as String,
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      pageId: jsonSerialization['pageId'] as int?,
      decisionId: jsonSerialization['decisionId'] as int?,
      note: jsonSerialization['note'] as String,
    );
  }

  final _idj7mpz9.AnsweredThreadKind kind;

  /// What your note is on, as your note's line in the chat names it: a
  /// page's title, else its topic; an issue's number, as `#6150`; a
  /// review's note's file and lines, as the note keeps them, as
  /// `lib/src/sync_streams.dart:58-60`, or the review's topic for one on
  /// the review itself; a decision's id, as `shell/p8`.
  final String title;

  /// When its agent's latest answer there came, in UTC.
  final DateTime at;

  /// A page's or a review's: its row (Page.id); null for a decision's.
  final int? pageId;

  /// A decision's: its row (Decision.id); null for a page's or a
  /// review's.
  final int? decisionId;

  /// The note whose thread it is, by its id there, as `n3`: a page's or a
  /// review's note; on a decision, your note or answer its agent's latest
  /// reply went to.
  final String note;

  /// Returns a shallow copy of this [AnsweredThread]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  AnsweredThread copyWith({
    _idj7mpz9.AnsweredThreadKind? kind,
    String? title,
    DateTime? at,
    int? pageId,
    int? decisionId,
    String? note,
  });
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is AnsweredThread &&
            (identical(
                  other.kind,
                  kind,
                ) ||
                other.kind == kind) &&
            (identical(
                  other.title,
                  title,
                ) ||
                other.title == title) &&
            (identical(
                  other.at,
                  at,
                ) ||
                other.at == at) &&
            (identical(
                  other.pageId,
                  pageId,
                ) ||
                other.pageId == pageId) &&
            (identical(
                  other.decisionId,
                  decisionId,
                ) ||
                other.decisionId == decisionId) &&
            (identical(
                  other.note,
                  note,
                ) ||
                other.note == note);
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      kind,
      title,
      at,
      pageId,
      decisionId,
      note,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AnsweredThread',
      'kind': kind.toJson(),
      'title': title,
      'at': at.toJson(),
      if (pageId != null) 'pageId': pageId,
      if (decisionId != null) 'decisionId': decisionId,
      'note': note,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'AnsweredThread',
      'kind': kind.toJson(),
      'title': title,
      'at': at.toJson(),
      if (pageId != null) 'pageId': pageId,
      if (decisionId != null) 'decisionId': decisionId,
      'note': note,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _AnsweredThreadImpl extends AnsweredThread {
  const _AnsweredThreadImpl({
    required _idj7mpz9.AnsweredThreadKind kind,
    required String title,
    required DateTime at,
    int? pageId,
    int? decisionId,
    required String note,
  }) : super._(
         kind: kind,
         title: title,
         at: at,
         pageId: pageId,
         decisionId: decisionId,
         note: note,
       );

  /// Returns a shallow copy of this [AnsweredThread]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  AnsweredThread copyWith({
    _idj7mpz9.AnsweredThreadKind? kind,
    String? title,
    DateTime? at,
    Object? pageId = _Undefined,
    Object? decisionId = _Undefined,
    String? note,
  }) {
    return AnsweredThread(
      kind: kind ?? this.kind,
      title: title ?? this.title,
      at: at ?? this.at,
      pageId: pageId is int? ? pageId : this.pageId,
      decisionId: decisionId is int? ? decisionId : this.decisionId,
      note: note ?? this.note,
    );
  }
}
