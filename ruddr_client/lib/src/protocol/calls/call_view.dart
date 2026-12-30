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
import '../calls/call_named.dart' as _i7hwq2zf;
import '../calls/call_show.dart' as _ikcosy4h;
import '../calls/call_type.dart' as _i4n6rnb7;
import '../decisions/decision_kind.dart' as _ie8t60ou;
import '../decisions/said_day.dart' as _ij6t9r5y;

/// A call as an app shows it (S51; SPEC §24): its item, and how this app
/// shows it. Its words are read when it's sent, never stored.
abstract class CallView
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  CallView._({
    required this.id,
    required this.type,
    required this.chatId,
    this.decisionId,
    this.approvalId,
    this.also,
    this.threadId,
    required this.at,
    this.showAs,
    this.chatName,
    required this.avatarSeed,
    this.projectName,
    this.decisionKind,
    this.title,
    this.titleDay,
    this.titleChats,
  });

  factory CallView({
    required int id,
    required _i4n6rnb7.CallType type,
    required int chatId,
    int? decisionId,
    String? approvalId,
    List<_i7hwq2zf.CallNamed>? also,
    int? threadId,
    required DateTime at,
    _ikcosy4h.CallShow? showAs,
    String? chatName,
    required String avatarSeed,
    String? projectName,
    _ie8t60ou.DecisionKind? decisionKind,
    String? title,
    _ij6t9r5y.SaidDay? titleDay,
    Map<int, String?>? titleChats,
  }) = _CallViewImpl;

  factory CallView.fromJson(Map<String, dynamic> jsonSerialization) {
    return CallView(
      id: jsonSerialization['id'] as int,
      type: _i4n6rnb7.CallType.fromJson((jsonSerialization['type'] as String)),
      chatId: jsonSerialization['chatId'] as int,
      decisionId: jsonSerialization['decisionId'] as int?,
      approvalId: jsonSerialization['approvalId'] as String?,
      also: jsonSerialization['also'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_i7hwq2zf.CallNamed>>(
              jsonSerialization['also'],
            ),
      threadId: jsonSerialization['threadId'] as int?,
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      showAs: jsonSerialization['showAs'] == null
          ? null
          : _ikcosy4h.CallShow.fromJson(
              (jsonSerialization['showAs'] as String),
            ),
      chatName: jsonSerialization['chatName'] as String?,
      avatarSeed: jsonSerialization['avatarSeed'] as String,
      projectName: jsonSerialization['projectName'] as String?,
      decisionKind: jsonSerialization['decisionKind'] == null
          ? null
          : _ie8t60ou.DecisionKind.fromJson(
              (jsonSerialization['decisionKind'] as String),
            ),
      title: jsonSerialization['title'] as String?,
      titleDay: jsonSerialization['titleDay'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ij6t9r5y.SaidDay>(
              jsonSerialization['titleDay'],
            ),
      titleChats: jsonSerialization['titleChats'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<Map<int, String?>>(
              jsonSerialization['titleChats'],
            ),
    );
  }

  /// Its call's row, one per item.
  int id;

  _i4n6rnb7.CallType type;

  int chatId;

  int? decisionId;

  String? approvalId;

  /// The other questions of its page that it stands for (S874): its
  /// notification goes once neither it nor any of them waits for you. Null
  /// for one that stands for itself alone.
  List<_i7hwq2zf.CallNamed>? also;

  /// The side thread whose answer it is, by its row's id (S834): a turn's
  /// alone, which its words are and its Open opens; null for the chat's own.
  int? threadId;

  /// When the call was made.
  DateTime at;

  /// How this app shows it; null from calls.read.
  _ikcosy4h.CallShow? showAs;

  /// Its chat's name, as the rail names it, and its avatar's seed.
  String? chatName;

  String avatarSeed;

  /// Its chat's project's name.
  String? projectName;

  /// A decision's kind, a check's words differing from a decision's.
  _ie8t60ou.DecisionKind? decisionKind;

  /// Its item's title: the decision's question, the Allow?'s summary, why
  /// its agent stopped (S834), or the reply's or the turn's first line.
  String? title;

  /// The day its title names (Decision.day; S846); null for none.
  _ij6t9r5y.SaidDay? titleDay;

  /// The names of the chats its title numbers, as `chat 26` (S376), as the
  /// list names them, read as it's sent: each number in [title] that's a
  /// listed chat's, by that number, its row's name, a member by its name
  /// in its team, null for one with none yet, which the app names as its
  /// rail does (chatNameOf); so a call's push, whose phone has no list of
  /// chats behind the app, names them as the list would. Which numbers
  /// name a chat is its reader's to say. Null for none.
  Map<int, String?>? titleChats;

  /// Returns a shallow copy of this [CallView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  CallView copyWith({
    int? id,
    _i4n6rnb7.CallType? type,
    int? chatId,
    int? decisionId,
    String? approvalId,
    List<_i7hwq2zf.CallNamed>? also =
        const _isc.$UndefinedList<_i7hwq2zf.CallNamed>(),
    int? threadId,
    DateTime? at,
    _ikcosy4h.CallShow? showAs,
    String? chatName,
    String? avatarSeed,
    String? projectName,
    _ie8t60ou.DecisionKind? decisionKind,
    String? title,
    _ij6t9r5y.SaidDay? titleDay = const _UndefinedCallView$titleDay(),
    Map<int, String?>? titleChats = const _isc.$UndefinedMap<int, String?>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'CallView',
      'id': id,
      'type': type.toJson(),
      'chatId': chatId,
      if (decisionId != null) 'decisionId': decisionId,
      if (approvalId != null) 'approvalId': approvalId,
      if (also != null) 'also': also?.toJson(valueToJson: (v) => v.toJson()),
      if (threadId != null) 'threadId': threadId,
      'at': at.toJson(),
      if (showAs != null) 'showAs': showAs?.toJson(),
      if (chatName != null) 'chatName': chatName,
      'avatarSeed': avatarSeed,
      if (projectName != null) 'projectName': projectName,
      if (decisionKind != null) 'decisionKind': decisionKind?.toJson(),
      if (title != null) 'title': title,
      if (titleDay != null) 'titleDay': titleDay?.toJson(),
      if (titleChats != null) 'titleChats': titleChats?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'CallView',
      'id': id,
      'type': type.toJson(),
      'chatId': chatId,
      if (decisionId != null) 'decisionId': decisionId,
      if (approvalId != null) 'approvalId': approvalId,
      if (also != null)
        'also': also?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (threadId != null) 'threadId': threadId,
      'at': at.toJson(),
      if (showAs != null) 'showAs': showAs?.toJson(),
      if (chatName != null) 'chatName': chatName,
      'avatarSeed': avatarSeed,
      if (projectName != null) 'projectName': projectName,
      if (decisionKind != null) 'decisionKind': decisionKind?.toJson(),
      if (title != null) 'title': title,
      if (titleDay != null) 'titleDay': titleDay?.toJsonForProtocol(),
      if (titleChats != null) 'titleChats': titleChats?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedCallView$titleDay extends _isc.UndefinedSentinel
    implements _ij6t9r5y.SaidDay {
  const _UndefinedCallView$titleDay();
}

class _CallViewImpl extends CallView {
  _CallViewImpl({
    required int id,
    required _i4n6rnb7.CallType type,
    required int chatId,
    int? decisionId,
    String? approvalId,
    List<_i7hwq2zf.CallNamed>? also,
    int? threadId,
    required DateTime at,
    _ikcosy4h.CallShow? showAs,
    String? chatName,
    required String avatarSeed,
    String? projectName,
    _ie8t60ou.DecisionKind? decisionKind,
    String? title,
    _ij6t9r5y.SaidDay? titleDay,
    Map<int, String?>? titleChats,
  }) : super._(
         id: id,
         type: type,
         chatId: chatId,
         decisionId: decisionId,
         approvalId: approvalId,
         also: also,
         threadId: threadId,
         at: at,
         showAs: showAs,
         chatName: chatName,
         avatarSeed: avatarSeed,
         projectName: projectName,
         decisionKind: decisionKind,
         title: title,
         titleDay: titleDay,
         titleChats: titleChats,
       );

  /// Returns a shallow copy of this [CallView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  CallView copyWith({
    int? id,
    _i4n6rnb7.CallType? type,
    int? chatId,
    Object? decisionId = _Undefined,
    Object? approvalId = _Undefined,
    List<_i7hwq2zf.CallNamed>? also =
        const _isc.$UndefinedList<_i7hwq2zf.CallNamed>(),
    Object? threadId = _Undefined,
    DateTime? at,
    Object? showAs = _Undefined,
    Object? chatName = _Undefined,
    String? avatarSeed,
    Object? projectName = _Undefined,
    Object? decisionKind = _Undefined,
    Object? title = _Undefined,
    _ij6t9r5y.SaidDay? titleDay = const _UndefinedCallView$titleDay(),
    Map<int, String?>? titleChats = const _isc.$UndefinedMap<int, String?>(),
  }) {
    return CallView(
      id: id ?? this.id,
      type: type ?? this.type,
      chatId: chatId ?? this.chatId,
      decisionId: decisionId is int? ? decisionId : this.decisionId,
      approvalId: approvalId is String? ? approvalId : this.approvalId,
      also: also is _isc.UndefinedSentinel
          ? this.also?.map((e0) => e0.copyWith()).toList()
          : also,
      threadId: threadId is int? ? threadId : this.threadId,
      at: at ?? this.at,
      showAs: showAs is _ikcosy4h.CallShow? ? showAs : this.showAs,
      chatName: chatName is String? ? chatName : this.chatName,
      avatarSeed: avatarSeed ?? this.avatarSeed,
      projectName: projectName is String? ? projectName : this.projectName,
      decisionKind: decisionKind is _ie8t60ou.DecisionKind?
          ? decisionKind
          : this.decisionKind,
      title: title is String? ? title : this.title,
      titleDay: titleDay is _isc.UndefinedSentinel
          ? this.titleDay?.copyWith()
          : titleDay,
      titleChats: titleChats is _isc.UndefinedSentinel
          ? this.titleChats?.map(
              (
                key0,
                value0,
              ) => MapEntry(
                key0,
                value0,
              ),
            )
          : titleChats,
    );
  }
}
