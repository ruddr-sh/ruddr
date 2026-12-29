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
import '../chats/staged_message.dart' as _ib7n3y56;

/// A chat: one agent's conversation (SPEC §6). Its content stays in the
/// agent's transcripts; the row holds pointers only. Its agent's state is
/// its record's ([agentRecord]) alone, since its columns went (S170).
abstract class Chat
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  Chat._({
    this.id,
    required this.agentKind,
    required this.cwd,
    required this.createdAt,
    String? avatarSeed,
    this.name,
    this.sessionId,
    this.role,
    this.coordinatorChatId,
    this.memberName,
    this.projectId,
    this.autoCompact,
    this.draft,
    this.draftAt,
    int? draftVersion,
    this.model,
    this.effort,
    this.permissionMode,
    bool? launchKept,
    this.skillsHash,
    this.seenAt,
    this.staged,
    this.subscriptionId,
    this.pinnedAt,
    this.pinnedBy,
    this.subscriptionPickedAt,
  }) : avatarSeed = avatarSeed ?? 'chat',
       draftVersion = draftVersion ?? 0,
       launchKept = launchKept ?? false;

  factory Chat({
    int? id,
    required _i36msw6e.AgentKind agentKind,
    required String cwd,
    required DateTime createdAt,
    String? avatarSeed,
    String? name,
    String? sessionId,
    String? role,
    int? coordinatorChatId,
    String? memberName,
    int? projectId,
    bool? autoCompact,
    String? draft,
    DateTime? draftAt,
    int? draftVersion,
    String? model,
    String? effort,
    String? permissionMode,
    bool? launchKept,
    String? skillsHash,
    DateTime? seenAt,
    List<_ib7n3y56.StagedMessage>? staged,
    int? subscriptionId,
    DateTime? pinnedAt,
    String? pinnedBy,
    DateTime? subscriptionPickedAt,
  }) = _ChatImpl;

  factory Chat.fromJson(Map<String, dynamic> jsonSerialization) {
    return Chat(
      id: jsonSerialization['id'] as int?,
      agentKind: _i36msw6e.AgentKind.fromJson(
        (jsonSerialization['agentKind'] as String),
      ),
      cwd: jsonSerialization['cwd'] as String,
      createdAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['createdAt'],
      ),
      avatarSeed: jsonSerialization['avatarSeed'] as String?,
      name: jsonSerialization['name'] as String?,
      sessionId: jsonSerialization['sessionId'] as String?,
      role: jsonSerialization['role'] as String?,
      coordinatorChatId: jsonSerialization['coordinatorChatId'] as int?,
      memberName: jsonSerialization['memberName'] as String?,
      projectId: jsonSerialization['projectId'] as int?,
      autoCompact: jsonSerialization['autoCompact'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['autoCompact']),
      draft: jsonSerialization['draft'] as String?,
      draftAt: jsonSerialization['draftAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['draftAt']),
      draftVersion: jsonSerialization['draftVersion'] as int?,
      model: jsonSerialization['model'] as String?,
      effort: jsonSerialization['effort'] as String?,
      permissionMode: jsonSerialization['permissionMode'] as String?,
      launchKept: jsonSerialization['launchKept'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['launchKept']),
      skillsHash: jsonSerialization['skillsHash'] as String?,
      seenAt: jsonSerialization['seenAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['seenAt']),
      staged: jsonSerialization['staged'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_ib7n3y56.StagedMessage>>(
              jsonSerialization['staged'],
            ),
      subscriptionId: jsonSerialization['subscriptionId'] as int?,
      pinnedAt: jsonSerialization['pinnedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['pinnedAt']),
      pinnedBy: jsonSerialization['pinnedBy'] as String?,
      subscriptionPickedAt: jsonSerialization['subscriptionPickedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['subscriptionPickedAt'],
            ),
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  _i36msw6e.AgentKind agentKind;

  String cwd;

  DateTime createdAt;

  /// The seed its avatar is drawn from (SPEC §6; shell.md, Avatars): the
  /// app's, or one the server drew at launch. A chat from before seeds were
  /// kept has `chat <id>`, the seed the app drew it with then (the
  /// migration's UPDATE). SQLite adds a column in place only with a default,
  /// so it has one; a launch always sets the seed.
  String avatarSeed;

  /// Your name for it (SPEC §19, chats.rename), which the rail shows over
  /// its agent's titles; null shows the latest title. A session brought in
  /// takes the name you typed in Bring in, else none when its agent titled
  /// it, else its first message (SPEC §8.5, S197). One with none takes its
  /// title as it starts fresh.
  String? name;

  /// The session it brings in (SPEC §8.5), or resumes once paused (§21):
  /// Claude's session id or Codex's thread id. The chat holds it from the
  /// request on, or from its pause, until it ends without its agent having
  /// run.
  String? sessionId;

  /// The role its agent runs in (SPEC §19), or null for none: the one it
  /// started in, or took since (its record's pending role, S133).
  String? role;

  /// A member's coordinator (SPEC §19, §20): the chat whose token started
  /// it. Null for a chat no other started.
  int? coordinatorChatId;

  /// A member's name in its team, its handle there (SPEC §20): `--name`,
  /// else its role, numbered when taken. Not the chat's name.
  String? memberName;

  /// Its project (SPEC §19): its folder's, a member's its coordinator's.
  /// Null only until the server gives one to a chat from before projects.
  int? projectId;

  /// Whether the idle rule compacts its agent (SPEC §22, chats.setAutoCompact);
  /// null for the agent's default, on for Claude and off for Codex.
  bool? autoCompact;

  /// What you're writing in its composer (SPEC §6): the last write from
  /// any device, null once it is cleared. A chat's stream sends it as a
  /// ChatDraft.
  String? draft;

  /// When [draft] was last written or cleared, by the server's own clock,
  /// a message staged from it or brought back into it too ([ChatDraft.at]);
  /// null for a chat never written to.
  DateTime? draftAt;

  /// How many times [draft] was written or cleared, or [staged] changed:
  /// the last one's number.
  int draftVersion;

  /// The model its agent runs on (SPEC §8.5): what its launch passed,
  /// Claude's `--model` or Codex's `-m`, then what its session last ran
  /// with, read at each pause, relaunch or bring-in (S48), which every
  /// resume, replay and relaunch passes again, so the session comes back
  /// as it ran; null for none, your default then.
  String? model;

  /// Its reasoning effort, kept and passed again alike: Claude's
  /// `--effort`, Codex's `model_reasoning_effort`; null for none.
  String? effort;

  /// Its permission mode, kept and passed again alike: Claude's
  /// `--permission-mode`, Codex's approval policy (`-a`); null for none,
  /// as for a launch that names none and a session not yet read.
  String? permissionMode;

  /// Whether [model], [effort] and [permissionMode] hold its launch's: set
  /// by every launch since the chat keeps them, at each handover that reads
  /// them (S48), and once read from a live agent's own command line. A
  /// chat paused before then has them from its transcript, where it names
  /// them, at its resume.
  bool launchKept;

  /// A Codex chat's: the hash of the skills' text its session holds (S45;
  /// TaughtSkills.hashOf), set at a fresh launch, which gives them in its
  /// developer instructions, and once hc takes them typed in. A session
  /// whose hash isn't the skills' now is owed them, typed once its agent is
  /// ready, as Codex's resume keeps a session's first instructions. Null
  /// for none, and for a Claude chat, whose plugins load at every launch.
  String? skillsHash;

  /// When you last saw it (S82; chats.seen): the server's clock as the
  /// app showed it, or stopped showing it, on any device, in UTC; null
  /// for a chat never seen.
  DateTime? seenAt;

  /// The messages you staged in it (S118), the newest first, each set
  /// aside from its composer until you bring it back or discard it; null
  /// for none. Written with [draft], in the same row write. Last, as a
  /// migration adds its column.
  List<_ib7n3y56.StagedMessage>? staged;

  /// The subscription its agent runs on (S203, S319; subscriptions.md):
  /// the id of one of its agent's AgentSubscriptions, whose credential
  /// every launch of it gets as its process starts, a resume and a
  /// relaunch as the first; null for
  /// Main, the stored login, as every chat from before it, and for one
  /// whose subscription was removed since, which launches on Main. Set as
  /// the chat is made: the first with room in the order chats take them,
  /// the one whose week resets first (limits/p2 A), else Main.
  /// Last, as a migration adds its column.
  int? subscriptionId;

  /// When you pinned it to the subscription it runs on (S221;
  /// subscriptions.md, Pin a subscription): the pin holds it there through
  /// every limit, each waiting for its reset, and no rule moves it; your
  /// own pick still does, and the pin holds it on the new one. Null while
  /// unpinned. Last, as a migration adds its column.
  DateTime? pinnedAt;

  /// Who pinned it, by name; null for you.
  String? pinnedBy;

  /// When you, or its coordinator, picked [subscriptionId] for it (S221;
  /// subscriptions.md, Pin a subscription): the pick waits for the launch
  /// that takes it, its next rest's relaunch, its resume, or the move a
  /// usage limit that holds it makes there at once, and no rule decides
  /// its move meanwhile. Null for none: once its new process runs there,
  /// or the pick was taken back. Last, as a migration adds its column.
  DateTime? subscriptionPickedAt;

  /// Returns a shallow copy of this [Chat]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  Chat copyWith({
    int? id,
    _i36msw6e.AgentKind? agentKind,
    String? cwd,
    DateTime? createdAt,
    String? avatarSeed,
    String? name,
    String? sessionId,
    String? role,
    int? coordinatorChatId,
    String? memberName,
    int? projectId,
    bool? autoCompact,
    String? draft,
    DateTime? draftAt = const _isc.$UndefinedDateTime(),
    int? draftVersion,
    String? model,
    String? effort,
    String? permissionMode,
    bool? launchKept,
    String? skillsHash,
    DateTime? seenAt = const _isc.$UndefinedDateTime(),
    List<_ib7n3y56.StagedMessage>? staged =
        const _isc.$UndefinedList<_ib7n3y56.StagedMessage>(),
    int? subscriptionId,
    DateTime? pinnedAt = const _isc.$UndefinedDateTime(),
    String? pinnedBy,
    DateTime? subscriptionPickedAt = const _isc.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'Chat',
      if (id != null) 'id': id,
      'agentKind': agentKind.toJson(),
      'cwd': cwd,
      'createdAt': createdAt.toJson(),
      'avatarSeed': avatarSeed,
      if (name != null) 'name': name,
      if (sessionId != null) 'sessionId': sessionId,
      if (role != null) 'role': role,
      if (coordinatorChatId != null) 'coordinatorChatId': coordinatorChatId,
      if (memberName != null) 'memberName': memberName,
      if (projectId != null) 'projectId': projectId,
      if (autoCompact != null) 'autoCompact': autoCompact,
      if (draft != null) 'draft': draft,
      if (draftAt != null) 'draftAt': draftAt?.toJson(),
      'draftVersion': draftVersion,
      if (model != null) 'model': model,
      if (effort != null) 'effort': effort,
      if (permissionMode != null) 'permissionMode': permissionMode,
      'launchKept': launchKept,
      if (skillsHash != null) 'skillsHash': skillsHash,
      if (seenAt != null) 'seenAt': seenAt?.toJson(),
      if (staged != null)
        'staged': staged?.toJson(valueToJson: (v) => v.toJson()),
      if (subscriptionId != null) 'subscriptionId': subscriptionId,
      if (pinnedAt != null) 'pinnedAt': pinnedAt?.toJson(),
      if (pinnedBy != null) 'pinnedBy': pinnedBy,
      if (subscriptionPickedAt != null)
        'subscriptionPickedAt': subscriptionPickedAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'Chat',
      if (id != null) 'id': id,
      'agentKind': agentKind.toJson(),
      'cwd': cwd,
      'createdAt': createdAt.toJson(),
      'avatarSeed': avatarSeed,
      if (name != null) 'name': name,
      if (sessionId != null) 'sessionId': sessionId,
      if (role != null) 'role': role,
      if (coordinatorChatId != null) 'coordinatorChatId': coordinatorChatId,
      if (memberName != null) 'memberName': memberName,
      if (projectId != null) 'projectId': projectId,
      if (autoCompact != null) 'autoCompact': autoCompact,
      if (draft != null) 'draft': draft,
      if (draftAt != null) 'draftAt': draftAt?.toJson(),
      'draftVersion': draftVersion,
      if (model != null) 'model': model,
      if (effort != null) 'effort': effort,
      if (permissionMode != null) 'permissionMode': permissionMode,
      'launchKept': launchKept,
      if (skillsHash != null) 'skillsHash': skillsHash,
      if (seenAt != null) 'seenAt': seenAt?.toJson(),
      if (staged != null)
        'staged': staged?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (subscriptionId != null) 'subscriptionId': subscriptionId,
      if (pinnedAt != null) 'pinnedAt': pinnedAt?.toJson(),
      if (pinnedBy != null) 'pinnedBy': pinnedBy,
      if (subscriptionPickedAt != null)
        'subscriptionPickedAt': subscriptionPickedAt?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ChatImpl extends Chat {
  _ChatImpl({
    int? id,
    required _i36msw6e.AgentKind agentKind,
    required String cwd,
    required DateTime createdAt,
    String? avatarSeed,
    String? name,
    String? sessionId,
    String? role,
    int? coordinatorChatId,
    String? memberName,
    int? projectId,
    bool? autoCompact,
    String? draft,
    DateTime? draftAt,
    int? draftVersion,
    String? model,
    String? effort,
    String? permissionMode,
    bool? launchKept,
    String? skillsHash,
    DateTime? seenAt,
    List<_ib7n3y56.StagedMessage>? staged,
    int? subscriptionId,
    DateTime? pinnedAt,
    String? pinnedBy,
    DateTime? subscriptionPickedAt,
  }) : super._(
         id: id,
         agentKind: agentKind,
         cwd: cwd,
         createdAt: createdAt,
         avatarSeed: avatarSeed,
         name: name,
         sessionId: sessionId,
         role: role,
         coordinatorChatId: coordinatorChatId,
         memberName: memberName,
         projectId: projectId,
         autoCompact: autoCompact,
         draft: draft,
         draftAt: draftAt,
         draftVersion: draftVersion,
         model: model,
         effort: effort,
         permissionMode: permissionMode,
         launchKept: launchKept,
         skillsHash: skillsHash,
         seenAt: seenAt,
         staged: staged,
         subscriptionId: subscriptionId,
         pinnedAt: pinnedAt,
         pinnedBy: pinnedBy,
         subscriptionPickedAt: subscriptionPickedAt,
       );

  /// Returns a shallow copy of this [Chat]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  Chat copyWith({
    Object? id = _Undefined,
    _i36msw6e.AgentKind? agentKind,
    String? cwd,
    DateTime? createdAt,
    String? avatarSeed,
    Object? name = _Undefined,
    Object? sessionId = _Undefined,
    Object? role = _Undefined,
    Object? coordinatorChatId = _Undefined,
    Object? memberName = _Undefined,
    Object? projectId = _Undefined,
    Object? autoCompact = _Undefined,
    Object? draft = _Undefined,
    DateTime? draftAt = const _isc.$UndefinedDateTime(),
    int? draftVersion,
    Object? model = _Undefined,
    Object? effort = _Undefined,
    Object? permissionMode = _Undefined,
    bool? launchKept,
    Object? skillsHash = _Undefined,
    DateTime? seenAt = const _isc.$UndefinedDateTime(),
    List<_ib7n3y56.StagedMessage>? staged =
        const _isc.$UndefinedList<_ib7n3y56.StagedMessage>(),
    Object? subscriptionId = _Undefined,
    DateTime? pinnedAt = const _isc.$UndefinedDateTime(),
    Object? pinnedBy = _Undefined,
    DateTime? subscriptionPickedAt = const _isc.$UndefinedDateTime(),
  }) {
    return Chat(
      id: id is int? ? id : this.id,
      agentKind: agentKind ?? this.agentKind,
      cwd: cwd ?? this.cwd,
      createdAt: createdAt ?? this.createdAt,
      avatarSeed: avatarSeed ?? this.avatarSeed,
      name: name is String? ? name : this.name,
      sessionId: sessionId is String? ? sessionId : this.sessionId,
      role: role is String? ? role : this.role,
      coordinatorChatId: coordinatorChatId is int?
          ? coordinatorChatId
          : this.coordinatorChatId,
      memberName: memberName is String? ? memberName : this.memberName,
      projectId: projectId is int? ? projectId : this.projectId,
      autoCompact: autoCompact is bool? ? autoCompact : this.autoCompact,
      draft: draft is String? ? draft : this.draft,
      draftAt: draftAt is _isc.UndefinedSentinel ? this.draftAt : draftAt,
      draftVersion: draftVersion ?? this.draftVersion,
      model: model is String? ? model : this.model,
      effort: effort is String? ? effort : this.effort,
      permissionMode: permissionMode is String?
          ? permissionMode
          : this.permissionMode,
      launchKept: launchKept ?? this.launchKept,
      skillsHash: skillsHash is String? ? skillsHash : this.skillsHash,
      seenAt: seenAt is _isc.UndefinedSentinel ? this.seenAt : seenAt,
      staged: staged is _isc.UndefinedSentinel
          ? this.staged?.map((e0) => e0.copyWith()).toList()
          : staged,
      subscriptionId: subscriptionId is int?
          ? subscriptionId
          : this.subscriptionId,
      pinnedAt: pinnedAt is _isc.UndefinedSentinel ? this.pinnedAt : pinnedAt,
      pinnedBy: pinnedBy is String? ? pinnedBy : this.pinnedBy,
      subscriptionPickedAt: subscriptionPickedAt is _isc.UndefinedSentinel
          ? this.subscriptionPickedAt
          : subscriptionPickedAt,
    );
  }
}
