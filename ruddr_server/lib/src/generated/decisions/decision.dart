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
import 'dart:async' as _ida;
import 'package:ruddr_server/src/generated/protocol.dart' as _i9eg9cwp;
import 'package:serverpod/serverpod.dart' as _is;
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
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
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
    this.openedIn,
    int? seenVersion,
    this.pageAt,
    this.pageOn,
    this.fromNote,
    this.byServer,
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
    String? openedIn,
    int? seenVersion,
    String? pageAt,
    String? pageOn,
    String? fromNote,
    bool? byServer,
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
          : _is.BoolJsonExtension.fromJson(jsonSerialization['replyUnseen']),
      openedAt: jsonSerialization['openedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['openedAt']),
      openedIn: jsonSerialization['openedIn'] as String?,
      seenVersion: jsonSerialization['seenVersion'] as int?,
      pageAt: jsonSerialization['pageAt'] as String?,
      pageOn: jsonSerialization['pageOn'] as String?,
      fromNote: jsonSerialization['fromNote'] as String?,
      byServer: jsonSerialization['byServer'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['byServer']),
      question: jsonSerialization['question'] as String?,
      day: jsonSerialization['day'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_ij6t9r5y.SaidDay>(
              jsonSerialization['day'],
            ),
      recommended: jsonSerialization['recommended'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_icqj2dl3.TitledOption>>(
              jsonSerialization['recommended'],
            ),
      goesOnTitle: jsonSerialization['goesOnTitle'] as String?,
      chosen: jsonSerialization['chosen'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_icqj2dl3.TitledOption>>(
              jsonSerialization['chosen'],
            ),
      commits: jsonSerialization['commits'] as int?,
      settledAt: jsonSerialization['settledAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['settledAt']),
      linkedAt: jsonSerialization['linkedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['linkedAt']),
      withdrawnAt: jsonSerialization['withdrawnAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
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
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['waitsSince']),
      answered: jsonSerialization['answered'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_icqj2dl3.TitledOption>>(
              jsonSerialization['answered'],
            ),
    );
  }

  static final t = DecisionTable();

  static const db = DecisionRepository._();

  @override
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

  /// Where its chat's transcript was read to as its agent opened it (S674;
  /// TranscriptPlace), as `<offset>:<path>`: a turn's end past it is one it
  /// waits on you since. Null for one opened before S674, which goes by
  /// [openedAt].
  String? openedIn;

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

  /// Whether the server opened it itself (S146; AutoResume's login
  /// check): your answer settles it, and none of its lines reaches its
  /// chat's agent, which never asked. Null for one an agent opened.
  bool? byServer;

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

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [Decision]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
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
    DateTime? openedAt = const _is.$UndefinedDateTime(),
    String? openedIn,
    int? seenVersion,
    String? pageAt,
    String? pageOn,
    String? fromNote,
    bool? byServer,
    String? question,
    _ij6t9r5y.SaidDay? day = const _UndefinedDecision$day(),
    List<_icqj2dl3.TitledOption>? recommended =
        const _is.$UndefinedList<_icqj2dl3.TitledOption>(),
    String? goesOnTitle,
    List<_icqj2dl3.TitledOption>? chosen =
        const _is.$UndefinedList<_icqj2dl3.TitledOption>(),
    int? commits,
    DateTime? settledAt = const _is.$UndefinedDateTime(),
    DateTime? linkedAt = const _is.$UndefinedDateTime(),
    DateTime? withdrawnAt = const _is.$UndefinedDateTime(),
    String? withdrawnReason,
    _ito542ms.DecisionWaitsOn? waitsOn,
    DateTime? waitsSince = const _is.$UndefinedDateTime(),
    List<_icqj2dl3.TitledOption>? answered =
        const _is.$UndefinedList<_icqj2dl3.TitledOption>(),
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
      if (openedIn != null) 'openedIn': openedIn,
      'seenVersion': seenVersion,
      if (pageAt != null) 'pageAt': pageAt,
      if (pageOn != null) 'pageOn': pageOn,
      if (fromNote != null) 'fromNote': fromNote,
      if (byServer != null) 'byServer': byServer,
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

  static DecisionInclude include() {
    return DecisionInclude._();
  }

  static DecisionIncludeList includeList({
    _is.WhereExpressionBuilder<DecisionTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<DecisionTable>? orderBy,
    _is.OrderByListBuilder<DecisionTable>? orderByList,
    DecisionInclude? include,
  }) {
    return DecisionIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(Decision.t),
      orderByList: orderByList?.call(Decision.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedDecision$day extends _is.UndefinedSentinel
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
    String? openedIn,
    int? seenVersion,
    String? pageAt,
    String? pageOn,
    String? fromNote,
    bool? byServer,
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
         openedIn: openedIn,
         seenVersion: seenVersion,
         pageAt: pageAt,
         pageOn: pageOn,
         fromNote: fromNote,
         byServer: byServer,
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
  @_is.useResult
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
    DateTime? openedAt = const _is.$UndefinedDateTime(),
    Object? openedIn = _Undefined,
    int? seenVersion,
    Object? pageAt = _Undefined,
    Object? pageOn = _Undefined,
    Object? fromNote = _Undefined,
    Object? byServer = _Undefined,
    Object? question = _Undefined,
    _ij6t9r5y.SaidDay? day = const _UndefinedDecision$day(),
    List<_icqj2dl3.TitledOption>? recommended =
        const _is.$UndefinedList<_icqj2dl3.TitledOption>(),
    Object? goesOnTitle = _Undefined,
    List<_icqj2dl3.TitledOption>? chosen =
        const _is.$UndefinedList<_icqj2dl3.TitledOption>(),
    Object? commits = _Undefined,
    DateTime? settledAt = const _is.$UndefinedDateTime(),
    DateTime? linkedAt = const _is.$UndefinedDateTime(),
    DateTime? withdrawnAt = const _is.$UndefinedDateTime(),
    Object? withdrawnReason = _Undefined,
    Object? waitsOn = _Undefined,
    DateTime? waitsSince = const _is.$UndefinedDateTime(),
    List<_icqj2dl3.TitledOption>? answered =
        const _is.$UndefinedList<_icqj2dl3.TitledOption>(),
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
      openedAt: openedAt is _is.UndefinedSentinel ? this.openedAt : openedAt,
      openedIn: openedIn is String? ? openedIn : this.openedIn,
      seenVersion: seenVersion ?? this.seenVersion,
      pageAt: pageAt is String? ? pageAt : this.pageAt,
      pageOn: pageOn is String? ? pageOn : this.pageOn,
      fromNote: fromNote is String? ? fromNote : this.fromNote,
      byServer: byServer is bool? ? byServer : this.byServer,
      question: question is String? ? question : this.question,
      day: day is _is.UndefinedSentinel ? this.day?.copyWith() : day,
      recommended: recommended is _is.UndefinedSentinel
          ? this.recommended?.map((e0) => e0.copyWith()).toList()
          : recommended,
      goesOnTitle: goesOnTitle is String? ? goesOnTitle : this.goesOnTitle,
      chosen: chosen is _is.UndefinedSentinel
          ? this.chosen?.map((e0) => e0.copyWith()).toList()
          : chosen,
      commits: commits is int? ? commits : this.commits,
      settledAt: settledAt is _is.UndefinedSentinel
          ? this.settledAt
          : settledAt,
      linkedAt: linkedAt is _is.UndefinedSentinel ? this.linkedAt : linkedAt,
      withdrawnAt: withdrawnAt is _is.UndefinedSentinel
          ? this.withdrawnAt
          : withdrawnAt,
      withdrawnReason: withdrawnReason is String?
          ? withdrawnReason
          : this.withdrawnReason,
      waitsOn: waitsOn is _ito542ms.DecisionWaitsOn? ? waitsOn : this.waitsOn,
      waitsSince: waitsSince is _is.UndefinedSentinel
          ? this.waitsSince
          : waitsSince,
      answered: answered is _is.UndefinedSentinel
          ? this.answered?.map((e0) => e0.copyWith()).toList()
          : answered,
    );
  }
}

class DecisionUpdateTable extends _is.UpdateTable<DecisionTable> {
  DecisionUpdateTable(super.table);

  _is.ColumnValue<int, int> projectId(int value) => _is.ColumnValue(
    table.projectId,
    value,
  );

  _is.ColumnValue<String, String> topic(String value) => _is.ColumnValue(
    table.topic,
    value,
  );

  _is.ColumnValue<String, String> code(String value) => _is.ColumnValue(
    table.code,
    value,
  );

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<_i61yvdf6.DecisionState, _i61yvdf6.DecisionState> state(
    _i61yvdf6.DecisionState value,
  ) => _is.ColumnValue(
    table.state,
    value,
  );

  _is.ColumnValue<_ie8t60ou.DecisionKind, _ie8t60ou.DecisionKind> kind(
    _ie8t60ou.DecisionKind value,
  ) => _is.ColumnValue(
    table.kind,
    value,
  );

  _is.ColumnValue<_i0ul7enu.CheckAnswer, _i0ul7enu.CheckAnswer> checkAnswer(
    _i0ul7enu.CheckAnswer? value,
  ) => _is.ColumnValue(
    table.checkAnswer,
    value,
  );

  _is.ColumnValue<int, int> latestVersion(int value) => _is.ColumnValue(
    table.latestVersion,
    value,
  );

  _is.ColumnValue<String, String> goesOnWith(String? value) => _is.ColumnValue(
    table.goesOnWith,
    value,
  );

  _is.ColumnValue<String, String> folder(String value) => _is.ColumnValue(
    table.folder,
    value,
  );

  _is.ColumnValue<int, int> watchedUpTo(int value) => _is.ColumnValue(
    table.watchedUpTo,
    value,
  );

  _is.ColumnValue<int, int> sentUpTo(int value) => _is.ColumnValue(
    table.sentUpTo,
    value,
  );

  _is.ColumnValue<bool, bool> replyUnseen(bool value) => _is.ColumnValue(
    table.replyUnseen,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> openedAt(DateTime? value) =>
      _is.ColumnValue(
        table.openedAt,
        value,
      );

  _is.ColumnValue<String, String> openedIn(String? value) => _is.ColumnValue(
    table.openedIn,
    value,
  );

  _is.ColumnValue<int, int> seenVersion(int value) => _is.ColumnValue(
    table.seenVersion,
    value,
  );

  _is.ColumnValue<String, String> pageAt(String? value) => _is.ColumnValue(
    table.pageAt,
    value,
  );

  _is.ColumnValue<String, String> pageOn(String? value) => _is.ColumnValue(
    table.pageOn,
    value,
  );

  _is.ColumnValue<String, String> fromNote(String? value) => _is.ColumnValue(
    table.fromNote,
    value,
  );

  _is.ColumnValue<bool, bool> byServer(bool? value) => _is.ColumnValue(
    table.byServer,
    value,
  );
}

class DecisionTable extends _is.Table<int?> {
  DecisionTable({super.tableRelation}) : super(tableName: 'decision') {
    updateTable = DecisionUpdateTable(this);
    projectId = _is.ColumnInt(
      'projectId',
      this,
    );
    topic = _is.ColumnString(
      'topic',
      this,
    );
    code = _is.ColumnString(
      'code',
      this,
    );
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    state = _is.ColumnEnum(
      'state',
      this,
      _is.EnumSerialization.byName,
    );
    kind = _is.ColumnEnum(
      'kind',
      this,
      _is.EnumSerialization.byName,
    );
    checkAnswer = _is.ColumnEnum(
      'checkAnswer',
      this,
      _is.EnumSerialization.byName,
    );
    latestVersion = _is.ColumnInt(
      'latestVersion',
      this,
    );
    goesOnWith = _is.ColumnString(
      'goesOnWith',
      this,
    );
    folder = _is.ColumnString(
      'folder',
      this,
    );
    watchedUpTo = _is.ColumnInt(
      'watchedUpTo',
      this,
      hasDefault: true,
    );
    sentUpTo = _is.ColumnInt(
      'sentUpTo',
      this,
      hasDefault: true,
    );
    replyUnseen = _is.ColumnBool(
      'replyUnseen',
      this,
      hasDefault: true,
    );
    openedAt = _is.ColumnDateTime(
      'openedAt',
      this,
    );
    openedIn = _is.ColumnString(
      'openedIn',
      this,
    );
    seenVersion = _is.ColumnInt(
      'seenVersion',
      this,
      hasDefault: true,
    );
    pageAt = _is.ColumnString(
      'pageAt',
      this,
    );
    pageOn = _is.ColumnString(
      'pageOn',
      this,
    );
    fromNote = _is.ColumnString(
      'fromNote',
      this,
    );
    byServer = _is.ColumnBool(
      'byServer',
      this,
    );
  }

  late final DecisionUpdateTable updateTable;

  /// The place of the chat that opened it (S355): its project's id, or,
  /// for a chat in no project, that chat's own id negated, which no
  /// project has. Its topic and code are that place's.
  late final _is.ColumnInt projectId;

  /// Its topic: lowercase letters, digits and -, as `shell`.
  late final _is.ColumnString topic;

  /// Its code in the topic, never given twice there: `p1`, `p2`… for a
  /// decision, `c1`, `c2`… for a check. Its id is `<topic>/<code>`.
  late final _is.ColumnString code;

  /// The chat whose agent opened it, and answers in it.
  late final _is.ColumnInt chatId;

  late final _is.ColumnEnum<_i61yvdf6.DecisionState> state;

  late final _is.ColumnEnum<_ie8t60ou.DecisionKind> kind;

  /// A check's: the word its one answer says (S86), Done or Approve, as
  /// `--answer` gave it; null for a decision, and for a check opened
  /// before S86, which reads Done.
  late final _is.ColumnEnum<_i0ul7enu.CheckAnswer> checkAnswer;

  /// Its latest version's number: `v<N>.md` in its folder, 1 as opened,
  /// one more each patch.
  late final _is.ColumnInt latestVersion;

  /// Not blocking: the option its agent goes on with meanwhile; null for
  /// a check, for a decision its agent waits for, and once settled.
  late final _is.ColumnString goesOnWith;

  /// Its folder, from the data directory:
  /// `decisions/<place>/<topic>/<code>`, its place as [projectId].
  late final _is.ColumnString folder;

  /// The number of the latest of your notes and answers its agent had,
  /// typed in, as 3 for n3; 0 for none. Each goes in once, a restart's
  /// included.
  late final _is.ColumnInt watchedUpTo;

  /// A page's question's: the number of the latest of your notes and
  /// answers on it that may go to its agent, as 3 for n3, as its page's
  /// Send notes, a change of its page's notes or your answer left it:
  /// while its page's notes go together, each of your notes after it that
  /// its agent wasn't given waits (S81), and so does your answer given
  /// with them (S136). 0 for none.
  late final _is.ColumnInt sentUpTo;

  /// Whether its agent replied in its thread since the app last showed it
  /// to you (decisions.seen): a reply marks the row, and on a waiting
  /// decision it calls, too.
  late final _is.ColumnBool replyUnseen;

  /// When its agent opened it, in UTC: its card's time in its chat. Null
  /// for one opened before the server kept it, which gets no card.
  late final _is.ColumnDateTime openedAt;

  /// Where its chat's transcript was read to as its agent opened it (S674;
  /// TranscriptPlace), as `<offset>:<path>`: a turn's end past it is one it
  /// waits on you since. Null for one opened before S674, which goes by
  /// [openedAt].
  late final _is.ColumnString openedIn;

  /// The newest of its versions the app has shown you (decisions.seen with
  /// a version), on every device: 0 for none. It never moves back; what a
  /// patch after it changed is marked as new (decisions.md, A37).
  late final _is.ColumnInt seenVersion;

  /// A page's question (decisions.md, A page in the app): the state of its
  /// topic's page it decides, as the page's address has it (`--at`),
  /// such as `#d-card`; null for none.
  late final _is.ColumnString pageAt;

  /// A page's question: the element it decides, as a selector (`--on`);
  /// null for none.
  late final _is.ColumnString pageOn;

  /// A page's question: the page's note its thread started with
  /// (`--from`), as `n3`, copied in as its first note, already given to
  /// its agent; null for none.
  late final _is.ColumnString fromNote;

  /// Whether the server opened it itself (S146; AutoResume's login
  /// check): your answer settles it, and none of its lines reaches its
  /// chat's agent, which never asked. Null for one an agent opened.
  late final _is.ColumnBool byServer;

  @override
  List<_is.Column> get columns => [
    id,
    projectId,
    topic,
    code,
    chatId,
    state,
    kind,
    checkAnswer,
    latestVersion,
    goesOnWith,
    folder,
    watchedUpTo,
    sentUpTo,
    replyUnseen,
    openedAt,
    openedIn,
    seenVersion,
    pageAt,
    pageOn,
    fromNote,
    byServer,
  ];
}

class DecisionInclude extends _is.IncludeObject {
  DecisionInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => Decision.t;
}

class DecisionIncludeList extends _is.IncludeList {
  DecisionIncludeList._({
    _is.WhereExpressionBuilder<DecisionTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(Decision.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => Decision.t;
}

class DecisionRepository {
  const DecisionRepository._();

  /// Returns a list of [Decision]s matching the given query parameters.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order of the items use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// The maximum number of items can be set by [limit]. If no limit is set,
  /// all items matching the query will be returned.
  ///
  /// [offset] defines how many items to skip, after which [limit] (or all)
  /// items are read from the database.
  ///
  /// ```dart
  /// var persons = await Persons.db.find(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.firstName,
  ///   limit: 100,
  /// );
  /// ```
  Future<List<Decision>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<DecisionTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<DecisionTable>? orderBy,
    _is.OrderByListBuilder<DecisionTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<Decision>(
      where: where?.call(Decision.t),
      orderBy: orderBy?.call(Decision.t),
      orderByList: orderByList?.call(Decision.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [Decision]s matching the given query parameters every time the
  /// source tables are modified.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order of the items use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// The maximum number of items can be set by [limit]. If no limit is set,
  /// all items matching the query will be returned.
  ///
  /// [offset] defines how many items to skip, after which [limit] (or all)
  /// items are read from the database.
  ///
  /// Use [throttle] to specify the minimum interval between queries. It can
  /// also be set to `null`, in which case the stream will only be throttled
  /// when its subscription is paused.
  ///
  /// Source tables are collected from the queried table, [where], [orderBy],
  /// [orderByList], and the [include] graph. [alsoTriggerOnTables] is added
  /// to that set. Pass [Table] instances such as `Decision.t`.
  ///
  /// Raw [Expression] SQL is not inspected. Tables referenced only in raw
  /// SQL must be passed via [alsoTriggerOnTables].
  ///
  /// The stream always reads committed state and never joins an ambient
  /// [Transaction]. Emissions for a write fire after that write commits.
  ///
  /// Currently only supported on SQLite. Calling this method on PostgreSQL
  /// throws an [UnsupportedError].
  ///
  /// ```dart
  /// var subscription = Persons.db.watch(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.firstName,
  ///   limit: 100,
  /// ).listen((persons) {
  ///   // Handle the latest matching rows.
  /// });
  /// ```
  _ida.Stream<List<Decision>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<DecisionTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<DecisionTable>? orderBy,
    _is.OrderByListBuilder<DecisionTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<Decision>(
      where: where?.call(Decision.t),
      orderBy: orderBy?.call(Decision.t),
      orderByList: orderByList?.call(Decision.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [Decision] matching the given query parameters.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// [offset] defines how many items to skip, after which the next one will be picked.
  ///
  /// ```dart
  /// var youngestPerson = await Persons.db.findFirstRow(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.age,
  /// );
  /// ```
  Future<Decision?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<DecisionTable>? where,
    int? offset,
    _is.OrderByBuilder<DecisionTable>? orderBy,
    _is.OrderByListBuilder<DecisionTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<Decision>(
      where: where?.call(Decision.t),
      orderBy: orderBy?.call(Decision.t),
      orderByList: orderByList?.call(Decision.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [Decision] by its [id] or null if no such row exists.
  Future<Decision?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<Decision>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [Decision]s in the list and returns the inserted rows.
  ///
  /// The returned [Decision]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// insert, none of the rows will be inserted.
  ///
  /// If [ignoreConflicts] is set to `true`, rows that conflict with existing
  /// rows are silently skipped, and only the successfully inserted rows are
  /// returned.
  ///
  /// If [noReturn] is set to `true`, the inserted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Decision>> insert(
    _is.DatabaseSession session,
    List<Decision> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<Decision>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [Decision] and returns the inserted row.
  ///
  /// The returned [Decision] will have its `id` field set.
  Future<Decision> insertRow(
    _is.DatabaseSession session,
    Decision row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<Decision>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [Decision]s in the list and returns the resulting rows.
  ///
  /// If a row conflicts on the given [conflictColumns], the existing row is
  /// updated with the new values. Otherwise, a new row is inserted.
  ///
  /// If [updateColumns] is provided, only those columns will be updated on
  /// conflict. If null, all non-conflict, non-id columns are updated.
  ///
  /// If [updateWhere] is provided, the update only applies to rows matching the
  /// given expression. Conflicting rows that don't match are skipped and not
  /// returned, so the resulting list may be shorter than [rows].
  ///
  /// The returned [Decision]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Decision>> upsert(
    _is.DatabaseSession session,
    List<Decision> rows, {
    required _is.ColumnSelections<DecisionTable> conflictColumns,
    _is.ColumnSelections<DecisionTable>? updateColumns,
    _is.WhereExpressionBuilder<DecisionTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<Decision>(
      rows,
      conflictColumns: conflictColumns(Decision.t),
      updateColumns: updateColumns?.call(Decision.t),
      updateWhere: updateWhere?.call(Decision.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [Decision] and returns the resulting row.
  ///
  /// If the row conflicts on the given [conflictColumns], the existing row is
  /// updated. Otherwise, a new row is inserted.
  ///
  /// If [updateColumns] is provided, only those columns will be updated on
  /// conflict. If null, all non-conflict, non-id columns are updated.
  ///
  /// If [updateWhere] is provided, the update only applies when the existing
  /// row matches the expression. Returns `null` if no row was affected — for
  /// example when [updateWhere] does not match the conflicting row.
  ///
  /// The returned [Decision] will have its `id` field set.
  Future<Decision?> upsertRow(
    _is.DatabaseSession session,
    Decision row, {
    required _is.ColumnSelections<DecisionTable> conflictColumns,
    _is.ColumnSelections<DecisionTable>? updateColumns,
    _is.WhereExpressionBuilder<DecisionTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<Decision>(
      row,
      conflictColumns: conflictColumns(Decision.t),
      updateColumns: updateColumns?.call(Decision.t),
      updateWhere: updateWhere?.call(Decision.t),
      transaction: transaction,
    );
  }

  /// Updates all [Decision]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Decision>> update(
    _is.DatabaseSession session,
    List<Decision> rows, {
    _is.ColumnSelections<DecisionTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<Decision>(
      rows,
      columns: columns?.call(Decision.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [Decision]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<Decision> updateRow(
    _is.DatabaseSession session,
    Decision row, {
    _is.ColumnSelections<DecisionTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<Decision>(
      row,
      columns: columns?.call(Decision.t),
      transaction: transaction,
    );
  }

  /// Updates a single [Decision] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<Decision?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<DecisionUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<Decision>(
      id,
      columnValues: columnValues(Decision.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [Decision]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Decision>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<DecisionUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<DecisionTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<DecisionTable>? orderBy,
    _is.OrderByListBuilder<DecisionTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<Decision>(
      columnValues: columnValues(Decision.t.updateTable),
      where: where(Decision.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(Decision.t),
      orderByList: orderByList?.call(Decision.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [Decision]s in the list and returns the deleted rows.
  ///
  /// To specify the order of the returned rows use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// This is an atomic operation, meaning that if one of the rows fail to
  /// be deleted, none of the rows will be deleted.
  ///
  /// If [noReturn] is set to `true`, the deleted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Decision>> delete(
    _is.DatabaseSession session,
    List<Decision> rows, {
    _is.OrderByBuilder<DecisionTable>? orderBy,
    _is.OrderByListBuilder<DecisionTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<Decision>(
      rows,
      orderBy: orderBy?.call(Decision.t),
      orderByList: orderByList?.call(Decision.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [Decision].
  Future<Decision> deleteRow(
    _is.DatabaseSession session,
    Decision row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<Decision>(
      row,
      transaction: transaction,
    );
  }

  /// Deletes all rows matching the [where] expression.
  ///
  /// To specify the order of the returned rows use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// If [noReturn] is set to `true`, the deleted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Decision>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<DecisionTable> where,
    _is.OrderByBuilder<DecisionTable>? orderBy,
    _is.OrderByListBuilder<DecisionTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<Decision>(
      where: where(Decision.t),
      orderBy: orderBy?.call(Decision.t),
      orderByList: orderByList?.call(Decision.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<DecisionTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<Decision>(
      where: where?.call(Decision.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [Decision] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<DecisionTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<Decision>(
      where: where(Decision.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
