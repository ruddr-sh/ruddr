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
import '../../chats/model/chat_decision_move.dart' as _ih0ffdct;
import '../../chats/model/chat_goal.dart' as _i1hs3qj5;
import '../../chats/model/chat_loop.dart' as _ih3syzvh;
import '../../chats/model/chat_model.dart' as _i46hvgkb;
import '../../chats/model/chat_model_event_kind.dart' as _ivb4stvw;
import '../../chats/model/chat_model_part.dart' as _i7pko1tr;
import '../../chats/model/chat_page_move.dart' as _id257hom;
import '../../chats/model/chat_page_state.dart' as _i6yt8h2b;
import '../../chats/model/chat_turn.dart' as _izwcsi8h;
import '../../decisions/answered_thread.dart' as _i7v2in22;
import '../../state/state_event.dart' as _i4vfph71;
import '../../threads/chat_thread.dart' as _iz89nmit;
import '../../transcripts/chat_item.dart' as _irgn1u0z;
import '../../transcripts/chat_map.dart' as _irtejz9b;

/// The chats' models' stream's one envelope (SPEC §12.1; S154,
/// chats.watchModels): one stream per device, of every chat not archived.
/// A stream that names cards (S527; chat-open/p2 A) has each decision
/// and page as its card reads it, and then what moved of it, never the
/// whole again; one that names none has each whole, as it moves too.
/// Each opening, one after a drop included, begins with `listed`, then
/// every listed chat's model whole, for the app to replace what it held
/// with them. An app that says what it holds, each chat by the mark it
/// came with (S643; HeldChat), gets only what differs: the server reads
/// each chat as it would send it, and says what the app holds as it
/// stands: a chat whose turn, decisions and pages stand by `held` in its
/// model's place, any other part by [asHeld]. The app never tells by
/// itself that what it holds stands, so a stream that caught up leaves it
/// holding what the server holds, whatever it held before. A chat whose
/// live agent's tail doesn't follow its transcript yet, as the server
/// starts, has its model once it does, or once it settles not to, never
/// one that misses what the agent wrote meanwhile (S301): until then, the
/// app keeps the one it held. Then only what changes, in the order it
/// happens, one event a change. No event of a chat comes before its model
/// or its `held`, and each applies to the turn its chat's last `model` or
/// `turn` gave. A model comes as soon as its turn's items are read
/// (chat-open/p1 A, 2026-12-17): each part its `follows` names comes
/// after it as its own change, as soon as it's read, then a `follows`
/// event names those still to come. So does a turn, its new items and a
/// page that moves, the records their new cards and questions point at
/// after them (S523).
abstract class ChatModelEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatModelEvent._({
    required this.kind,
    this.chatId,
    this.chatIds,
    this.model,
    this.mark,
    this.asHeld,
    this.turn,
    this.items,
    this.removedIds,
    this.pulledIds,
    this.decision,
    this.page,
    this.decisionMove,
    this.pageMove,
    this.draft,
    this.map,
    this.stateChange,
    this.threads,
    this.answeredThreads,
    this.screenText,
    this.historyExpiresAt,
    this.caughtUp,
    this.goal,
    this.loop,
    this.follows,
    this.answerKey,
    this.before,
    this.fillKey,
  });

  factory ChatModelEvent({
    required _ivb4stvw.ChatModelEventKind kind,
    int? chatId,
    List<int>? chatIds,
    _i46hvgkb.ChatModel? model,
    String? mark,
    List<_i7pko1tr.ChatModelPart>? asHeld,
    _izwcsi8h.ChatTurn? turn,
    List<_irgn1u0z.ChatItem>? items,
    List<String>? removedIds,
    List<String>? pulledIds,
    _i7j7082w.ChatDecision? decision,
    _i6yt8h2b.ChatPageState? page,
    _ih0ffdct.ChatDecisionMove? decisionMove,
    _id257hom.ChatPageMove? pageMove,
    _i0a2u4bq.ChatDraft? draft,
    _irtejz9b.ChatMap? map,
    _i4vfph71.StateEvent? stateChange,
    List<_iz89nmit.ChatThread>? threads,
    List<_i7v2in22.AnsweredThread>? answeredThreads,
    String? screenText,
    DateTime? historyExpiresAt,
    bool? caughtUp,
    _i1hs3qj5.ChatGoal? goal,
    _ih3syzvh.ChatLoop? loop,
    List<_i7pko1tr.ChatModelPart>? follows,
    String? answerKey,
    String? before,
    String? fillKey,
  }) = _ChatModelEventImpl;

  factory ChatModelEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatModelEvent(
      kind: _ivb4stvw.ChatModelEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      chatId: jsonSerialization['chatId'] as int?,
      chatIds: jsonSerialization['chatIds'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<int>>(
              jsonSerialization['chatIds'],
            ),
      model: jsonSerialization['model'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_i46hvgkb.ChatModel>(
              jsonSerialization['model'],
            ),
      mark: jsonSerialization['mark'] as String?,
      asHeld: jsonSerialization['asHeld'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_i7pko1tr.ChatModelPart>>(
              jsonSerialization['asHeld'],
            ),
      turn: jsonSerialization['turn'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_izwcsi8h.ChatTurn>(
              jsonSerialization['turn'],
            ),
      items: jsonSerialization['items'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_irgn1u0z.ChatItem>>(
              jsonSerialization['items'],
            ),
      removedIds: jsonSerialization['removedIds'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['removedIds'],
            ),
      pulledIds: jsonSerialization['pulledIds'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['pulledIds'],
            ),
      decision: jsonSerialization['decision'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_i7j7082w.ChatDecision>(
              jsonSerialization['decision'],
            ),
      page: jsonSerialization['page'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_i6yt8h2b.ChatPageState>(
              jsonSerialization['page'],
            ),
      decisionMove: jsonSerialization['decisionMove'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ih0ffdct.ChatDecisionMove>(
              jsonSerialization['decisionMove'],
            ),
      pageMove: jsonSerialization['pageMove'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_id257hom.ChatPageMove>(
              jsonSerialization['pageMove'],
            ),
      draft: jsonSerialization['draft'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_i0a2u4bq.ChatDraft>(
              jsonSerialization['draft'],
            ),
      map: jsonSerialization['map'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_irtejz9b.ChatMap>(
              jsonSerialization['map'],
            ),
      stateChange: jsonSerialization['stateChange'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_i4vfph71.StateEvent>(
              jsonSerialization['stateChange'],
            ),
      threads: jsonSerialization['threads'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_iz89nmit.ChatThread>>(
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
      before: jsonSerialization['before'] as String?,
      fillKey: jsonSerialization['fillKey'] as String?,
    );
  }

  _ivb4stvw.ChatModelEventKind kind;

  /// Every kind but listed: the chat it tells of.
  int? chatId;

  /// listed: the chats listed now, the most recently active first, whose
  /// models follow in that order.
  List<int>? chatIds;

  /// model: the chat's model: after listed, then as a chat comes to the
  /// list, made, brought in or taken out of the archive; whole but for
  /// the parts it names on their way (ChatModel.follows).
  _i46hvgkb.ChatModel? model;

  /// The chat's mark, each time it moves, on a stream that takes marks
  /// (S643): the app keeps the last one it was given, with what it holds
  /// of the chat, and gives it back as it opens the stream again
  /// (HeldChat); empty for none. It says what the app holds as the server
  /// sent it: each part once it's in, till an event changes that part,
  /// which then comes whole on the next opening.
  String? mark;

  /// model, held and follows: the parts the app holds as they stand
  /// (S643), as the mark it gave says: none of them comes, none is on its
  /// way, and the app keeps the one it holds of each, its model's own
  /// empty. Null for none.
  List<_i7pko1tr.ChatModelPart>? asHeld;

  /// turn: the chat's foot whole, in place of the one held, as it moved
  /// on: its newest page grew a page past what the server keeps, or its
  /// transcript switched. The decisions and pages it no longer holds go
  /// with the old one, but for the pages the chat holds undropped, as
  /// their rows last told say, and their questions (S166). It comes as
  /// soon as its items are read (S523): the decisions and pages it holds
  /// newly follow it, each as it's read, its `follows` naming its model's
  /// records on their way till they're in.
  _izwcsi8h.ChatTurn? turn;

  /// items: items appended to the turn, oldest first, or in place of the
  /// one it holds with the same id: the transcript's, the server's
  /// records' lines, an Allow?'s line as it goes, and its threads' lines
  /// and messages, marked with their thread (S94). They come as soon as
  /// they're read (S523): the decisions and pages they hold newly follow
  /// them, each as it's read, their `follows` naming the model's records
  /// on their way till they're in.
  List<_irgn1u0z.ChatItem>? items;

  /// items: the ids of items that went, as a queued message the agent
  /// took, or a Codex call that ended.
  List<String>? removedIds;

  /// items: the ids of queued messages a `popAll` pulled back into
  /// Claude's input (S57), as ChatEvent.pulledIds.
  List<String>? pulledIds;

  /// decision: one of the turn's decisions as it stands now: as it
  /// changes; as the model's records come (chat-open/p1 A), and after a
  /// turn, items or a page that holds it newly (S523); and as a page of
  /// history the device's app read brings its records, before that page's
  /// `follows`. On a stream that names cards, as its card reads it
  /// (RecordCards; S527), and only as the model comes to hold it, or as a
  /// page of history brings it: what moves of it is a `decisionMoved`.
  _i7j7082w.ChatDecision? decision;

  /// page: one of the model's pages as it stands now, as decision: one
  /// the chat came to hold (S166), its card in the turn or not; and one
  /// that left it, dropped or taken by another chat, told once more, its
  /// row saying so, which then goes from the model unless the turn holds
  /// its card or line. One that moves, and one a turn or its items hold
  /// newly, comes before the questions it holds newly (S523), its
  /// `follows`, or theirs, naming the model's records on their way till
  /// they're in. As the model's records come, and a page of history's, it
  /// comes after its questions. On a stream that names cards, as its card
  /// reads it, as decision: what moves of it is a `pageMoved`.
  _i6yt8h2b.ChatPageState? page;

  /// decisionMoved: what moved of one of the model's decisions, as its
  /// card reads it, since this stream last told it, on a stream that
  /// names cards (S527; chat-open/p2 A; ChatsEndpoint.watchModels): one
  /// it holds not yet, or holds newly, comes as a `decision`, its card.
  _ih0ffdct.ChatDecisionMove? decisionMove;

  /// pageMoved: what moved of one of the model's pages, as decisionMoved
  /// of a decision, on a stream that names cards; with `follows` when
  /// it holds questions newly.
  _id257hom.ChatPageMove? pageMove;

  /// draft: the chat's draft as stored, from any device: each write,
  /// clear, stage, bring back and discard. The highest version holds.
  /// held: as it stands, a model's.
  _i0a2u4bq.ChatDraft? draft;

  /// map: what changed in the chat's map (S119), from its first stretch
  /// that changed on, as ChatEvent.map; as it comes after a model that
  /// named it on its way, whole, from its first, or, for an app that
  /// holds it by its mark (S643), from the first stretch that isn't as it
  /// holds it.
  _irtejz9b.ChatMap? map;

  /// state: a change of the chat's state as it happens, as state.watch
  /// tells it: a block changed, a new one included, with its newest line
  /// alone (a ChatState's); one gone; the seen mark; one of its team's
  /// units. The state whole, as a `snapshot`, only as it comes after a
  /// model that named it on its way, the changes told after its read
  /// after it.
  _i4vfph71.StateEvent? stateChange;

  /// threads: the chat's threads whole, as one changes or comes.
  List<_iz89nmit.ChatThread>? threads;

  /// answered: the threads where the chat's agent answered words of
  /// yours, and you haven't read its answer, whole, as they change (S356;
  /// ChatModel.answeredThreads). held: as they stand.
  List<_i7v2in22.AnsweredThread>? answeredThreads;

  /// screen: what its agent's screen shows as it blocks on what no card
  /// answers, or on Claude's own dialog; null once neither holds. held: as
  /// a model's, null too while [follows] names `screen`.
  String? screenText;

  /// historyExpiry: when Claude starts deleting the chat's transcripts
  /// now, as ChatEvent.historyExpiresAt. held: as a model's, null too while
  /// [follows] names `historyExpiry`.
  DateTime? historyExpiresAt;

  /// caughtUp: whether the server is caught up with the chat now, as
  /// ChatModel.caughtUp, as it changes (S301). held: whether it is.
  bool? caughtUp;

  /// goal: the chat's goal and its loop as they stand now, each null for
  /// none, as either changes (S531; ChatModel.goal, ChatModel.loop).
  /// held: as they stand.
  _i1hs3qj5.ChatGoal? goal;

  _ih3syzvh.ChatLoop? loop;

  /// follows: the parts of the chat's model still on their way, each
  /// time they shrink (ChatModel.follows), none once all are in. held: the
  /// parts on their way after it, as a model's, never its records. turn:
  /// those on their way after it, its records among them while the
  /// decisions and pages it holds newly are (S523); items and page, as
  /// turn, only when they hold one newly. With
  /// [before] or [fillKey], the parts of that page of history still on
  /// their way: none, once its records came (ChatHistory.follows).
  List<_i7pko1tr.ChatModelPart>? follows;

  /// follows: the key of the answer of `chat.model`, its messages first,
  /// that this stream's copy of the chat has now caught up with (S728;
  /// ChatModel.answerKey): it holds every message that the answer does.
  /// [follows] names the copy's own parts still on their way. Only on the
  /// streams of the app that asked, which held the chat as it was
  /// answered.
  String? answerKey;

  /// follows: the cursor the page of history whose records came was
  /// read with, as `chat.history` took it.
  String? before;

  /// follows: the key the fill whose records came was read for, as
  /// `chat.fill` took it (A170).
  String? fillKey;

  /// Returns a shallow copy of this [ChatModelEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatModelEvent copyWith({
    _ivb4stvw.ChatModelEventKind? kind,
    int? chatId,
    List<int>? chatIds = const _isc.$UndefinedList<int>(),
    _i46hvgkb.ChatModel? model = const _UndefinedChatModelEvent$model(),
    String? mark,
    List<_i7pko1tr.ChatModelPart>? asHeld =
        const _isc.$UndefinedList<_i7pko1tr.ChatModelPart>(),
    _izwcsi8h.ChatTurn? turn = const _UndefinedChatModelEvent$turn(),
    List<_irgn1u0z.ChatItem>? items =
        const _isc.$UndefinedList<_irgn1u0z.ChatItem>(),
    List<String>? removedIds = const _isc.$UndefinedList<String>(),
    List<String>? pulledIds = const _isc.$UndefinedList<String>(),
    _i7j7082w.ChatDecision? decision =
        const _UndefinedChatModelEvent$decision(),
    _i6yt8h2b.ChatPageState? page = const _UndefinedChatModelEvent$page(),
    _ih0ffdct.ChatDecisionMove? decisionMove =
        const _UndefinedChatModelEvent$decisionMove(),
    _id257hom.ChatPageMove? pageMove =
        const _UndefinedChatModelEvent$pageMove(),
    _i0a2u4bq.ChatDraft? draft = const _UndefinedChatModelEvent$draft(),
    _irtejz9b.ChatMap? map = const _UndefinedChatModelEvent$map(),
    _i4vfph71.StateEvent? stateChange =
        const _UndefinedChatModelEvent$stateChange(),
    List<_iz89nmit.ChatThread>? threads =
        const _isc.$UndefinedList<_iz89nmit.ChatThread>(),
    List<_i7v2in22.AnsweredThread>? answeredThreads =
        const _isc.$UndefinedList<_i7v2in22.AnsweredThread>(),
    String? screenText,
    DateTime? historyExpiresAt = const _isc.$UndefinedDateTime(),
    bool? caughtUp,
    _i1hs3qj5.ChatGoal? goal = const _UndefinedChatModelEvent$goal(),
    _ih3syzvh.ChatLoop? loop = const _UndefinedChatModelEvent$loop(),
    List<_i7pko1tr.ChatModelPart>? follows =
        const _isc.$UndefinedList<_i7pko1tr.ChatModelPart>(),
    String? answerKey,
    String? before,
    String? fillKey,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatModelEvent',
      'kind': kind.toJson(),
      if (chatId != null) 'chatId': chatId,
      if (chatIds != null) 'chatIds': chatIds?.toJson(),
      if (model != null) 'model': model?.toJson(),
      if (mark != null) 'mark': mark,
      if (asHeld != null)
        'asHeld': asHeld?.toJson(valueToJson: (v) => v.toJson()),
      if (turn != null) 'turn': turn?.toJson(),
      if (items != null) 'items': items?.toJson(valueToJson: (v) => v.toJson()),
      if (removedIds != null) 'removedIds': removedIds?.toJson(),
      if (pulledIds != null) 'pulledIds': pulledIds?.toJson(),
      if (decision != null) 'decision': decision?.toJson(),
      if (page != null) 'page': page?.toJson(),
      if (decisionMove != null) 'decisionMove': decisionMove?.toJson(),
      if (pageMove != null) 'pageMove': pageMove?.toJson(),
      if (draft != null) 'draft': draft?.toJson(),
      if (map != null) 'map': map?.toJson(),
      if (stateChange != null) 'stateChange': stateChange?.toJson(),
      if (threads != null)
        'threads': threads?.toJson(valueToJson: (v) => v.toJson()),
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
      if (before != null) 'before': before,
      if (fillKey != null) 'fillKey': fillKey,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatModelEvent',
      'kind': kind.toJson(),
      if (chatId != null) 'chatId': chatId,
      if (chatIds != null) 'chatIds': chatIds?.toJson(),
      if (model != null) 'model': model?.toJsonForProtocol(),
      if (mark != null) 'mark': mark,
      if (asHeld != null)
        'asHeld': asHeld?.toJson(valueToJson: (v) => v.toJson()),
      if (turn != null) 'turn': turn?.toJsonForProtocol(),
      if (items != null)
        'items': items?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (removedIds != null) 'removedIds': removedIds?.toJson(),
      if (pulledIds != null) 'pulledIds': pulledIds?.toJson(),
      if (decision != null) 'decision': decision?.toJsonForProtocol(),
      if (page != null) 'page': page?.toJsonForProtocol(),
      if (decisionMove != null)
        'decisionMove': decisionMove?.toJsonForProtocol(),
      if (pageMove != null) 'pageMove': pageMove?.toJsonForProtocol(),
      if (draft != null) 'draft': draft?.toJsonForProtocol(),
      if (map != null) 'map': map?.toJsonForProtocol(),
      if (stateChange != null) 'stateChange': stateChange?.toJsonForProtocol(),
      if (threads != null)
        'threads': threads?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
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
      if (before != null) 'before': before,
      if (fillKey != null) 'fillKey': fillKey,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedChatModelEvent$model extends _isc.UndefinedSentinel
    implements _i46hvgkb.ChatModel {
  const _UndefinedChatModelEvent$model();
}

class _UndefinedChatModelEvent$turn extends _isc.UndefinedSentinel
    implements _izwcsi8h.ChatTurn {
  const _UndefinedChatModelEvent$turn();
}

class _UndefinedChatModelEvent$decision extends _isc.UndefinedSentinel
    implements _i7j7082w.ChatDecision {
  const _UndefinedChatModelEvent$decision();
}

class _UndefinedChatModelEvent$page extends _isc.UndefinedSentinel
    implements _i6yt8h2b.ChatPageState {
  const _UndefinedChatModelEvent$page();
}

class _UndefinedChatModelEvent$decisionMove extends _isc.UndefinedSentinel
    implements _ih0ffdct.ChatDecisionMove {
  const _UndefinedChatModelEvent$decisionMove();
}

class _UndefinedChatModelEvent$pageMove extends _isc.UndefinedSentinel
    implements _id257hom.ChatPageMove {
  const _UndefinedChatModelEvent$pageMove();
}

class _UndefinedChatModelEvent$draft extends _isc.UndefinedSentinel
    implements _i0a2u4bq.ChatDraft {
  const _UndefinedChatModelEvent$draft();
}

class _UndefinedChatModelEvent$map extends _isc.UndefinedSentinel
    implements _irtejz9b.ChatMap {
  const _UndefinedChatModelEvent$map();
}

class _UndefinedChatModelEvent$stateChange extends _isc.UndefinedSentinel
    implements _i4vfph71.StateEvent {
  const _UndefinedChatModelEvent$stateChange();
}

class _UndefinedChatModelEvent$goal extends _isc.UndefinedSentinel
    implements _i1hs3qj5.ChatGoal {
  const _UndefinedChatModelEvent$goal();
}

class _UndefinedChatModelEvent$loop extends _isc.UndefinedSentinel
    implements _ih3syzvh.ChatLoop {
  const _UndefinedChatModelEvent$loop();
}

class _ChatModelEventImpl extends ChatModelEvent {
  _ChatModelEventImpl({
    required _ivb4stvw.ChatModelEventKind kind,
    int? chatId,
    List<int>? chatIds,
    _i46hvgkb.ChatModel? model,
    String? mark,
    List<_i7pko1tr.ChatModelPart>? asHeld,
    _izwcsi8h.ChatTurn? turn,
    List<_irgn1u0z.ChatItem>? items,
    List<String>? removedIds,
    List<String>? pulledIds,
    _i7j7082w.ChatDecision? decision,
    _i6yt8h2b.ChatPageState? page,
    _ih0ffdct.ChatDecisionMove? decisionMove,
    _id257hom.ChatPageMove? pageMove,
    _i0a2u4bq.ChatDraft? draft,
    _irtejz9b.ChatMap? map,
    _i4vfph71.StateEvent? stateChange,
    List<_iz89nmit.ChatThread>? threads,
    List<_i7v2in22.AnsweredThread>? answeredThreads,
    String? screenText,
    DateTime? historyExpiresAt,
    bool? caughtUp,
    _i1hs3qj5.ChatGoal? goal,
    _ih3syzvh.ChatLoop? loop,
    List<_i7pko1tr.ChatModelPart>? follows,
    String? answerKey,
    String? before,
    String? fillKey,
  }) : super._(
         kind: kind,
         chatId: chatId,
         chatIds: chatIds,
         model: model,
         mark: mark,
         asHeld: asHeld,
         turn: turn,
         items: items,
         removedIds: removedIds,
         pulledIds: pulledIds,
         decision: decision,
         page: page,
         decisionMove: decisionMove,
         pageMove: pageMove,
         draft: draft,
         map: map,
         stateChange: stateChange,
         threads: threads,
         answeredThreads: answeredThreads,
         screenText: screenText,
         historyExpiresAt: historyExpiresAt,
         caughtUp: caughtUp,
         goal: goal,
         loop: loop,
         follows: follows,
         answerKey: answerKey,
         before: before,
         fillKey: fillKey,
       );

  /// Returns a shallow copy of this [ChatModelEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatModelEvent copyWith({
    _ivb4stvw.ChatModelEventKind? kind,
    Object? chatId = _Undefined,
    List<int>? chatIds = const _isc.$UndefinedList<int>(),
    _i46hvgkb.ChatModel? model = const _UndefinedChatModelEvent$model(),
    Object? mark = _Undefined,
    List<_i7pko1tr.ChatModelPart>? asHeld =
        const _isc.$UndefinedList<_i7pko1tr.ChatModelPart>(),
    _izwcsi8h.ChatTurn? turn = const _UndefinedChatModelEvent$turn(),
    List<_irgn1u0z.ChatItem>? items =
        const _isc.$UndefinedList<_irgn1u0z.ChatItem>(),
    List<String>? removedIds = const _isc.$UndefinedList<String>(),
    List<String>? pulledIds = const _isc.$UndefinedList<String>(),
    _i7j7082w.ChatDecision? decision =
        const _UndefinedChatModelEvent$decision(),
    _i6yt8h2b.ChatPageState? page = const _UndefinedChatModelEvent$page(),
    _ih0ffdct.ChatDecisionMove? decisionMove =
        const _UndefinedChatModelEvent$decisionMove(),
    _id257hom.ChatPageMove? pageMove =
        const _UndefinedChatModelEvent$pageMove(),
    _i0a2u4bq.ChatDraft? draft = const _UndefinedChatModelEvent$draft(),
    _irtejz9b.ChatMap? map = const _UndefinedChatModelEvent$map(),
    _i4vfph71.StateEvent? stateChange =
        const _UndefinedChatModelEvent$stateChange(),
    List<_iz89nmit.ChatThread>? threads =
        const _isc.$UndefinedList<_iz89nmit.ChatThread>(),
    List<_i7v2in22.AnsweredThread>? answeredThreads =
        const _isc.$UndefinedList<_i7v2in22.AnsweredThread>(),
    Object? screenText = _Undefined,
    DateTime? historyExpiresAt = const _isc.$UndefinedDateTime(),
    Object? caughtUp = _Undefined,
    _i1hs3qj5.ChatGoal? goal = const _UndefinedChatModelEvent$goal(),
    _ih3syzvh.ChatLoop? loop = const _UndefinedChatModelEvent$loop(),
    List<_i7pko1tr.ChatModelPart>? follows =
        const _isc.$UndefinedList<_i7pko1tr.ChatModelPart>(),
    Object? answerKey = _Undefined,
    Object? before = _Undefined,
    Object? fillKey = _Undefined,
  }) {
    return ChatModelEvent(
      kind: kind ?? this.kind,
      chatId: chatId is int? ? chatId : this.chatId,
      chatIds: chatIds is _isc.UndefinedSentinel
          ? this.chatIds?.map((e0) => e0).toList()
          : chatIds,
      model: model is _isc.UndefinedSentinel ? this.model?.copyWith() : model,
      mark: mark is String? ? mark : this.mark,
      asHeld: asHeld is _isc.UndefinedSentinel
          ? this.asHeld?.map((e0) => e0).toList()
          : asHeld,
      turn: turn is _isc.UndefinedSentinel ? this.turn?.copyWith() : turn,
      items: items is _isc.UndefinedSentinel
          ? this.items?.map((e0) => e0.copyWith()).toList()
          : items,
      removedIds: removedIds is _isc.UndefinedSentinel
          ? this.removedIds?.map((e0) => e0).toList()
          : removedIds,
      pulledIds: pulledIds is _isc.UndefinedSentinel
          ? this.pulledIds?.map((e0) => e0).toList()
          : pulledIds,
      decision: decision is _isc.UndefinedSentinel
          ? this.decision?.copyWith()
          : decision,
      page: page is _isc.UndefinedSentinel ? this.page?.copyWith() : page,
      decisionMove: decisionMove is _isc.UndefinedSentinel
          ? this.decisionMove?.copyWith()
          : decisionMove,
      pageMove: pageMove is _isc.UndefinedSentinel
          ? this.pageMove?.copyWith()
          : pageMove,
      draft: draft is _isc.UndefinedSentinel ? this.draft?.copyWith() : draft,
      map: map is _isc.UndefinedSentinel ? this.map?.copyWith() : map,
      stateChange: stateChange is _isc.UndefinedSentinel
          ? this.stateChange?.copyWith()
          : stateChange,
      threads: threads is _isc.UndefinedSentinel
          ? this.threads?.map((e0) => e0.copyWith()).toList()
          : threads,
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
      before: before is String? ? before : this.before,
      fillKey: fillKey is String? ? fillKey : this.fillKey,
    );
  }
}
