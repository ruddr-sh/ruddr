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
import '../chats/model/chat_decision.dart' as _iashvl7a;
import '../chats/model/chat_decision_move.dart' as _ip976we8;
import '../chats/model/chat_page_move.dart' as _i3xhvypr;
import '../chats/model/chat_page_state.dart' as _ipe3pfvx;
import '../projects/artifacts_event_kind.dart' as _ifthxe0q;
import '../transcripts/artifact_link.dart' as _isi5oqeu;

/// What `projects.watchArtifacts` streams of a project's kept list (S171,
/// S173; SPEC §12.1): a snapshot of all of it first, as the server keeps
/// it, then each change: a chat's artifacts, as its record tells one or it
/// joins the project or leaves it; a page, as it moves; a question asked
/// on one. A watch that names cards (S527; chat-open/p2 A) has each page
/// and question as its list reads it (S1007), then what moved of it, as a
/// chat's model's stream does: no review, which no list of pages shows, and
/// no question settled with nothing of yours to send, which is read as it's
/// opened.
abstract class ArtifactsEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ArtifactsEvent._({
    required this.kind,
    this.artifacts,
    this.chatId,
    this.pages,
    this.questions,
    this.page,
    this.question,
    this.pageMove,
    this.questionMove,
  });

  factory ArtifactsEvent({
    required _ifthxe0q.ArtifactsEventKind kind,
    List<_isi5oqeu.ArtifactLink>? artifacts,
    int? chatId,
    List<_ipe3pfvx.ChatPageState>? pages,
    List<_iashvl7a.ChatDecision>? questions,
    _ipe3pfvx.ChatPageState? page,
    _iashvl7a.ChatDecision? question,
    _i3xhvypr.ChatPageMove? pageMove,
    _ip976we8.ChatDecisionMove? questionMove,
  }) = _ArtifactsEventImpl;

  factory ArtifactsEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return ArtifactsEvent(
      kind: _ifthxe0q.ArtifactsEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      artifacts: jsonSerialization['artifacts'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_isi5oqeu.ArtifactLink>>(
              jsonSerialization['artifacts'],
            ),
      chatId: jsonSerialization['chatId'] as int?,
      pages: jsonSerialization['pages'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_ipe3pfvx.ChatPageState>>(
              jsonSerialization['pages'],
            ),
      questions: jsonSerialization['questions'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_iashvl7a.ChatDecision>>(
              jsonSerialization['questions'],
            ),
      page: jsonSerialization['page'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ipe3pfvx.ChatPageState>(
              jsonSerialization['page'],
            ),
      question: jsonSerialization['question'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_iashvl7a.ChatDecision>(
              jsonSerialization['question'],
            ),
      pageMove: jsonSerialization['pageMove'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_i3xhvypr.ChatPageMove>(
              jsonSerialization['pageMove'],
            ),
      questionMove: jsonSerialization['questionMove'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ip976we8.ChatDecisionMove>(
              jsonSerialization['questionMove'],
            ),
    );
  }

  _ifthxe0q.ArtifactsEventKind kind;

  /// A snapshot's: every artifact of the project's chats, each naming its
  /// chat, the newest first. A change's: chat [chatId]'s, all of them as
  /// they are now in this project, none once it has none there.
  List<_isi5oqeu.ArtifactLink>? artifacts;

  /// A change's: the chat whose artifacts these are.
  int? chatId;

  /// A snapshot's (S173): every page of the project that its agent hasn't
  /// dropped, archived chats' too, as a chat's model holds it
  /// (ChatModel.pages), in the order they were opened.
  List<_ipe3pfvx.ChatPageState>? pages;

  /// A snapshot's: the questions asked on them, as a chat's model holds
  /// them (ChatModel.decisions).
  List<_iashvl7a.ChatDecision>? questions;

  /// A page's: one of the project's pages as it stands now, one opened
  /// or moved; and one its agent dropped, told once more, its row saying
  /// so, which then leaves the list.
  _ipe3pfvx.ChatPageState? page;

  /// A question's: one asked on one of the project's pages, as it stands
  /// now, as it moves, and before the page that first lists it.
  _iashvl7a.ChatDecision? question;

  /// pageMoved: what moved of one of the project's pages the watch holds,
  /// as its card reads it, since the watch last told it, on a watch that
  /// names cards (S527); one it holds not yet comes as a `page`.
  _i3xhvypr.ChatPageMove? pageMove;

  /// questionMoved: what moved of a question asked on one of the
  /// project's pages, as pageMoved of a page.
  _ip976we8.ChatDecisionMove? questionMove;

  /// Returns a shallow copy of this [ArtifactsEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ArtifactsEvent copyWith({
    _ifthxe0q.ArtifactsEventKind? kind,
    List<_isi5oqeu.ArtifactLink>? artifacts =
        const _isc.$UndefinedList<_isi5oqeu.ArtifactLink>(),
    int? chatId,
    List<_ipe3pfvx.ChatPageState>? pages =
        const _isc.$UndefinedList<_ipe3pfvx.ChatPageState>(),
    List<_iashvl7a.ChatDecision>? questions =
        const _isc.$UndefinedList<_iashvl7a.ChatDecision>(),
    _ipe3pfvx.ChatPageState? page = const _UndefinedArtifactsEvent$page(),
    _iashvl7a.ChatDecision? question =
        const _UndefinedArtifactsEvent$question(),
    _i3xhvypr.ChatPageMove? pageMove =
        const _UndefinedArtifactsEvent$pageMove(),
    _ip976we8.ChatDecisionMove? questionMove =
        const _UndefinedArtifactsEvent$questionMove(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ArtifactsEvent',
      'kind': kind.toJson(),
      if (artifacts != null)
        'artifacts': artifacts?.toJson(valueToJson: (v) => v.toJson()),
      if (chatId != null) 'chatId': chatId,
      if (pages != null) 'pages': pages?.toJson(valueToJson: (v) => v.toJson()),
      if (questions != null)
        'questions': questions?.toJson(valueToJson: (v) => v.toJson()),
      if (page != null) 'page': page?.toJson(),
      if (question != null) 'question': question?.toJson(),
      if (pageMove != null) 'pageMove': pageMove?.toJson(),
      if (questionMove != null) 'questionMove': questionMove?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ArtifactsEvent',
      'kind': kind.toJson(),
      if (artifacts != null)
        'artifacts': artifacts?.toJson(
          valueToJson: (v) => v.toJsonForProtocol(),
        ),
      if (chatId != null) 'chatId': chatId,
      if (pages != null)
        'pages': pages?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (questions != null)
        'questions': questions?.toJson(
          valueToJson: (v) => v.toJsonForProtocol(),
        ),
      if (page != null) 'page': page?.toJsonForProtocol(),
      if (question != null) 'question': question?.toJsonForProtocol(),
      if (pageMove != null) 'pageMove': pageMove?.toJsonForProtocol(),
      if (questionMove != null)
        'questionMove': questionMove?.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedArtifactsEvent$page extends _isc.UndefinedSentinel
    implements _ipe3pfvx.ChatPageState {
  const _UndefinedArtifactsEvent$page();
}

class _UndefinedArtifactsEvent$question extends _isc.UndefinedSentinel
    implements _iashvl7a.ChatDecision {
  const _UndefinedArtifactsEvent$question();
}

class _UndefinedArtifactsEvent$pageMove extends _isc.UndefinedSentinel
    implements _i3xhvypr.ChatPageMove {
  const _UndefinedArtifactsEvent$pageMove();
}

class _UndefinedArtifactsEvent$questionMove extends _isc.UndefinedSentinel
    implements _ip976we8.ChatDecisionMove {
  const _UndefinedArtifactsEvent$questionMove();
}

class _ArtifactsEventImpl extends ArtifactsEvent {
  _ArtifactsEventImpl({
    required _ifthxe0q.ArtifactsEventKind kind,
    List<_isi5oqeu.ArtifactLink>? artifacts,
    int? chatId,
    List<_ipe3pfvx.ChatPageState>? pages,
    List<_iashvl7a.ChatDecision>? questions,
    _ipe3pfvx.ChatPageState? page,
    _iashvl7a.ChatDecision? question,
    _i3xhvypr.ChatPageMove? pageMove,
    _ip976we8.ChatDecisionMove? questionMove,
  }) : super._(
         kind: kind,
         artifacts: artifacts,
         chatId: chatId,
         pages: pages,
         questions: questions,
         page: page,
         question: question,
         pageMove: pageMove,
         questionMove: questionMove,
       );

  /// Returns a shallow copy of this [ArtifactsEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ArtifactsEvent copyWith({
    _ifthxe0q.ArtifactsEventKind? kind,
    List<_isi5oqeu.ArtifactLink>? artifacts =
        const _isc.$UndefinedList<_isi5oqeu.ArtifactLink>(),
    Object? chatId = _Undefined,
    List<_ipe3pfvx.ChatPageState>? pages =
        const _isc.$UndefinedList<_ipe3pfvx.ChatPageState>(),
    List<_iashvl7a.ChatDecision>? questions =
        const _isc.$UndefinedList<_iashvl7a.ChatDecision>(),
    _ipe3pfvx.ChatPageState? page = const _UndefinedArtifactsEvent$page(),
    _iashvl7a.ChatDecision? question =
        const _UndefinedArtifactsEvent$question(),
    _i3xhvypr.ChatPageMove? pageMove =
        const _UndefinedArtifactsEvent$pageMove(),
    _ip976we8.ChatDecisionMove? questionMove =
        const _UndefinedArtifactsEvent$questionMove(),
  }) {
    return ArtifactsEvent(
      kind: kind ?? this.kind,
      artifacts: artifacts is _isc.UndefinedSentinel
          ? this.artifacts?.map((e0) => e0.copyWith()).toList()
          : artifacts,
      chatId: chatId is int? ? chatId : this.chatId,
      pages: pages is _isc.UndefinedSentinel
          ? this.pages?.map((e0) => e0.copyWith()).toList()
          : pages,
      questions: questions is _isc.UndefinedSentinel
          ? this.questions?.map((e0) => e0.copyWith()).toList()
          : questions,
      page: page is _isc.UndefinedSentinel ? this.page?.copyWith() : page,
      question: question is _isc.UndefinedSentinel
          ? this.question?.copyWith()
          : question,
      pageMove: pageMove is _isc.UndefinedSentinel
          ? this.pageMove?.copyWith()
          : pageMove,
      questionMove: questionMove is _isc.UndefinedSentinel
          ? this.questionMove?.copyWith()
          : questionMove,
    );
  }
}
