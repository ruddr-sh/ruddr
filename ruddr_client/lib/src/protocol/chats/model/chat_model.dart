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
import '../../chats/chat_draft.dart' as _i0a2u4bq;
import '../../chats/model/chat_decision.dart' as _i7j7082w;
import '../../chats/model/chat_goal.dart' as _i1hs3qj5;
import '../../chats/model/chat_loop.dart' as _ih3syzvh;
import '../../chats/model/chat_model_part.dart' as _i7pko1tr;
import '../../chats/model/chat_page_state.dart' as _i6yt8h2b;
import '../../chats/model/chat_state.dart' as _iq53ikod;
import '../../chats/model/chat_turn.dart' as _izwcsi8h;
import '../../decisions/answered_thread.dart' as _i7v2in22;
import '../../threads/chat_thread.dart' as _iz89nmit;
import '../../transcripts/chat_map.dart' as _irtejz9b;

/// A listed chat as it stands (S154): all its thread draws in its first
/// frame, built from the server's stores as they stand, never kept apart
/// from them. A device's stream sends it as soon as its turn's items are
/// read (chat-open/p1 A, 2026-12-17): each part still on its way, named
/// in [follows], comes after it as its own change on the same stream.
abstract class ChatModel
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatModel._({
    required this.chatId,
    required this.turn,
    required this.decisions,
    required this.pages,
    required this.draft,
    required this.map,
    required this.state,
    required this.threads,
    this.answeredThreads,
    this.screenText,
    this.historyExpiresAt,
    this.caughtUp,
    this.goal,
    this.loop,
    this.follows,
    this.answerKey,
  });

  factory ChatModel({
    required int chatId,
    required _izwcsi8h.ChatTurn turn,
    required List<_i7j7082w.ChatDecision> decisions,
    required List<_i6yt8h2b.ChatPageState> pages,
    required _i0a2u4bq.ChatDraft draft,
    required _irtejz9b.ChatMap map,
    required _iq53ikod.ChatState state,
    required List<_iz89nmit.ChatThread> threads,
    List<_i7v2in22.AnsweredThread>? answeredThreads,
    String? screenText,
    DateTime? historyExpiresAt,
    bool? caughtUp,
    _i1hs3qj5.ChatGoal? goal,
    _ih3syzvh.ChatLoop? loop,
    List<_i7pko1tr.ChatModelPart>? follows,
    String? answerKey,
  }) = _ChatModelImpl;

  factory ChatModel.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatModel(
      chatId: jsonSerialization['chatId'] as int,
      turn: _iiuo4gst.Protocol().deserialize<_izwcsi8h.ChatTurn>(
        jsonSerialization['turn'],
      ),
      decisions: _iiuo4gst.Protocol().deserialize<List<_i7j7082w.ChatDecision>>(
        jsonSerialization['decisions'],
      ),
      pages: _iiuo4gst.Protocol().deserialize<List<_i6yt8h2b.ChatPageState>>(
        jsonSerialization['pages'],
      ),
      draft: _iiuo4gst.Protocol().deserialize<_i0a2u4bq.ChatDraft>(
        jsonSerialization['draft'],
      ),
      map: _iiuo4gst.Protocol().deserialize<_irtejz9b.ChatMap>(
        jsonSerialization['map'],
      ),
      state: _iiuo4gst.Protocol().deserialize<_iq53ikod.ChatState>(
        jsonSerialization['state'],
      ),
      threads: _iiuo4gst.Protocol().deserialize<List<_iz89nmit.ChatThread>>(
        jsonSerialization['threads'],
      ),
      answeredThreads: jsonSerialization['answeredThreads'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_i7v2in22.AnsweredThread>>(
              jsonSerialization['answeredThreads'],
            ),
      screenText: jsonSerialization['screenText'] as String?,
      historyExpiresAt: jsonSerialization['historyExpiresAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['historyExpiresAt'],
            ),
      caughtUp: jsonSerialization['caughtUp'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['caughtUp']),
      goal: jsonSerialization['goal'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_i1hs3qj5.ChatGoal>(
              jsonSerialization['goal'],
            ),
      loop: jsonSerialization['loop'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ih3syzvh.ChatLoop>(
              jsonSerialization['loop'],
            ),
      follows: jsonSerialization['follows'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_i7pko1tr.ChatModelPart>>(
              jsonSerialization['follows'],
            ),
      answerKey: jsonSerialization['answerKey'] as String?,
    );
  }

  int chatId;

  /// Its foot: its turn's newest page, as the server keeps it (S151).
  _izwcsi8h.ChatTurn turn;

  /// The decisions whose card or line the turn holds, and the questions
  /// of its pages, as each stands; exactly those: to a stream that names
  /// cards, of its pages' those open, or with words of yours its agent
  /// wasn't given (S1007). None while [follows]
  /// names `records`: each comes as a `decision` event as it's read,
  /// whichever is read first.
  List<_i7j7082w.ChatDecision> decisions;

  /// Its pages, as each stands; exactly those: the turn's, whose card or
  /// line it holds, as its items hold them, then every other page the
  /// chat holds that its agent hasn't dropped, in the order they were
  /// opened (S166), whose cards stand above the turn. A page of the
  /// turn's stays while it holds its card or line, dropped or held by
  /// another chat as its row says. None while [follows] names `records`:
  /// each comes as a `page` event as it's read, after its questions, so
  /// in no order.
  List<_i6yt8h2b.ChatPageState> pages;

  /// Its draft and its staged messages (SPEC §6; S118).
  _i0a2u4bq.ChatDraft draft;

  /// Its map (S119), whole; empty while [follows] names `map`.
  _irtejz9b.ChatMap map;

  /// Its state as its strip and its State panel draw it; empty while
  /// [follows] names `state`.
  _iq53ikod.ChatState state;

  /// Its threads, in the order they were started (threads.watch's
  /// snapshot); none while [follows] names `threads`.
  List<_iz89nmit.ChatThread> threads;

  /// The threads where its agent answered words of yours, and you haven't
  /// read its answer (S356), as its row has them (ChatListRow): the bar
  /// over its box names each. Null from a server before it.
  List<_i7v2in22.AnsweredThread>? answeredThreads;

  /// What its agent's screen shows while it blocks on what no card
  /// answers, or on Claude's own dialog; null otherwise, and while
  /// [follows] names `screen`.
  String? screenText;

  /// When Claude starts deleting its transcripts (SPEC §9.1); null for a
  /// Codex chat, or one with none left, and while [follows] names
  /// `historyExpiry`.
  DateTime? historyExpiresAt;

  /// Whether the server is caught up with it (S301; startup.md, A message
  /// is on its way until a caught-up server confirms or refuses it): its
  /// live agent's tail follows its transcript, or it has no live agent.
  /// While it isn't, a message of yours waits for its copy with no clock
  /// running. Null from a server before S301.
  bool? caughtUp;

  /// Its goal, and its loop, as each stands (S531; goals.md, It stands on
  /// the box's head): null for none, and from a server before S531. Each
  /// change comes as a `goal` event.
  _i1hs3qj5.ChatGoal? goal;

  _ih3syzvh.ChatLoop? loop;

  /// The parts still on their way (chat-open/p1 A), each to come as its
  /// own change on the stream, after which a `follows` event names those
  /// still to come: none once all are in. A part named here reads as on
  /// its way, empty or null; one not named holds what the chat has, but
  /// one its event says the app holds (ChatModelEvent.asHeld), empty. None
  /// for `chat.model`'s, read whole; null from a server before it.
  List<_i7pko1tr.ChatModelPart>? follows;

  /// For `chat.model`'s answer with its messages first (S728), whose
  /// [follows] names every other part: the key of the `follows` event by
  /// which the app's stream says that its own copy of the chat holds all
  /// that this answer does (ChatModelEvent.answerKey). A copy that comes
  /// before it can be the older of the two, and takes this answer's place
  /// only then; one of a stream opened after this answer came is the newer.
  /// Null on every other model, and from a server before it.
  String? answerKey;

  /// Returns a shallow copy of this [ChatModel]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatModel copyWith({
    int? chatId,
    _izwcsi8h.ChatTurn? turn,
    List<_i7j7082w.ChatDecision>? decisions,
    List<_i6yt8h2b.ChatPageState>? pages,
    _i0a2u4bq.ChatDraft? draft,
    _irtejz9b.ChatMap? map,
    _iq53ikod.ChatState? state,
    List<_iz89nmit.ChatThread>? threads,
    List<_i7v2in22.AnsweredThread>? answeredThreads =
        const _isc.$UndefinedList<_i7v2in22.AnsweredThread>(),
    String? screenText,
    DateTime? historyExpiresAt = const _isc.$UndefinedDateTime(),
    bool? caughtUp,
    _i1hs3qj5.ChatGoal? goal = const _UndefinedChatModel$goal(),
    _ih3syzvh.ChatLoop? loop = const _UndefinedChatModel$loop(),
    List<_i7pko1tr.ChatModelPart>? follows =
        const _isc.$UndefinedList<_i7pko1tr.ChatModelPart>(),
    String? answerKey,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatModel',
      'chatId': chatId,
      'turn': turn.toJson(),
      'decisions': decisions.toJson(valueToJson: (v) => v.toJson()),
      'pages': pages.toJson(valueToJson: (v) => v.toJson()),
      'draft': draft.toJson(),
      'map': map.toJson(),
      'state': state.toJson(),
      'threads': threads.toJson(valueToJson: (v) => v.toJson()),
      if (answeredThreads != null)
        'answeredThreads': answeredThreads?.toJson(
          valueToJson: (v) => v.toJson(),
        ),
      if (screenText != null) 'screenText': screenText,
      if (historyExpiresAt != null)
        'historyExpiresAt': historyExpiresAt?.toJson(),
      if (caughtUp != null) 'caughtUp': caughtUp,
      if (goal != null) 'goal': goal?.toJson(),
      if (loop != null) 'loop': loop?.toJson(),
      if (follows != null)
        'follows': follows?.toJson(valueToJson: (v) => v.toJson()),
      if (answerKey != null) 'answerKey': answerKey,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatModel',
      'chatId': chatId,
      'turn': turn.toJsonForProtocol(),
      'decisions': decisions.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'pages': pages.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'draft': draft.toJsonForProtocol(),
      'map': map.toJsonForProtocol(),
      'state': state.toJsonForProtocol(),
      'threads': threads.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (answeredThreads != null)
        'answeredThreads': answeredThreads?.toJson(
          valueToJson: (v) => v.toJsonForProtocol(),
        ),
      if (screenText != null) 'screenText': screenText,
      if (historyExpiresAt != null)
        'historyExpiresAt': historyExpiresAt?.toJson(),
      if (caughtUp != null) 'caughtUp': caughtUp,
      if (goal != null) 'goal': goal?.toJsonForProtocol(),
      if (loop != null) 'loop': loop?.toJsonForProtocol(),
      if (follows != null)
        'follows': follows?.toJson(valueToJson: (v) => v.toJson()),
      if (answerKey != null) 'answerKey': answerKey,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedChatModel$goal extends _isc.UndefinedSentinel
    implements _i1hs3qj5.ChatGoal {
  const _UndefinedChatModel$goal();
}

class _UndefinedChatModel$loop extends _isc.UndefinedSentinel
    implements _ih3syzvh.ChatLoop {
  const _UndefinedChatModel$loop();
}

class _ChatModelImpl extends ChatModel {
  _ChatModelImpl({
    required int chatId,
    required _izwcsi8h.ChatTurn turn,
    required List<_i7j7082w.ChatDecision> decisions,
    required List<_i6yt8h2b.ChatPageState> pages,
    required _i0a2u4bq.ChatDraft draft,
    required _irtejz9b.ChatMap map,
    required _iq53ikod.ChatState state,
    required List<_iz89nmit.ChatThread> threads,
    List<_i7v2in22.AnsweredThread>? answeredThreads,
    String? screenText,
    DateTime? historyExpiresAt,
    bool? caughtUp,
    _i1hs3qj5.ChatGoal? goal,
    _ih3syzvh.ChatLoop? loop,
    List<_i7pko1tr.ChatModelPart>? follows,
    String? answerKey,
  }) : super._(
         chatId: chatId,
         turn: turn,
         decisions: decisions,
         pages: pages,
         draft: draft,
         map: map,
         state: state,
         threads: threads,
         answeredThreads: answeredThreads,
         screenText: screenText,
         historyExpiresAt: historyExpiresAt,
         caughtUp: caughtUp,
         goal: goal,
         loop: loop,
         follows: follows,
         answerKey: answerKey,
       );

  /// Returns a shallow copy of this [ChatModel]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatModel copyWith({
    int? chatId,
    _izwcsi8h.ChatTurn? turn,
    List<_i7j7082w.ChatDecision>? decisions,
    List<_i6yt8h2b.ChatPageState>? pages,
    _i0a2u4bq.ChatDraft? draft,
    _irtejz9b.ChatMap? map,
    _iq53ikod.ChatState? state,
    List<_iz89nmit.ChatThread>? threads,
    List<_i7v2in22.AnsweredThread>? answeredThreads =
        const _isc.$UndefinedList<_i7v2in22.AnsweredThread>(),
    Object? screenText = _Undefined,
    DateTime? historyExpiresAt = const _isc.$UndefinedDateTime(),
    Object? caughtUp = _Undefined,
    _i1hs3qj5.ChatGoal? goal = const _UndefinedChatModel$goal(),
    _ih3syzvh.ChatLoop? loop = const _UndefinedChatModel$loop(),
    List<_i7pko1tr.ChatModelPart>? follows =
        const _isc.$UndefinedList<_i7pko1tr.ChatModelPart>(),
    Object? answerKey = _Undefined,
  }) {
    return ChatModel(
      chatId: chatId ?? this.chatId,
      turn: turn ?? this.turn.copyWith(),
      decisions:
          decisions ?? this.decisions.map((e0) => e0.copyWith()).toList(),
      pages: pages ?? this.pages.map((e0) => e0.copyWith()).toList(),
      draft: draft ?? this.draft.copyWith(),
      map: map ?? this.map.copyWith(),
      state: state ?? this.state.copyWith(),
      threads: threads ?? this.threads.map((e0) => e0.copyWith()).toList(),
      answeredThreads: answeredThreads is _isc.UndefinedSentinel
          ? this.answeredThreads?.map((e0) => e0.copyWith()).toList()
          : answeredThreads,
      screenText: screenText is String? ? screenText : this.screenText,
      historyExpiresAt: historyExpiresAt is _isc.UndefinedSentinel
          ? this.historyExpiresAt
          : historyExpiresAt,
      caughtUp: caughtUp is bool? ? caughtUp : this.caughtUp,
      goal: goal is _isc.UndefinedSentinel ? this.goal?.copyWith() : goal,
      loop: loop is _isc.UndefinedSentinel ? this.loop?.copyWith() : loop,
      follows: follows is _isc.UndefinedSentinel
          ? this.follows?.map((e0) => e0).toList()
          : follows,
      answerKey: answerKey is String? ? answerKey : this.answerKey,
    );
  }
}
