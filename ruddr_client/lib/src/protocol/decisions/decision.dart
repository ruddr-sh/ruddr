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
import '../decisions/check_answer.dart' as _i0ul7enu;
import '../decisions/decision_kind.dart' as _ie8t60ou;
import '../decisions/decision_state.dart' as _i61yvdf6;
import '../decisions/decision_waits_on.dart' as _ito542ms;
import '../decisions/said_day.dart' as _ij6t9r5y;
import '../decisions/titled_option.dart' as _icqj2dl3;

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
    this.checkAnswer,
    required this.latestVersion,
    this.goesOnWith,
    required this.folder,
    int? watchedUpTo,
    int? sentUpTo,
    bool? replyUnseen,
    this.openedAt,
    int? seenVersion,
    this.pageAt,
    this.pageOn,
    this.fromNote,
    this.question,
    this.day,
    this.recommended,
    this.goesOnTitle,
    this.chosen,
    this.commits,
    this.settledAt,
    this.linkedAt,
    this.withdrawnAt,
    this.withdrawnReason,
    this.waitsOn,
    this.waitsSince,
    this.answered,
  }) : watchedUpTo = watchedUpTo ?? 0,
       sentUpTo = sentUpTo ?? 0,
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
    _i0ul7enu.CheckAnswer? checkAnswer,
    required int latestVersion,
    String? goesOnWith,
    required String folder,
    int? watchedUpTo,
    int? sentUpTo,
    bool? replyUnseen,
    DateTime? openedAt,
    int? seenVersion,
    String? pageAt,
    String? pageOn,
    String? fromNote,
    String? question,
    _ij6t9r5y.SaidDay? day,
    List<_icqj2dl3.TitledOption>? recommended,
    String? goesOnTitle,
    List<_icqj2dl3.TitledOption>? chosen,
    int? commits,
    DateTime? settledAt,
    DateTime? linkedAt,
    DateTime? withdrawnAt,
    String? withdrawnReason,
    _ito542ms.DecisionWaitsOn? waitsOn,
    DateTime? waitsSince,
    List<_icqj2dl3.TitledOption>? answered,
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
      checkAnswer: jsonSerialization['checkAnswer'] == null
          ? null
          : _i0ul7enu.CheckAnswer.fromJson(
              (jsonSerialization['checkAnswer'] as String),
            ),
      latestVersion: jsonSerialization['latestVersion'] as int,
      goesOnWith: jsonSerialization['goesOnWith'] as String?,
      folder: jsonSerialization['folder'] as String,
      watchedUpTo: jsonSerialization['watchedUpTo'] as int?,
      sentUpTo: jsonSerialization['sentUpTo'] as int?,
      replyUnseen: jsonSerialization['replyUnseen'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['replyUnseen']),
      openedAt: jsonSerialization['openedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['openedAt']),
      seenVersion: jsonSerialization['seenVersion'] as int?,
      pageAt: jsonSerialization['pageAt'] as String?,
      pageOn: jsonSerialization['pageOn'] as String?,
      fromNote: jsonSerialization['fromNote'] as String?,
      question: jsonSerialization['question'] as String?,
      day: jsonSerialization['day'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ij6t9r5y.SaidDay>(
              jsonSerialization['day'],
            ),
      recommended: jsonSerialization['recommended'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_icqj2dl3.TitledOption>>(
              jsonSerialization['recommended'],
            ),
      goesOnTitle: jsonSerialization['goesOnTitle'] as String?,
      chosen: jsonSerialization['chosen'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_icqj2dl3.TitledOption>>(
              jsonSerialization['chosen'],
            ),
      commits: jsonSerialization['commits'] as int?,
      settledAt: jsonSerialization['settledAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['settledAt']),
      linkedAt: jsonSerialization['linkedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['linkedAt']),
      withdrawnAt: jsonSerialization['withdrawnAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['withdrawnAt'],
            ),
      withdrawnReason: jsonSerialization['withdrawnReason'] as String?,
      waitsOn: jsonSerialization['waitsOn'] == null
          ? null
          : _ito542ms.DecisionWaitsOn.fromJson(
              (jsonSerialization['waitsOn'] as String),
            ),
      waitsSince: jsonSerialization['waitsSince'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['waitsSince'],
            ),
      answered: jsonSerialization['answered'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_icqj2dl3.TitledOption>>(
              jsonSerialization['answered'],
            ),
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  /// The place of the chat that opened it (S355): its project's id, or,
  /// for a chat in no project, that chat's own id negated, which no
  /// project has. Its topic and code are that place's.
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

  /// A check's: the word its one answer says (S86), Done or Approve, as
  /// `--answer` gave it; null for a decision, and for a check opened
  /// before S86, which reads Done.
  _i0ul7enu.CheckAnswer? checkAnswer;

  /// Its latest version's number: `v<N>.md` in its folder, 1 as opened,
  /// one more each patch.
  int latestVersion;

  /// Not blocking: the option its agent goes on with meanwhile; null for
  /// a check, for a decision its agent waits for, and once settled.
  String? goesOnWith;

  /// Its folder, from the data directory:
  /// `decisions/<place>/<topic>/<code>`, its place as [projectId].
  String folder;

  /// The number of the latest of your notes and answers its agent had,
  /// typed in, as 3 for n3; 0 for none. Each goes in once, a restart's
  /// included.
  int watchedUpTo;

  /// A page's question's: the number of the latest of your notes and
  /// answers on it that may go to its agent, as 3 for n3, as its page's
  /// Send notes, a change of its page's notes or your answer left it:
  /// while its page's notes go together, each of your notes after it that
  /// its agent wasn't given waits (S81), and so does your answer given
  /// with them (S136). 0 for none.
  int sentUpTo;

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

  /// A page's question (decisions.md, A page in the app): the state of its
  /// topic's page it decides, as the page's address has it (`--at`),
  /// such as `#d-card`; null for none.
  String? pageAt;

  /// A page's question: the element it decides, as a selector (`--on`);
  /// null for none.
  String? pageOn;

  /// A page's question: the page's note its thread started with
  /// (`--from`), as `n3`, copied in as its first note, already given to
  /// its agent; null for none.
  String? fromNote;

  /// Its question: its latest version's `#` line.
  String? question;

  /// The day [question] names, where the server's own check names one, as a
  /// login's that runs out (S846); null for any other.
  _ij6t9r5y.SaidDay? day;

  /// The options its latest version recommends, `{rec}`, in its order:
  /// with several choices, more than one can be.
  List<_icqj2dl3.TitledOption>? recommended;

  /// Not blocking: the title of the option it goes on with, [goesOnWith].
  String? goesOnTitle;

  /// Settled or built: the options it was settled on, in the settle's
  /// order; none while it is open, for a check's Done, or for several
  /// choices answered with none.
  List<_icqj2dl3.TitledOption>? chosen;

  /// How many commits are linked to it, each once.
  int? commits;

  /// When its agent settled it, in UTC; null while it is open.
  DateTime? settledAt;

  /// When its agent last linked commits to it, in UTC; null while none
  /// are.
  DateTime? linkedAt;

  /// Withdrawn (S83): when its agent withdrew it, in UTC; null while it
  /// isn't.
  DateTime? withdrawnAt;

  /// Withdrawn: the reason its agent gave; null while it isn't, and for a
  /// page's question its page's drop withdrew, which gives none.
  String? withdrawnReason;

  /// Whom it waits on, by its thread: you as it opens, and again once its
  /// agent replies; its agent once you answer it or write a note; a
  /// patch leaves it as it was. Null once it's settled or withdrawn, and
  /// while your answer waits with its page's notes (S136): what waits is
  /// your Send.
  _ito542ms.DecisionWaitsOn? waitsOn;

  /// When it last came to wait on you (S82), in UTC, by its thread as
  /// [waitsOn] is: [openedAt] as it opens, or its agent's reply that put
  /// it back to you; a reply while it waits on you already leaves it.
  /// Null while it waits on its agent, once it's settled or withdrawn, and
  /// for one opened before [openedAt] was kept.
  DateTime? waitsSince;

  /// While it waits on its agent with your answer, or your answer waits
  /// with its page's notes (S136): the options you picked, in your
  /// order, as the latest version names them; none for a check's Done,
  /// or for several choices answered with none. Null while it waits on
  /// you, on its agent for a note alone, and once it's settled or
  /// withdrawn.
  List<_icqj2dl3.TitledOption>? answered;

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
    _i0ul7enu.CheckAnswer? checkAnswer,
    int? latestVersion,
    String? goesOnWith,
    String? folder,
    int? watchedUpTo,
    int? sentUpTo,
    bool? replyUnseen,
    DateTime? openedAt = const _isc.$UndefinedDateTime(),
    int? seenVersion,
    String? pageAt,
    String? pageOn,
    String? fromNote,
    String? question,
    _ij6t9r5y.SaidDay? day = const _UndefinedDecision$day(),
    List<_icqj2dl3.TitledOption>? recommended =
        const _isc.$UndefinedList<_icqj2dl3.TitledOption>(),
    String? goesOnTitle,
    List<_icqj2dl3.TitledOption>? chosen =
        const _isc.$UndefinedList<_icqj2dl3.TitledOption>(),
    int? commits,
    DateTime? settledAt = const _isc.$UndefinedDateTime(),
    DateTime? linkedAt = const _isc.$UndefinedDateTime(),
    DateTime? withdrawnAt = const _isc.$UndefinedDateTime(),
    String? withdrawnReason,
    _ito542ms.DecisionWaitsOn? waitsOn,
    DateTime? waitsSince = const _isc.$UndefinedDateTime(),
    List<_icqj2dl3.TitledOption>? answered =
        const _isc.$UndefinedList<_icqj2dl3.TitledOption>(),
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
      if (checkAnswer != null) 'checkAnswer': checkAnswer?.toJson(),
      'latestVersion': latestVersion,
      if (goesOnWith != null) 'goesOnWith': goesOnWith,
      'folder': folder,
      'watchedUpTo': watchedUpTo,
      'sentUpTo': sentUpTo,
      'replyUnseen': replyUnseen,
      if (openedAt != null) 'openedAt': openedAt?.toJson(),
      'seenVersion': seenVersion,
      if (pageAt != null) 'pageAt': pageAt,
      if (pageOn != null) 'pageOn': pageOn,
      if (fromNote != null) 'fromNote': fromNote,
      if (question != null) 'question': question,
      if (day != null) 'day': day?.toJson(),
      if (recommended != null)
        'recommended': recommended?.toJson(valueToJson: (v) => v.toJson()),
      if (goesOnTitle != null) 'goesOnTitle': goesOnTitle,
      if (chosen != null)
        'chosen': chosen?.toJson(valueToJson: (v) => v.toJson()),
      if (commits != null) 'commits': commits,
      if (settledAt != null) 'settledAt': settledAt?.toJson(),
      if (linkedAt != null) 'linkedAt': linkedAt?.toJson(),
      if (withdrawnAt != null) 'withdrawnAt': withdrawnAt?.toJson(),
      if (withdrawnReason != null) 'withdrawnReason': withdrawnReason,
      if (waitsOn != null) 'waitsOn': waitsOn?.toJson(),
      if (waitsSince != null) 'waitsSince': waitsSince?.toJson(),
      if (answered != null)
        'answered': answered?.toJson(valueToJson: (v) => v.toJson()),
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
      if (checkAnswer != null) 'checkAnswer': checkAnswer?.toJson(),
      'latestVersion': latestVersion,
      if (goesOnWith != null) 'goesOnWith': goesOnWith,
      'folder': folder,
      'watchedUpTo': watchedUpTo,
      'sentUpTo': sentUpTo,
      'replyUnseen': replyUnseen,
      if (openedAt != null) 'openedAt': openedAt?.toJson(),
      'seenVersion': seenVersion,
      if (pageAt != null) 'pageAt': pageAt,
      if (pageOn != null) 'pageOn': pageOn,
      if (fromNote != null) 'fromNote': fromNote,
      if (question != null) 'question': question,
      if (day != null) 'day': day?.toJsonForProtocol(),
      if (recommended != null)
        'recommended': recommended?.toJson(
          valueToJson: (v) => v.toJsonForProtocol(),
        ),
      if (goesOnTitle != null) 'goesOnTitle': goesOnTitle,
      if (chosen != null)
        'chosen': chosen?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (commits != null) 'commits': commits,
      if (settledAt != null) 'settledAt': settledAt?.toJson(),
      if (linkedAt != null) 'linkedAt': linkedAt?.toJson(),
      if (withdrawnAt != null) 'withdrawnAt': withdrawnAt?.toJson(),
      if (withdrawnReason != null) 'withdrawnReason': withdrawnReason,
      if (waitsOn != null) 'waitsOn': waitsOn?.toJson(),
      if (waitsSince != null) 'waitsSince': waitsSince?.toJson(),
      if (answered != null)
        'answered': answered?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedDecision$day extends _isc.UndefinedSentinel
    implements _ij6t9r5y.SaidDay {
  const _UndefinedDecision$day();
}

class _DecisionImpl extends Decision {
  _DecisionImpl({
    int? id,
    required int projectId,
    required String topic,
    required String code,
    required int chatId,
    required _i61yvdf6.DecisionState state,
    required _ie8t60ou.DecisionKind kind,
    _i0ul7enu.CheckAnswer? checkAnswer,
    required int latestVersion,
    String? goesOnWith,
    required String folder,
    int? watchedUpTo,
    int? sentUpTo,
    bool? replyUnseen,
    DateTime? openedAt,
    int? seenVersion,
    String? pageAt,
    String? pageOn,
    String? fromNote,
    String? question,
    _ij6t9r5y.SaidDay? day,
    List<_icqj2dl3.TitledOption>? recommended,
    String? goesOnTitle,
    List<_icqj2dl3.TitledOption>? chosen,
    int? commits,
    DateTime? settledAt,
    DateTime? linkedAt,
    DateTime? withdrawnAt,
    String? withdrawnReason,
    _ito542ms.DecisionWaitsOn? waitsOn,
    DateTime? waitsSince,
    List<_icqj2dl3.TitledOption>? answered,
  }) : super._(
         id: id,
         projectId: projectId,
         topic: topic,
         code: code,
         chatId: chatId,
         state: state,
         kind: kind,
         checkAnswer: checkAnswer,
         latestVersion: latestVersion,
         goesOnWith: goesOnWith,
         folder: folder,
         watchedUpTo: watchedUpTo,
         sentUpTo: sentUpTo,
         replyUnseen: replyUnseen,
         openedAt: openedAt,
         seenVersion: seenVersion,
         pageAt: pageAt,
         pageOn: pageOn,
         fromNote: fromNote,
         question: question,
         day: day,
         recommended: recommended,
         goesOnTitle: goesOnTitle,
         chosen: chosen,
         commits: commits,
         settledAt: settledAt,
         linkedAt: linkedAt,
         withdrawnAt: withdrawnAt,
         withdrawnReason: withdrawnReason,
         waitsOn: waitsOn,
         waitsSince: waitsSince,
         answered: answered,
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
    Object? checkAnswer = _Undefined,
    int? latestVersion,
    Object? goesOnWith = _Undefined,
    String? folder,
    int? watchedUpTo,
    int? sentUpTo,
    bool? replyUnseen,
    DateTime? openedAt = const _isc.$UndefinedDateTime(),
    int? seenVersion,
    Object? pageAt = _Undefined,
    Object? pageOn = _Undefined,
    Object? fromNote = _Undefined,
    Object? question = _Undefined,
    _ij6t9r5y.SaidDay? day = const _UndefinedDecision$day(),
    List<_icqj2dl3.TitledOption>? recommended =
        const _isc.$UndefinedList<_icqj2dl3.TitledOption>(),
    Object? goesOnTitle = _Undefined,
    List<_icqj2dl3.TitledOption>? chosen =
        const _isc.$UndefinedList<_icqj2dl3.TitledOption>(),
    Object? commits = _Undefined,
    DateTime? settledAt = const _isc.$UndefinedDateTime(),
    DateTime? linkedAt = const _isc.$UndefinedDateTime(),
    DateTime? withdrawnAt = const _isc.$UndefinedDateTime(),
    Object? withdrawnReason = _Undefined,
    Object? waitsOn = _Undefined,
    DateTime? waitsSince = const _isc.$UndefinedDateTime(),
    List<_icqj2dl3.TitledOption>? answered =
        const _isc.$UndefinedList<_icqj2dl3.TitledOption>(),
  }) {
    return Decision(
      id: id is int? ? id : this.id,
      projectId: projectId ?? this.projectId,
      topic: topic ?? this.topic,
      code: code ?? this.code,
      chatId: chatId ?? this.chatId,
      state: state ?? this.state,
      kind: kind ?? this.kind,
      checkAnswer: checkAnswer is _i0ul7enu.CheckAnswer?
          ? checkAnswer
          : this.checkAnswer,
      latestVersion: latestVersion ?? this.latestVersion,
      goesOnWith: goesOnWith is String? ? goesOnWith : this.goesOnWith,
      folder: folder ?? this.folder,
      watchedUpTo: watchedUpTo ?? this.watchedUpTo,
      sentUpTo: sentUpTo ?? this.sentUpTo,
      replyUnseen: replyUnseen ?? this.replyUnseen,
      openedAt: openedAt is _isc.UndefinedSentinel ? this.openedAt : openedAt,
      seenVersion: seenVersion ?? this.seenVersion,
      pageAt: pageAt is String? ? pageAt : this.pageAt,
      pageOn: pageOn is String? ? pageOn : this.pageOn,
      fromNote: fromNote is String? ? fromNote : this.fromNote,
      question: question is String? ? question : this.question,
      day: day is _isc.UndefinedSentinel ? this.day?.copyWith() : day,
      recommended: recommended is _isc.UndefinedSentinel
          ? this.recommended?.map((e0) => e0.copyWith()).toList()
          : recommended,
      goesOnTitle: goesOnTitle is String? ? goesOnTitle : this.goesOnTitle,
      chosen: chosen is _isc.UndefinedSentinel
          ? this.chosen?.map((e0) => e0.copyWith()).toList()
          : chosen,
      commits: commits is int? ? commits : this.commits,
      settledAt: settledAt is _isc.UndefinedSentinel
          ? this.settledAt
          : settledAt,
      linkedAt: linkedAt is _isc.UndefinedSentinel ? this.linkedAt : linkedAt,
      withdrawnAt: withdrawnAt is _isc.UndefinedSentinel
          ? this.withdrawnAt
          : withdrawnAt,
      withdrawnReason: withdrawnReason is String?
          ? withdrawnReason
          : this.withdrawnReason,
      waitsOn: waitsOn is _ito542ms.DecisionWaitsOn? ? waitsOn : this.waitsOn,
      waitsSince: waitsSince is _isc.UndefinedSentinel
          ? this.waitsSince
          : waitsSince,
      answered: answered is _isc.UndefinedSentinel
          ? this.answered?.map((e0) => e0.copyWith()).toList()
          : answered,
    );
  }
}
