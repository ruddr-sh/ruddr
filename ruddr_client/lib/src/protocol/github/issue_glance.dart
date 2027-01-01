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
import '../chats/chat_draft.dart' as _io2m7w68;
import '../github/issue_comment.dart' as _ims93ibg;
import '../github/issue_reply.dart' as _irz8w52g;

/// An issue a pull request closes, as its glance shows it (github-prs/p4
/// A; github.md, *Pull requests, Collaborators*; design page 98's
/// `.glance`): its head, its opening post and its comments as a thread,
/// oldest first, and your reply waiting for Post, read as the lanes are
/// (github.md, *Reads and refresh*).
abstract class IssueGlance
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  IssueGlance._({
    required this.number,
    required this.title,
    required this.open,
    required this.labels,
    required this.url,
    required this.post,
    required this.comments,
    this.reply,
    required this.login,
    this.seenUpTo,
    this.seenAt,
    this.chatId,
    this.draft,
    this.draftNote,
    this.readAt,
    this.reached,
  });

  factory IssueGlance({
    required int number,
    required String title,
    required bool open,
    required List<String> labels,
    required String url,
    required _ims93ibg.IssueComment post,
    required List<_ims93ibg.IssueComment> comments,
    _irz8w52g.IssueReply? reply,
    required String login,
    int? seenUpTo,
    DateTime? seenAt,
    int? chatId,
    _io2m7w68.ChatDraft? draft,
    bool? draftNote,
    DateTime? readAt,
    bool? reached,
  }) = _IssueGlanceImpl;

  factory IssueGlance.fromJson(Map<String, dynamic> jsonSerialization) {
    return IssueGlance(
      number: jsonSerialization['number'] as int,
      title: jsonSerialization['title'] as String,
      open: _isc.BoolJsonExtension.fromJson(jsonSerialization['open']),
      labels: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['labels'],
      ),
      url: jsonSerialization['url'] as String,
      post: _iiuo4gst.Protocol().deserialize<_ims93ibg.IssueComment>(
        jsonSerialization['post'],
      ),
      comments: _iiuo4gst.Protocol().deserialize<List<_ims93ibg.IssueComment>>(
        jsonSerialization['comments'],
      ),
      reply: jsonSerialization['reply'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_irz8w52g.IssueReply>(
              jsonSerialization['reply'],
            ),
      login: jsonSerialization['login'] as String,
      seenUpTo: jsonSerialization['seenUpTo'] as int?,
      seenAt: jsonSerialization['seenAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['seenAt']),
      chatId: jsonSerialization['chatId'] as int?,
      draft: jsonSerialization['draft'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_io2m7w68.ChatDraft>(
              jsonSerialization['draft'],
            ),
      draftNote: jsonSerialization['draftNote'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['draftNote']),
      readAt: jsonSerialization['readAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['readAt']),
      reached: jsonSerialization['reached'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['reached']),
    );
  }

  int number;

  String title;

  /// Whether it's still open, else closed.
  bool open;

  /// Its labels' names, in GitHub's order.
  List<String> labels;

  /// Its address on GitHub, which the glance's door opens.
  String url;

  /// Its opening post, its author's and when it was opened.
  _ims93ibg.IssueComment post;

  /// Its comments, oldest first.
  List<_ims93ibg.IssueComment> comments;

  /// Your reply waiting for Post; null while there's none.
  _irz8w52g.IssueReply? reply;

  /// Your login on GitHub, the gh login's, whose face your reply draws.
  String login;

  /// The last of its words you've seen, on any device, by GitHub's id: its
  /// post's, the issue's own, else a comment's (S591). Null before you saw
  /// any: it opens at its top.
  int? seenUpTo;

  /// When [seenUpTo]'s words were written (S591): once they're gone from
  /// GitHub, what's new starts after it. Null with it.
  DateTime? seenAt;

  /// The chat it was started in (S579), whose agent answers your notes on
  /// it (S591); null for none, and for one that's archived or deleted, which is
  /// on it no more (S1020; [IssueRow.agents]).
  int? chatId;

  /// The words in its box as the server keeps them, from any device (S591;
  /// github.md, *An issue, opened*), as a chat's draft is ([ChatDraft]),
  /// none staged: empty and numbered 0 before any were written. Null from
  /// a server before S591.
  _io2m7w68.ChatDraft? draft;

  /// The side [draft]'s words were written on (S591): true for the box's
  /// Note, to your agent, false for its Comment, on GitHub, and for none
  /// kept. Null from a server before S591.
  bool? draftNote;

  /// When what it shows last matched GitHub (S986). Null from a server before
  /// S986.
  DateTime? readAt;

  /// Whether GitHub was reached the last time it was read (S986); null before a
  /// read since the server started, and from a server before S986. While it
  /// isn't, it stands as it was at `readAt`, and says since when, as the
  /// issues' list does ([IssuesEvent]).
  bool? reached;

  /// Returns a shallow copy of this [IssueGlance]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  IssueGlance copyWith({
    int? number,
    String? title,
    bool? open,
    List<String>? labels,
    String? url,
    _ims93ibg.IssueComment? post,
    List<_ims93ibg.IssueComment>? comments,
    _irz8w52g.IssueReply? reply = const _UndefinedIssueGlance$reply(),
    String? login,
    int? seenUpTo,
    DateTime? seenAt = const _isc.$UndefinedDateTime(),
    int? chatId,
    _io2m7w68.ChatDraft? draft = const _UndefinedIssueGlance$draft(),
    bool? draftNote,
    DateTime? readAt = const _isc.$UndefinedDateTime(),
    bool? reached,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'IssueGlance',
      'number': number,
      'title': title,
      'open': open,
      'labels': labels.toJson(),
      'url': url,
      'post': post.toJson(),
      'comments': comments.toJson(valueToJson: (v) => v.toJson()),
      if (reply != null) 'reply': reply?.toJson(),
      'login': login,
      if (seenUpTo != null) 'seenUpTo': seenUpTo,
      if (seenAt != null) 'seenAt': seenAt?.toJson(),
      if (chatId != null) 'chatId': chatId,
      if (draft != null) 'draft': draft?.toJson(),
      if (draftNote != null) 'draftNote': draftNote,
      if (readAt != null) 'readAt': readAt?.toJson(),
      if (reached != null) 'reached': reached,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'IssueGlance',
      'number': number,
      'title': title,
      'open': open,
      'labels': labels.toJson(),
      'url': url,
      'post': post.toJsonForProtocol(),
      'comments': comments.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (reply != null) 'reply': reply?.toJsonForProtocol(),
      'login': login,
      if (seenUpTo != null) 'seenUpTo': seenUpTo,
      if (seenAt != null) 'seenAt': seenAt?.toJson(),
      if (chatId != null) 'chatId': chatId,
      if (draft != null) 'draft': draft?.toJsonForProtocol(),
      if (draftNote != null) 'draftNote': draftNote,
      if (readAt != null) 'readAt': readAt?.toJson(),
      if (reached != null) 'reached': reached,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedIssueGlance$reply extends _isc.UndefinedSentinel
    implements _irz8w52g.IssueReply {
  const _UndefinedIssueGlance$reply();
}

class _UndefinedIssueGlance$draft extends _isc.UndefinedSentinel
    implements _io2m7w68.ChatDraft {
  const _UndefinedIssueGlance$draft();
}

class _IssueGlanceImpl extends IssueGlance {
  _IssueGlanceImpl({
    required int number,
    required String title,
    required bool open,
    required List<String> labels,
    required String url,
    required _ims93ibg.IssueComment post,
    required List<_ims93ibg.IssueComment> comments,
    _irz8w52g.IssueReply? reply,
    required String login,
    int? seenUpTo,
    DateTime? seenAt,
    int? chatId,
    _io2m7w68.ChatDraft? draft,
    bool? draftNote,
    DateTime? readAt,
    bool? reached,
  }) : super._(
         number: number,
         title: title,
         open: open,
         labels: labels,
         url: url,
         post: post,
         comments: comments,
         reply: reply,
         login: login,
         seenUpTo: seenUpTo,
         seenAt: seenAt,
         chatId: chatId,
         draft: draft,
         draftNote: draftNote,
         readAt: readAt,
         reached: reached,
       );

  /// Returns a shallow copy of this [IssueGlance]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  IssueGlance copyWith({
    int? number,
    String? title,
    bool? open,
    List<String>? labels,
    String? url,
    _ims93ibg.IssueComment? post,
    List<_ims93ibg.IssueComment>? comments,
    _irz8w52g.IssueReply? reply = const _UndefinedIssueGlance$reply(),
    String? login,
    Object? seenUpTo = _Undefined,
    DateTime? seenAt = const _isc.$UndefinedDateTime(),
    Object? chatId = _Undefined,
    _io2m7w68.ChatDraft? draft = const _UndefinedIssueGlance$draft(),
    Object? draftNote = _Undefined,
    DateTime? readAt = const _isc.$UndefinedDateTime(),
    Object? reached = _Undefined,
  }) {
    return IssueGlance(
      number: number ?? this.number,
      title: title ?? this.title,
      open: open ?? this.open,
      labels: labels ?? this.labels.map((e0) => e0).toList(),
      url: url ?? this.url,
      post: post ?? this.post.copyWith(),
      comments: comments ?? this.comments.map((e0) => e0.copyWith()).toList(),
      reply: reply is _isc.UndefinedSentinel ? this.reply?.copyWith() : reply,
      login: login ?? this.login,
      seenUpTo: seenUpTo is int? ? seenUpTo : this.seenUpTo,
      seenAt: seenAt is _isc.UndefinedSentinel ? this.seenAt : seenAt,
      chatId: chatId is int? ? chatId : this.chatId,
      draft: draft is _isc.UndefinedSentinel ? this.draft?.copyWith() : draft,
      draftNote: draftNote is bool? ? draftNote : this.draftNote,
      readAt: readAt is _isc.UndefinedSentinel ? this.readAt : readAt,
      reached: reached is bool? ? reached : this.reached,
    );
  }
}
