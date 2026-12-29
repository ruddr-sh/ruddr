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
import '../agents/agent_kind.dart' as _i36msw6e;

/// One of the caller's team as `ruddr agent ls` lists it (SPEC §20): a
/// coordinator's members, or a member's coordinator, named `coordinator`,
/// and its siblings.
abstract class TeamMemberView
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  TeamMemberView._({
    required this.name,
    required this.chatId,
    this.role,
    required this.agentKind,
    required this.state,
    this.message,
    this.unit,
    this.queue,
    this.contextTokens,
    this.roleFile,
    this.subscription,
    this.subscriptionPick,
    this.pinnedAt,
    this.pinnedBy,
  });

  factory TeamMemberView({
    required String name,
    required int chatId,
    String? role,
    required _i36msw6e.AgentKind agentKind,
    required String state,
    String? message,
    String? unit,
    List<String>? queue,
    int? contextTokens,
    String? roleFile,
    String? subscription,
    String? subscriptionPick,
    DateTime? pinnedAt,
    String? pinnedBy,
  }) = _TeamMemberViewImpl;

  factory TeamMemberView.fromJson(Map<String, dynamic> jsonSerialization) {
    return TeamMemberView(
      name: jsonSerialization['name'] as String,
      chatId: jsonSerialization['chatId'] as int,
      role: jsonSerialization['role'] as String?,
      agentKind: _i36msw6e.AgentKind.fromJson(
        (jsonSerialization['agentKind'] as String),
      ),
      state: jsonSerialization['state'] as String,
      message: jsonSerialization['message'] as String?,
      unit: jsonSerialization['unit'] as String?,
      queue: jsonSerialization['queue'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['queue'],
            ),
      contextTokens: jsonSerialization['contextTokens'] as int?,
      roleFile: jsonSerialization['roleFile'] as String?,
      subscription: jsonSerialization['subscription'] as String?,
      subscriptionPick: jsonSerialization['subscriptionPick'] as String?,
      pinnedAt: jsonSerialization['pinnedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['pinnedAt']),
      pinnedBy: jsonSerialization['pinnedBy'] as String?,
    );
  }

  /// Its name in the team.
  String name;

  int chatId;

  /// The role it started in, if any.
  String? role;

  _i36msw6e.AgentKind agentKind;

  /// hc's status word (`idle`, `working`, `done`, `blocked`, `error`),
  /// `starting` before its first, `stopped` once its start told nothing for
  /// as long as one is given (S604, S677), `paused` while its chat is (S344), or `ended` once its chat
  /// has.
  String state;

  /// Its status message, as hc reports it; how long it has been starting,
  /// as `for 45s`; or why it stopped.
  String? message;

  /// The unit it works on or reviews now (S79), as `S79`; null for none.
  String? unit;

  /// Its units after that one, in its queue's order (S79).
  List<String>? queue;

  /// Its agent's context now, in tokens; null when unknown.
  int? contextTokens;

  /// Its role's file, as `ruddr agent ls` names it (agents-cli/p1 2):
  /// `roles/<role>.md`, yours, or `.agents/roles/<role>.md`, its
  /// project's; null with no role, or one whose file can't be read.
  String? roleFile;

  /// The subscription its agent's process runs on, by its name (S777;
  /// subscriptions.md, Pin a subscription), as its card's row shows it
  /// (ChatListRow.subscription): null with Main alone for its agent, for
  /// one ended, and from a server before it.
  String? subscription;

  /// The one picked for it to move to at its next rest, by its name; null
  /// with none waiting.
  String? subscriptionPick;

  /// When it was pinned to its subscription, the one picked for it that
  /// waits included; null while unpinned.
  DateTime? pinnedAt;

  /// Who pinned it: `coordinator` for its coordinator; null for the owner.
  String? pinnedBy;

  /// Returns a shallow copy of this [TeamMemberView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  TeamMemberView copyWith({
    String? name,
    int? chatId,
    String? role,
    _i36msw6e.AgentKind? agentKind,
    String? state,
    String? message,
    String? unit,
    List<String>? queue = const _isc.$UndefinedList<String>(),
    int? contextTokens,
    String? roleFile,
    String? subscription,
    String? subscriptionPick,
    DateTime? pinnedAt = const _isc.$UndefinedDateTime(),
    String? pinnedBy,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'TeamMemberView',
      'name': name,
      'chatId': chatId,
      if (role != null) 'role': role,
      'agentKind': agentKind.toJson(),
      'state': state,
      if (message != null) 'message': message,
      if (unit != null) 'unit': unit,
      if (queue != null) 'queue': queue?.toJson(),
      if (contextTokens != null) 'contextTokens': contextTokens,
      if (roleFile != null) 'roleFile': roleFile,
      if (subscription != null) 'subscription': subscription,
      if (subscriptionPick != null) 'subscriptionPick': subscriptionPick,
      if (pinnedAt != null) 'pinnedAt': pinnedAt?.toJson(),
      if (pinnedBy != null) 'pinnedBy': pinnedBy,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'TeamMemberView',
      'name': name,
      'chatId': chatId,
      if (role != null) 'role': role,
      'agentKind': agentKind.toJson(),
      'state': state,
      if (message != null) 'message': message,
      if (unit != null) 'unit': unit,
      if (queue != null) 'queue': queue?.toJson(),
      if (contextTokens != null) 'contextTokens': contextTokens,
      if (roleFile != null) 'roleFile': roleFile,
      if (subscription != null) 'subscription': subscription,
      if (subscriptionPick != null) 'subscriptionPick': subscriptionPick,
      if (pinnedAt != null) 'pinnedAt': pinnedAt?.toJson(),
      if (pinnedBy != null) 'pinnedBy': pinnedBy,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _TeamMemberViewImpl extends TeamMemberView {
  _TeamMemberViewImpl({
    required String name,
    required int chatId,
    String? role,
    required _i36msw6e.AgentKind agentKind,
    required String state,
    String? message,
    String? unit,
    List<String>? queue,
    int? contextTokens,
    String? roleFile,
    String? subscription,
    String? subscriptionPick,
    DateTime? pinnedAt,
    String? pinnedBy,
  }) : super._(
         name: name,
         chatId: chatId,
         role: role,
         agentKind: agentKind,
         state: state,
         message: message,
         unit: unit,
         queue: queue,
         contextTokens: contextTokens,
         roleFile: roleFile,
         subscription: subscription,
         subscriptionPick: subscriptionPick,
         pinnedAt: pinnedAt,
         pinnedBy: pinnedBy,
       );

  /// Returns a shallow copy of this [TeamMemberView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  TeamMemberView copyWith({
    String? name,
    int? chatId,
    Object? role = _Undefined,
    _i36msw6e.AgentKind? agentKind,
    String? state,
    Object? message = _Undefined,
    Object? unit = _Undefined,
    List<String>? queue = const _isc.$UndefinedList<String>(),
    Object? contextTokens = _Undefined,
    Object? roleFile = _Undefined,
    Object? subscription = _Undefined,
    Object? subscriptionPick = _Undefined,
    DateTime? pinnedAt = const _isc.$UndefinedDateTime(),
    Object? pinnedBy = _Undefined,
  }) {
    return TeamMemberView(
      name: name ?? this.name,
      chatId: chatId ?? this.chatId,
      role: role is String? ? role : this.role,
      agentKind: agentKind ?? this.agentKind,
      state: state ?? this.state,
      message: message is String? ? message : this.message,
      unit: unit is String? ? unit : this.unit,
      queue: queue is _isc.UndefinedSentinel
          ? this.queue?.map((e0) => e0).toList()
          : queue,
      contextTokens: contextTokens is int? ? contextTokens : this.contextTokens,
      roleFile: roleFile is String? ? roleFile : this.roleFile,
      subscription: subscription is String? ? subscription : this.subscription,
      subscriptionPick: subscriptionPick is String?
          ? subscriptionPick
          : this.subscriptionPick,
      pinnedAt: pinnedAt is _isc.UndefinedSentinel ? this.pinnedAt : pinnedAt,
      pinnedBy: pinnedBy is String? ? pinnedBy : this.pinnedBy,
    );
  }
}
