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
import '../agents/message_chip.dart' as _ilm8ku4h;
import '../chats/chat_image.dart' as _ipaxf5bj;

/// A new chat's agent (SPEC §12.2), or a session from outside the app
/// resumed under the app's launch (§8.5).
abstract class LaunchRequest
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  LaunchRequest._({
    required this.kind,
    required this.cwd,
    this.model,
    this.effort,
    this.task,
    this.images,
    this.chips,
    this.session,
    this.stop,
    this.avatarSeed,
    this.name,
    this.coordinatorChatId,
    this.role,
  });

  factory LaunchRequest({
    required _i36msw6e.AgentKind kind,
    required String cwd,
    String? model,
    String? effort,
    String? task,
    List<_ipaxf5bj.ChatImage>? images,
    List<_ilm8ku4h.MessageChip>? chips,
    String? session,
    bool? stop,
    String? avatarSeed,
    String? name,
    int? coordinatorChatId,
    String? role,
  }) = _LaunchRequestImpl;

  factory LaunchRequest.fromJson(Map<String, dynamic> jsonSerialization) {
    return LaunchRequest(
      kind: _i36msw6e.AgentKind.fromJson((jsonSerialization['kind'] as String)),
      cwd: jsonSerialization['cwd'] as String,
      model: jsonSerialization['model'] as String?,
      effort: jsonSerialization['effort'] as String?,
      task: jsonSerialization['task'] as String?,
      images: jsonSerialization['images'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_ipaxf5bj.ChatImage>>(
              jsonSerialization['images'],
            ),
      chips: jsonSerialization['chips'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_ilm8ku4h.MessageChip>>(
              jsonSerialization['chips'],
            ),
      session: jsonSerialization['session'] as String?,
      stop: jsonSerialization['stop'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['stop']),
      avatarSeed: jsonSerialization['avatarSeed'] as String?,
      name: jsonSerialization['name'] as String?,
      coordinatorChatId: jsonSerialization['coordinatorChatId'] as int?,
      role: jsonSerialization['role'] as String?,
    );
  }

  _i36msw6e.AgentKind kind;

  /// The folder it runs in, trusted for it before it runs (SPEC §8.3;
  /// S604): absolute, or under the server's home with a leading ~. No
  /// project's own,
  /// `~/.ruddr/agents/no_project`, starts it in no project (S353;
  /// agents.md, Chats with no project), in a folder of its own the server
  /// makes and trusts there, `~/.ruddr/agents/no_project/<its number>`.
  String cwd;

  String? model;

  /// The reasoning effort: Claude's `--effort`, Codex's
  /// `model_reasoning_effort`.
  String? effort;

  /// The first message. A session comes in without one.
  String? task;

  /// The first message's images (S72), saved in the new chat's folder as
  /// a message's are, each path on a line of its own after [task]. A
  /// session comes in without them.
  List<_ipaxf5bj.ChatImage>? images;

  /// The skills, commands and files you picked in [task] (S230;
  /// MessageChip), written in its agent's own form as a message's in its
  /// chat are; yours starting with a command its agent's terminal keeps is
  /// refused. A session comes in without them.
  List<_ilm8ku4h.MessageChip>? chips;

  /// A session to bring in (§8.5): a Claude session id or a Codex thread
  /// id, whose transcript is in [cwd].
  String? session;

  /// Stops [session] where it runs before it comes in: once Claude's record
  /// says it's idle, the server ends the process the record names (§8.5).
  bool? stop;

  /// The seed the app drew the new chat's avatar with; the server picks one
  /// when it's missing, and keeps it on the chat row (SPEC §12.2).
  String? avatarSeed;

  /// The name you gave a session coming in (S100), its chat's; else its
  /// title, Claude's AI title or its first message.
  String? name;

  /// The chat a session coming in was dropped onto (S100; agents.md, p6
  /// A): it comes in as that chat's member, from that chat's project only
  /// (S67), named after [name] in its team.
  int? coordinatorChatId;

  /// The role it starts in (SPEC §19), a file in the server's roles/
  /// folder whose body its agent gets as its own instructions, [task] going
  /// in alone; null for none. [kind] is Runs
  /// on, the agent it starts whatever the role's: the role's model and
  /// effort apply only on its own agent, and [model] and [effort] win.
  String? role;

  /// Returns a shallow copy of this [LaunchRequest]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  LaunchRequest copyWith({
    _i36msw6e.AgentKind? kind,
    String? cwd,
    String? model,
    String? effort,
    String? task,
    List<_ipaxf5bj.ChatImage>? images =
        const _isc.$UndefinedList<_ipaxf5bj.ChatImage>(),
    List<_ilm8ku4h.MessageChip>? chips =
        const _isc.$UndefinedList<_ilm8ku4h.MessageChip>(),
    String? session,
    bool? stop,
    String? avatarSeed,
    String? name,
    int? coordinatorChatId,
    String? role,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'LaunchRequest',
      'kind': kind.toJson(),
      'cwd': cwd,
      if (model != null) 'model': model,
      if (effort != null) 'effort': effort,
      if (task != null) 'task': task,
      if (images != null)
        'images': images?.toJson(valueToJson: (v) => v.toJson()),
      if (chips != null) 'chips': chips?.toJson(valueToJson: (v) => v.toJson()),
      if (session != null) 'session': session,
      if (stop != null) 'stop': stop,
      if (avatarSeed != null) 'avatarSeed': avatarSeed,
      if (name != null) 'name': name,
      if (coordinatorChatId != null) 'coordinatorChatId': coordinatorChatId,
      if (role != null) 'role': role,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'LaunchRequest',
      'kind': kind.toJson(),
      'cwd': cwd,
      if (model != null) 'model': model,
      if (effort != null) 'effort': effort,
      if (task != null) 'task': task,
      if (images != null)
        'images': images?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (chips != null)
        'chips': chips?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (session != null) 'session': session,
      if (stop != null) 'stop': stop,
      if (avatarSeed != null) 'avatarSeed': avatarSeed,
      if (name != null) 'name': name,
      if (coordinatorChatId != null) 'coordinatorChatId': coordinatorChatId,
      if (role != null) 'role': role,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _LaunchRequestImpl extends LaunchRequest {
  _LaunchRequestImpl({
    required _i36msw6e.AgentKind kind,
    required String cwd,
    String? model,
    String? effort,
    String? task,
    List<_ipaxf5bj.ChatImage>? images,
    List<_ilm8ku4h.MessageChip>? chips,
    String? session,
    bool? stop,
    String? avatarSeed,
    String? name,
    int? coordinatorChatId,
    String? role,
  }) : super._(
         kind: kind,
         cwd: cwd,
         model: model,
         effort: effort,
         task: task,
         images: images,
         chips: chips,
         session: session,
         stop: stop,
         avatarSeed: avatarSeed,
         name: name,
         coordinatorChatId: coordinatorChatId,
         role: role,
       );

  /// Returns a shallow copy of this [LaunchRequest]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  LaunchRequest copyWith({
    _i36msw6e.AgentKind? kind,
    String? cwd,
    Object? model = _Undefined,
    Object? effort = _Undefined,
    Object? task = _Undefined,
    List<_ipaxf5bj.ChatImage>? images =
        const _isc.$UndefinedList<_ipaxf5bj.ChatImage>(),
    List<_ilm8ku4h.MessageChip>? chips =
        const _isc.$UndefinedList<_ilm8ku4h.MessageChip>(),
    Object? session = _Undefined,
    Object? stop = _Undefined,
    Object? avatarSeed = _Undefined,
    Object? name = _Undefined,
    Object? coordinatorChatId = _Undefined,
    Object? role = _Undefined,
  }) {
    return LaunchRequest(
      kind: kind ?? this.kind,
      cwd: cwd ?? this.cwd,
      model: model is String? ? model : this.model,
      effort: effort is String? ? effort : this.effort,
      task: task is String? ? task : this.task,
      images: images is _isc.UndefinedSentinel
          ? this.images?.map((e0) => e0.copyWith()).toList()
          : images,
      chips: chips is _isc.UndefinedSentinel
          ? this.chips?.map((e0) => e0.copyWith()).toList()
          : chips,
      session: session is String? ? session : this.session,
      stop: stop is bool? ? stop : this.stop,
      avatarSeed: avatarSeed is String? ? avatarSeed : this.avatarSeed,
      name: name is String? ? name : this.name,
      coordinatorChatId: coordinatorChatId is int?
          ? coordinatorChatId
          : this.coordinatorChatId,
      role: role is String? ? role : this.role,
    );
  }
}
