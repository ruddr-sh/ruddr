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
import '../github/issue_agent.dart' as _is4ikbpf;
import '../github/issue_group.dart' as _i1e0dqxw;
import '../github/issue_word.dart' as _iizagf33;

/// An open issue as a project's Issues view lists it (github.md, *Issues*,
/// *The list*; design page 106, The list): what its row draws, read from
/// the server's copy of the repository's issues.
abstract class IssueRow
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  IssueRow._({
    required this.number,
    required this.title,
    required this.author,
    required this.avatarUrl,
    required this.byYou,
    required this.yours,
    required this.group,
    required this.labels,
    required this.openedAt,
    this.lastWord,
    required this.at,
    this.othersAt,
    this.chatId,
    required this.pulls,
    this.agents,
  });

  factory IssueRow({
    required int number,
    required String title,
    required String author,
    required String avatarUrl,
    required bool byYou,
    required bool yours,
    required _i1e0dqxw.IssueGroup group,
    required List<String> labels,
    required DateTime openedAt,
    _iizagf33.IssueWord? lastWord,
    required DateTime at,
    DateTime? othersAt,
    int? chatId,
    required List<int> pulls,
    List<_is4ikbpf.IssueAgent>? agents,
  }) = _IssueRowImpl;

  factory IssueRow.fromJson(Map<String, dynamic> jsonSerialization) {
    return IssueRow(
      number: jsonSerialization['number'] as int,
      title: jsonSerialization['title'] as String,
      author: jsonSerialization['author'] as String,
      avatarUrl: jsonSerialization['avatarUrl'] as String,
      byYou: _isc.BoolJsonExtension.fromJson(jsonSerialization['byYou']),
      yours: _isc.BoolJsonExtension.fromJson(jsonSerialization['yours']),
      group: _i1e0dqxw.IssueGroup.fromJson(
        (jsonSerialization['group'] as String),
      ),
      labels: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['labels'],
      ),
      openedAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['openedAt'],
      ),
      lastWord: jsonSerialization['lastWord'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_iizagf33.IssueWord>(
              jsonSerialization['lastWord'],
            ),
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      othersAt: jsonSerialization['othersAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['othersAt']),
      chatId: jsonSerialization['chatId'] as int?,
      pulls: _iiuo4gst.Protocol().deserialize<List<int>>(
        jsonSerialization['pulls'],
      ),
      agents: jsonSerialization['agents'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_is4ikbpf.IssueAgent>>(
              jsonSerialization['agents'],
            ),
    );
  }

  int number;

  /// GitHub's title, its Markdown code spans kept, which the row draws.
  String title;

  /// Its author's login, and the address of their avatar on GitHub.
  String author;

  String avatarUrl;

  /// Whether you opened it, which its row says as "you".
  bool byYou;

  /// Whether it's in Yours: opened by you, or assigned to you. Never for
  /// one you only answered, or that mentions you (github-issues/p1 A).
  bool yours;

  /// Collaborators or Community, by its author against the PRs' own
  /// Collaborators list, which the people button opens.
  _i1e0dqxw.IssueGroup group;

  /// Its labels' names, in GitHub's order, which Find reads.
  List<String> labels;

  DateTime openedAt;

  /// Its last comment's author, face and time; null while nobody
  /// answered, which its row says as No reply yet.
  _iizagf33.IssueWord? lastWord;

  /// The latest word by somebody other than you, else its opening:
  /// `othersAt ?? openedAt`. The list's order, the latest first, and its
  /// row's time; never the last comment's when that's yours, so your own
  /// words never bring an issue up (server-implementer, 2026-12-23).
  /// `lastWord` keeps its own `at`, which can be yours and later.
  DateTime at;

  /// The latest that somebody other than you wrote in it: its opening, by
  /// them, or their last comment; null while every word is yours. A
  /// label or an edit never moves it. What's new is told by this alone
  /// ([IssueLooks]).
  DateTime? othersAt;

  /// The chat it was started in, its link kept here (Start); null for
  /// none. It ends with the chat. An archived one is still named here, for an
  /// app built before S1020, though it's on the issue no more ([agents]).
  int? chatId;

  /// The open PRs that close it (Closes #N in their bodies), lowest first,
  /// each a badge in its Work.
  List<int> pulls;

  /// The chats on it (S1020), the one made last first, each once: the one it was
  /// started in, and those that wrote a pull request of [pulls], or hold its
  /// review. Null from a server before S1020, whose row has [chatId] alone.
  List<_is4ikbpf.IssueAgent>? agents;

  /// Returns a shallow copy of this [IssueRow]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  IssueRow copyWith({
    int? number,
    String? title,
    String? author,
    String? avatarUrl,
    bool? byYou,
    bool? yours,
    _i1e0dqxw.IssueGroup? group,
    List<String>? labels,
    DateTime? openedAt,
    _iizagf33.IssueWord? lastWord = const _UndefinedIssueRow$lastWord(),
    DateTime? at,
    DateTime? othersAt = const _isc.$UndefinedDateTime(),
    int? chatId,
    List<int>? pulls,
    List<_is4ikbpf.IssueAgent>? agents =
        const _isc.$UndefinedList<_is4ikbpf.IssueAgent>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'IssueRow',
      'number': number,
      'title': title,
      'author': author,
      'avatarUrl': avatarUrl,
      'byYou': byYou,
      'yours': yours,
      'group': group.toJson(),
      'labels': labels.toJson(),
      'openedAt': openedAt.toJson(),
      if (lastWord != null) 'lastWord': lastWord?.toJson(),
      'at': at.toJson(),
      if (othersAt != null) 'othersAt': othersAt?.toJson(),
      if (chatId != null) 'chatId': chatId,
      'pulls': pulls.toJson(),
      if (agents != null)
        'agents': agents?.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'IssueRow',
      'number': number,
      'title': title,
      'author': author,
      'avatarUrl': avatarUrl,
      'byYou': byYou,
      'yours': yours,
      'group': group.toJson(),
      'labels': labels.toJson(),
      'openedAt': openedAt.toJson(),
      if (lastWord != null) 'lastWord': lastWord?.toJsonForProtocol(),
      'at': at.toJson(),
      if (othersAt != null) 'othersAt': othersAt?.toJson(),
      if (chatId != null) 'chatId': chatId,
      'pulls': pulls.toJson(),
      if (agents != null)
        'agents': agents?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedIssueRow$lastWord extends _isc.UndefinedSentinel
    implements _iizagf33.IssueWord {
  const _UndefinedIssueRow$lastWord();
}

class _IssueRowImpl extends IssueRow {
  _IssueRowImpl({
    required int number,
    required String title,
    required String author,
    required String avatarUrl,
    required bool byYou,
    required bool yours,
    required _i1e0dqxw.IssueGroup group,
    required List<String> labels,
    required DateTime openedAt,
    _iizagf33.IssueWord? lastWord,
    required DateTime at,
    DateTime? othersAt,
    int? chatId,
    required List<int> pulls,
    List<_is4ikbpf.IssueAgent>? agents,
  }) : super._(
         number: number,
         title: title,
         author: author,
         avatarUrl: avatarUrl,
         byYou: byYou,
         yours: yours,
         group: group,
         labels: labels,
         openedAt: openedAt,
         lastWord: lastWord,
         at: at,
         othersAt: othersAt,
         chatId: chatId,
         pulls: pulls,
         agents: agents,
       );

  /// Returns a shallow copy of this [IssueRow]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  IssueRow copyWith({
    int? number,
    String? title,
    String? author,
    String? avatarUrl,
    bool? byYou,
    bool? yours,
    _i1e0dqxw.IssueGroup? group,
    List<String>? labels,
    DateTime? openedAt,
    _iizagf33.IssueWord? lastWord = const _UndefinedIssueRow$lastWord(),
    DateTime? at,
    DateTime? othersAt = const _isc.$UndefinedDateTime(),
    Object? chatId = _Undefined,
    List<int>? pulls,
    List<_is4ikbpf.IssueAgent>? agents =
        const _isc.$UndefinedList<_is4ikbpf.IssueAgent>(),
  }) {
    return IssueRow(
      number: number ?? this.number,
      title: title ?? this.title,
      author: author ?? this.author,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      byYou: byYou ?? this.byYou,
      yours: yours ?? this.yours,
      group: group ?? this.group,
      labels: labels ?? this.labels.map((e0) => e0).toList(),
      openedAt: openedAt ?? this.openedAt,
      lastWord: lastWord is _isc.UndefinedSentinel
          ? this.lastWord?.copyWith()
          : lastWord,
      at: at ?? this.at,
      othersAt: othersAt is _isc.UndefinedSentinel ? this.othersAt : othersAt,
      chatId: chatId is int? ? chatId : this.chatId,
      pulls: pulls ?? this.pulls.map((e0) => e0).toList(),
      agents: agents is _isc.UndefinedSentinel
          ? this.agents?.map((e0) => e0.copyWith()).toList()
          : agents,
    );
  }
}
