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
import '../agents/agent_kind.dart' as _i36msw6e;
import '../agents/coming_in.dart' as _i9s76aw9;
import '../agents/held_dequeue.dart' as _iu7lobw4;
import '../chats/interruption.dart' as _ihnyul6m;
import '../chats/staged_message.dart' as _ib7n3y56;
import '../chats/taken_role.dart' as _ip9uheh9;

/// A chat: one agent's conversation (SPEC §6). Its content stays in the
/// agent's transcripts; the row holds pointers only.
abstract class Chat implements _is.TableRow<int?>, _is.ProtocolSerialization {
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
    this.roleBody,
    this.coordinatorChatId,
    this.memberName,
    this.tokenHash,
    this.tokenSecret,
    this.projectId,
    this.autoCompact,
    bool? pausing,
    this.pausedAt,
    bool? resuming,
    this.heldLineId,
    this.heldDequeues,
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
    this.answeredAt,
    this.answersReadTo,
    this.newsAt,
    this.pickModel,
    this.pickEffort,
    bool? inPauseAll,
    this.comingIn,
    this.removedLinks,
    bool? freshing,
    this.freshFrom,
    this.deletedAt,
    this.archivedAt,
    this.staged,
    this.leftOutHash,
    this.takesRole,
    this.compactsForRole,
    this.interruption,
    this.pauseMarkBy,
    bool? pauseMarkOwed,
    this.agentRecord,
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
    String? roleBody,
    int? coordinatorChatId,
    String? memberName,
    String? tokenHash,
    String? tokenSecret,
    int? projectId,
    bool? autoCompact,
    bool? pausing,
    DateTime? pausedAt,
    bool? resuming,
    String? heldLineId,
    List<_iu7lobw4.HeldDequeue>? heldDequeues,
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
    DateTime? answeredAt,
    DateTime? answersReadTo,
    DateTime? newsAt,
    String? pickModel,
    String? pickEffort,
    bool? inPauseAll,
    _i9s76aw9.ComingIn? comingIn,
    Map<String, DateTime>? removedLinks,
    bool? freshing,
    String? freshFrom,
    DateTime? deletedAt,
    DateTime? archivedAt,
    List<_ib7n3y56.StagedMessage>? staged,
    String? leftOutHash,
    _ip9uheh9.TakenRole? takesRole,
    DateTime? compactsForRole,
    _ihnyul6m.Interruption? interruption,
    String? pauseMarkBy,
    bool? pauseMarkOwed,
    String? agentRecord,
  }) = _ChatImpl;

  factory Chat.fromJson(Map<String, dynamic> jsonSerialization) {
    return Chat(
      id: jsonSerialization['id'] as int?,
      agentKind: _i36msw6e.AgentKind.fromJson(
        (jsonSerialization['agentKind'] as String),
      ),
      cwd: jsonSerialization['cwd'] as String,
      hcAddress: jsonSerialization['hcAddress'] as String?,
      createdAt: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['createdAt'],
      ),
      endedAt: jsonSerialization['endedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['endedAt']),
      avatarSeed: jsonSerialization['avatarSeed'] as String?,
      name: jsonSerialization['name'] as String?,
      sessionId: jsonSerialization['sessionId'] as String?,
      launchUnanswered: jsonSerialization['launchUnanswered'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(
              jsonSerialization['launchUnanswered'],
            ),
      role: jsonSerialization['role'] as String?,
      roleBody: jsonSerialization['roleBody'] as String?,
      coordinatorChatId: jsonSerialization['coordinatorChatId'] as int?,
      memberName: jsonSerialization['memberName'] as String?,
      tokenHash: jsonSerialization['tokenHash'] as String?,
      tokenSecret: jsonSerialization['tokenSecret'] as String?,
      projectId: jsonSerialization['projectId'] as int?,
      autoCompact: jsonSerialization['autoCompact'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['autoCompact']),
      pausing: jsonSerialization['pausing'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['pausing']),
      pausedAt: jsonSerialization['pausedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['pausedAt']),
      resuming: jsonSerialization['resuming'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['resuming']),
      heldLineId: jsonSerialization['heldLineId'] as String?,
      heldDequeues: jsonSerialization['heldDequeues'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_iu7lobw4.HeldDequeue>>(
              jsonSerialization['heldDequeues'],
            ),
      draft: jsonSerialization['draft'] as String?,
      draftAt: jsonSerialization['draftAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['draftAt']),
      draftVersion: jsonSerialization['draftVersion'] as int?,
      model: jsonSerialization['model'] as String?,
      effort: jsonSerialization['effort'] as String?,
      permissionMode: jsonSerialization['permissionMode'] as String?,
      launchKept: jsonSerialization['launchKept'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['launchKept']),
      relaunching: jsonSerialization['relaunching'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['relaunching']),
      skillsHash: jsonSerialization['skillsHash'] as String?,
      seenAt: jsonSerialization['seenAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['seenAt']),
      answeredAt: jsonSerialization['answeredAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['answeredAt']),
      answersReadTo: jsonSerialization['answersReadTo'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['answersReadTo'],
            ),
      newsAt: jsonSerialization['newsAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['newsAt']),
      pickModel: jsonSerialization['pickModel'] as String?,
      pickEffort: jsonSerialization['pickEffort'] as String?,
      inPauseAll: jsonSerialization['inPauseAll'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['inPauseAll']),
      comingIn: jsonSerialization['comingIn'] == null
          ? null
          : _i9s76aw9.ComingIn.fromJson(
              (jsonSerialization['comingIn'] as String),
            ),
      removedLinks: jsonSerialization['removedLinks'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<Map<String, DateTime>>(
              jsonSerialization['removedLinks'],
            ),
      freshing: jsonSerialization['freshing'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['freshing']),
      freshFrom: jsonSerialization['freshFrom'] as String?,
      deletedAt: jsonSerialization['deletedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['deletedAt']),
      archivedAt: jsonSerialization['archivedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['archivedAt']),
      staged: jsonSerialization['staged'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_ib7n3y56.StagedMessage>>(
              jsonSerialization['staged'],
            ),
      leftOutHash: jsonSerialization['leftOutHash'] as String?,
      takesRole: jsonSerialization['takesRole'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_ip9uheh9.TakenRole>(
              jsonSerialization['takesRole'],
            ),
      compactsForRole: jsonSerialization['compactsForRole'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['compactsForRole'],
            ),
      interruption: jsonSerialization['interruption'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_ihnyul6m.Interruption>(
              jsonSerialization['interruption'],
            ),
      pauseMarkBy: jsonSerialization['pauseMarkBy'] as String?,
      pauseMarkOwed: jsonSerialization['pauseMarkOwed'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['pauseMarkOwed']),
      agentRecord: jsonSerialization['agentRecord'] as String?,
    );
  }

  static final t = ChatTable();

  static const db = ChatRepository._();

  @override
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

  /// The role's body its agent gets as its own instructions at every launch
  /// of the chat (SPEC §19), as the chat was first launched with it: the
  /// file may change after.
  String? roleBody;

  /// A member's coordinator (SPEC §19, §20): the chat whose token started
  /// it. Null for a chat no other started.
  int? coordinatorChatId;

  /// A member's name in its team, its handle there (SPEC §20): `--name`,
  /// else its role, numbered when taken. Not the chat's name.
  String? memberName;

  /// The SHA-256, in hex, of the token its latest launch gave its agent in
  /// RUDDR_TOKEN (SPEC §20): the server keeps no token itself.
  String? tokenHash;

  /// The secret its launches' tokens are made with and checked against
  /// (SPEC §20): kept from the row's insert, before its first launch, so a
  /// token holds on disk before its agent can call, whichever launch hc
  /// runs. Never sent.
  String? tokenSecret;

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

  /// The id of the transcript line that last let one of its held messages
  /// go (SPEC §21): each line lets one go, in the order they were typed, so
  /// a line up to it, read again as after a restart, lets none go.
  String? heldLineId;

  /// What Claude's queue took of its held messages, whose dequeued lines
  /// let none go (SPEC §21, HeldDequeue).
  List<_iu7lobw4.HeldDequeue>? heldDequeues;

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

  /// When its agent last answered you (S82; ChatListRow.answeredAt), as
  /// the server read its transcripts, in UTC: kept, so a start needn't
  /// read back to it. Null for none yet.
  DateTime? answeredAt;

  /// The end of the latest of its turns the server read for whether it
  /// answered you (S82), in UTC: a start reads only the turns that ended
  /// after it. Null for none yet.
  DateTime? answersReadTo;

  /// When it last had something for you (S89; ChatListRow.newsAt), in
  /// UTC: set as it's made, and moved only forward, by
  /// AgentService.news. Null for a chat from before it, which reads
  /// [answeredAt], else [createdAt], until its first news.
  DateTime? newsAt;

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

  /// The links you removed from its Pages (S103; live.md, The chat's
  /// Pages), each by its address (ChatLink.url) with when: kept off them
  /// until it goes by again after that.
  Map<String, DateTime>? removedLinks;

  /// Whether Start fresh runs for it (S101; agents.md, Start fresh): set
  /// as it starts, its agent marked relaunching and ended if it runs, and
  /// cleared once the new session's agent is in, which then starts from
  /// its role's instructions alone. A restart takes it up again.
  bool freshing;

  /// The session its latest Start fresh left (S101), which Undo resumes:
  /// kept until the next Start fresh, or Undo; null for none.
  String? freshFrom;

  /// When you deleted it (S101; agents.md, Delete): the row stays as its
  /// id's alone, with its project and folder and nothing of yours, so no
  /// later chat takes the id its kept decisions and pages name, and its
  /// images folder theirs keep. The server reads no row deleted; null for
  /// every other.
  DateTime? deletedAt;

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

  /// The hash of what its latest launch left out as its role said (S121,
  /// S124; LeftOut.hash), Claude's and Codex's, null for nothing, so a
  /// change to the role's keys relaunches it (§8.6). Kept apart from
  /// [skillsHash], so a change to the skills' text is typed into a Codex
  /// session as before, and neither reads as the other. Last, as a
  /// migration adds its column.
  String? leftOutHash;

  /// The role it takes at its agent's next launch (S133), given after the
  /// chat was made: a running agent relaunches for it at its next idle
  /// moment, a paused one takes it as it resumes. Cleared once that
  /// launch is in, [role] naming it from then; null for none waiting. A
  /// restart takes it up again. Last but one, as a migration adds its
  /// column.
  _ip9uheh9.TakenRole? takesRole;

  /// When a Codex launch that took a role it was given (S133) came in
  /// without the role's instructions, which a resumed Codex session takes
  /// only from its next compaction: what comes for its agent waits until
  /// that compaction went in (Relaunches), across a restart too. Null for
  /// none owed: a Claude's, a fresh start's, or once it went in. Last but
  /// three, as a migration adds its column.
  DateTime? compactsForRole;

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

  /// Its agent's record (S156, S167; AgentMachine), as JSON: the records
  /// its state's columns give ([AgentMachine.recordOf]), whose projection
  /// ([AgentMachine.rowOf]) they are. Written with them, in the same row
  /// write, by every write of them (AgentRows); null only for a row
  /// deleted, or from before it until the server's start fills it. Last,
  /// as a migration adds its column.
  String? agentRecord;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [Chat]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  Chat copyWith({
    int? id,
    _i36msw6e.AgentKind? agentKind,
    String? cwd,
    String? hcAddress,
    DateTime? createdAt,
    DateTime? endedAt = const _is.$UndefinedDateTime(),
    String? avatarSeed,
    String? name,
    String? sessionId,
    bool? launchUnanswered,
    String? role,
    String? roleBody,
    int? coordinatorChatId,
    String? memberName,
    String? tokenHash,
    String? tokenSecret,
    int? projectId,
    bool? autoCompact,
    bool? pausing,
    DateTime? pausedAt = const _is.$UndefinedDateTime(),
    bool? resuming,
    String? heldLineId,
    List<_iu7lobw4.HeldDequeue>? heldDequeues =
        const _is.$UndefinedList<_iu7lobw4.HeldDequeue>(),
    String? draft,
    DateTime? draftAt = const _is.$UndefinedDateTime(),
    int? draftVersion,
    String? model,
    String? effort,
    String? permissionMode,
    bool? launchKept,
    bool? relaunching,
    String? skillsHash,
    DateTime? seenAt = const _is.$UndefinedDateTime(),
    DateTime? answeredAt = const _is.$UndefinedDateTime(),
    DateTime? answersReadTo = const _is.$UndefinedDateTime(),
    DateTime? newsAt = const _is.$UndefinedDateTime(),
    String? pickModel,
    String? pickEffort,
    bool? inPauseAll,
    _i9s76aw9.ComingIn? comingIn,
    Map<String, DateTime>? removedLinks =
        const _is.$UndefinedMap<String, DateTime>(),
    bool? freshing,
    String? freshFrom,
    DateTime? deletedAt = const _is.$UndefinedDateTime(),
    DateTime? archivedAt = const _is.$UndefinedDateTime(),
    List<_ib7n3y56.StagedMessage>? staged =
        const _is.$UndefinedList<_ib7n3y56.StagedMessage>(),
    String? leftOutHash,
    _ip9uheh9.TakenRole? takesRole = const _UndefinedChat$takesRole(),
    DateTime? compactsForRole = const _is.$UndefinedDateTime(),
    _ihnyul6m.Interruption? interruption = const _UndefinedChat$interruption(),
    String? pauseMarkBy,
    bool? pauseMarkOwed,
    String? agentRecord,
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
      if (roleBody != null) 'roleBody': roleBody,
      if (coordinatorChatId != null) 'coordinatorChatId': coordinatorChatId,
      if (memberName != null) 'memberName': memberName,
      if (tokenHash != null) 'tokenHash': tokenHash,
      if (tokenSecret != null) 'tokenSecret': tokenSecret,
      if (projectId != null) 'projectId': projectId,
      if (autoCompact != null) 'autoCompact': autoCompact,
      'pausing': pausing,
      if (pausedAt != null) 'pausedAt': pausedAt?.toJson(),
      'resuming': resuming,
      if (heldLineId != null) 'heldLineId': heldLineId,
      if (heldDequeues != null)
        'heldDequeues': heldDequeues?.toJson(valueToJson: (v) => v.toJson()),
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
      if (answeredAt != null) 'answeredAt': answeredAt?.toJson(),
      if (answersReadTo != null) 'answersReadTo': answersReadTo?.toJson(),
      if (newsAt != null) 'newsAt': newsAt?.toJson(),
      if (pickModel != null) 'pickModel': pickModel,
      if (pickEffort != null) 'pickEffort': pickEffort,
      'inPauseAll': inPauseAll,
      if (comingIn != null) 'comingIn': comingIn?.toJson(),
      if (removedLinks != null)
        'removedLinks': removedLinks?.toJson(valueToJson: (v) => v.toJson()),
      'freshing': freshing,
      if (freshFrom != null) 'freshFrom': freshFrom,
      if (deletedAt != null) 'deletedAt': deletedAt?.toJson(),
      if (archivedAt != null) 'archivedAt': archivedAt?.toJson(),
      if (staged != null)
        'staged': staged?.toJson(valueToJson: (v) => v.toJson()),
      if (leftOutHash != null) 'leftOutHash': leftOutHash,
      if (takesRole != null) 'takesRole': takesRole?.toJson(),
      if (compactsForRole != null) 'compactsForRole': compactsForRole?.toJson(),
      if (interruption != null) 'interruption': interruption?.toJson(),
      if (pauseMarkBy != null) 'pauseMarkBy': pauseMarkBy,
      'pauseMarkOwed': pauseMarkOwed,
      if (agentRecord != null) 'agentRecord': agentRecord,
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

  static ChatInclude include() {
    return ChatInclude._();
  }

  static ChatIncludeList includeList({
    _is.WhereExpressionBuilder<ChatTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatTable>? orderBy,
    _is.OrderByListBuilder<ChatTable>? orderByList,
    ChatInclude? include,
  }) {
    return ChatIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(Chat.t),
      orderByList: orderByList?.call(Chat.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedChat$takesRole extends _is.UndefinedSentinel
    implements _ip9uheh9.TakenRole {
  const _UndefinedChat$takesRole();
}

class _UndefinedChat$interruption extends _is.UndefinedSentinel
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
    String? roleBody,
    int? coordinatorChatId,
    String? memberName,
    String? tokenHash,
    String? tokenSecret,
    int? projectId,
    bool? autoCompact,
    bool? pausing,
    DateTime? pausedAt,
    bool? resuming,
    String? heldLineId,
    List<_iu7lobw4.HeldDequeue>? heldDequeues,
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
    DateTime? answeredAt,
    DateTime? answersReadTo,
    DateTime? newsAt,
    String? pickModel,
    String? pickEffort,
    bool? inPauseAll,
    _i9s76aw9.ComingIn? comingIn,
    Map<String, DateTime>? removedLinks,
    bool? freshing,
    String? freshFrom,
    DateTime? deletedAt,
    DateTime? archivedAt,
    List<_ib7n3y56.StagedMessage>? staged,
    String? leftOutHash,
    _ip9uheh9.TakenRole? takesRole,
    DateTime? compactsForRole,
    _ihnyul6m.Interruption? interruption,
    String? pauseMarkBy,
    bool? pauseMarkOwed,
    String? agentRecord,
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
         roleBody: roleBody,
         coordinatorChatId: coordinatorChatId,
         memberName: memberName,
         tokenHash: tokenHash,
         tokenSecret: tokenSecret,
         projectId: projectId,
         autoCompact: autoCompact,
         pausing: pausing,
         pausedAt: pausedAt,
         resuming: resuming,
         heldLineId: heldLineId,
         heldDequeues: heldDequeues,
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
         answeredAt: answeredAt,
         answersReadTo: answersReadTo,
         newsAt: newsAt,
         pickModel: pickModel,
         pickEffort: pickEffort,
         inPauseAll: inPauseAll,
         comingIn: comingIn,
         removedLinks: removedLinks,
         freshing: freshing,
         freshFrom: freshFrom,
         deletedAt: deletedAt,
         archivedAt: archivedAt,
         staged: staged,
         leftOutHash: leftOutHash,
         takesRole: takesRole,
         compactsForRole: compactsForRole,
         interruption: interruption,
         pauseMarkBy: pauseMarkBy,
         pauseMarkOwed: pauseMarkOwed,
         agentRecord: agentRecord,
       );

  /// Returns a shallow copy of this [Chat]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  Chat copyWith({
    Object? id = _Undefined,
    _i36msw6e.AgentKind? agentKind,
    String? cwd,
    Object? hcAddress = _Undefined,
    DateTime? createdAt,
    DateTime? endedAt = const _is.$UndefinedDateTime(),
    String? avatarSeed,
    Object? name = _Undefined,
    Object? sessionId = _Undefined,
    bool? launchUnanswered,
    Object? role = _Undefined,
    Object? roleBody = _Undefined,
    Object? coordinatorChatId = _Undefined,
    Object? memberName = _Undefined,
    Object? tokenHash = _Undefined,
    Object? tokenSecret = _Undefined,
    Object? projectId = _Undefined,
    Object? autoCompact = _Undefined,
    bool? pausing,
    DateTime? pausedAt = const _is.$UndefinedDateTime(),
    bool? resuming,
    Object? heldLineId = _Undefined,
    List<_iu7lobw4.HeldDequeue>? heldDequeues =
        const _is.$UndefinedList<_iu7lobw4.HeldDequeue>(),
    Object? draft = _Undefined,
    DateTime? draftAt = const _is.$UndefinedDateTime(),
    int? draftVersion,
    Object? model = _Undefined,
    Object? effort = _Undefined,
    Object? permissionMode = _Undefined,
    bool? launchKept,
    bool? relaunching,
    Object? skillsHash = _Undefined,
    DateTime? seenAt = const _is.$UndefinedDateTime(),
    DateTime? answeredAt = const _is.$UndefinedDateTime(),
    DateTime? answersReadTo = const _is.$UndefinedDateTime(),
    DateTime? newsAt = const _is.$UndefinedDateTime(),
    Object? pickModel = _Undefined,
    Object? pickEffort = _Undefined,
    bool? inPauseAll,
    Object? comingIn = _Undefined,
    Map<String, DateTime>? removedLinks =
        const _is.$UndefinedMap<String, DateTime>(),
    bool? freshing,
    Object? freshFrom = _Undefined,
    DateTime? deletedAt = const _is.$UndefinedDateTime(),
    DateTime? archivedAt = const _is.$UndefinedDateTime(),
    List<_ib7n3y56.StagedMessage>? staged =
        const _is.$UndefinedList<_ib7n3y56.StagedMessage>(),
    Object? leftOutHash = _Undefined,
    _ip9uheh9.TakenRole? takesRole = const _UndefinedChat$takesRole(),
    DateTime? compactsForRole = const _is.$UndefinedDateTime(),
    _ihnyul6m.Interruption? interruption = const _UndefinedChat$interruption(),
    Object? pauseMarkBy = _Undefined,
    bool? pauseMarkOwed,
    Object? agentRecord = _Undefined,
  }) {
    return Chat(
      id: id is int? ? id : this.id,
      agentKind: agentKind ?? this.agentKind,
      cwd: cwd ?? this.cwd,
      hcAddress: hcAddress is String? ? hcAddress : this.hcAddress,
      createdAt: createdAt ?? this.createdAt,
      endedAt: endedAt is _is.UndefinedSentinel ? this.endedAt : endedAt,
      avatarSeed: avatarSeed ?? this.avatarSeed,
      name: name is String? ? name : this.name,
      sessionId: sessionId is String? ? sessionId : this.sessionId,
      launchUnanswered: launchUnanswered ?? this.launchUnanswered,
      role: role is String? ? role : this.role,
      roleBody: roleBody is String? ? roleBody : this.roleBody,
      coordinatorChatId: coordinatorChatId is int?
          ? coordinatorChatId
          : this.coordinatorChatId,
      memberName: memberName is String? ? memberName : this.memberName,
      tokenHash: tokenHash is String? ? tokenHash : this.tokenHash,
      tokenSecret: tokenSecret is String? ? tokenSecret : this.tokenSecret,
      projectId: projectId is int? ? projectId : this.projectId,
      autoCompact: autoCompact is bool? ? autoCompact : this.autoCompact,
      pausing: pausing ?? this.pausing,
      pausedAt: pausedAt is _is.UndefinedSentinel ? this.pausedAt : pausedAt,
      resuming: resuming ?? this.resuming,
      heldLineId: heldLineId is String? ? heldLineId : this.heldLineId,
      heldDequeues: heldDequeues is _is.UndefinedSentinel
          ? this.heldDequeues?.map((e0) => e0.copyWith()).toList()
          : heldDequeues,
      draft: draft is String? ? draft : this.draft,
      draftAt: draftAt is _is.UndefinedSentinel ? this.draftAt : draftAt,
      draftVersion: draftVersion ?? this.draftVersion,
      model: model is String? ? model : this.model,
      effort: effort is String? ? effort : this.effort,
      permissionMode: permissionMode is String?
          ? permissionMode
          : this.permissionMode,
      launchKept: launchKept ?? this.launchKept,
      relaunching: relaunching ?? this.relaunching,
      skillsHash: skillsHash is String? ? skillsHash : this.skillsHash,
      seenAt: seenAt is _is.UndefinedSentinel ? this.seenAt : seenAt,
      answeredAt: answeredAt is _is.UndefinedSentinel
          ? this.answeredAt
          : answeredAt,
      answersReadTo: answersReadTo is _is.UndefinedSentinel
          ? this.answersReadTo
          : answersReadTo,
      newsAt: newsAt is _is.UndefinedSentinel ? this.newsAt : newsAt,
      pickModel: pickModel is String? ? pickModel : this.pickModel,
      pickEffort: pickEffort is String? ? pickEffort : this.pickEffort,
      inPauseAll: inPauseAll ?? this.inPauseAll,
      comingIn: comingIn is _i9s76aw9.ComingIn? ? comingIn : this.comingIn,
      removedLinks: removedLinks is _is.UndefinedSentinel
          ? this.removedLinks?.map(
              (
                key0,
                value0,
              ) => MapEntry(
                key0,
                value0,
              ),
            )
          : removedLinks,
      freshing: freshing ?? this.freshing,
      freshFrom: freshFrom is String? ? freshFrom : this.freshFrom,
      deletedAt: deletedAt is _is.UndefinedSentinel
          ? this.deletedAt
          : deletedAt,
      archivedAt: archivedAt is _is.UndefinedSentinel
          ? this.archivedAt
          : archivedAt,
      staged: staged is _is.UndefinedSentinel
          ? this.staged?.map((e0) => e0.copyWith()).toList()
          : staged,
      leftOutHash: leftOutHash is String? ? leftOutHash : this.leftOutHash,
      takesRole: takesRole is _is.UndefinedSentinel
          ? this.takesRole?.copyWith()
          : takesRole,
      compactsForRole: compactsForRole is _is.UndefinedSentinel
          ? this.compactsForRole
          : compactsForRole,
      interruption: interruption is _is.UndefinedSentinel
          ? this.interruption?.copyWith()
          : interruption,
      pauseMarkBy: pauseMarkBy is String? ? pauseMarkBy : this.pauseMarkBy,
      pauseMarkOwed: pauseMarkOwed ?? this.pauseMarkOwed,
      agentRecord: agentRecord is String? ? agentRecord : this.agentRecord,
    );
  }
}

class ChatUpdateTable extends _is.UpdateTable<ChatTable> {
  ChatUpdateTable(super.table);

  _is.ColumnValue<_i36msw6e.AgentKind, _i36msw6e.AgentKind> agentKind(
    _i36msw6e.AgentKind value,
  ) => _is.ColumnValue(
    table.agentKind,
    value,
  );

  _is.ColumnValue<String, String> cwd(String value) => _is.ColumnValue(
    table.cwd,
    value,
  );

  _is.ColumnValue<String, String> hcAddress(String? value) => _is.ColumnValue(
    table.hcAddress,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> createdAt(DateTime value) =>
      _is.ColumnValue(
        table.createdAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> endedAt(DateTime? value) =>
      _is.ColumnValue(
        table.endedAt,
        value,
      );

  _is.ColumnValue<String, String> avatarSeed(String value) => _is.ColumnValue(
    table.avatarSeed,
    value,
  );

  _is.ColumnValue<String, String> name(String? value) => _is.ColumnValue(
    table.name,
    value,
  );

  _is.ColumnValue<String, String> sessionId(String? value) => _is.ColumnValue(
    table.sessionId,
    value,
  );

  _is.ColumnValue<bool, bool> launchUnanswered(bool value) => _is.ColumnValue(
    table.launchUnanswered,
    value,
  );

  _is.ColumnValue<String, String> role(String? value) => _is.ColumnValue(
    table.role,
    value,
  );

  _is.ColumnValue<String, String> roleBody(String? value) => _is.ColumnValue(
    table.roleBody,
    value,
  );

  _is.ColumnValue<int, int> coordinatorChatId(int? value) => _is.ColumnValue(
    table.coordinatorChatId,
    value,
  );

  _is.ColumnValue<String, String> memberName(String? value) => _is.ColumnValue(
    table.memberName,
    value,
  );

  _is.ColumnValue<String, String> tokenHash(String? value) => _is.ColumnValue(
    table.tokenHash,
    value,
  );

  _is.ColumnValue<String, String> tokenSecret(String? value) => _is.ColumnValue(
    table.tokenSecret,
    value,
  );

  _is.ColumnValue<int, int> projectId(int? value) => _is.ColumnValue(
    table.projectId,
    value,
  );

  _is.ColumnValue<bool, bool> autoCompact(bool? value) => _is.ColumnValue(
    table.autoCompact,
    value,
  );

  _is.ColumnValue<bool, bool> pausing(bool value) => _is.ColumnValue(
    table.pausing,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> pausedAt(DateTime? value) =>
      _is.ColumnValue(
        table.pausedAt,
        value,
      );

  _is.ColumnValue<bool, bool> resuming(bool value) => _is.ColumnValue(
    table.resuming,
    value,
  );

  _is.ColumnValue<String, String> heldLineId(String? value) => _is.ColumnValue(
    table.heldLineId,
    value,
  );

  _is.ColumnValue<List<_iu7lobw4.HeldDequeue>, List<_iu7lobw4.HeldDequeue>>
  heldDequeues(List<_iu7lobw4.HeldDequeue>? value) => _is.ColumnValue(
    table.heldDequeues,
    value,
  );

  _is.ColumnValue<String, String> draft(String? value) => _is.ColumnValue(
    table.draft,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> draftAt(DateTime? value) =>
      _is.ColumnValue(
        table.draftAt,
        value,
      );

  _is.ColumnValue<int, int> draftVersion(int value) => _is.ColumnValue(
    table.draftVersion,
    value,
  );

  _is.ColumnValue<String, String> model(String? value) => _is.ColumnValue(
    table.model,
    value,
  );

  _is.ColumnValue<String, String> effort(String? value) => _is.ColumnValue(
    table.effort,
    value,
  );

  _is.ColumnValue<String, String> permissionMode(String? value) =>
      _is.ColumnValue(
        table.permissionMode,
        value,
      );

  _is.ColumnValue<bool, bool> launchKept(bool value) => _is.ColumnValue(
    table.launchKept,
    value,
  );

  _is.ColumnValue<bool, bool> relaunching(bool value) => _is.ColumnValue(
    table.relaunching,
    value,
  );

  _is.ColumnValue<String, String> skillsHash(String? value) => _is.ColumnValue(
    table.skillsHash,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> seenAt(DateTime? value) =>
      _is.ColumnValue(
        table.seenAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> answeredAt(DateTime? value) =>
      _is.ColumnValue(
        table.answeredAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> answersReadTo(DateTime? value) =>
      _is.ColumnValue(
        table.answersReadTo,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> newsAt(DateTime? value) =>
      _is.ColumnValue(
        table.newsAt,
        value,
      );

  _is.ColumnValue<String, String> pickModel(String? value) => _is.ColumnValue(
    table.pickModel,
    value,
  );

  _is.ColumnValue<String, String> pickEffort(String? value) => _is.ColumnValue(
    table.pickEffort,
    value,
  );

  _is.ColumnValue<bool, bool> inPauseAll(bool value) => _is.ColumnValue(
    table.inPauseAll,
    value,
  );

  _is.ColumnValue<_i9s76aw9.ComingIn, _i9s76aw9.ComingIn> comingIn(
    _i9s76aw9.ComingIn? value,
  ) => _is.ColumnValue(
    table.comingIn,
    value,
  );

  _is.ColumnValue<Map<String, DateTime>, Map<String, DateTime>> removedLinks(
    Map<String, DateTime>? value,
  ) => _is.ColumnValue(
    table.removedLinks,
    value,
  );

  _is.ColumnValue<bool, bool> freshing(bool value) => _is.ColumnValue(
    table.freshing,
    value,
  );

  _is.ColumnValue<String, String> freshFrom(String? value) => _is.ColumnValue(
    table.freshFrom,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> deletedAt(DateTime? value) =>
      _is.ColumnValue(
        table.deletedAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> archivedAt(DateTime? value) =>
      _is.ColumnValue(
        table.archivedAt,
        value,
      );

  _is.ColumnValue<List<_ib7n3y56.StagedMessage>, List<_ib7n3y56.StagedMessage>>
  staged(List<_ib7n3y56.StagedMessage>? value) => _is.ColumnValue(
    table.staged,
    value,
  );

  _is.ColumnValue<String, String> leftOutHash(String? value) => _is.ColumnValue(
    table.leftOutHash,
    value,
  );

  _is.ColumnValue<_ip9uheh9.TakenRole, _ip9uheh9.TakenRole> takesRole(
    _ip9uheh9.TakenRole? value,
  ) => _is.ColumnValue(
    table.takesRole,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> compactsForRole(DateTime? value) =>
      _is.ColumnValue(
        table.compactsForRole,
        value,
      );

  _is.ColumnValue<_ihnyul6m.Interruption, _ihnyul6m.Interruption> interruption(
    _ihnyul6m.Interruption? value,
  ) => _is.ColumnValue(
    table.interruption,
    value,
  );

  _is.ColumnValue<String, String> pauseMarkBy(String? value) => _is.ColumnValue(
    table.pauseMarkBy,
    value,
  );

  _is.ColumnValue<bool, bool> pauseMarkOwed(bool value) => _is.ColumnValue(
    table.pauseMarkOwed,
    value,
  );

  _is.ColumnValue<String, String> agentRecord(String? value) => _is.ColumnValue(
    table.agentRecord,
    value,
  );
}

class ChatTable extends _is.Table<int?> {
  ChatTable({super.tableRelation}) : super(tableName: 'chat') {
    updateTable = ChatUpdateTable(this);
    agentKind = _is.ColumnEnum(
      'agentKind',
      this,
      _is.EnumSerialization.byName,
    );
    cwd = _is.ColumnString(
      'cwd',
      this,
    );
    hcAddress = _is.ColumnString(
      'hcAddress',
      this,
    );
    createdAt = _is.ColumnDateTime(
      'createdAt',
      this,
    );
    endedAt = _is.ColumnDateTime(
      'endedAt',
      this,
    );
    avatarSeed = _is.ColumnString(
      'avatarSeed',
      this,
      hasDefault: true,
    );
    name = _is.ColumnString(
      'name',
      this,
    );
    sessionId = _is.ColumnString(
      'sessionId',
      this,
    );
    launchUnanswered = _is.ColumnBool(
      'launchUnanswered',
      this,
      hasDefault: true,
    );
    role = _is.ColumnString(
      'role',
      this,
    );
    roleBody = _is.ColumnString(
      'roleBody',
      this,
    );
    coordinatorChatId = _is.ColumnInt(
      'coordinatorChatId',
      this,
    );
    memberName = _is.ColumnString(
      'memberName',
      this,
    );
    tokenHash = _is.ColumnString(
      'tokenHash',
      this,
    );
    tokenSecret = _is.ColumnString(
      'tokenSecret',
      this,
    );
    projectId = _is.ColumnInt(
      'projectId',
      this,
    );
    autoCompact = _is.ColumnBool(
      'autoCompact',
      this,
    );
    pausing = _is.ColumnBool(
      'pausing',
      this,
      hasDefault: true,
    );
    pausedAt = _is.ColumnDateTime(
      'pausedAt',
      this,
    );
    resuming = _is.ColumnBool(
      'resuming',
      this,
      hasDefault: true,
    );
    heldLineId = _is.ColumnString(
      'heldLineId',
      this,
    );
    heldDequeues = _is.ColumnSerializable<List<_iu7lobw4.HeldDequeue>>(
      'heldDequeues',
      this,
    );
    draft = _is.ColumnString(
      'draft',
      this,
    );
    draftAt = _is.ColumnDateTime(
      'draftAt',
      this,
    );
    draftVersion = _is.ColumnInt(
      'draftVersion',
      this,
      hasDefault: true,
    );
    model = _is.ColumnString(
      'model',
      this,
    );
    effort = _is.ColumnString(
      'effort',
      this,
    );
    permissionMode = _is.ColumnString(
      'permissionMode',
      this,
    );
    launchKept = _is.ColumnBool(
      'launchKept',
      this,
      hasDefault: true,
    );
    relaunching = _is.ColumnBool(
      'relaunching',
      this,
      hasDefault: true,
    );
    skillsHash = _is.ColumnString(
      'skillsHash',
      this,
    );
    seenAt = _is.ColumnDateTime(
      'seenAt',
      this,
    );
    answeredAt = _is.ColumnDateTime(
      'answeredAt',
      this,
    );
    answersReadTo = _is.ColumnDateTime(
      'answersReadTo',
      this,
    );
    newsAt = _is.ColumnDateTime(
      'newsAt',
      this,
    );
    pickModel = _is.ColumnString(
      'pickModel',
      this,
    );
    pickEffort = _is.ColumnString(
      'pickEffort',
      this,
    );
    inPauseAll = _is.ColumnBool(
      'inPauseAll',
      this,
      hasDefault: true,
    );
    comingIn = _is.ColumnEnum(
      'comingIn',
      this,
      _is.EnumSerialization.byName,
    );
    removedLinks = _is.ColumnSerializable<Map<String, DateTime>>(
      'removedLinks',
      this,
    );
    freshing = _is.ColumnBool(
      'freshing',
      this,
      hasDefault: true,
    );
    freshFrom = _is.ColumnString(
      'freshFrom',
      this,
    );
    deletedAt = _is.ColumnDateTime(
      'deletedAt',
      this,
    );
    archivedAt = _is.ColumnDateTime(
      'archivedAt',
      this,
    );
    staged = _is.ColumnSerializable<List<_ib7n3y56.StagedMessage>>(
      'staged',
      this,
    );
    leftOutHash = _is.ColumnString(
      'leftOutHash',
      this,
    );
    takesRole = _is.ColumnSerializable<_ip9uheh9.TakenRole>(
      'takesRole',
      this,
    );
    compactsForRole = _is.ColumnDateTime(
      'compactsForRole',
      this,
    );
    interruption = _is.ColumnSerializable<_ihnyul6m.Interruption>(
      'interruption',
      this,
    );
    pauseMarkBy = _is.ColumnString(
      'pauseMarkBy',
      this,
    );
    pauseMarkOwed = _is.ColumnBool(
      'pauseMarkOwed',
      this,
      hasDefault: true,
    );
    agentRecord = _is.ColumnString(
      'agentRecord',
      this,
    );
  }

  late final ChatUpdateTable updateTable;

  late final _is.ColumnEnum<_i36msw6e.AgentKind> agentKind;

  late final _is.ColumnString cwd;

  /// The hc address of its agent's terminal, once launched.
  late final _is.ColumnString hcAddress;

  late final _is.ColumnDateTime createdAt;

  /// When its agent's terminal ended: finished, or gone from hc.
  late final _is.ColumnDateTime endedAt;

  /// The seed its avatar is drawn from (SPEC §6; shell.md, Avatars): the
  /// app's, or one the server drew at launch. A chat from before seeds were
  /// kept has `chat <id>`, the seed the app drew it with then (the
  /// migration's UPDATE). SQLite adds a column in place only with a default,
  /// so it has one; a launch always sets the seed.
  late final _is.ColumnString avatarSeed;

  /// Your name for it (SPEC §19, chats.rename), which the rail shows over
  /// its agent's titles; null shows the latest title. A session brought in
  /// takes the name you typed in Bring in, else none when its agent titled
  /// it, else its first message (SPEC §8.5, S197).
  late final _is.ColumnString name;

  /// The session it brings in (SPEC §8.5), or resumes once paused (§21):
  /// Claude's session id or Codex's thread id. The chat holds it from the
  /// request on, or from its pause, until it ends without its agent having
  /// run.
  late final _is.ColumnString sessionId;

  /// Whether hc has yet to answer the launch of the agent that brings
  /// [sessionId] in (SPEC §8.5): set before `terminal.run`, and cleared by
  /// hc's answer or by its terminal joining the chat. While it is set the
  /// chat holds the session, whatever its end and across restarts, since
  /// hc may still run it.
  late final _is.ColumnBool launchUnanswered;

  /// The role its agent runs in (SPEC §19), or null for none: the one it
  /// started in, or took since ([takesRole], S133).
  late final _is.ColumnString role;

  /// The role's body its agent gets as its own instructions at every launch
  /// of the chat (SPEC §19), as the chat was first launched with it: the
  /// file may change after.
  late final _is.ColumnString roleBody;

  /// A member's coordinator (SPEC §19, §20): the chat whose token started
  /// it. Null for a chat no other started.
  late final _is.ColumnInt coordinatorChatId;

  /// A member's name in its team, its handle there (SPEC §20): `--name`,
  /// else its role, numbered when taken. Not the chat's name.
  late final _is.ColumnString memberName;

  /// The SHA-256, in hex, of the token its latest launch gave its agent in
  /// RUDDR_TOKEN (SPEC §20): the server keeps no token itself.
  late final _is.ColumnString tokenHash;

  /// The secret its launches' tokens are made with and checked against
  /// (SPEC §20): kept from the row's insert, before its first launch, so a
  /// token holds on disk before its agent can call, whichever launch hc
  /// runs. Never sent.
  late final _is.ColumnString tokenSecret;

  /// Its project (SPEC §19): its folder's, a member's its coordinator's.
  /// Null only until the server gives one to a chat from before projects.
  late final _is.ColumnInt projectId;

  /// Whether the idle rule compacts its agent (SPEC §22, chats.setAutoCompact);
  /// null for the agent's default, on for Claude and off for Codex.
  late final _is.ColumnBool autoCompact;

  /// Whether its agent is pausing (SPEC §21): set, with [sessionId], before
  /// its terminal is killed, so a restart finds it paused, never ended.
  late final _is.ColumnBool pausing;

  /// When its agent paused (SPEC §21): its terminal gone, its session kept
  /// in [sessionId] to resume. Cleared once the resumed agent joins it.
  late final _is.ColumnDateTime pausedAt;

  /// Whether its agent's resume is under way (SPEC §21, Resume runs once):
  /// set before `terminal.run`, cleared when a terminal joins the chat.
  /// While it stands, a second resume, or the server or its connection
  /// coming back, replays it as a bring-in does (§8.5).
  late final _is.ColumnBool resuming;

  /// The id of the transcript line that last let one of its held messages
  /// go (SPEC §21): each line lets one go, in the order they were typed, so
  /// a line up to it, read again as after a restart, lets none go.
  late final _is.ColumnString heldLineId;

  /// What Claude's queue took of its held messages, whose dequeued lines
  /// let none go (SPEC §21, HeldDequeue).
  late final _is.ColumnSerializable<List<_iu7lobw4.HeldDequeue>> heldDequeues;

  /// What you're writing in its composer (SPEC §6): the last write from
  /// any device, null once it is cleared. A chat's stream sends it as a
  /// ChatDraft.
  late final _is.ColumnString draft;

  /// When the server stored the last write or clear of [draft], or the
  /// last change of [staged], by its own clock; null for a chat never
  /// written to.
  late final _is.ColumnDateTime draftAt;

  /// How many times [draft] was written or cleared, or [staged] changed:
  /// the last one's number.
  late final _is.ColumnInt draftVersion;

  /// The model its agent runs on (SPEC §8.5): what its launch passed,
  /// Claude's `--model` or Codex's `-m`, then what its session last ran
  /// with, read at each pause, relaunch or bring-in (S48), which every
  /// resume, replay and relaunch passes again, so the session comes back
  /// as it ran; null for none, your default then.
  late final _is.ColumnString model;

  /// Its reasoning effort, kept and passed again alike: Claude's
  /// `--effort`, Codex's `model_reasoning_effort`; null for none.
  late final _is.ColumnString effort;

  /// Its permission mode, kept and passed again alike: Claude's
  /// `--permission-mode`, Codex's approval policy (`-a`); null for none,
  /// as for a launch that names none and a session not yet read.
  late final _is.ColumnString permissionMode;

  /// Whether [model], [effort] and [permissionMode] hold its launch's: set
  /// by every launch since the chat keeps them, at each handover that reads
  /// them (S48), and once read from a live agent's own command line. A
  /// chat paused before then has them from its transcript, where it names
  /// them, at its resume.
  late final _is.ColumnBool launchKept;

  /// Whether its agent is being relaunched under the launch as it is now
  /// (SPEC §8.6): set, with [pausing], before its agent ends, and cleared
  /// only once its agent is back, so a restart or an hc that refuses or
  /// loses the resume resumes it at the next start or when hc is back,
  /// never leaving it paused. Its end records no pause.
  late final _is.ColumnBool relaunching;

  /// A Codex chat's: the hash of the skills' text its session holds (S45;
  /// CodexSkills.hashOf), set at a fresh launch, which gives them in its
  /// developer instructions, and once hc takes them typed in. A session
  /// whose hash isn't the skills' now is owed them, typed once its agent is
  /// ready, as Codex's resume keeps a session's first instructions. Null
  /// for none, and for a Claude chat, whose plugins load at every launch.
  late final _is.ColumnString skillsHash;

  /// When you last saw it (S82; chats.seen): the server's clock as the
  /// app showed it, or stopped showing it, on any device, in UTC; null
  /// for a chat never seen.
  late final _is.ColumnDateTime seenAt;

  /// When its agent last answered you (S82; ChatListRow.answeredAt), as
  /// the server read its transcripts, in UTC: kept, so a start needn't
  /// read back to it. Null for none yet.
  late final _is.ColumnDateTime answeredAt;

  /// The end of the latest of its turns the server read for whether it
  /// answered you (S82), in UTC: a start reads only the turns that ended
  /// after it. Null for none yet.
  late final _is.ColumnDateTime answersReadTo;

  /// When it last had something for you (S89; ChatListRow.newsAt), in
  /// UTC: set as it's made, and moved only forward, by
  /// AgentService.news. Null for a chat from before it, which reads
  /// [answeredAt], else [createdAt], until its first news.
  late final _is.ColumnDateTime newsAt;

  /// What you picked for its agent to run on (S85; picker.md, p9 D): the
  /// model's id as its agent takes it (`claude-opus-5-5`, `gpt-6.1-terra`),
  /// and the effort. It waits for the agent's idle moment, where the server
  /// types it into the session, compacted first, or for its resume, whose
  /// command takes it; then it goes, and [model] and [effort] say what the
  /// session runs. Null for none.
  late final _is.ColumnString pickModel;

  late final _is.ColumnString pickEffort;

  /// Whether Pause all holds it (SPEC §21; shell.md, A handbrake): set as
  /// Pause all starts, for each chat whose agent runs then, and kept while
  /// it pauses and once it's paused; cleared as Resume all or Cancel is
  /// pulled, for every chat it holds at once (S161, rule B), and once its
  /// agent is back by its own Resume or your message. A restart pauses
  /// each live agent whose chat it holds while its Pause all's step is
  /// owed ([pauseMarkOwed]). Another agent's message to it waits and wakes
  /// nobody.
  late final _is.ColumnBool inPauseAll;

  /// How its session, brought in, is coming (S100; SPEC §8.5): it waits
  /// where it runs, its agent stopped there once idle or once its turn
  /// ends, a Codex thread until no other process holds it, a member
  /// until its coordinator's agent is in; cleared once its agent is in,
  /// or when it didn't come in. A restart takes each wait up again.
  late final _is.ColumnEnum<_i9s76aw9.ComingIn> comingIn;

  /// The links you removed from its Pages (S103; live.md, The chat's
  /// Pages), each by its address (ChatLink.url) with when: kept off them
  /// until it goes by again after that.
  late final _is.ColumnSerializable<Map<String, DateTime>> removedLinks;

  /// Whether Start fresh runs for it (S101; agents.md, Start fresh): set
  /// as it starts, its agent marked relaunching and ended if it runs, and
  /// cleared once the new session's agent is in, which then starts from
  /// its role's instructions alone. A restart takes it up again.
  late final _is.ColumnBool freshing;

  /// The session its latest Start fresh left (S101), which Undo resumes:
  /// kept until the next Start fresh, or Undo; null for none.
  late final _is.ColumnString freshFrom;

  /// When you deleted it (S101; agents.md, Delete): the row stays as its
  /// id's alone, with its project and folder and nothing of yours, so no
  /// later chat takes the id its kept decisions and pages name, and its
  /// images folder theirs keep. The server reads no row deleted; null for
  /// every other.
  late final _is.ColumnDateTime deletedAt;

  /// When you archived it (S101; agents.md, Archived chats): its agent
  /// paused as Pause pauses it, a coordinator's members with it, and the
  /// chat at the list's foot; null once reopened, and for every other
  /// chat.
  late final _is.ColumnDateTime archivedAt;

  /// The messages you staged in it (S118), the newest first, each set
  /// aside from its composer until you bring it back or discard it; null
  /// for none. Written with [draft], in the same row write. Last, as a
  /// migration adds its column.
  late final _is.ColumnSerializable<List<_ib7n3y56.StagedMessage>> staged;

  /// The hash of what its latest launch left out as its role said (S121,
  /// S124; LeftOut.hash), Claude's and Codex's, null for nothing, so a
  /// change to the role's keys relaunches it (§8.6). Kept apart from
  /// [skillsHash], so a change to the skills' text is typed into a Codex
  /// session as before, and neither reads as the other. Last, as a
  /// migration adds its column.
  late final _is.ColumnString leftOutHash;

  /// The role it takes at its agent's next launch (S133), given after the
  /// chat was made: a running agent relaunches for it at its next idle
  /// moment, a paused one takes it as it resumes. Cleared once that
  /// launch is in, [role] naming it from then; null for none waiting. A
  /// restart takes it up again. Last but one, as a migration adds its
  /// column.
  late final _is.ColumnSerializable<_ip9uheh9.TakenRole> takesRole;

  /// When a Codex launch that took a role it was given (S133) came in
  /// without the role's instructions, which a resumed Codex session takes
  /// only from its next compaction: what comes for its agent waits until
  /// that compaction went in (Relaunches), across a restart too. Null for
  /// none owed: a Claude's, a fresh start's, or once it went in. Last but
  /// three, as a migration adds its column.
  late final _is.ColumnDateTime compactsForRole;

  /// Its agent's turn that ended short on a cause Ruddr resumes (S146;
  /// AutoResume): written as it ends, as each resume goes in and as Ruddr
  /// plans the next, and cleared once a later turn gets through, or the
  /// chat is paused, archived or ended. A restart takes it up again. Null
  /// for none. Last but two, as a migration adds its column.
  late final _is.ColumnSerializable<_ihnyul6m.Interruption> interruption;

  /// The operation that owns its pause mark (S161, rule B), as
  /// `<kind>:<id>`, the kind `pause-all`, `resume-all`, `pause` or
  /// `resume`: the latest Pause all or Resume all that set or cleared
  /// [inPauseAll], or the latest pause or resume of this chat alone.
  /// Each step of an operation acts only while it owns the mark. Null
  /// before any. Last but two, as a migration adds its column.
  late final _is.ColumnString pauseMarkBy;

  /// Whether [pauseMarkBy]'s step for this chat is still owed: from the
  /// operation taking the mark until the chat is paused, or resumed with
  /// its terminal adopted or replayed, or its step called off or failed
  /// for good. A restart takes each owed step up again, and only those.
  /// Last but one, as a migration adds its column.
  late final _is.ColumnBool pauseMarkOwed;

  /// Its agent's record (S156, S167; AgentMachine), as JSON: the records
  /// its state's columns give ([AgentMachine.recordOf]), whose projection
  /// ([AgentMachine.rowOf]) they are. Written with them, in the same row
  /// write, by every write of them (AgentRows); null only for a row
  /// deleted, or from before it until the server's start fills it. Last,
  /// as a migration adds its column.
  late final _is.ColumnString agentRecord;

  @override
  List<_is.Column> get columns => [
    id,
    agentKind,
    cwd,
    hcAddress,
    createdAt,
    endedAt,
    avatarSeed,
    name,
    sessionId,
    launchUnanswered,
    role,
    roleBody,
    coordinatorChatId,
    memberName,
    tokenHash,
    tokenSecret,
    projectId,
    autoCompact,
    pausing,
    pausedAt,
    resuming,
    heldLineId,
    heldDequeues,
    draft,
    draftAt,
    draftVersion,
    model,
    effort,
    permissionMode,
    launchKept,
    relaunching,
    skillsHash,
    seenAt,
    answeredAt,
    answersReadTo,
    newsAt,
    pickModel,
    pickEffort,
    inPauseAll,
    comingIn,
    removedLinks,
    freshing,
    freshFrom,
    deletedAt,
    archivedAt,
    staged,
    leftOutHash,
    takesRole,
    compactsForRole,
    interruption,
    pauseMarkBy,
    pauseMarkOwed,
    agentRecord,
  ];
}

class ChatInclude extends _is.IncludeObject {
  ChatInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => Chat.t;
}

class ChatIncludeList extends _is.IncludeList {
  ChatIncludeList._({
    _is.WhereExpressionBuilder<ChatTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(Chat.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => Chat.t;
}

class ChatRepository {
  const ChatRepository._();

  /// Returns a list of [Chat]s matching the given query parameters.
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
  Future<List<Chat>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatTable>? orderBy,
    _is.OrderByListBuilder<ChatTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<Chat>(
      where: where?.call(Chat.t),
      orderBy: orderBy?.call(Chat.t),
      orderByList: orderByList?.call(Chat.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [Chat]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `Chat.t`.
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
  _ida.Stream<List<Chat>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatTable>? orderBy,
    _is.OrderByListBuilder<ChatTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<Chat>(
      where: where?.call(Chat.t),
      orderBy: orderBy?.call(Chat.t),
      orderByList: orderByList?.call(Chat.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [Chat] matching the given query parameters.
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
  Future<Chat?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatTable>? where,
    int? offset,
    _is.OrderByBuilder<ChatTable>? orderBy,
    _is.OrderByListBuilder<ChatTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<Chat>(
      where: where?.call(Chat.t),
      orderBy: orderBy?.call(Chat.t),
      orderByList: orderByList?.call(Chat.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [Chat] by its [id] or null if no such row exists.
  Future<Chat?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<Chat>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [Chat]s in the list and returns the inserted rows.
  ///
  /// The returned [Chat]s will have their `id` fields set.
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
  Future<List<Chat>> insert(
    _is.DatabaseSession session,
    List<Chat> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<Chat>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [Chat] and returns the inserted row.
  ///
  /// The returned [Chat] will have its `id` field set.
  Future<Chat> insertRow(
    _is.DatabaseSession session,
    Chat row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<Chat>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [Chat]s in the list and returns the resulting rows.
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
  /// The returned [Chat]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Chat>> upsert(
    _is.DatabaseSession session,
    List<Chat> rows, {
    required _is.ColumnSelections<ChatTable> conflictColumns,
    _is.ColumnSelections<ChatTable>? updateColumns,
    _is.WhereExpressionBuilder<ChatTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<Chat>(
      rows,
      conflictColumns: conflictColumns(Chat.t),
      updateColumns: updateColumns?.call(Chat.t),
      updateWhere: updateWhere?.call(Chat.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [Chat] and returns the resulting row.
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
  /// The returned [Chat] will have its `id` field set.
  Future<Chat?> upsertRow(
    _is.DatabaseSession session,
    Chat row, {
    required _is.ColumnSelections<ChatTable> conflictColumns,
    _is.ColumnSelections<ChatTable>? updateColumns,
    _is.WhereExpressionBuilder<ChatTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<Chat>(
      row,
      conflictColumns: conflictColumns(Chat.t),
      updateColumns: updateColumns?.call(Chat.t),
      updateWhere: updateWhere?.call(Chat.t),
      transaction: transaction,
    );
  }

  /// Updates all [Chat]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Chat>> update(
    _is.DatabaseSession session,
    List<Chat> rows, {
    _is.ColumnSelections<ChatTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<Chat>(
      rows,
      columns: columns?.call(Chat.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [Chat]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<Chat> updateRow(
    _is.DatabaseSession session,
    Chat row, {
    _is.ColumnSelections<ChatTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<Chat>(
      row,
      columns: columns?.call(Chat.t),
      transaction: transaction,
    );
  }

  /// Updates a single [Chat] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<Chat?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<ChatUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<Chat>(
      id,
      columnValues: columnValues(Chat.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [Chat]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Chat>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<ChatUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<ChatTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatTable>? orderBy,
    _is.OrderByListBuilder<ChatTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<Chat>(
      columnValues: columnValues(Chat.t.updateTable),
      where: where(Chat.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(Chat.t),
      orderByList: orderByList?.call(Chat.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [Chat]s in the list and returns the deleted rows.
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
  Future<List<Chat>> delete(
    _is.DatabaseSession session,
    List<Chat> rows, {
    _is.OrderByBuilder<ChatTable>? orderBy,
    _is.OrderByListBuilder<ChatTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<Chat>(
      rows,
      orderBy: orderBy?.call(Chat.t),
      orderByList: orderByList?.call(Chat.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [Chat].
  Future<Chat> deleteRow(
    _is.DatabaseSession session,
    Chat row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<Chat>(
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
  Future<List<Chat>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ChatTable> where,
    _is.OrderByBuilder<ChatTable>? orderBy,
    _is.OrderByListBuilder<ChatTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<Chat>(
      where: where(Chat.t),
      orderBy: orderBy?.call(Chat.t),
      orderByList: orderByList?.call(Chat.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<Chat>(
      where: where?.call(Chat.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [Chat] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ChatTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<Chat>(
      where: where(Chat.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
