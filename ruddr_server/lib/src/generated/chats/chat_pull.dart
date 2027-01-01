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
import 'package:ruddr_server/src/generated/protocol.dart' as _i9eg9cwp;
import 'package:serverpod/serverpod.dart' as _is;
import '../chats/chat_issue.dart' as _ififuv1s;
import '../reviews/review_pull.dart' as _i9hlgdri;

/// A pull request a chat is on (S1027; [ChatOn]): one its agent opened, by one
/// of its folders being on that branch, one under review in it, or one you
/// linked, by its address in a message of yours.
abstract class ChatPull
    implements _is.SerializableModel, _is.ProtocolSerialization {
  ChatPull._({
    required this.repository,
    required this.number,
    this.title,
    this.pageId,
    this.pull,
    required this.waitsOnYou,
    required this.leads,
    this.memberChatId,
    required this.linked,
    required this.issues,
    required this.at,
    this.endedAt,
  });

  factory ChatPull({
    required String repository,
    required int number,
    String? title,
    int? pageId,
    _i9hlgdri.ReviewPull? pull,
    required bool waitsOnYou,
    required bool leads,
    int? memberChatId,
    required bool linked,
    required List<_ififuv1s.ChatIssue> issues,
    required DateTime at,
    DateTime? endedAt,
  }) = _ChatPullImpl;

  factory ChatPull.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatPull(
      repository: jsonSerialization['repository'] as String,
      number: jsonSerialization['number'] as int,
      title: jsonSerialization['title'] as String?,
      pageId: jsonSerialization['pageId'] as int?,
      pull: jsonSerialization['pull'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_i9hlgdri.ReviewPull>(
              jsonSerialization['pull'],
            ),
      waitsOnYou: _is.BoolJsonExtension.fromJson(
        jsonSerialization['waitsOnYou'],
      ),
      leads: _is.BoolJsonExtension.fromJson(jsonSerialization['leads']),
      memberChatId: jsonSerialization['memberChatId'] as int?,
      linked: _is.BoolJsonExtension.fromJson(jsonSerialization['linked']),
      issues: _i9eg9cwp.Protocol().deserialize<List<_ififuv1s.ChatIssue>>(
        jsonSerialization['issues'],
      ),
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      endedAt: jsonSerialization['endedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['endedAt']),
    );
  }

  /// Its repository, as `owner/name`, and its number: its address.
  String repository;

  int number;

  /// Null while nobody read it.
  String? title;

  /// Its review's page in the project, whoever holds it; null for none.
  int? pageId;

  /// How it stands, as its review's card says it: null while nobody read it.
  _i9hlgdri.ReviewPull? pull;

  /// Whether it waits on you, as its review's row in Work says; of one with no
  /// review, whether it's your move on GitHub.
  bool waitsOnYou;

  /// Whether it's the one the door wears the ring of: the first that waits on
  /// you, else the first that's open or a draft. One at most.
  bool leads;

  /// In a coordinator's chat, the member's whose it is; null for its own.
  int? memberChatId;

  /// Whether you linked it, and nothing else has the chat on it: what
  /// `chat.unlink` takes off.
  bool linked;

  /// The issues it closes, as GitHub lists them: of one that two of the
  /// chat's close, the first's.
  List<_ififuv1s.ChatIssue> issues;

  /// When the chat came to it: when it was opened, its review was, or you
  /// linked it, the first of them.
  DateTime at;

  /// When it merged or closed, whose day it stays for; null while it's open.
  DateTime? endedAt;

  /// Returns a shallow copy of this [ChatPull]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ChatPull copyWith({
    String? repository,
    int? number,
    String? title,
    int? pageId,
    _i9hlgdri.ReviewPull? pull = const _UndefinedChatPull$pull(),
    bool? waitsOnYou,
    bool? leads,
    int? memberChatId,
    bool? linked,
    List<_ififuv1s.ChatIssue>? issues,
    DateTime? at,
    DateTime? endedAt = const _is.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatPull',
      'repository': repository,
      'number': number,
      if (title != null) 'title': title,
      if (pageId != null) 'pageId': pageId,
      if (pull != null) 'pull': pull?.toJson(),
      'waitsOnYou': waitsOnYou,
      'leads': leads,
      if (memberChatId != null) 'memberChatId': memberChatId,
      'linked': linked,
      'issues': issues.toJson(valueToJson: (v) => v.toJson()),
      'at': at.toJson(),
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatPull',
      'repository': repository,
      'number': number,
      if (title != null) 'title': title,
      if (pageId != null) 'pageId': pageId,
      if (pull != null) 'pull': pull?.toJsonForProtocol(),
      'waitsOnYou': waitsOnYou,
      'leads': leads,
      if (memberChatId != null) 'memberChatId': memberChatId,
      'linked': linked,
      'issues': issues.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'at': at.toJson(),
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
    };
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedChatPull$pull extends _is.UndefinedSentinel
    implements _i9hlgdri.ReviewPull {
  const _UndefinedChatPull$pull();
}

class _ChatPullImpl extends ChatPull {
  _ChatPullImpl({
    required String repository,
    required int number,
    String? title,
    int? pageId,
    _i9hlgdri.ReviewPull? pull,
    required bool waitsOnYou,
    required bool leads,
    int? memberChatId,
    required bool linked,
    required List<_ififuv1s.ChatIssue> issues,
    required DateTime at,
    DateTime? endedAt,
  }) : super._(
         repository: repository,
         number: number,
         title: title,
         pageId: pageId,
         pull: pull,
         waitsOnYou: waitsOnYou,
         leads: leads,
         memberChatId: memberChatId,
         linked: linked,
         issues: issues,
         at: at,
         endedAt: endedAt,
       );

  /// Returns a shallow copy of this [ChatPull]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ChatPull copyWith({
    String? repository,
    int? number,
    Object? title = _Undefined,
    Object? pageId = _Undefined,
    _i9hlgdri.ReviewPull? pull = const _UndefinedChatPull$pull(),
    bool? waitsOnYou,
    bool? leads,
    Object? memberChatId = _Undefined,
    bool? linked,
    List<_ififuv1s.ChatIssue>? issues,
    DateTime? at,
    DateTime? endedAt = const _is.$UndefinedDateTime(),
  }) {
    return ChatPull(
      repository: repository ?? this.repository,
      number: number ?? this.number,
      title: title is String? ? title : this.title,
      pageId: pageId is int? ? pageId : this.pageId,
      pull: pull is _is.UndefinedSentinel ? this.pull?.copyWith() : pull,
      waitsOnYou: waitsOnYou ?? this.waitsOnYou,
      leads: leads ?? this.leads,
      memberChatId: memberChatId is int? ? memberChatId : this.memberChatId,
      linked: linked ?? this.linked,
      issues: issues ?? this.issues.map((e0) => e0.copyWith()).toList(),
      at: at ?? this.at,
      endedAt: endedAt is _is.UndefinedSentinel ? this.endedAt : endedAt,
    );
  }
}
