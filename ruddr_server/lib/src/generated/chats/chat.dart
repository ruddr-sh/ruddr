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
import '../agents/held_dequeue.dart' as _iu7lobw4;
import '../agents/message_chip.dart' as _ilm8ku4h;
import '../chats/draft_image.dart' as _idf2zsro;
import '../chats/draft_write.dart' as _itibyyxg;
import '../chats/staged_message.dart' as _ib7n3y56;

/// A chat: one agent's conversation (SPEC §6). Its content stays in the
/// agent's transcripts; the row holds pointers only. Its agent's state is
/// its record's ([agentRecord]) alone, since its columns went (S170).
abstract class Chat implements _is.TableRow<int?>, _is.ProtocolSerialization {
  Chat._({
    this.id,
    required this.agentKind,
    required this.cwd,
    required this.createdAt,
    String? avatarSeed,
    this.name,
    this.sessionId,
    this.role,
    this.roleBody,
    this.coordinatorChatId,
    this.memberName,
    this.tokenHash,
    this.tokenSecret,
    this.projectId,
    this.autoCompact,
    this.heldLineId,
    this.heldDequeues,
    this.draft,
    this.draftAt,
    int? draftVersion,
    this.model,
    this.effort,
    this.permissionMode,
    bool? launchKept,
    this.skillsHash,
    this.seenAt,
    this.answeredAt,
    this.answersReadTo,
    this.newsAt,
    this.removedLinks,
    this.freshFrom,
    this.deletedAt,
    this.staged,
    this.leftOutHash,
    this.agentRecord,
    this.columnsBefore,
    this.subscriptionId,
    this.pinnedAt,
    this.pinnedBy,
    this.subscriptionPickedAt,
    this.wroteAt,
    this.followsTab,
    this.followsKept,
    this.freshName,
    this.sendId,
    this.draftImages,
    this.draftChips,
    this.draftExtra,
    this.draftWrite,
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
    String? roleBody,
    int? coordinatorChatId,
    String? memberName,
    String? tokenHash,
    String? tokenSecret,
    int? projectId,
    bool? autoCompact,
    String? heldLineId,
    List<_iu7lobw4.HeldDequeue>? heldDequeues,
    String? draft,
    DateTime? draftAt,
    int? draftVersion,
    String? model,
    String? effort,
    String? permissionMode,
    bool? launchKept,
    String? skillsHash,
    DateTime? seenAt,
    DateTime? answeredAt,
    DateTime? answersReadTo,
    DateTime? newsAt,
    Map<String, DateTime>? removedLinks,
    String? freshFrom,
    DateTime? deletedAt,
    List<_ib7n3y56.StagedMessage>? staged,
    String? leftOutHash,
    String? agentRecord,
    String? columnsBefore,
    int? subscriptionId,
    DateTime? pinnedAt,
    String? pinnedBy,
    DateTime? subscriptionPickedAt,
    DateTime? wroteAt,
    String? followsTab,
    bool? followsKept,
    String? freshName,
    String? sendId,
    List<_idf2zsro.DraftImage>? draftImages,
    List<_ilm8ku4h.MessageChip>? draftChips,
    String? draftExtra,
    _itibyyxg.DraftWrite? draftWrite,
  }) = _ChatImpl;

  factory Chat.fromJson(Map<String, dynamic> jsonSerialization) {
    return Chat(
      id: jsonSerialization['id'] as int?,
      agentKind: _i36msw6e.AgentKind.fromJson(
        (jsonSerialization['agentKind'] as String),
      ),
      cwd: jsonSerialization['cwd'] as String,
      createdAt: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['createdAt'],
      ),
      avatarSeed: jsonSerialization['avatarSeed'] as String?,
      name: jsonSerialization['name'] as String?,
      sessionId: jsonSerialization['sessionId'] as String?,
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
      removedLinks: jsonSerialization['removedLinks'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<Map<String, DateTime>>(
              jsonSerialization['removedLinks'],
            ),
      freshFrom: jsonSerialization['freshFrom'] as String?,
      deletedAt: jsonSerialization['deletedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['deletedAt']),
      staged: jsonSerialization['staged'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_ib7n3y56.StagedMessage>>(
              jsonSerialization['staged'],
            ),
      leftOutHash: jsonSerialization['leftOutHash'] as String?,
      agentRecord: jsonSerialization['agentRecord'] as String?,
      columnsBefore: jsonSerialization['columnsBefore'] as String?,
      subscriptionId: jsonSerialization['subscriptionId'] as int?,
      pinnedAt: jsonSerialization['pinnedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['pinnedAt']),
      pinnedBy: jsonSerialization['pinnedBy'] as String?,
      subscriptionPickedAt: jsonSerialization['subscriptionPickedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['subscriptionPickedAt'],
            ),
      wroteAt: jsonSerialization['wroteAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['wroteAt']),
      followsTab: jsonSerialization['followsTab'] as String?,
      followsKept: jsonSerialization['followsKept'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['followsKept']),
      freshName: jsonSerialization['freshName'] as String?,
      sendId: jsonSerialization['sendId'] as String?,
      draftImages: jsonSerialization['draftImages'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_idf2zsro.DraftImage>>(
              jsonSerialization['draftImages'],
            ),
      draftChips: jsonSerialization['draftChips'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_ilm8ku4h.MessageChip>>(
              jsonSerialization['draftChips'],
            ),
      draftExtra: jsonSerialization['draftExtra'] as String?,
      draftWrite: jsonSerialization['draftWrite'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_itibyyxg.DraftWrite>(
              jsonSerialization['draftWrite'],
            ),
    );
  }

  static final t = ChatTable();

  static const db = ChatRepository._();

  @override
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

  /// When its agent last answered you (S82; ChatListRow.answeredAt), as
  /// the server read its transcripts, in UTC: kept, so a start needn't
  /// read back to it. Null for none yet.
  DateTime? answeredAt;

  /// The end of the latest of its turns the server read for whether it
  /// answered you (S82), in UTC: a start reads only the turns that ended
  /// after it. Null for none yet.
  DateTime? answersReadTo;

  /// Its own news time (S89, S211; ChatListRow.newsAt), in UTC: set as
  /// it's made, and moved only forward by your message, typed, queued or
  /// held (AgentService). Its events for you are its record's
  /// ([agentRecord]), written once there: the row's newsAt is the later
  /// of the two (AgentService.newsOf). Null for a chat from before it,
  /// which reads [answeredAt], else [createdAt], until your first message.
  DateTime? newsAt;

  /// The links you removed from its Pages (S103; live.md, The chat's
  /// Pages), each by its address (ChatLink.url) with when: kept off them
  /// until it goes by again after that.
  Map<String, DateTime>? removedLinks;

  /// The session its latest Start fresh left (S101), which Undo resumes:
  /// kept until the next Start fresh, or Undo; null for none. Empty where
  /// it left none with anything in it, whose Undo begins a new one (S770).
  String? freshFrom;

  /// When you deleted it (S101; agents.md, Delete): the row stays as its
  /// id's alone, with its project and folder and nothing of yours, so no
  /// later chat takes the id its kept decisions and pages name, and its
  /// images folder theirs keep. The server reads no row deleted; null for
  /// every other.
  DateTime? deletedAt;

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

  /// Its agent's record (S156, S167; AgentMachine), as JSON: its state,
  /// which every move of it writes (AgentRows), and which readers read
  /// through its projection ([AgentMachine.rowOf]) since its state's own
  /// columns went (S170). Null only for a row deleted, or one from before
  /// it, which the server's start gives its record. Last, as a migration
  /// adds its column.
  String? agentRecord;

  /// Its state columns as they stood when S170's migration dropped them
  /// ([ChatColumnsBefore], as JSON): the server's start makes its record
  /// from them, as S167's did, for a row with none, as a backup from
  /// before its record, or one behind them, then lets them go. Null for
  /// every row since, and once a record is stored.
  String? columnsBefore;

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

  /// When your last message in it went in (S292; ChatListRow.wroteAt), in
  /// UTC: typed, queued or held, as the server took it (AgentService), or
  /// as it was made with your first message as its task. Never set by its
  /// being made alone, a session brought in or anything an agent writes;
  /// null before your first. Last, as a migration adds its column.
  DateTime? wroteAt;

  /// The tab its model follows (S568; other-agents.md, *Models from the
  /// agent*, picker/p10 A): a main model named with no version, as Opus or
  /// astra, by its name in config/models.yaml, whose latest every launch
  /// passes, and which it moves onto at its rest once that latest moves.
  /// Set as it's made: the tab, or that tab's latest id, its card's pick
  /// names, else the tab its role's file names by its short name, as
  /// `opus`, else the tab its agent's own default is; and by each pick it
  /// takes. Null for a model by its id: one picked under ⋯ that no tab's
  /// latest is, a role's that names a version, as `gpt-6.1-terra`, a
  /// session brought in, and a `/model` typed in its terminal. Last, as a
  /// migration adds its column.
  String? followsTab;

  /// Whether [followsTab] holds what it follows (S568): true once it's
  /// set, as it's made, and for a row from before it, which kept only an
  /// id, once the server's start decided it: the tab whose family its id
  /// is in, unless its role's file names a version; null until then.
  /// Last, as a migration adds its column.
  bool? followsKept;

  /// The title its latest Start fresh kept as [name] (L553), which Undo
  /// takes back while it's still its name; null where it had a name of
  /// yours, or no title. Last, as a migration adds its column.
  String? freshName;

  /// The id the app sent its launch with (S629; ChatListRow.sendId), for
  /// good: a launch of that id sent again starts no other. Null for one
  /// launched with none. Last, as a migration adds its column.
  String? sendId;

  /// The pictures of [draft] in their places, the chips you picked in it
  /// and what the app keeps beside it (S748; ChatDraft), written with it;
  /// null for none. Last, as a migration adds its column.
  List<_idf2zsro.DraftImage>? draftImages;

  List<_ilm8ku4h.MessageChip>? draftChips;

  String? draftExtra;

  /// Which write of which device's [draft] is ([ChatDraft.write]). Last, as a
  /// migration adds its column.
  _itibyyxg.DraftWrite? draftWrite;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [Chat]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  Chat copyWith({
    int? id,
    _i36msw6e.AgentKind? agentKind,
    String? cwd,
    DateTime? createdAt,
    String? avatarSeed,
    String? name,
    String? sessionId,
    String? role,
    String? roleBody,
    int? coordinatorChatId,
    String? memberName,
    String? tokenHash,
    String? tokenSecret,
    int? projectId,
    bool? autoCompact,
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
    String? skillsHash,
    DateTime? seenAt = const _is.$UndefinedDateTime(),
    DateTime? answeredAt = const _is.$UndefinedDateTime(),
    DateTime? answersReadTo = const _is.$UndefinedDateTime(),
    DateTime? newsAt = const _is.$UndefinedDateTime(),
    Map<String, DateTime>? removedLinks =
        const _is.$UndefinedMap<String, DateTime>(),
    String? freshFrom,
    DateTime? deletedAt = const _is.$UndefinedDateTime(),
    List<_ib7n3y56.StagedMessage>? staged =
        const _is.$UndefinedList<_ib7n3y56.StagedMessage>(),
    String? leftOutHash,
    String? agentRecord,
    String? columnsBefore,
    int? subscriptionId,
    DateTime? pinnedAt = const _is.$UndefinedDateTime(),
    String? pinnedBy,
    DateTime? subscriptionPickedAt = const _is.$UndefinedDateTime(),
    DateTime? wroteAt = const _is.$UndefinedDateTime(),
    String? followsTab,
    bool? followsKept,
    String? freshName,
    String? sendId,
    List<_idf2zsro.DraftImage>? draftImages =
        const _is.$UndefinedList<_idf2zsro.DraftImage>(),
    List<_ilm8ku4h.MessageChip>? draftChips =
        const _is.$UndefinedList<_ilm8ku4h.MessageChip>(),
    String? draftExtra,
    _itibyyxg.DraftWrite? draftWrite = const _UndefinedChat$draftWrite(),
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
      if (roleBody != null) 'roleBody': roleBody,
      if (coordinatorChatId != null) 'coordinatorChatId': coordinatorChatId,
      if (memberName != null) 'memberName': memberName,
      if (tokenHash != null) 'tokenHash': tokenHash,
      if (tokenSecret != null) 'tokenSecret': tokenSecret,
      if (projectId != null) 'projectId': projectId,
      if (autoCompact != null) 'autoCompact': autoCompact,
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
      if (skillsHash != null) 'skillsHash': skillsHash,
      if (seenAt != null) 'seenAt': seenAt?.toJson(),
      if (answeredAt != null) 'answeredAt': answeredAt?.toJson(),
      if (answersReadTo != null) 'answersReadTo': answersReadTo?.toJson(),
      if (newsAt != null) 'newsAt': newsAt?.toJson(),
      if (removedLinks != null)
        'removedLinks': removedLinks?.toJson(valueToJson: (v) => v.toJson()),
      if (freshFrom != null) 'freshFrom': freshFrom,
      if (deletedAt != null) 'deletedAt': deletedAt?.toJson(),
      if (staged != null)
        'staged': staged?.toJson(valueToJson: (v) => v.toJson()),
      if (leftOutHash != null) 'leftOutHash': leftOutHash,
      if (agentRecord != null) 'agentRecord': agentRecord,
      if (columnsBefore != null) 'columnsBefore': columnsBefore,
      if (subscriptionId != null) 'subscriptionId': subscriptionId,
      if (pinnedAt != null) 'pinnedAt': pinnedAt?.toJson(),
      if (pinnedBy != null) 'pinnedBy': pinnedBy,
      if (subscriptionPickedAt != null)
        'subscriptionPickedAt': subscriptionPickedAt?.toJson(),
      if (wroteAt != null) 'wroteAt': wroteAt?.toJson(),
      if (followsTab != null) 'followsTab': followsTab,
      if (followsKept != null) 'followsKept': followsKept,
      if (freshName != null) 'freshName': freshName,
      if (sendId != null) 'sendId': sendId,
      if (draftImages != null)
        'draftImages': draftImages?.toJson(valueToJson: (v) => v.toJson()),
      if (draftChips != null)
        'draftChips': draftChips?.toJson(valueToJson: (v) => v.toJson()),
      if (draftExtra != null) 'draftExtra': draftExtra,
      if (draftWrite != null) 'draftWrite': draftWrite?.toJson(),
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

class _UndefinedChat$draftWrite extends _is.UndefinedSentinel
    implements _itibyyxg.DraftWrite {
  const _UndefinedChat$draftWrite();
}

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
    String? roleBody,
    int? coordinatorChatId,
    String? memberName,
    String? tokenHash,
    String? tokenSecret,
    int? projectId,
    bool? autoCompact,
    String? heldLineId,
    List<_iu7lobw4.HeldDequeue>? heldDequeues,
    String? draft,
    DateTime? draftAt,
    int? draftVersion,
    String? model,
    String? effort,
    String? permissionMode,
    bool? launchKept,
    String? skillsHash,
    DateTime? seenAt,
    DateTime? answeredAt,
    DateTime? answersReadTo,
    DateTime? newsAt,
    Map<String, DateTime>? removedLinks,
    String? freshFrom,
    DateTime? deletedAt,
    List<_ib7n3y56.StagedMessage>? staged,
    String? leftOutHash,
    String? agentRecord,
    String? columnsBefore,
    int? subscriptionId,
    DateTime? pinnedAt,
    String? pinnedBy,
    DateTime? subscriptionPickedAt,
    DateTime? wroteAt,
    String? followsTab,
    bool? followsKept,
    String? freshName,
    String? sendId,
    List<_idf2zsro.DraftImage>? draftImages,
    List<_ilm8ku4h.MessageChip>? draftChips,
    String? draftExtra,
    _itibyyxg.DraftWrite? draftWrite,
  }) : super._(
         id: id,
         agentKind: agentKind,
         cwd: cwd,
         createdAt: createdAt,
         avatarSeed: avatarSeed,
         name: name,
         sessionId: sessionId,
         role: role,
         roleBody: roleBody,
         coordinatorChatId: coordinatorChatId,
         memberName: memberName,
         tokenHash: tokenHash,
         tokenSecret: tokenSecret,
         projectId: projectId,
         autoCompact: autoCompact,
         heldLineId: heldLineId,
         heldDequeues: heldDequeues,
         draft: draft,
         draftAt: draftAt,
         draftVersion: draftVersion,
         model: model,
         effort: effort,
         permissionMode: permissionMode,
         launchKept: launchKept,
         skillsHash: skillsHash,
         seenAt: seenAt,
         answeredAt: answeredAt,
         answersReadTo: answersReadTo,
         newsAt: newsAt,
         removedLinks: removedLinks,
         freshFrom: freshFrom,
         deletedAt: deletedAt,
         staged: staged,
         leftOutHash: leftOutHash,
         agentRecord: agentRecord,
         columnsBefore: columnsBefore,
         subscriptionId: subscriptionId,
         pinnedAt: pinnedAt,
         pinnedBy: pinnedBy,
         subscriptionPickedAt: subscriptionPickedAt,
         wroteAt: wroteAt,
         followsTab: followsTab,
         followsKept: followsKept,
         freshName: freshName,
         sendId: sendId,
         draftImages: draftImages,
         draftChips: draftChips,
         draftExtra: draftExtra,
         draftWrite: draftWrite,
       );

  /// Returns a shallow copy of this [Chat]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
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
    Object? roleBody = _Undefined,
    Object? coordinatorChatId = _Undefined,
    Object? memberName = _Undefined,
    Object? tokenHash = _Undefined,
    Object? tokenSecret = _Undefined,
    Object? projectId = _Undefined,
    Object? autoCompact = _Undefined,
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
    Object? skillsHash = _Undefined,
    DateTime? seenAt = const _is.$UndefinedDateTime(),
    DateTime? answeredAt = const _is.$UndefinedDateTime(),
    DateTime? answersReadTo = const _is.$UndefinedDateTime(),
    DateTime? newsAt = const _is.$UndefinedDateTime(),
    Map<String, DateTime>? removedLinks =
        const _is.$UndefinedMap<String, DateTime>(),
    Object? freshFrom = _Undefined,
    DateTime? deletedAt = const _is.$UndefinedDateTime(),
    List<_ib7n3y56.StagedMessage>? staged =
        const _is.$UndefinedList<_ib7n3y56.StagedMessage>(),
    Object? leftOutHash = _Undefined,
    Object? agentRecord = _Undefined,
    Object? columnsBefore = _Undefined,
    Object? subscriptionId = _Undefined,
    DateTime? pinnedAt = const _is.$UndefinedDateTime(),
    Object? pinnedBy = _Undefined,
    DateTime? subscriptionPickedAt = const _is.$UndefinedDateTime(),
    DateTime? wroteAt = const _is.$UndefinedDateTime(),
    Object? followsTab = _Undefined,
    Object? followsKept = _Undefined,
    Object? freshName = _Undefined,
    Object? sendId = _Undefined,
    List<_idf2zsro.DraftImage>? draftImages =
        const _is.$UndefinedList<_idf2zsro.DraftImage>(),
    List<_ilm8ku4h.MessageChip>? draftChips =
        const _is.$UndefinedList<_ilm8ku4h.MessageChip>(),
    Object? draftExtra = _Undefined,
    _itibyyxg.DraftWrite? draftWrite = const _UndefinedChat$draftWrite(),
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
      roleBody: roleBody is String? ? roleBody : this.roleBody,
      coordinatorChatId: coordinatorChatId is int?
          ? coordinatorChatId
          : this.coordinatorChatId,
      memberName: memberName is String? ? memberName : this.memberName,
      tokenHash: tokenHash is String? ? tokenHash : this.tokenHash,
      tokenSecret: tokenSecret is String? ? tokenSecret : this.tokenSecret,
      projectId: projectId is int? ? projectId : this.projectId,
      autoCompact: autoCompact is bool? ? autoCompact : this.autoCompact,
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
      skillsHash: skillsHash is String? ? skillsHash : this.skillsHash,
      seenAt: seenAt is _is.UndefinedSentinel ? this.seenAt : seenAt,
      answeredAt: answeredAt is _is.UndefinedSentinel
          ? this.answeredAt
          : answeredAt,
      answersReadTo: answersReadTo is _is.UndefinedSentinel
          ? this.answersReadTo
          : answersReadTo,
      newsAt: newsAt is _is.UndefinedSentinel ? this.newsAt : newsAt,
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
      freshFrom: freshFrom is String? ? freshFrom : this.freshFrom,
      deletedAt: deletedAt is _is.UndefinedSentinel
          ? this.deletedAt
          : deletedAt,
      staged: staged is _is.UndefinedSentinel
          ? this.staged?.map((e0) => e0.copyWith()).toList()
          : staged,
      leftOutHash: leftOutHash is String? ? leftOutHash : this.leftOutHash,
      agentRecord: agentRecord is String? ? agentRecord : this.agentRecord,
      columnsBefore: columnsBefore is String?
          ? columnsBefore
          : this.columnsBefore,
      subscriptionId: subscriptionId is int?
          ? subscriptionId
          : this.subscriptionId,
      pinnedAt: pinnedAt is _is.UndefinedSentinel ? this.pinnedAt : pinnedAt,
      pinnedBy: pinnedBy is String? ? pinnedBy : this.pinnedBy,
      subscriptionPickedAt: subscriptionPickedAt is _is.UndefinedSentinel
          ? this.subscriptionPickedAt
          : subscriptionPickedAt,
      wroteAt: wroteAt is _is.UndefinedSentinel ? this.wroteAt : wroteAt,
      followsTab: followsTab is String? ? followsTab : this.followsTab,
      followsKept: followsKept is bool? ? followsKept : this.followsKept,
      freshName: freshName is String? ? freshName : this.freshName,
      sendId: sendId is String? ? sendId : this.sendId,
      draftImages: draftImages is _is.UndefinedSentinel
          ? this.draftImages?.map((e0) => e0.copyWith()).toList()
          : draftImages,
      draftChips: draftChips is _is.UndefinedSentinel
          ? this.draftChips?.map((e0) => e0.copyWith()).toList()
          : draftChips,
      draftExtra: draftExtra is String? ? draftExtra : this.draftExtra,
      draftWrite: draftWrite is _is.UndefinedSentinel
          ? this.draftWrite?.copyWith()
          : draftWrite,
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

  _is.ColumnValue<DateTime, DateTime> createdAt(DateTime value) =>
      _is.ColumnValue(
        table.createdAt,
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

  _is.ColumnValue<Map<String, DateTime>, Map<String, DateTime>> removedLinks(
    Map<String, DateTime>? value,
  ) => _is.ColumnValue(
    table.removedLinks,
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

  _is.ColumnValue<List<_ib7n3y56.StagedMessage>, List<_ib7n3y56.StagedMessage>>
  staged(List<_ib7n3y56.StagedMessage>? value) => _is.ColumnValue(
    table.staged,
    value,
  );

  _is.ColumnValue<String, String> leftOutHash(String? value) => _is.ColumnValue(
    table.leftOutHash,
    value,
  );

  _is.ColumnValue<String, String> agentRecord(String? value) => _is.ColumnValue(
    table.agentRecord,
    value,
  );

  _is.ColumnValue<String, String> columnsBefore(String? value) =>
      _is.ColumnValue(
        table.columnsBefore,
        value,
      );

  _is.ColumnValue<int, int> subscriptionId(int? value) => _is.ColumnValue(
    table.subscriptionId,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> pinnedAt(DateTime? value) =>
      _is.ColumnValue(
        table.pinnedAt,
        value,
      );

  _is.ColumnValue<String, String> pinnedBy(String? value) => _is.ColumnValue(
    table.pinnedBy,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> subscriptionPickedAt(DateTime? value) =>
      _is.ColumnValue(
        table.subscriptionPickedAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> wroteAt(DateTime? value) =>
      _is.ColumnValue(
        table.wroteAt,
        value,
      );

  _is.ColumnValue<String, String> followsTab(String? value) => _is.ColumnValue(
    table.followsTab,
    value,
  );

  _is.ColumnValue<bool, bool> followsKept(bool? value) => _is.ColumnValue(
    table.followsKept,
    value,
  );

  _is.ColumnValue<String, String> freshName(String? value) => _is.ColumnValue(
    table.freshName,
    value,
  );

  _is.ColumnValue<String, String> sendId(String? value) => _is.ColumnValue(
    table.sendId,
    value,
  );

  _is.ColumnValue<List<_idf2zsro.DraftImage>, List<_idf2zsro.DraftImage>>
  draftImages(List<_idf2zsro.DraftImage>? value) => _is.ColumnValue(
    table.draftImages,
    value,
  );

  _is.ColumnValue<List<_ilm8ku4h.MessageChip>, List<_ilm8ku4h.MessageChip>>
  draftChips(List<_ilm8ku4h.MessageChip>? value) => _is.ColumnValue(
    table.draftChips,
    value,
  );

  _is.ColumnValue<String, String> draftExtra(String? value) => _is.ColumnValue(
    table.draftExtra,
    value,
  );

  _is.ColumnValue<_itibyyxg.DraftWrite, _itibyyxg.DraftWrite> draftWrite(
    _itibyyxg.DraftWrite? value,
  ) => _is.ColumnValue(
    table.draftWrite,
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
    createdAt = _is.ColumnDateTime(
      'createdAt',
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
    removedLinks = _is.ColumnSerializable<Map<String, DateTime>>(
      'removedLinks',
      this,
    );
    freshFrom = _is.ColumnString(
      'freshFrom',
      this,
    );
    deletedAt = _is.ColumnDateTime(
      'deletedAt',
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
    agentRecord = _is.ColumnString(
      'agentRecord',
      this,
    );
    columnsBefore = _is.ColumnString(
      'columnsBefore',
      this,
    );
    subscriptionId = _is.ColumnInt(
      'subscriptionId',
      this,
    );
    pinnedAt = _is.ColumnDateTime(
      'pinnedAt',
      this,
    );
    pinnedBy = _is.ColumnString(
      'pinnedBy',
      this,
    );
    subscriptionPickedAt = _is.ColumnDateTime(
      'subscriptionPickedAt',
      this,
    );
    wroteAt = _is.ColumnDateTime(
      'wroteAt',
      this,
    );
    followsTab = _is.ColumnString(
      'followsTab',
      this,
    );
    followsKept = _is.ColumnBool(
      'followsKept',
      this,
    );
    freshName = _is.ColumnString(
      'freshName',
      this,
    );
    sendId = _is.ColumnString(
      'sendId',
      this,
    );
    draftImages = _is.ColumnSerializable<List<_idf2zsro.DraftImage>>(
      'draftImages',
      this,
    );
    draftChips = _is.ColumnSerializable<List<_ilm8ku4h.MessageChip>>(
      'draftChips',
      this,
    );
    draftExtra = _is.ColumnString(
      'draftExtra',
      this,
    );
    draftWrite = _is.ColumnSerializable<_itibyyxg.DraftWrite>(
      'draftWrite',
      this,
    );
  }

  late final ChatUpdateTable updateTable;

  late final _is.ColumnEnum<_i36msw6e.AgentKind> agentKind;

  late final _is.ColumnString cwd;

  late final _is.ColumnDateTime createdAt;

  /// The seed its avatar is drawn from (SPEC §6; shell.md, Avatars): the
  /// app's, or one the server drew at launch. A chat from before seeds were
  /// kept has `chat <id>`, the seed the app drew it with then (the
  /// migration's UPDATE). SQLite adds a column in place only with a default,
  /// so it has one; a launch always sets the seed.
  late final _is.ColumnString avatarSeed;

  /// Your name for it (SPEC §19, chats.rename), which the rail shows over
  /// its agent's titles; null shows the latest title. A session brought in
  /// takes the name you typed in Bring in, else none when its agent titled
  /// it, else its first message (SPEC §8.5, S197). One with none takes its
  /// title as it starts fresh.
  late final _is.ColumnString name;

  /// The session it brings in (SPEC §8.5), or resumes once paused (§21):
  /// Claude's session id or Codex's thread id. The chat holds it from the
  /// request on, or from its pause, until it ends without its agent having
  /// run.
  late final _is.ColumnString sessionId;

  /// The role its agent runs in (SPEC §19), or null for none: the one it
  /// started in, or took since (its record's pending role, S133).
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

  /// When [draft] was last written or cleared, by the server's own clock,
  /// a message staged from it or brought back into it too ([ChatDraft.at]);
  /// null for a chat never written to.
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

  /// A Codex chat's: the hash of the skills' text its session holds (S45;
  /// TaughtSkills.hashOf), set at a fresh launch, which gives them in its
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

  /// Its own news time (S89, S211; ChatListRow.newsAt), in UTC: set as
  /// it's made, and moved only forward by your message, typed, queued or
  /// held (AgentService). Its events for you are its record's
  /// ([agentRecord]), written once there: the row's newsAt is the later
  /// of the two (AgentService.newsOf). Null for a chat from before it,
  /// which reads [answeredAt], else [createdAt], until your first message.
  late final _is.ColumnDateTime newsAt;

  /// The links you removed from its Pages (S103; live.md, The chat's
  /// Pages), each by its address (ChatLink.url) with when: kept off them
  /// until it goes by again after that.
  late final _is.ColumnSerializable<Map<String, DateTime>> removedLinks;

  /// The session its latest Start fresh left (S101), which Undo resumes:
  /// kept until the next Start fresh, or Undo; null for none. Empty where
  /// it left none with anything in it, whose Undo begins a new one (S770).
  late final _is.ColumnString freshFrom;

  /// When you deleted it (S101; agents.md, Delete): the row stays as its
  /// id's alone, with its project and folder and nothing of yours, so no
  /// later chat takes the id its kept decisions and pages name, and its
  /// images folder theirs keep. The server reads no row deleted; null for
  /// every other.
  late final _is.ColumnDateTime deletedAt;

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

  /// Its agent's record (S156, S167; AgentMachine), as JSON: its state,
  /// which every move of it writes (AgentRows), and which readers read
  /// through its projection ([AgentMachine.rowOf]) since its state's own
  /// columns went (S170). Null only for a row deleted, or one from before
  /// it, which the server's start gives its record. Last, as a migration
  /// adds its column.
  late final _is.ColumnString agentRecord;

  /// Its state columns as they stood when S170's migration dropped them
  /// ([ChatColumnsBefore], as JSON): the server's start makes its record
  /// from them, as S167's did, for a row with none, as a backup from
  /// before its record, or one behind them, then lets them go. Null for
  /// every row since, and once a record is stored.
  late final _is.ColumnString columnsBefore;

  /// The subscription its agent runs on (S203, S319; subscriptions.md):
  /// the id of one of its agent's AgentSubscriptions, whose credential
  /// every launch of it gets as its process starts, a resume and a
  /// relaunch as the first; null for
  /// Main, the stored login, as every chat from before it, and for one
  /// whose subscription was removed since, which launches on Main. Set as
  /// the chat is made: the first with room in the order chats take them,
  /// the one whose week resets first (limits/p2 A), else Main.
  /// Last, as a migration adds its column.
  late final _is.ColumnInt subscriptionId;

  /// When you pinned it to the subscription it runs on (S221;
  /// subscriptions.md, Pin a subscription): the pin holds it there through
  /// every limit, each waiting for its reset, and no rule moves it; your
  /// own pick still does, and the pin holds it on the new one. Null while
  /// unpinned. Last, as a migration adds its column.
  late final _is.ColumnDateTime pinnedAt;

  /// Who pinned it, by name; null for you.
  late final _is.ColumnString pinnedBy;

  /// When you, or its coordinator, picked [subscriptionId] for it (S221;
  /// subscriptions.md, Pin a subscription): the pick waits for the launch
  /// that takes it, its next rest's relaunch, its resume, or the move a
  /// usage limit that holds it makes there at once, and no rule decides
  /// its move meanwhile. Null for none: once its new process runs there,
  /// or the pick was taken back. Last, as a migration adds its column.
  late final _is.ColumnDateTime subscriptionPickedAt;

  /// When your last message in it went in (S292; ChatListRow.wroteAt), in
  /// UTC: typed, queued or held, as the server took it (AgentService), or
  /// as it was made with your first message as its task. Never set by its
  /// being made alone, a session brought in or anything an agent writes;
  /// null before your first. Last, as a migration adds its column.
  late final _is.ColumnDateTime wroteAt;

  /// The tab its model follows (S568; other-agents.md, *Models from the
  /// agent*, picker/p10 A): a main model named with no version, as Opus or
  /// astra, by its name in config/models.yaml, whose latest every launch
  /// passes, and which it moves onto at its rest once that latest moves.
  /// Set as it's made: the tab, or that tab's latest id, its card's pick
  /// names, else the tab its role's file names by its short name, as
  /// `opus`, else the tab its agent's own default is; and by each pick it
  /// takes. Null for a model by its id: one picked under ⋯ that no tab's
  /// latest is, a role's that names a version, as `gpt-6.1-terra`, a
  /// session brought in, and a `/model` typed in its terminal. Last, as a
  /// migration adds its column.
  late final _is.ColumnString followsTab;

  /// Whether [followsTab] holds what it follows (S568): true once it's
  /// set, as it's made, and for a row from before it, which kept only an
  /// id, once the server's start decided it: the tab whose family its id
  /// is in, unless its role's file names a version; null until then.
  /// Last, as a migration adds its column.
  late final _is.ColumnBool followsKept;

  /// The title its latest Start fresh kept as [name] (L553), which Undo
  /// takes back while it's still its name; null where it had a name of
  /// yours, or no title. Last, as a migration adds its column.
  late final _is.ColumnString freshName;

  /// The id the app sent its launch with (S629; ChatListRow.sendId), for
  /// good: a launch of that id sent again starts no other. Null for one
  /// launched with none. Last, as a migration adds its column.
  late final _is.ColumnString sendId;

  /// The pictures of [draft] in their places, the chips you picked in it
  /// and what the app keeps beside it (S748; ChatDraft), written with it;
  /// null for none. Last, as a migration adds its column.
  late final _is.ColumnSerializable<List<_idf2zsro.DraftImage>> draftImages;

  late final _is.ColumnSerializable<List<_ilm8ku4h.MessageChip>> draftChips;

  late final _is.ColumnString draftExtra;

  /// Which write of which device's [draft] is ([ChatDraft.write]). Last, as a
  /// migration adds its column.
  late final _is.ColumnSerializable<_itibyyxg.DraftWrite> draftWrite;

  @override
  List<_is.Column> get columns => [
    id,
    agentKind,
    cwd,
    createdAt,
    avatarSeed,
    name,
    sessionId,
    role,
    roleBody,
    coordinatorChatId,
    memberName,
    tokenHash,
    tokenSecret,
    projectId,
    autoCompact,
    heldLineId,
    heldDequeues,
    draft,
    draftAt,
    draftVersion,
    model,
    effort,
    permissionMode,
    launchKept,
    skillsHash,
    seenAt,
    answeredAt,
    answersReadTo,
    newsAt,
    removedLinks,
    freshFrom,
    deletedAt,
    staged,
    leftOutHash,
    agentRecord,
    columnsBefore,
    subscriptionId,
    pinnedAt,
    pinnedBy,
    subscriptionPickedAt,
    wroteAt,
    followsTab,
    followsKept,
    freshName,
    sendId,
    draftImages,
    draftChips,
    draftExtra,
    draftWrite,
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
