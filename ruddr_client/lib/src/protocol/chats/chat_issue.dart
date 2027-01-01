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

/// An issue a chat is on (S1027; [ChatOn]): one that a pull request of its
/// closes, one you gave it, one you linked, or one its agent opened.
abstract class ChatIssue
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatIssue._({
    required this.repository,
    required this.number,
    this.title,
    this.open,
    this.onChatId,
    required this.openedHere,
    required this.linked,
    required this.at,
    this.endedAt,
  });

  factory ChatIssue({
    required String repository,
    required int number,
    String? title,
    bool? open,
    int? onChatId,
    required bool openedHere,
    required bool linked,
    required DateTime at,
    DateTime? endedAt,
  }) = _ChatIssueImpl;

  factory ChatIssue.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatIssue(
      repository: jsonSerialization['repository'] as String,
      number: jsonSerialization['number'] as int,
      title: jsonSerialization['title'] as String?,
      open: jsonSerialization['open'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['open']),
      onChatId: jsonSerialization['onChatId'] as int?,
      openedHere: _isc.BoolJsonExtension.fromJson(
        jsonSerialization['openedHere'],
      ),
      linked: _isc.BoolJsonExtension.fromJson(jsonSerialization['linked']),
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      endedAt: jsonSerialization['endedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['endedAt']),
    );
  }

  /// Its repository, as `owner/name`, and its number: its address.
  String repository;

  int number;

  /// Null while nobody read it.
  String? title;

  /// Null while nobody read it.
  bool? open;

  /// The chat that's on it, this one before any other, as its row in Issues
  /// shows it (IssueRow.agents); null for none.
  int? onChatId;

  /// Whether the chat's agent opened it.
  bool openedHere;

  /// Whether you linked it, and nothing else has the chat on it: what
  /// `chat.unlink` takes off.
  bool linked;

  /// When the chat came to it.
  DateTime at;

  /// When it closed, whose day it stays for; null while it's open.
  DateTime? endedAt;

  /// Returns a shallow copy of this [ChatIssue]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatIssue copyWith({
    String? repository,
    int? number,
    String? title,
    bool? open,
    int? onChatId,
    bool? openedHere,
    bool? linked,
    DateTime? at,
    DateTime? endedAt = const _isc.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatIssue',
      'repository': repository,
      'number': number,
      if (title != null) 'title': title,
      if (open != null) 'open': open,
      if (onChatId != null) 'onChatId': onChatId,
      'openedHere': openedHere,
      'linked': linked,
      'at': at.toJson(),
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatIssue',
      'repository': repository,
      'number': number,
      if (title != null) 'title': title,
      if (open != null) 'open': open,
      if (onChatId != null) 'onChatId': onChatId,
      'openedHere': openedHere,
      'linked': linked,
      'at': at.toJson(),
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ChatIssueImpl extends ChatIssue {
  _ChatIssueImpl({
    required String repository,
    required int number,
    String? title,
    bool? open,
    int? onChatId,
    required bool openedHere,
    required bool linked,
    required DateTime at,
    DateTime? endedAt,
  }) : super._(
         repository: repository,
         number: number,
         title: title,
         open: open,
         onChatId: onChatId,
         openedHere: openedHere,
         linked: linked,
         at: at,
         endedAt: endedAt,
       );

  /// Returns a shallow copy of this [ChatIssue]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatIssue copyWith({
    String? repository,
    int? number,
    Object? title = _Undefined,
    Object? open = _Undefined,
    Object? onChatId = _Undefined,
    bool? openedHere,
    bool? linked,
    DateTime? at,
    DateTime? endedAt = const _isc.$UndefinedDateTime(),
  }) {
    return ChatIssue(
      repository: repository ?? this.repository,
      number: number ?? this.number,
      title: title is String? ? title : this.title,
      open: open is bool? ? open : this.open,
      onChatId: onChatId is int? ? onChatId : this.onChatId,
      openedHere: openedHere ?? this.openedHere,
      linked: linked ?? this.linked,
      at: at ?? this.at,
      endedAt: endedAt is _isc.UndefinedSentinel ? this.endedAt : endedAt,
    );
  }
}
