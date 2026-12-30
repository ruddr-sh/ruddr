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
import '../agents/held_state.dart' as _il0p7wqe;

/// A message waiting for a chat's agent that isn't ready (SPEC §6, §21): a
/// new chat's first message, its launch's task (§8.3), one for a paused
/// agent, which resumes it, or one for an agent that waits on you, on an
/// Allow? or a question, which goes in once you answered (S755, S916); each
/// alike.
/// Typed in once, in order, when the agent is ready, and deleted once the
/// transcript holds it: the one row with a message's text the database
/// keeps. One whose agent ended first stays, [notSent] (S766).
abstract class HeldMessage
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  HeldMessage._({
    this.id,
    required this.chatId,
    required this.text,
    this.caller,
    required this.at,
    required this.seq,
    _il0p7wqe.HeldState? state,
    this.sentAt,
    this.forChatId,
    bool? wakes,
    bool? pulledBack,
  }) : state = state ?? _il0p7wqe.HeldState.waiting,
       wakes = wakes ?? true,
       pulledBack = pulledBack ?? false;

  factory HeldMessage({
    int? id,
    required int chatId,
    required String text,
    String? caller,
    required DateTime at,
    required int seq,
    _il0p7wqe.HeldState? state,
    DateTime? sentAt,
    int? forChatId,
    bool? wakes,
    bool? pulledBack,
  }) = _HeldMessageImpl;

  factory HeldMessage.fromJson(Map<String, dynamic> jsonSerialization) {
    return HeldMessage(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      text: jsonSerialization['text'] as String,
      caller: jsonSerialization['caller'] as String?,
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      seq: jsonSerialization['seq'] as int,
      state: jsonSerialization['state'] == null
          ? null
          : _il0p7wqe.HeldState.fromJson(
              (jsonSerialization['state'] as String),
            ),
      sentAt: jsonSerialization['sentAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['sentAt']),
      forChatId: jsonSerialization['forChatId'] as int?,
      wakes: jsonSerialization['wakes'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['wakes']),
      pulledBack: jsonSerialization['pulledBack'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['pulledBack']),
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  int chatId;

  String text;

  /// Where it was sent from, or null for yours: its sender's terminal
  /// then, `t7`, or its chat's own address, `chat:7`, for one with none
  /// (SPEC §9.4, §20).
  String? caller;

  /// When it was sent.
  DateTime at;

  /// Its place in the order the server received its chat's messages
  /// (§21): they go in, and come back after a restart, in that order,
  /// whenever their inserts land.
  int seq;

  /// Where it is: waiting, going in, or typed and not yet in the
  /// transcript (§21).
  _il0p7wqe.HeldState state;

  /// When it was marked going: the transcript's lines from then on can
  /// hold it.
  DateTime? sentAt;

  /// The paused team member an @ in it named (§21), which resumed for it:
  /// it waits until that one is ready, then goes into its own chat.
  int? forChatId;

  /// Whether it resumes its paused agent: not another agent's message to
  /// one of a pausing coordinator's team, which waits for that one's next
  /// resume (§21).
  bool wakes;

  /// Whether Up pulled it back out of Claude's queue with yours (S57):
  /// another agent's message, the server's typed note or hc's notice, its
  /// text whole, wrapper and all, typed back as it is. It never shows, as
  /// in Claude's queue, and goes once hc takes it; but one that names its
  /// sender ([caller]) has its words alone, and stays until its agent took it,
  /// so that its sender hears where it never went in (S934).
  bool pulledBack;

  /// Returns a shallow copy of this [HeldMessage]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  HeldMessage copyWith({
    int? id,
    int? chatId,
    String? text,
    String? caller,
    DateTime? at,
    int? seq,
    _il0p7wqe.HeldState? state,
    DateTime? sentAt = const _isc.$UndefinedDateTime(),
    int? forChatId,
    bool? wakes,
    bool? pulledBack,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'HeldMessage',
      if (id != null) 'id': id,
      'chatId': chatId,
      'text': text,
      if (caller != null) 'caller': caller,
      'at': at.toJson(),
      'seq': seq,
      'state': state.toJson(),
      if (sentAt != null) 'sentAt': sentAt?.toJson(),
      if (forChatId != null) 'forChatId': forChatId,
      'wakes': wakes,
      'pulledBack': pulledBack,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'HeldMessage',
      if (id != null) 'id': id,
      'chatId': chatId,
      'text': text,
      if (caller != null) 'caller': caller,
      'at': at.toJson(),
      'seq': seq,
      'state': state.toJson(),
      if (sentAt != null) 'sentAt': sentAt?.toJson(),
      if (forChatId != null) 'forChatId': forChatId,
      'wakes': wakes,
      'pulledBack': pulledBack,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _HeldMessageImpl extends HeldMessage {
  _HeldMessageImpl({
    int? id,
    required int chatId,
    required String text,
    String? caller,
    required DateTime at,
    required int seq,
    _il0p7wqe.HeldState? state,
    DateTime? sentAt,
    int? forChatId,
    bool? wakes,
    bool? pulledBack,
  }) : super._(
         id: id,
         chatId: chatId,
         text: text,
         caller: caller,
         at: at,
         seq: seq,
         state: state,
         sentAt: sentAt,
         forChatId: forChatId,
         wakes: wakes,
         pulledBack: pulledBack,
       );

  /// Returns a shallow copy of this [HeldMessage]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  HeldMessage copyWith({
    Object? id = _Undefined,
    int? chatId,
    String? text,
    Object? caller = _Undefined,
    DateTime? at,
    int? seq,
    _il0p7wqe.HeldState? state,
    DateTime? sentAt = const _isc.$UndefinedDateTime(),
    Object? forChatId = _Undefined,
    bool? wakes,
    bool? pulledBack,
  }) {
    return HeldMessage(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      text: text ?? this.text,
      caller: caller is String? ? caller : this.caller,
      at: at ?? this.at,
      seq: seq ?? this.seq,
      state: state ?? this.state,
      sentAt: sentAt is _isc.UndefinedSentinel ? this.sentAt : sentAt,
      forChatId: forChatId is int? ? forChatId : this.forChatId,
      wakes: wakes ?? this.wakes,
      pulledBack: pulledBack ?? this.pulledBack,
    );
  }
}
