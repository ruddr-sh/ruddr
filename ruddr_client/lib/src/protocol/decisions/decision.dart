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
import '../decisions/decision_kind.dart' as _ie8t60ou;
import '../decisions/decision_state.dart' as _i61yvdf6;

/// A decision's pointer row (SPEC §6, §25; decisions.md, The decision's
/// format and where it lives). The decision is its folder in the server's
/// data directory, which holds its versions, captures and thread; this row
/// points at it, and follows it, never ahead of it. Rows stay: a code is
/// never given twice.
abstract class Decision
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  Decision._({
    this.id,
    required this.projectId,
    required this.topic,
    required this.code,
    required this.chatId,
    required this.state,
    required this.kind,
    required this.latestVersion,
    this.goesOnWith,
    required this.folder,
    int? watchedUpTo,
    bool? replyUnseen,
    this.openedAt,
    int? seenVersion,
  }) : watchedUpTo = watchedUpTo ?? 0,
       replyUnseen = replyUnseen ?? false,
       seenVersion = seenVersion ?? 0;

  factory Decision({
    int? id,
    required int projectId,
    required String topic,
    required String code,
    required int chatId,
    required _i61yvdf6.DecisionState state,
    required _ie8t60ou.DecisionKind kind,
    required int latestVersion,
    String? goesOnWith,
    required String folder,
    int? watchedUpTo,
    bool? replyUnseen,
    DateTime? openedAt,
    int? seenVersion,
  }) = _DecisionImpl;

  factory Decision.fromJson(Map<String, dynamic> jsonSerialization) {
    return Decision(
      id: jsonSerialization['id'] as int?,
      projectId: jsonSerialization['projectId'] as int,
      topic: jsonSerialization['topic'] as String,
      code: jsonSerialization['code'] as String,
      chatId: jsonSerialization['chatId'] as int,
      state: _i61yvdf6.DecisionState.fromJson(
        (jsonSerialization['state'] as String),
      ),
      kind: _ie8t60ou.DecisionKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      latestVersion: jsonSerialization['latestVersion'] as int,
      goesOnWith: jsonSerialization['goesOnWith'] as String?,
      folder: jsonSerialization['folder'] as String,
      watchedUpTo: jsonSerialization['watchedUpTo'] as int?,
      replyUnseen: jsonSerialization['replyUnseen'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['replyUnseen']),
      openedAt: jsonSerialization['openedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['openedAt']),
      seenVersion: jsonSerialization['seenVersion'] as int?,
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  /// The project of the chat that opened it.
  int projectId;

  /// Its topic: lowercase letters, digits and -, as `shell`.
  String topic;

  /// Its code in the topic, never given twice there: `p1`, `p2`… for a
  /// decision, `c1`, `c2`… for a check. Its id is `<topic>/<code>`.
  String code;

  /// The chat whose agent opened it, and answers in it.
  int chatId;

  _i61yvdf6.DecisionState state;

  _ie8t60ou.DecisionKind kind;

  /// Its latest version's number: `v<N>.md` in its folder, 1 as opened,
  /// one more each patch.
  int latestVersion;

  /// Not blocking: the option its agent goes on with meanwhile; null for
  /// a check, for a decision its agent waits for, and once settled.
  String? goesOnWith;

  /// Its folder, from the data directory:
  /// `decisions/<project>/<topic>/<code>`.
  String folder;

  /// The number of the latest of your notes and answers its agent's
  /// `ruddr decision watch` had, as 3 for n3; 0 for none. A watch gives
  /// each one once, a restart's included.
  int watchedUpTo;

  /// Whether its agent replied in its thread since the app last showed it
  /// to you (decisions.seen): a reply marks the row, and on a waiting
  /// decision it calls, too.
  bool replyUnseen;

  /// When its agent opened it, in UTC: its card's time in its chat. Null
  /// for one opened before the server kept it, which gets no card.
  DateTime? openedAt;

  /// The newest of its versions the app has shown you (decisions.seen with
  /// a version), on every device: 0 for none. It never moves back; what a
  /// patch after it changed is marked as new (decisions.md, A37).
  int seenVersion;

  /// Returns a shallow copy of this [Decision]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  Decision copyWith({
    int? id,
    int? projectId,
    String? topic,
    String? code,
    int? chatId,
    _i61yvdf6.DecisionState? state,
    _ie8t60ou.DecisionKind? kind,
    int? latestVersion,
    String? goesOnWith,
    String? folder,
    int? watchedUpTo,
    bool? replyUnseen,
    DateTime? openedAt = const _isc.$UndefinedDateTime(),
    int? seenVersion,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'Decision',
      if (id != null) 'id': id,
      'projectId': projectId,
      'topic': topic,
      'code': code,
      'chatId': chatId,
      'state': state.toJson(),
      'kind': kind.toJson(),
      'latestVersion': latestVersion,
      if (goesOnWith != null) 'goesOnWith': goesOnWith,
      'folder': folder,
      'watchedUpTo': watchedUpTo,
      'replyUnseen': replyUnseen,
      if (openedAt != null) 'openedAt': openedAt?.toJson(),
      'seenVersion': seenVersion,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'Decision',
      if (id != null) 'id': id,
      'projectId': projectId,
      'topic': topic,
      'code': code,
      'chatId': chatId,
      'state': state.toJson(),
      'kind': kind.toJson(),
      'latestVersion': latestVersion,
      if (goesOnWith != null) 'goesOnWith': goesOnWith,
      'folder': folder,
      'watchedUpTo': watchedUpTo,
      'replyUnseen': replyUnseen,
      if (openedAt != null) 'openedAt': openedAt?.toJson(),
      'seenVersion': seenVersion,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _DecisionImpl extends Decision {
  _DecisionImpl({
    int? id,
    required int projectId,
    required String topic,
    required String code,
    required int chatId,
    required _i61yvdf6.DecisionState state,
    required _ie8t60ou.DecisionKind kind,
    required int latestVersion,
    String? goesOnWith,
    required String folder,
    int? watchedUpTo,
    bool? replyUnseen,
    DateTime? openedAt,
    int? seenVersion,
  }) : super._(
         id: id,
         projectId: projectId,
         topic: topic,
         code: code,
         chatId: chatId,
         state: state,
         kind: kind,
         latestVersion: latestVersion,
         goesOnWith: goesOnWith,
         folder: folder,
         watchedUpTo: watchedUpTo,
         replyUnseen: replyUnseen,
         openedAt: openedAt,
         seenVersion: seenVersion,
       );

  /// Returns a shallow copy of this [Decision]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  Decision copyWith({
    Object? id = _Undefined,
    int? projectId,
    String? topic,
    String? code,
    int? chatId,
    _i61yvdf6.DecisionState? state,
    _ie8t60ou.DecisionKind? kind,
    int? latestVersion,
    Object? goesOnWith = _Undefined,
    String? folder,
    int? watchedUpTo,
    bool? replyUnseen,
    DateTime? openedAt = const _isc.$UndefinedDateTime(),
    int? seenVersion,
  }) {
    return Decision(
      id: id is int? ? id : this.id,
      projectId: projectId ?? this.projectId,
      topic: topic ?? this.topic,
      code: code ?? this.code,
      chatId: chatId ?? this.chatId,
      state: state ?? this.state,
      kind: kind ?? this.kind,
      latestVersion: latestVersion ?? this.latestVersion,
      goesOnWith: goesOnWith is String? ? goesOnWith : this.goesOnWith,
      folder: folder ?? this.folder,
      watchedUpTo: watchedUpTo ?? this.watchedUpTo,
      replyUnseen: replyUnseen ?? this.replyUnseen,
      openedAt: openedAt is _isc.UndefinedSentinel ? this.openedAt : openedAt,
      seenVersion: seenVersion ?? this.seenVersion,
    );
  }
}
