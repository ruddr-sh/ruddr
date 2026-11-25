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
import '../agents/coming_in.dart' as _i9s76aw9;
import '../chats/interruption.dart' as _ihnyul6m;
import '../chats/staged_message.dart' as _ib7n3y56;
import '../chats/taken_role.dart' as _ip9uheh9;

/// A chat: one agent's conversation (SPEC §6). Its content stays in the
/// agent's transcripts; the row holds pointers only.
abstract class Chat
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  Chat._({
    this.id,
    required this.agentKind,
    required this.cwd,
    this.hcAddress,
    required this.createdAt,
    this.endedAt,
    String? avatarSeed,
    this.name,
    this.sessionId,
    bool? launchUnanswered,
    this.role,
    this.coordinatorChatId,
    this.memberName,
    this.projectId,
    this.autoCompact,
    bool? pausing,
    this.pausedAt,
    bool? resuming,
    this.draft,
    this.draftAt,
    int? draftVersion,
    this.model,
    this.effort,
    this.permissionMode,
    bool? launchKept,
    bool? relaunching,
    this.skillsHash,
    this.seenAt,
    this.pickModel,
    this.pickEffort,
    bool? inPauseAll,
    this.comingIn,
    bool? freshing,
    this.archivedAt,
    this.staged,
    this.takesRole,
    this.interruption,
    this.pauseMarkBy,
    bool? pauseMarkOwed,
  }) : avatarSeed = avatarSeed ?? 'chat',
       launchUnanswered = launchUnanswered ?? false,
       pausing = pausing ?? false,
       resuming = resuming ?? false,
       draftVersion = draftVersion ?? 0,
       launchKept = launchKept ?? false,
       relaunching = relaunching ?? false,
       inPauseAll = inPauseAll ?? false,
       freshing = freshing ?? false,
       pauseMarkOwed = pauseMarkOwed ?? false;

  factory Chat({
    int? id,
    required _i36msw6e.AgentKind agentKind,
    required String cwd,
    String? hcAddress,
    required DateTime createdAt,
    DateTime? endedAt,
    String? avatarSeed,
    String? name,
    String? sessionId,
    bool? launchUnanswered,
    String? role,
    int? coordinatorChatId,
    String? memberName,
    int? projectId,
    bool? autoCompact,
    bool? pausing,
    DateTime? pausedAt,
    bool? resuming,
    String? draft,
    DateTime? draftAt,
    int? draftVersion,
    String? model,
    String? effort,
    String? permissionMode,
    bool? launchKept,
    bool? relaunching,
    String? skillsHash,
    DateTime? seenAt,
    String? pickModel,
    String? pickEffort,
    bool? inPauseAll,
    _i9s76aw9.ComingIn? comingIn,
    bool? freshing,
    DateTime? archivedAt,
    List<_ib7n3y56.StagedMessage>? staged,
    _ip9uheh9.TakenRole? takesRole,
    _ihnyul6m.Interruption? interruption,
    String? pauseMarkBy,
    bool? pauseMarkOwed,
  }) = _ChatImpl;

  factory Chat.fromJson(Map<String, dynamic> jsonSerialization) {
    return Chat(
      id: jsonSerialization['id'] as int?,
      agentKind: _i36msw6e.AgentKind.fromJson(
        (jsonSerialization['agentKind'] as String),
      ),
      cwd: jsonSerialization['cwd'] as String,
      hcAddress: jsonSerialization['hcAddress'] as String?,
      createdAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['createdAt'],
      ),
      endedAt: jsonSerialization['endedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['endedAt']),
      avatarSeed: jsonSerialization['avatarSeed'] as String?,
      name: jsonSerialization['name'] as String?,
      sessionId: jsonSerialization['sessionId'] as String?,
      launchUnanswered: jsonSerialization['launchUnanswered'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(
              jsonSerialization['launchUnanswered'],
            ),
      role: jsonSerialization['role'] as String?,
      coordinatorChatId: jsonSerialization['coordinatorChatId'] as int?,
      memberName: jsonSerialization['memberName'] as String?,
      projectId: jsonSerialization['projectId'] as int?,
      autoCompact: jsonSerialization['autoCompact'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['autoCompact']),
      pausing: jsonSerialization['pausing'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['pausing']),
      pausedAt: jsonSerialization['pausedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['pausedAt']),
      resuming: jsonSerialization['resuming'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['resuming']),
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
      relaunching: jsonSerialization['relaunching'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['relaunching']),
      skillsHash: jsonSerialization['skillsHash'] as String?,
      seenAt: jsonSerialization['seenAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['seenAt']),
      pickModel: jsonSerialization['pickModel'] as String?,
      pickEffort: jsonSerialization['pickEffort'] as String?,
      inPauseAll: jsonSerialization['inPauseAll'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['inPauseAll']),
      comingIn: jsonSerialization['comingIn'] == null
          ? null
          : _i9s76aw9.ComingIn.fromJson(
              (jsonSerialization['comingIn'] as String),
            ),
      freshing: jsonSerialization['freshing'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['freshing']),
      archivedAt: jsonSerialization['archivedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['archivedAt'],
            ),
      staged: jsonSerialization['staged'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_ib7n3y56.StagedMessage>>(
              jsonSerialization['staged'],
            ),
      takesRole: jsonSerialization['takesRole'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ip9uheh9.TakenRole>(
              jsonSerialization['takesRole'],
            ),
      interruption: jsonSerialization['interruption'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ihnyul6m.Interruption>(
              jsonSerialization['interruption'],
            ),
      pauseMarkBy: jsonSerialization['pauseMarkBy'] as String?,
      pauseMarkOwed: jsonSerialization['pauseMarkOwed'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['pauseMarkOwed']),
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  _i36msw6e.AgentKind agentKind;

  String cwd;

  /// The hc address of its agent's terminal, once launched.
  String? hcAddress;

  DateTime createdAt;

  /// When its agent's terminal ended: finished, or gone from hc.
  DateTime? endedAt;

  /// The seed its avatar is drawn from (SPEC §6; shell.md, Avatars): the
  /// app's, or one the server drew at launch. A chat from before seeds were
  /// kept has `chat <id>`, the seed the app drew it with then (the
  /// migration's UPDATE). SQLite adds a column in place only with a default,
  /// so it has one; a launch always sets the seed.
  String avatarSeed;

  /// Your name for it (SPEC §19, chats.rename), which the rail shows over
  /// its agent's titles; null shows the latest title. A session brought in
  /// takes the name you typed in Bring in, else none when its agent titled
  /// it, else its first message (SPEC §8.5, S197).
  String? name;

  /// The session it brings in (SPEC §8.5), or resumes once paused (§21):
  /// Claude's session id or Codex's thread id. The chat holds it from the
  /// request on, or from its pause, until it ends without its agent having
  /// run.
  String? sessionId;

  /// Whether hc has yet to answer the launch of the agent that brings
  /// [sessionId] in (SPEC §8.5): set before `terminal.run`, and cleared by
  /// hc's answer or by its terminal joining the chat. While it is set the
  /// chat holds the session, whatever its end and across restarts, since
  /// hc may still run it.
  bool launchUnanswered;

  /// The role its agent runs in (SPEC §19), or null for none: the one it
  /// started in, or took since ([takesRole], S133).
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

  /// Whether its agent is pausing (SPEC §21): set, with [sessionId], before
  /// its terminal is killed, so a restart finds it paused, never ended.
  bool pausing;

  /// When its agent paused (SPEC §21): its terminal gone, its session kept
  /// in [sessionId] to resume. Cleared once the resumed agent joins it.
  DateTime? pausedAt;

  /// Whether its agent's resume is under way (SPEC §21, Resume runs once):
  /// set before `terminal.run`, cleared when a terminal joins the chat.
  /// While it stands, a second resume, or the server or its connection
  /// coming back, replays it as a bring-in does (§8.5).
  bool resuming;

  /// What you're writing in its composer (SPEC §6): the last write from
  /// any device, null once it is cleared. A chat's stream sends it as a
  /// ChatDraft.
  String? draft;

  /// When the server stored the last write or clear of [draft], or the
  /// last change of [staged], by its own clock; null for a chat never
  /// written to.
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

  /// Whether its agent is being relaunched under the launch as it is now
  /// (SPEC §8.6): set, with [pausing], before its agent ends, and cleared
  /// only once its agent is back, so a restart or an hc that refuses or
  /// loses the resume resumes it at the next start or when hc is back,
  /// never leaving it paused. Its end records no pause.
  bool relaunching;

  /// A Codex chat's: the hash of the skills' text its session holds (S45;
  /// CodexSkills.hashOf), set at a fresh launch, which gives them in its
  /// developer instructions, and once hc takes them typed in. A session
  /// whose hash isn't the skills' now is owed them, typed once its agent is
  /// ready, as Codex's resume keeps a session's first instructions. Null
  /// for none, and for a Claude chat, whose plugins load at every launch.
  String? skillsHash;

  /// When you last saw it (S82; chats.seen): the server's clock as the
  /// app showed it, or stopped showing it, on any device, in UTC; null
  /// for a chat never seen.
  DateTime? seenAt;

  /// What you picked for its agent to run on (S85; picker.md, p9 D): the
  /// model's id as its agent takes it (`claude-opus-5-5`, `gpt-6.1-terra`),
  /// and the effort. It waits for the agent's idle moment, where the server
  /// types it into the session, compacted first, or for its resume, whose
  /// command takes it; then it goes, and [model] and [effort] say what the
  /// session runs. Null for none.
  String? pickModel;

  String? pickEffort;

  /// Whether Pause all holds it (SPEC §21; shell.md, A handbrake): set as
  /// Pause all starts, for each chat whose agent runs then, and kept while
  /// it pauses and once it's paused; cleared as Resume all or Cancel is
  /// pulled, for every chat it holds at once (S161, rule B), and once its
  /// agent is back by its own Resume or your message. A restart pauses
  /// each live agent whose chat it holds while its Pause all's step is
  /// owed ([pauseMarkOwed]). Another agent's message to it waits and wakes
  /// nobody.
  bool inPauseAll;

  /// How its session, brought in, is coming (S100; SPEC §8.5): it waits
  /// where it runs, its agent stopped there once idle or once its turn
  /// ends, a Codex thread until no other process holds it, a member
  /// until its coordinator's agent is in; cleared once its agent is in,
  /// or when it didn't come in. A restart takes each wait up again.
  _i9s76aw9.ComingIn? comingIn;

  /// Whether Start fresh runs for it (S101; agents.md, Start fresh): set
  /// as it starts, its agent marked relaunching and ended if it runs, and
  /// cleared once the new session's agent is in, which then starts from
  /// its role's instructions alone. A restart takes it up again.
  bool freshing;

  /// When you archived it (S101; agents.md, Archived chats): its agent
  /// paused as Pause pauses it, a coordinator's members with it, and the
  /// chat at the list's foot; null once reopened, and for every other
  /// chat.
  DateTime? archivedAt;

  /// The messages you staged in it (S118), the newest first, each set
  /// aside from its composer until you bring it back or discard it; null
  /// for none. Written with [draft], in the same row write. Last, as a
  /// migration adds its column.
  List<_ib7n3y56.StagedMessage>? staged;

  /// The role it takes at its agent's next launch (S133), given after the
  /// chat was made: a running agent relaunches for it at its next idle
  /// moment, a paused one takes it as it resumes. Cleared once that
  /// launch is in, [role] naming it from then; null for none waiting. A
  /// restart takes it up again. Last but one, as a migration adds its
  /// column.
  _ip9uheh9.TakenRole? takesRole;

  /// Its agent's turn that ended short on a cause Ruddr resumes (S146;
  /// AutoResume): written as it ends, as each resume goes in and as Ruddr
  /// plans the next, and cleared once a later turn gets through, or the
  /// chat is paused, archived or ended. A restart takes it up again. Null
  /// for none. Last but two, as a migration adds its column.
  _ihnyul6m.Interruption? interruption;

  /// The operation that owns its pause mark (S161, rule B), as
  /// `<kind>:<id>`, the kind `pause-all`, `resume-all`, `pause` or
  /// `resume`: the latest Pause all or Resume all that set or cleared
  /// [inPauseAll], or the latest pause or resume of this chat alone.
  /// Each step of an operation acts only while it owns the mark. Null
  /// before any. Last but two, as a migration adds its column.
  String? pauseMarkBy;

  /// Whether [pauseMarkBy]'s step for this chat is still owed: from the
  /// operation taking the mark until the chat is paused, or resumed with
  /// its terminal adopted or replayed, or its step called off or failed
  /// for good. A restart takes each owed step up again, and only those.
  /// Last but one, as a migration adds its column.
  bool pauseMarkOwed;

  /// Returns a shallow copy of this [Chat]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  Chat copyWith({
    int? id,
    _i36msw6e.AgentKind? agentKind,
    String? cwd,
    String? hcAddress,
    DateTime? createdAt,
    DateTime? endedAt = const _isc.$UndefinedDateTime(),
    String? avatarSeed,
    String? name,
    String? sessionId,
    bool? launchUnanswered,
    String? role,
    int? coordinatorChatId,
    String? memberName,
    int? projectId,
    bool? autoCompact,
    bool? pausing,
    DateTime? pausedAt = const _isc.$UndefinedDateTime(),
    bool? resuming,
    String? draft,
    DateTime? draftAt = const _isc.$UndefinedDateTime(),
    int? draftVersion,
    String? model,
    String? effort,
    String? permissionMode,
    bool? launchKept,
    bool? relaunching,
    String? skillsHash,
    DateTime? seenAt = const _isc.$UndefinedDateTime(),
    String? pickModel,
    String? pickEffort,
    bool? inPauseAll,
    _i9s76aw9.ComingIn? comingIn,
    bool? freshing,
    DateTime? archivedAt = const _isc.$UndefinedDateTime(),
    List<_ib7n3y56.StagedMessage>? staged =
        const _isc.$UndefinedList<_ib7n3y56.StagedMessage>(),
    _ip9uheh9.TakenRole? takesRole = const _UndefinedChat$takesRole(),
    _ihnyul6m.Interruption? interruption = const _UndefinedChat$interruption(),
    String? pauseMarkBy,
    bool? pauseMarkOwed,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'Chat',
      if (id != null) 'id': id,
      'agentKind': agentKind.toJson(),
      'cwd': cwd,
      if (hcAddress != null) 'hcAddress': hcAddress,
      'createdAt': createdAt.toJson(),
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
      'avatarSeed': avatarSeed,
      if (name != null) 'name': name,
      if (sessionId != null) 'sessionId': sessionId,
      'launchUnanswered': launchUnanswered,
      if (role != null) 'role': role,
      if (coordinatorChatId != null) 'coordinatorChatId': coordinatorChatId,
      if (memberName != null) 'memberName': memberName,
      if (projectId != null) 'projectId': projectId,
      if (autoCompact != null) 'autoCompact': autoCompact,
      'pausing': pausing,
      if (pausedAt != null) 'pausedAt': pausedAt?.toJson(),
      'resuming': resuming,
      if (draft != null) 'draft': draft,
      if (draftAt != null) 'draftAt': draftAt?.toJson(),
      'draftVersion': draftVersion,
      if (model != null) 'model': model,
      if (effort != null) 'effort': effort,
      if (permissionMode != null) 'permissionMode': permissionMode,
      'launchKept': launchKept,
      'relaunching': relaunching,
      if (skillsHash != null) 'skillsHash': skillsHash,
      if (seenAt != null) 'seenAt': seenAt?.toJson(),
      if (pickModel != null) 'pickModel': pickModel,
      if (pickEffort != null) 'pickEffort': pickEffort,
      'inPauseAll': inPauseAll,
      if (comingIn != null) 'comingIn': comingIn?.toJson(),
      'freshing': freshing,
      if (archivedAt != null) 'archivedAt': archivedAt?.toJson(),
      if (staged != null)
        'staged': staged?.toJson(valueToJson: (v) => v.toJson()),
      if (takesRole != null) 'takesRole': takesRole?.toJson(),
      if (interruption != null) 'interruption': interruption?.toJson(),
      if (pauseMarkBy != null) 'pauseMarkBy': pauseMarkBy,
      'pauseMarkOwed': pauseMarkOwed,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'Chat',
      if (id != null) 'id': id,
      'agentKind': agentKind.toJson(),
      'cwd': cwd,
      if (hcAddress != null) 'hcAddress': hcAddress,
      'createdAt': createdAt.toJson(),
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
      'avatarSeed': avatarSeed,
      if (name != null) 'name': name,
      if (sessionId != null) 'sessionId': sessionId,
      'launchUnanswered': launchUnanswered,
      if (role != null) 'role': role,
      if (coordinatorChatId != null) 'coordinatorChatId': coordinatorChatId,
      if (memberName != null) 'memberName': memberName,
      if (projectId != null) 'projectId': projectId,
      if (autoCompact != null) 'autoCompact': autoCompact,
      'pausing': pausing,
      if (pausedAt != null) 'pausedAt': pausedAt?.toJson(),
      'resuming': resuming,
      if (draft != null) 'draft': draft,
      if (draftAt != null) 'draftAt': draftAt?.toJson(),
      'draftVersion': draftVersion,
      if (model != null) 'model': model,
      if (effort != null) 'effort': effort,
      if (permissionMode != null) 'permissionMode': permissionMode,
      'launchKept': launchKept,
      'relaunching': relaunching,
      if (skillsHash != null) 'skillsHash': skillsHash,
      if (seenAt != null) 'seenAt': seenAt?.toJson(),
      if (pickModel != null) 'pickModel': pickModel,
      if (pickEffort != null) 'pickEffort': pickEffort,
      'inPauseAll': inPauseAll,
      if (comingIn != null) 'comingIn': comingIn?.toJson(),
      'freshing': freshing,
      if (archivedAt != null) 'archivedAt': archivedAt?.toJson(),
      if (staged != null)
        'staged': staged?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (takesRole != null) 'takesRole': takesRole?.toJsonForProtocol(),
      if (interruption != null)
        'interruption': interruption?.toJsonForProtocol(),
      if (pauseMarkBy != null) 'pauseMarkBy': pauseMarkBy,
      'pauseMarkOwed': pauseMarkOwed,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedChat$takesRole extends _isc.UndefinedSentinel
    implements _ip9uheh9.TakenRole {
  const _UndefinedChat$takesRole();
}

class _UndefinedChat$interruption extends _isc.UndefinedSentinel
    implements _ihnyul6m.Interruption {
  const _UndefinedChat$interruption();
}

class _ChatImpl extends Chat {
  _ChatImpl({
    int? id,
    required _i36msw6e.AgentKind agentKind,
    required String cwd,
    String? hcAddress,
    required DateTime createdAt,
    DateTime? endedAt,
    String? avatarSeed,
    String? name,
    String? sessionId,
    bool? launchUnanswered,
    String? role,
    int? coordinatorChatId,
    String? memberName,
    int? projectId,
    bool? autoCompact,
    bool? pausing,
    DateTime? pausedAt,
    bool? resuming,
    String? draft,
    DateTime? draftAt,
    int? draftVersion,
    String? model,
    String? effort,
    String? permissionMode,
    bool? launchKept,
    bool? relaunching,
    String? skillsHash,
    DateTime? seenAt,
    String? pickModel,
    String? pickEffort,
    bool? inPauseAll,
    _i9s76aw9.ComingIn? comingIn,
    bool? freshing,
    DateTime? archivedAt,
    List<_ib7n3y56.StagedMessage>? staged,
    _ip9uheh9.TakenRole? takesRole,
    _ihnyul6m.Interruption? interruption,
    String? pauseMarkBy,
    bool? pauseMarkOwed,
  }) : super._(
         id: id,
         agentKind: agentKind,
         cwd: cwd,
         hcAddress: hcAddress,
         createdAt: createdAt,
         endedAt: endedAt,
         avatarSeed: avatarSeed,
         name: name,
         sessionId: sessionId,
         launchUnanswered: launchUnanswered,
         role: role,
         coordinatorChatId: coordinatorChatId,
         memberName: memberName,
         projectId: projectId,
         autoCompact: autoCompact,
         pausing: pausing,
         pausedAt: pausedAt,
         resuming: resuming,
         draft: draft,
         draftAt: draftAt,
         draftVersion: draftVersion,
         model: model,
         effort: effort,
         permissionMode: permissionMode,
         launchKept: launchKept,
         relaunching: relaunching,
         skillsHash: skillsHash,
         seenAt: seenAt,
         pickModel: pickModel,
         pickEffort: pickEffort,
         inPauseAll: inPauseAll,
         comingIn: comingIn,
         freshing: freshing,
         archivedAt: archivedAt,
         staged: staged,
         takesRole: takesRole,
         interruption: interruption,
         pauseMarkBy: pauseMarkBy,
         pauseMarkOwed: pauseMarkOwed,
       );

  /// Returns a shallow copy of this [Chat]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  Chat copyWith({
    Object? id = _Undefined,
    _i36msw6e.AgentKind? agentKind,
    String? cwd,
    Object? hcAddress = _Undefined,
    DateTime? createdAt,
    DateTime? endedAt = const _isc.$UndefinedDateTime(),
    String? avatarSeed,
    Object? name = _Undefined,
    Object? sessionId = _Undefined,
    bool? launchUnanswered,
    Object? role = _Undefined,
    Object? coordinatorChatId = _Undefined,
    Object? memberName = _Undefined,
    Object? projectId = _Undefined,
    Object? autoCompact = _Undefined,
    bool? pausing,
    DateTime? pausedAt = const _isc.$UndefinedDateTime(),
    bool? resuming,
    Object? draft = _Undefined,
    DateTime? draftAt = const _isc.$UndefinedDateTime(),
    int? draftVersion,
    Object? model = _Undefined,
    Object? effort = _Undefined,
    Object? permissionMode = _Undefined,
    bool? launchKept,
    bool? relaunching,
    Object? skillsHash = _Undefined,
    DateTime? seenAt = const _isc.$UndefinedDateTime(),
    Object? pickModel = _Undefined,
    Object? pickEffort = _Undefined,
    bool? inPauseAll,
    Object? comingIn = _Undefined,
    bool? freshing,
    DateTime? archivedAt = const _isc.$UndefinedDateTime(),
    List<_ib7n3y56.StagedMessage>? staged =
        const _isc.$UndefinedList<_ib7n3y56.StagedMessage>(),
    _ip9uheh9.TakenRole? takesRole = const _UndefinedChat$takesRole(),
    _ihnyul6m.Interruption? interruption = const _UndefinedChat$interruption(),
    Object? pauseMarkBy = _Undefined,
    bool? pauseMarkOwed,
  }) {
    return Chat(
      id: id is int? ? id : this.id,
      agentKind: agentKind ?? this.agentKind,
      cwd: cwd ?? this.cwd,
      hcAddress: hcAddress is String? ? hcAddress : this.hcAddress,
      createdAt: createdAt ?? this.createdAt,
      endedAt: endedAt is _isc.UndefinedSentinel ? this.endedAt : endedAt,
      avatarSeed: avatarSeed ?? this.avatarSeed,
      name: name is String? ? name : this.name,
      sessionId: sessionId is String? ? sessionId : this.sessionId,
      launchUnanswered: launchUnanswered ?? this.launchUnanswered,
      role: role is String? ? role : this.role,
      coordinatorChatId: coordinatorChatId is int?
          ? coordinatorChatId
          : this.coordinatorChatId,
      memberName: memberName is String? ? memberName : this.memberName,
      projectId: projectId is int? ? projectId : this.projectId,
      autoCompact: autoCompact is bool? ? autoCompact : this.autoCompact,
      pausing: pausing ?? this.pausing,
      pausedAt: pausedAt is _isc.UndefinedSentinel ? this.pausedAt : pausedAt,
      resuming: resuming ?? this.resuming,
      draft: draft is String? ? draft : this.draft,
      draftAt: draftAt is _isc.UndefinedSentinel ? this.draftAt : draftAt,
      draftVersion: draftVersion ?? this.draftVersion,
      model: model is String? ? model : this.model,
      effort: effort is String? ? effort : this.effort,
      permissionMode: permissionMode is String?
          ? permissionMode
          : this.permissionMode,
      launchKept: launchKept ?? this.launchKept,
      relaunching: relaunching ?? this.relaunching,
      skillsHash: skillsHash is String? ? skillsHash : this.skillsHash,
      seenAt: seenAt is _isc.UndefinedSentinel ? this.seenAt : seenAt,
      pickModel: pickModel is String? ? pickModel : this.pickModel,
      pickEffort: pickEffort is String? ? pickEffort : this.pickEffort,
      inPauseAll: inPauseAll ?? this.inPauseAll,
      comingIn: comingIn is _i9s76aw9.ComingIn? ? comingIn : this.comingIn,
      freshing: freshing ?? this.freshing,
      archivedAt: archivedAt is _isc.UndefinedSentinel
          ? this.archivedAt
          : archivedAt,
      staged: staged is _isc.UndefinedSentinel
          ? this.staged?.map((e0) => e0.copyWith()).toList()
          : staged,
      takesRole: takesRole is _isc.UndefinedSentinel
          ? this.takesRole?.copyWith()
          : takesRole,
      interruption: interruption is _isc.UndefinedSentinel
          ? this.interruption?.copyWith()
          : interruption,
      pauseMarkBy: pauseMarkBy is String? ? pauseMarkBy : this.pauseMarkBy,
      pauseMarkOwed: pauseMarkOwed ?? this.pauseMarkOwed,
    );
  }
}
