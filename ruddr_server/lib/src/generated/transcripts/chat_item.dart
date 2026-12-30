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
import 'package:serverpod_serialization/serverpod_serialization.dart' as _iss;
import '../agents/approval_request.dart' as _icl7p5qt;
import '../agents/message_chip.dart' as _ilm8ku4h;
import '../agents/runs_on.dart' as _iqoq7scq;
import '../approvals/approval_end.dart' as _igfy4vhk;
import '../chats/call_run.dart' as _ikkby6cv;
import '../chats/interruption_cause.dart' as _ip0x67ji;
import '../decisions/decision_entry.dart' as _i4s7w8oo;
import '../github/issue_given.dart' as _imstufhz;
import '../machine/disk_trouble.dart' as _ildqwbkd;
import '../pages/page_entry.dart' as _i4e4nqib;
import '../routines/routine_line.dart' as _ic15lqp3;
import '../transcripts/agent_switch.dart' as _iy4dxirs;
import '../transcripts/chat_item_kind.dart' as _it44mc1y;
import '../transcripts/chat_page_lead.dart' as _i22l2xzg;
import '../transcripts/compaction_cause.dart' as _i2r63wp3;
import '../transcripts/goal_line.dart' as _iswh75i2;
import '../transcripts/lost_connection_line.dart' as _i7d996wz;
import '../transcripts/stop_line.dart' as _il3hz2r7;
import '../transcripts/subscription_line.dart' as _iu9wy5q0;
import '../transcripts/tool_kind.dart' as _iqir2qds;

/// One item of a chat, from one transcript line (SPEC §9, §12.2).
@_is.immutable
abstract class ChatItem
    implements _is.SerializableModel, _is.ProtocolSerialization {
  const ChatItem._({
    required this.id,
    required this.kind,
    this.messageId,
    this.text,
    required this.truncated,
    this.wholeLength,
    this.wholeAt,
    this.toolName,
    this.toolKind,
    this.toolAsCalled,
    this.toolCallId,
    this.toolSummary,
    this.toolSummaryCode,
    this.toolFiles,
    this.artifactUrl,
    this.artifactTitle,
    this.artifactPath,
    this.artifactVersion,
    required this.running,
    this.noStep,
    this.waitsOn,
    this.waitsOnCode,
    required this.queued,
    bool? held,
    this.was,
    this.fromAsk,
    this.toYou,
    this.notSent,
    this.chips,
    this.ruddrResume,
    this.goalLine,
    this.routine,
    this.disk,
    this.fromMemory,
    this.pauseWhy,
    this.images,
    this.fromTerminal,
    this.fromName,
    this.fromChatId,
    this.toName,
    this.toChatId,
    this.result,
    this.compactionCause,
    this.contextBefore,
    this.contextAfter,
    this.compactionUnit,
    this.compactionFocus,
    this.compactionSeen,
    this.decisionId,
    this.entry,
    this.stateBlock,
    this.pageId,
    this.pageEntry,
    this.issue,
    this.approval,
    this.approvalEnd,
    this.wentAt,
    this.stop,
    this.runsOn,
    this.subscriptionLine,
    this.agentSwitch,
    this.lostConnection,
    this.failureCause,
    this.fromTranscript,
    this.threadId,
    this.failure,
    this.lead,
    this.runId,
    this.runAt,
    this.ran,
    this.encrypted,
    this.sendId,
    required this.at,
  }) : held = held ?? false;

  const factory ChatItem({
    required String id,
    required _it44mc1y.ChatItemKind kind,
    String? messageId,
    String? text,
    required bool truncated,
    int? wholeLength,
    String? wholeAt,
    String? toolName,
    _iqir2qds.ToolKind? toolKind,
    String? toolAsCalled,
    String? toolCallId,
    String? toolSummary,
    bool? toolSummaryCode,
    List<String>? toolFiles,
    String? artifactUrl,
    String? artifactTitle,
    String? artifactPath,
    int? artifactVersion,
    required bool running,
    bool? noStep,
    String? waitsOn,
    bool? waitsOnCode,
    required bool queued,
    bool? held,
    String? was,
    bool? fromAsk,
    bool? toYou,
    String? notSent,
    List<_ilm8ku4h.MessageChip>? chips,
    bool? ruddrResume,
    _iswh75i2.GoalLine? goalLine,
    _ic15lqp3.RoutineLine? routine,
    _ildqwbkd.DiskTrouble? disk,
    bool? fromMemory,
    String? pauseWhy,
    List<String>? images,
    String? fromTerminal,
    String? fromName,
    int? fromChatId,
    String? toName,
    int? toChatId,
    String? result,
    _i2r63wp3.CompactionCause? compactionCause,
    int? contextBefore,
    int? contextAfter,
    String? compactionUnit,
    String? compactionFocus,
    bool? compactionSeen,
    int? decisionId,
    _i4s7w8oo.DecisionEntry? entry,
    String? stateBlock,
    int? pageId,
    _i4e4nqib.PageEntry? pageEntry,
    _imstufhz.IssueGiven? issue,
    _icl7p5qt.ApprovalRequest? approval,
    _igfy4vhk.ApprovalEnd? approvalEnd,
    DateTime? wentAt,
    _il3hz2r7.StopLine? stop,
    _iqoq7scq.RunsOn? runsOn,
    _iu9wy5q0.SubscriptionLine? subscriptionLine,
    _iy4dxirs.AgentSwitch? agentSwitch,
    _i7d996wz.LostConnectionLine? lostConnection,
    _ip0x67ji.InterruptionCause? failureCause,
    bool? fromTranscript,
    int? threadId,
    String? failure,
    _i22l2xzg.ChatPageLead? lead,
    String? runId,
    int? runAt,
    _ikkby6cv.CallRun? ran,
    bool? encrypted,
    String? sendId,
    required DateTime at,
  }) = _ChatItemImpl;

  factory ChatItem.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatItem(
      id: jsonSerialization['id'] as String,
      kind: _it44mc1y.ChatItemKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      messageId: jsonSerialization['messageId'] as String?,
      text: jsonSerialization['text'] as String?,
      truncated: _is.BoolJsonExtension.fromJson(jsonSerialization['truncated']),
      wholeLength: jsonSerialization['wholeLength'] as int?,
      wholeAt: jsonSerialization['wholeAt'] as String?,
      toolName: jsonSerialization['toolName'] as String?,
      toolKind: jsonSerialization['toolKind'] == null
          ? null
          : _iqir2qds.ToolKind.fromJson(
              (jsonSerialization['toolKind'] as String),
            ),
      toolAsCalled: jsonSerialization['toolAsCalled'] as String?,
      toolCallId: jsonSerialization['toolCallId'] as String?,
      toolSummary: jsonSerialization['toolSummary'] as String?,
      toolSummaryCode: jsonSerialization['toolSummaryCode'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(
              jsonSerialization['toolSummaryCode'],
            ),
      toolFiles: jsonSerialization['toolFiles'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<String>>(
              jsonSerialization['toolFiles'],
            ),
      artifactUrl: jsonSerialization['artifactUrl'] as String?,
      artifactTitle: jsonSerialization['artifactTitle'] as String?,
      artifactPath: jsonSerialization['artifactPath'] as String?,
      artifactVersion: jsonSerialization['artifactVersion'] as int?,
      running: _is.BoolJsonExtension.fromJson(jsonSerialization['running']),
      noStep: jsonSerialization['noStep'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['noStep']),
      waitsOn: jsonSerialization['waitsOn'] as String?,
      waitsOnCode: jsonSerialization['waitsOnCode'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['waitsOnCode']),
      queued: _is.BoolJsonExtension.fromJson(jsonSerialization['queued']),
      held: jsonSerialization['held'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['held']),
      was: jsonSerialization['was'] as String?,
      fromAsk: jsonSerialization['fromAsk'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['fromAsk']),
      toYou: jsonSerialization['toYou'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['toYou']),
      notSent: jsonSerialization['notSent'] as String?,
      chips: jsonSerialization['chips'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_ilm8ku4h.MessageChip>>(
              jsonSerialization['chips'],
            ),
      ruddrResume: jsonSerialization['ruddrResume'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['ruddrResume']),
      goalLine: jsonSerialization['goalLine'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_iswh75i2.GoalLine>(
              jsonSerialization['goalLine'],
            ),
      routine: jsonSerialization['routine'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_ic15lqp3.RoutineLine>(
              jsonSerialization['routine'],
            ),
      disk: jsonSerialization['disk'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_ildqwbkd.DiskTrouble>(
              jsonSerialization['disk'],
            ),
      fromMemory: jsonSerialization['fromMemory'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['fromMemory']),
      pauseWhy: jsonSerialization['pauseWhy'] as String?,
      images: jsonSerialization['images'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<String>>(
              jsonSerialization['images'],
            ),
      fromTerminal: jsonSerialization['fromTerminal'] as String?,
      fromName: jsonSerialization['fromName'] as String?,
      fromChatId: jsonSerialization['fromChatId'] as int?,
      toName: jsonSerialization['toName'] as String?,
      toChatId: jsonSerialization['toChatId'] as int?,
      result: jsonSerialization['result'] as String?,
      compactionCause: jsonSerialization['compactionCause'] == null
          ? null
          : _i2r63wp3.CompactionCause.fromJson(
              (jsonSerialization['compactionCause'] as String),
            ),
      contextBefore: jsonSerialization['contextBefore'] as int?,
      contextAfter: jsonSerialization['contextAfter'] as int?,
      compactionUnit: jsonSerialization['compactionUnit'] as String?,
      compactionFocus: jsonSerialization['compactionFocus'] as String?,
      compactionSeen: jsonSerialization['compactionSeen'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['compactionSeen']),
      decisionId: jsonSerialization['decisionId'] as int?,
      entry: jsonSerialization['entry'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_i4s7w8oo.DecisionEntry>(
              jsonSerialization['entry'],
            ),
      stateBlock: jsonSerialization['stateBlock'] as String?,
      pageId: jsonSerialization['pageId'] as int?,
      pageEntry: jsonSerialization['pageEntry'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_i4e4nqib.PageEntry>(
              jsonSerialization['pageEntry'],
            ),
      issue: jsonSerialization['issue'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_imstufhz.IssueGiven>(
              jsonSerialization['issue'],
            ),
      approval: jsonSerialization['approval'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_icl7p5qt.ApprovalRequest>(
              jsonSerialization['approval'],
            ),
      approvalEnd: jsonSerialization['approvalEnd'] == null
          ? null
          : _igfy4vhk.ApprovalEnd.fromJson(
              (jsonSerialization['approvalEnd'] as String),
            ),
      wentAt: jsonSerialization['wentAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['wentAt']),
      stop: jsonSerialization['stop'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_il3hz2r7.StopLine>(
              jsonSerialization['stop'],
            ),
      runsOn: jsonSerialization['runsOn'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_iqoq7scq.RunsOn>(
              jsonSerialization['runsOn'],
            ),
      subscriptionLine: jsonSerialization['subscriptionLine'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_iu9wy5q0.SubscriptionLine>(
              jsonSerialization['subscriptionLine'],
            ),
      agentSwitch: jsonSerialization['agentSwitch'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_iy4dxirs.AgentSwitch>(
              jsonSerialization['agentSwitch'],
            ),
      lostConnection: jsonSerialization['lostConnection'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_i7d996wz.LostConnectionLine>(
              jsonSerialization['lostConnection'],
            ),
      failureCause: jsonSerialization['failureCause'] == null
          ? null
          : _ip0x67ji.InterruptionCause.fromJson(
              (jsonSerialization['failureCause'] as String),
            ),
      fromTranscript: jsonSerialization['fromTranscript'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['fromTranscript']),
      threadId: jsonSerialization['threadId'] as int?,
      failure: jsonSerialization['failure'] as String?,
      lead: jsonSerialization['lead'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_i22l2xzg.ChatPageLead>(
              jsonSerialization['lead'],
            ),
      runId: jsonSerialization['runId'] as String?,
      runAt: jsonSerialization['runAt'] as int?,
      ran: jsonSerialization['ran'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_ikkby6cv.CallRun>(
              jsonSerialization['ran'],
            ),
      encrypted: jsonSerialization['encrypted'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['encrypted']),
      sendId: jsonSerialization['sendId'] as String?,
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
    );
  }

  /// Stable across pages and the live tail: Claude's entry uuid (or a
  /// queued message's delivery id), Codex's item or call id. An item only
  /// the live tail brings has an id starting with `live:` (SPEC §12.3).
  final String id;

  final _it44mc1y.ChatItemKind kind;

  /// Groups the blocks of one assistant message.
  final String? messageId;

  /// A tool's text is cut at 4 KB, and [truncated] says so. In a chat's
  /// model and its history, a tool's result holds only the lines the app
  /// reads of its output, a refusal of the agents' CLI and a last line that
  /// is a path, and none without them (S615).
  final String? text;

  final bool truncated;

  /// The whole length of an item's text that came cut (S154): on a page,
  /// a tool's the adapter cut at 4 KB ([truncated]); in a chat's model
  /// and its history, any item but your and its agent's words, which go
  /// whole, whose text, summary or result is over 1,024 characters, cut
  /// to them, the length the longest has in its transcript. `chat.item`
  /// reads it whole as it opens. Null for an item sent whole.
  final int? wholeLength;

  /// Where an item a chat's model and its history cut reads whole (S154),
  /// opaque: its transcript and its line's byte offset, as a page's
  /// cursor names them, and its id. `chat.item` takes it, and reads that
  /// line alone. Null for one they send whole, or one no transcript's
  /// line holds, which they send whole too.
  final String? wholeAt;

  final String? toolName;

  /// A call's kind (S424; other-agents.md, *A call's kind*), as its
  /// adapter gives it from its tool as its agent named it, which its icon
  /// draws; [toolName] stays the line's name, Other's words, and
  /// [toolAsCalled] names the tool for the icon's tip. Null for any other
  /// item; a server before S424 sends none.
  final _iqir2qds.ToolKind? toolKind;

  /// The tool as its agent called it, as its record names the call (S424;
  /// other-agents.md, *A call's name*; SPEC §12.1's raw word beside
  /// [toolKind]), which the icon's tip names (tool-icons/p1 A): Claude's
  /// tool, `Bash` or `mcp__probe__echo`; Codex's call's name, `exec`, its
  /// item's type, `CommandExecution`, an MCP call's `tool`, `echo`, an
  /// extension's `kind`, `web.search`; Grok's tool, `shellToolCall`;
  /// agy's, `run_command`. [toolName] keeps the line's own name, `command`
  /// for any agent's shell. Null for any other item.
  final String? toolAsCalled;

  /// Pairs a call with its result.
  final String? toolCallId;

  final String? toolSummary;

  /// Whether [toolSummary], a call's words, is code (S426; other-agents.md,
  /// *A call's name*), as its adapter reads its tool: a command, a path's
  /// pattern, a URL or a patch, which its line sets as code; false for
  /// words, set in Geist: the agent's own, as Claude's description of a
  /// Bash call, a search's query, a task's description, a to-do, and those
  /// of any tool its adapter doesn't know. Null for any other item, and
  /// from a server before S426.
  final bool? toolSummaryCode;

  /// The files a call names by their paths, as its adapter reads them
  /// (L272; chat.md, *A file's line leads with its name*): Claude's Read,
  /// Write, Edit, MultiEdit and NotebookEdit, Artifact's file or each of
  /// its files, and each file a Codex patch changes. A call's line leads
  /// with its file's name when it has one. Null for a call that names
  /// none, and for any other item.
  final List<String>? toolFiles;

  final String? artifactUrl;

  final String? artifactTitle;

  /// The file an artifact was published from, as Claude's record names it
  /// (S103): its `frame-link`'s path, or its publish's.
  final String? artifactPath;

  /// An artifact publish's number among its address's, as `v3` counts it
  /// (S103): its result's `seq`.
  final int? artifactVersion;

  /// A call with no result in what the server read after it. A later
  /// result with the same toolCallId ends it.
  final bool running;

  /// No step of its agent's (S321), drawn as any item: a call that runs no
  /// command of its own, a Codex `exec` script that only polls a command
  /// left running, with write_stdin (S58), drawn running, the chat's row
  /// and its line naming the command it waits on, or a script that names
  /// no command, whose item, a file or a tool's argument, names the step
  /// once it lands, as its source never does (S336); or a command's record
  /// that lands once its agent took another step since its call's output,
  /// or since its latest poll of that command, ended, as Codex's
  /// CommandExecution of a command left running does, taking the place of
  /// that call. Its agent's words, and the step that names its line, stay
  /// as they were. A record that lands before any other step stands for
  /// its call, or its poll, a step. Null for any other item.
  final bool? noStep;

  /// The command a poll waits on (S321): the one the call whose output
  /// named the session it polls left running, as that call names it. Null
  /// for any other item, and for a poll whose session no call read names.
  final String? waitsOn;

  /// Whether [waitsOn] is code (S426), as the call that left its command
  /// running marks its words ([toolSummaryCode]). Null with no [waitsOn],
  /// for one whose mark no reading kept, and from a server before S426.
  final bool? waitsOnCode;

  /// A message you sent mid-turn that the agent hasn't taken yet: live
  /// only, never on a page. Its id starts with `live:q:`, or `held:` for
  /// one [held].
  final bool queued;

  /// A message the server keeps on disk for the chat's agent until it is
  /// ready (SPEC §21), which Cancel deletes while it waits: queued, not
  /// yet Claude's own.
  final bool held;

  /// The id this message of yours stood under until it was put back (S934),
  /// as Up in another box took your agent's whole queue out: [queued] again
  /// under a new id, or [held], or [notSent]. The change that brings it tells
  /// that id gone, so that one takes the other's place. Null for any other
  /// item, and once the server started again.
  final String? was;

  /// Whether this [queued] message of yours is an ask you sent from a review's
  /// or an issue's sheet (S900): it draws your words as any does, but came from
  /// no box of its chat, so Up in none takes it back (S934). It says so while
  /// it's queued, [held] or [notSent]; null for any other item.
  final bool? fromAsk;

  /// Whether these words of its agent's are a message to you though the turn
  /// isn't yours (S941; quiet.md, *Whose turn it is*): those that end a turn your
  /// own words began elsewhere, a note, an answer or a question on its state, or
  /// one that the end of a job left running in such a turn began. The app draws
  /// them as a bubble, and all else in that turn as its run. It says so as they're
  /// read, and no more once a step of its agent's follows them there; null for any
  /// other item.
  final bool? toYou;

  /// Why a message of yours the server held never went in (S766), in
  /// Ruddr's words, one short line, such as "its agent ended": it's Not
  /// sent, still [held] and [queued] by the same id, for an app from
  /// before, and goes only by agents.sendAgain; agents.cancel takes it out.
  /// Null for any other item.
  final String? notSent;

  /// The skills, commands and files you picked in a [held] message of
  /// yours, each where it stands in [text] (S766), so Edit puts them back
  /// from any device. Null for none, and for any other item.
  final List<_ilm8ku4h.MessageChip>? chips;

  /// Whether it is Ruddr's resume ([ChatItemKind.notice]; S146, A165):
  /// "Continue where you stopped.", which the server typed into the agent
  /// as its `<ruddr-resume>` note, so that the app knows it by its label,
  /// never by its words. Null for any other item.
  final bool? ruddrResume;

  /// A goal's or a loop's line (S531; goals.md, The thread tells each
  /// step): on your message that set one, its kind and interval; on an
  /// information line ([ChatItemKind.notice]), the step it tells, so that
  /// the app knows it by its label, never by its words. Null for any other
  /// item, and from a server before S531.
  final _iswh75i2.GoalLine? goalLine;

  /// A routine's line ([ChatItemKind.routine], [ChatItemKind.routineRun];
  /// S682): the routine, and what its line tells of it. Null for any other
  /// item.
  final _ic15lqp3.RoutineLine? routine;

  /// A line of when your PC's disk took no writes
  /// ([ChatItemKind.diskOutage]; S749): from when to when. Null for any
  /// other item.
  final _ildqwbkd.DiskTrouble? disk;

  /// Whether your agent's words are shown from the server's memory (S749;
  /// loading.md, A disk that takes no writes): your PC's disk took no
  /// writes as its turn ended, so its own record doesn't have them. The
  /// same item comes again without it once the server keeps them, and goes
  /// once its agent's record has them. Null for any other item.
  final bool? fromMemory;

  /// A pause's line a restart made ([ChatItemKind.paused], in its own
  /// chat; S233): what stopped its terminal, as hc told it, "WSL
  /// restarted", "WSL shut down", "hc's holder stopped" or "hc was
  /// stopped". Null for every other item.
  final String? pauseWhy;

  /// The chat's own images your message carried (S72), in order: their
  /// ids, the names `chat.image` serves them by. The agent got each one's
  /// path; the text keeps the words alone, and an image the transcript
  /// holds that isn't the chat's own stays `[image]` in it.
  final List<String>? images;

  /// A message from another agent ([ChatItemKind.fromAgent]): the hc
  /// terminal that sent it, as its wrapper names it (`t7`), or its
  /// sender's chat, for one with no terminal as it went in (`chat:7`).
  final String? fromTerminal;

  /// Its sender's name, as the wrapper gives it: its chat's, or its
  /// terminal's in hc.
  final String? fromName;

  /// The chat whose agent ran in that terminal, or that address names,
  /// when it is one of the app's.
  final int? fromChatId;

  /// A team line ([ChatItemKind.startedAgent], [ChatItemKind.toAgent]):
  /// the member it names as the call typed it (`--name` or the role for a
  /// start; `coordinator` for a member's coordinator). A [held] message's:
  /// the paused member its @ named, resuming for it, which it waits for.
  /// A line of your housekeeping's (S358; ChatItemKind.renamedChat to
  /// wroteNote): the name the chat or the project showed just before the
  /// change, a made project's folder as its call named it; null for the
  /// caller's own chat, and for a chat that showed none.
  final String? toName;

  /// The chat of the member [toName] named when the call ran, when the
  /// server can tell: the one that start made, or the one a send reached;
  /// a [held] message's, the one resuming; a housekeeping line's, the chat
  /// it changed (S358).
  final int? toChatId;

  /// A team line's result, the line the agents' CLI printed, when the same
  /// transcript line holds it (Codex). Claude's comes as the toolResult
  /// with the line's toolCallId, which holds here the lines the app reads
  /// of its whole output; a chat's model and its history send them as its
  /// [text] (S615).
  final String? result;

  /// A compaction line ([ChatItemKind.compaction]): why it ran, and the
  /// agent's context before and after it, in tokens, when the transcript
  /// tells (SPEC §22). Codex's gives no after.
  final _i2r63wp3.CompactionCause? compactionCause;

  final int? contextBefore;

  final int? contextAfter;

  /// A compaction line's facts beside its cause (compaction.md, Each
  /// compactor): the unit it compacted for, as `S163`, and its
  /// coordinator's focus, its first ask's.
  final String? compactionUnit;

  final String? compactionFocus;

  /// False for a compaction that wasn't seen within its limit, the
  /// server's own line, with no figures (compaction-path/p2 A); null for
  /// one its transcript shows.
  final bool? compactionSeen;

  /// A decision's card or line ([ChatItemKind.decisionCard],
  /// [ChatItemKind.decisionLine]): the decision, by its row's id.
  final int? decisionId;

  /// A decision's line: the entry of its thread it stands for, your note,
  /// your answer or a patch.
  final _i4s7w8oo.DecisionEntry? entry;

  /// A line of the chat's state ([ChatItemKind.stateUpdated],
  /// [ChatItemKind.stateDropped]): its block's id, as `s24` or `now`.
  final String? stateBlock;

  /// A page's card or line ([ChatItemKind.pageCard],
  /// [ChatItemKind.pageLine]): the page, by its row's id.
  final int? pageId;

  /// A page's line: the entry of its thread it stands for, your note, your
  /// write or a version.
  final _i4e4nqib.PageEntry? pageEntry;

  /// An issue's card ([ChatItemKind.issueCard]; A688): which it is, and its
  /// title as Start gave it. Null for any other item.
  final _imstufhz.IssueGiven? issue;

  /// An Allow? that went ([ChatItemKind.approval], S31): the request as
  /// its card showed it, what became of it, and when it went.
  final _icl7p5qt.ApprovalRequest? approval;

  final _igfy4vhk.ApprovalEnd? approvalEnd;

  /// When its Allow? went, or its stop was over.
  final DateTime? wentAt;

  /// A stop's line ([ChatItemKind.stopped], S747): why it stopped, and
  /// which agent.
  final _il3hz2r7.StopLine? stop;

  /// A pick's line ([ChatItemKind.runsOn], S85): what you picked, the
  /// model by its name.
  final _iqoq7scq.RunsOn? runsOn;

  /// A switch's line at a limit ([ChatItemKind.limitReached],
  /// [ChatItemKind.switchedSubscription], S204): the subscription, and
  /// what ran out or what it runs on from here.
  final _iu9wy5q0.SubscriptionLine? subscriptionLine;

  /// A move's line to another agent ([ChatItemKind.switchedAgent], S650):
  /// from which agent to which, and what the new one runs on.
  final _iy4dxirs.AgentSwitch? agentSwitch;

  /// A lost connection's line ([ChatItemKind.lostConnection], S244): the
  /// run of tries it stands for.
  final _i7d996wz.LostConnectionLine? lostConnection;

  /// Why its line's turn ended short (S146), as its adapter reads it: a
  /// lost connection or capacity's line is its run's, which its
  /// lostConnection line stands for (S244); unknown for a failure whose
  /// cause it maps to none (S549); null for any other item.
  final _ip0x67ji.InterruptionCause? failureCause;

  /// True for an item its agent's transcript made (S242): set by the one
  /// maker of the vendor adapters' items and by a fill's rests, which
  /// stand for its lines; null for each of Ruddr's own lines, whatever
  /// makes them, the server's records, their live lines and what it holds
  /// for the agent. Its own, never a set of what the chat holds now: a
  /// run's stamps read it ([isRuddrs]).
  final bool? fromTranscript;

  /// The chat's thread it is in (S94; threads.md), by its row's id: your
  /// message tagged with it, the turn that message started, or its
  /// agent's reply there. The chat's pages leave these out and the
  /// thread's pages hold them; the chat's live stream brings them marked.
  /// A thread's line ([ChatItemKind.threadLine]): the thread it stands
  /// for.
  final int? threadId;

  /// A move's line that couldn't come back ([ChatItemKind.newVersion],
  /// S147): that its agent didn't start, in words for a person, why being in
  /// the server's log (S839); null for one that came back.
  final String? failure;

  /// A run's rest ([ChatItemKind.runRest], A170): where the turns stand
  /// after the lines it stands for, as a page's lead says where they stand
  /// as it begins.
  final _i22l2xzg.ChatPageLead? lead;

  /// A line of a run, as the thread folds the chat's items (S238; A174):
  /// its run, by the id of the run's first line, and its place in it from
  /// 0, [runAt]. A rest's are its run's and the place of the first line it
  /// stands for; each line it stands for is a place, [wholeLength] of
  /// them. The same line has the same run and place on every page, in the
  /// turn, the fill and the live tail. Null for an item that is no run's
  /// line, a thread's own, and a line of a run whose start lies further
  /// back than its page's lead could read (§9.2).
  final String? runId;

  final int? runAt;

  /// The subagent this call started, or wrote to (S976): what opens its run. On
  /// the call, or, as an artifact's address is, on its result by the same
  /// [toolCallId], which comes once Claude names it. Null for any other item,
  /// one whose subagent isn't told, and from a server before S976.
  final _ikkby6cv.CallRun? ran;

  /// Whether this message's words are encrypted by the agent that sent it, so
  /// that none can be shown (S976): [text] is empty. As Codex's to its
  /// subagents. Null for any other item.
  final bool? encrypted;

  /// The id the app sent your message with (S307; startup.md, A message
  /// is on its way until a caught-up server confirms or refuses it): on
  /// the line of yours the server typed, once that line proved it, so
  /// the app pairs its message by its id, never by its words. On a [held]
  /// one of yours too (S766), as it waits and once it's [notSent]. Null for
  /// any other item.
  final String? sendId;

  final DateTime at;

  /// Returns a shallow copy of this [ChatItem]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ChatItem copyWith({
    String? id,
    _it44mc1y.ChatItemKind? kind,
    String? messageId,
    String? text,
    bool? truncated,
    int? wholeLength,
    String? wholeAt,
    String? toolName,
    _iqir2qds.ToolKind? toolKind,
    String? toolAsCalled,
    String? toolCallId,
    String? toolSummary,
    bool? toolSummaryCode,
    List<String>? toolFiles = const _is.$UndefinedList<String>(),
    String? artifactUrl,
    String? artifactTitle,
    String? artifactPath,
    int? artifactVersion,
    bool? running,
    bool? noStep,
    String? waitsOn,
    bool? waitsOnCode,
    bool? queued,
    bool? held,
    String? was,
    bool? fromAsk,
    bool? toYou,
    String? notSent,
    List<_ilm8ku4h.MessageChip>? chips =
        const _is.$UndefinedList<_ilm8ku4h.MessageChip>(),
    bool? ruddrResume,
    _iswh75i2.GoalLine? goalLine = const _UndefinedChatItem$goalLine(),
    _ic15lqp3.RoutineLine? routine = const _UndefinedChatItem$routine(),
    _ildqwbkd.DiskTrouble? disk = const _UndefinedChatItem$disk(),
    bool? fromMemory,
    String? pauseWhy,
    List<String>? images = const _is.$UndefinedList<String>(),
    String? fromTerminal,
    String? fromName,
    int? fromChatId,
    String? toName,
    int? toChatId,
    String? result,
    _i2r63wp3.CompactionCause? compactionCause,
    int? contextBefore,
    int? contextAfter,
    String? compactionUnit,
    String? compactionFocus,
    bool? compactionSeen,
    int? decisionId,
    _i4s7w8oo.DecisionEntry? entry = const _UndefinedChatItem$entry(),
    String? stateBlock,
    int? pageId,
    _i4e4nqib.PageEntry? pageEntry = const _UndefinedChatItem$pageEntry(),
    _imstufhz.IssueGiven? issue = const _UndefinedChatItem$issue(),
    _icl7p5qt.ApprovalRequest? approval = const _UndefinedChatItem$approval(),
    _igfy4vhk.ApprovalEnd? approvalEnd,
    DateTime? wentAt = const _is.$UndefinedDateTime(),
    _il3hz2r7.StopLine? stop = const _UndefinedChatItem$stop(),
    _iqoq7scq.RunsOn? runsOn = const _UndefinedChatItem$runsOn(),
    _iu9wy5q0.SubscriptionLine? subscriptionLine =
        const _UndefinedChatItem$subscriptionLine(),
    _iy4dxirs.AgentSwitch? agentSwitch = const _UndefinedChatItem$agentSwitch(),
    _i7d996wz.LostConnectionLine? lostConnection =
        const _UndefinedChatItem$lostConnection(),
    _ip0x67ji.InterruptionCause? failureCause,
    bool? fromTranscript,
    int? threadId,
    String? failure,
    _i22l2xzg.ChatPageLead? lead = const _UndefinedChatItem$lead(),
    String? runId,
    int? runAt,
    _ikkby6cv.CallRun? ran = const _UndefinedChatItem$ran(),
    bool? encrypted,
    String? sendId,
    DateTime? at,
  });
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is ChatItem &&
            (identical(
                  other.id,
                  id,
                ) ||
                other.id == id) &&
            (identical(
                  other.kind,
                  kind,
                ) ||
                other.kind == kind) &&
            (identical(
                  other.messageId,
                  messageId,
                ) ||
                other.messageId == messageId) &&
            (identical(
                  other.text,
                  text,
                ) ||
                other.text == text) &&
            (identical(
                  other.truncated,
                  truncated,
                ) ||
                other.truncated == truncated) &&
            (identical(
                  other.wholeLength,
                  wholeLength,
                ) ||
                other.wholeLength == wholeLength) &&
            (identical(
                  other.wholeAt,
                  wholeAt,
                ) ||
                other.wholeAt == wholeAt) &&
            (identical(
                  other.toolName,
                  toolName,
                ) ||
                other.toolName == toolName) &&
            (identical(
                  other.toolKind,
                  toolKind,
                ) ||
                other.toolKind == toolKind) &&
            (identical(
                  other.toolAsCalled,
                  toolAsCalled,
                ) ||
                other.toolAsCalled == toolAsCalled) &&
            (identical(
                  other.toolCallId,
                  toolCallId,
                ) ||
                other.toolCallId == toolCallId) &&
            (identical(
                  other.toolSummary,
                  toolSummary,
                ) ||
                other.toolSummary == toolSummary) &&
            (identical(
                  other.toolSummaryCode,
                  toolSummaryCode,
                ) ||
                other.toolSummaryCode == toolSummaryCode) &&
            const _iss.DeepCollectionEquality().equals(
              other.toolFiles,
              toolFiles,
            ) &&
            (identical(
                  other.artifactUrl,
                  artifactUrl,
                ) ||
                other.artifactUrl == artifactUrl) &&
            (identical(
                  other.artifactTitle,
                  artifactTitle,
                ) ||
                other.artifactTitle == artifactTitle) &&
            (identical(
                  other.artifactPath,
                  artifactPath,
                ) ||
                other.artifactPath == artifactPath) &&
            (identical(
                  other.artifactVersion,
                  artifactVersion,
                ) ||
                other.artifactVersion == artifactVersion) &&
            (identical(
                  other.running,
                  running,
                ) ||
                other.running == running) &&
            (identical(
                  other.noStep,
                  noStep,
                ) ||
                other.noStep == noStep) &&
            (identical(
                  other.waitsOn,
                  waitsOn,
                ) ||
                other.waitsOn == waitsOn) &&
            (identical(
                  other.waitsOnCode,
                  waitsOnCode,
                ) ||
                other.waitsOnCode == waitsOnCode) &&
            (identical(
                  other.queued,
                  queued,
                ) ||
                other.queued == queued) &&
            (identical(
                  other.held,
                  held,
                ) ||
                other.held == held) &&
            (identical(
                  other.was,
                  was,
                ) ||
                other.was == was) &&
            (identical(
                  other.fromAsk,
                  fromAsk,
                ) ||
                other.fromAsk == fromAsk) &&
            (identical(
                  other.toYou,
                  toYou,
                ) ||
                other.toYou == toYou) &&
            (identical(
                  other.notSent,
                  notSent,
                ) ||
                other.notSent == notSent) &&
            const _iss.DeepCollectionEquality().equals(
              other.chips,
              chips,
            ) &&
            (identical(
                  other.ruddrResume,
                  ruddrResume,
                ) ||
                other.ruddrResume == ruddrResume) &&
            (identical(
                  other.goalLine,
                  goalLine,
                ) ||
                other.goalLine == goalLine) &&
            (identical(
                  other.routine,
                  routine,
                ) ||
                other.routine == routine) &&
            (identical(
                  other.disk,
                  disk,
                ) ||
                other.disk == disk) &&
            (identical(
                  other.fromMemory,
                  fromMemory,
                ) ||
                other.fromMemory == fromMemory) &&
            (identical(
                  other.pauseWhy,
                  pauseWhy,
                ) ||
                other.pauseWhy == pauseWhy) &&
            const _iss.DeepCollectionEquality().equals(
              other.images,
              images,
            ) &&
            (identical(
                  other.fromTerminal,
                  fromTerminal,
                ) ||
                other.fromTerminal == fromTerminal) &&
            (identical(
                  other.fromName,
                  fromName,
                ) ||
                other.fromName == fromName) &&
            (identical(
                  other.fromChatId,
                  fromChatId,
                ) ||
                other.fromChatId == fromChatId) &&
            (identical(
                  other.toName,
                  toName,
                ) ||
                other.toName == toName) &&
            (identical(
                  other.toChatId,
                  toChatId,
                ) ||
                other.toChatId == toChatId) &&
            (identical(
                  other.result,
                  result,
                ) ||
                other.result == result) &&
            (identical(
                  other.compactionCause,
                  compactionCause,
                ) ||
                other.compactionCause == compactionCause) &&
            (identical(
                  other.contextBefore,
                  contextBefore,
                ) ||
                other.contextBefore == contextBefore) &&
            (identical(
                  other.contextAfter,
                  contextAfter,
                ) ||
                other.contextAfter == contextAfter) &&
            (identical(
                  other.compactionUnit,
                  compactionUnit,
                ) ||
                other.compactionUnit == compactionUnit) &&
            (identical(
                  other.compactionFocus,
                  compactionFocus,
                ) ||
                other.compactionFocus == compactionFocus) &&
            (identical(
                  other.compactionSeen,
                  compactionSeen,
                ) ||
                other.compactionSeen == compactionSeen) &&
            (identical(
                  other.decisionId,
                  decisionId,
                ) ||
                other.decisionId == decisionId) &&
            (identical(
                  other.entry,
                  entry,
                ) ||
                other.entry == entry) &&
            (identical(
                  other.stateBlock,
                  stateBlock,
                ) ||
                other.stateBlock == stateBlock) &&
            (identical(
                  other.pageId,
                  pageId,
                ) ||
                other.pageId == pageId) &&
            (identical(
                  other.pageEntry,
                  pageEntry,
                ) ||
                other.pageEntry == pageEntry) &&
            (identical(
                  other.issue,
                  issue,
                ) ||
                other.issue == issue) &&
            (identical(
                  other.approval,
                  approval,
                ) ||
                other.approval == approval) &&
            (identical(
                  other.approvalEnd,
                  approvalEnd,
                ) ||
                other.approvalEnd == approvalEnd) &&
            (identical(
                  other.wentAt,
                  wentAt,
                ) ||
                other.wentAt == wentAt) &&
            (identical(
                  other.stop,
                  stop,
                ) ||
                other.stop == stop) &&
            (identical(
                  other.runsOn,
                  runsOn,
                ) ||
                other.runsOn == runsOn) &&
            (identical(
                  other.subscriptionLine,
                  subscriptionLine,
                ) ||
                other.subscriptionLine == subscriptionLine) &&
            (identical(
                  other.agentSwitch,
                  agentSwitch,
                ) ||
                other.agentSwitch == agentSwitch) &&
            (identical(
                  other.lostConnection,
                  lostConnection,
                ) ||
                other.lostConnection == lostConnection) &&
            (identical(
                  other.failureCause,
                  failureCause,
                ) ||
                other.failureCause == failureCause) &&
            (identical(
                  other.fromTranscript,
                  fromTranscript,
                ) ||
                other.fromTranscript == fromTranscript) &&
            (identical(
                  other.threadId,
                  threadId,
                ) ||
                other.threadId == threadId) &&
            (identical(
                  other.failure,
                  failure,
                ) ||
                other.failure == failure) &&
            (identical(
                  other.lead,
                  lead,
                ) ||
                other.lead == lead) &&
            (identical(
                  other.runId,
                  runId,
                ) ||
                other.runId == runId) &&
            (identical(
                  other.runAt,
                  runAt,
                ) ||
                other.runAt == runAt) &&
            (identical(
                  other.ran,
                  ran,
                ) ||
                other.ran == ran) &&
            (identical(
                  other.encrypted,
                  encrypted,
                ) ||
                other.encrypted == encrypted) &&
            (identical(
                  other.sendId,
                  sendId,
                ) ||
                other.sendId == sendId) &&
            (identical(
                  other.at,
                  at,
                ) ||
                other.at == at);
  }

  @override
  int get hashCode {
    return Object.hashAll([
      runtimeType,
      id,
      kind,
      messageId,
      text,
      truncated,
      wholeLength,
      wholeAt,
      toolName,
      toolKind,
      toolAsCalled,
      toolCallId,
      toolSummary,
      toolSummaryCode,
      const _iss.DeepCollectionEquality().hash(toolFiles),
      artifactUrl,
      artifactTitle,
      artifactPath,
      artifactVersion,
      running,
      noStep,
      waitsOn,
      waitsOnCode,
      queued,
      held,
      was,
      fromAsk,
      toYou,
      notSent,
      const _iss.DeepCollectionEquality().hash(chips),
      ruddrResume,
      goalLine,
      routine,
      disk,
      fromMemory,
      pauseWhy,
      const _iss.DeepCollectionEquality().hash(images),
      fromTerminal,
      fromName,
      fromChatId,
      toName,
      toChatId,
      result,
      compactionCause,
      contextBefore,
      contextAfter,
      compactionUnit,
      compactionFocus,
      compactionSeen,
      decisionId,
      entry,
      stateBlock,
      pageId,
      pageEntry,
      issue,
      approval,
      approvalEnd,
      wentAt,
      stop,
      runsOn,
      subscriptionLine,
      agentSwitch,
      lostConnection,
      failureCause,
      fromTranscript,
      threadId,
      failure,
      lead,
      runId,
      runAt,
      ran,
      encrypted,
      sendId,
      at,
    ]);
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatItem',
      'id': id,
      'kind': kind.toJson(),
      if (messageId != null) 'messageId': messageId,
      if (text != null) 'text': text,
      'truncated': truncated,
      if (wholeLength != null) 'wholeLength': wholeLength,
      if (wholeAt != null) 'wholeAt': wholeAt,
      if (toolName != null) 'toolName': toolName,
      if (toolKind != null) 'toolKind': toolKind?.toJson(),
      if (toolAsCalled != null) 'toolAsCalled': toolAsCalled,
      if (toolCallId != null) 'toolCallId': toolCallId,
      if (toolSummary != null) 'toolSummary': toolSummary,
      if (toolSummaryCode != null) 'toolSummaryCode': toolSummaryCode,
      if (toolFiles != null) 'toolFiles': toolFiles?.toJson(),
      if (artifactUrl != null) 'artifactUrl': artifactUrl,
      if (artifactTitle != null) 'artifactTitle': artifactTitle,
      if (artifactPath != null) 'artifactPath': artifactPath,
      if (artifactVersion != null) 'artifactVersion': artifactVersion,
      'running': running,
      if (noStep != null) 'noStep': noStep,
      if (waitsOn != null) 'waitsOn': waitsOn,
      if (waitsOnCode != null) 'waitsOnCode': waitsOnCode,
      'queued': queued,
      'held': held,
      if (was != null) 'was': was,
      if (fromAsk != null) 'fromAsk': fromAsk,
      if (toYou != null) 'toYou': toYou,
      if (notSent != null) 'notSent': notSent,
      if (chips != null) 'chips': chips?.toJson(valueToJson: (v) => v.toJson()),
      if (ruddrResume != null) 'ruddrResume': ruddrResume,
      if (goalLine != null) 'goalLine': goalLine?.toJson(),
      if (routine != null) 'routine': routine?.toJson(),
      if (disk != null) 'disk': disk?.toJson(),
      if (fromMemory != null) 'fromMemory': fromMemory,
      if (pauseWhy != null) 'pauseWhy': pauseWhy,
      if (images != null) 'images': images?.toJson(),
      if (fromTerminal != null) 'fromTerminal': fromTerminal,
      if (fromName != null) 'fromName': fromName,
      if (fromChatId != null) 'fromChatId': fromChatId,
      if (toName != null) 'toName': toName,
      if (toChatId != null) 'toChatId': toChatId,
      if (result != null) 'result': result,
      if (compactionCause != null) 'compactionCause': compactionCause?.toJson(),
      if (contextBefore != null) 'contextBefore': contextBefore,
      if (contextAfter != null) 'contextAfter': contextAfter,
      if (compactionUnit != null) 'compactionUnit': compactionUnit,
      if (compactionFocus != null) 'compactionFocus': compactionFocus,
      if (compactionSeen != null) 'compactionSeen': compactionSeen,
      if (decisionId != null) 'decisionId': decisionId,
      if (entry != null) 'entry': entry?.toJson(),
      if (stateBlock != null) 'stateBlock': stateBlock,
      if (pageId != null) 'pageId': pageId,
      if (pageEntry != null) 'pageEntry': pageEntry?.toJson(),
      if (issue != null) 'issue': issue?.toJson(),
      if (approval != null) 'approval': approval?.toJson(),
      if (approvalEnd != null) 'approvalEnd': approvalEnd?.toJson(),
      if (wentAt != null) 'wentAt': wentAt?.toJson(),
      if (stop != null) 'stop': stop?.toJson(),
      if (runsOn != null) 'runsOn': runsOn?.toJson(),
      if (subscriptionLine != null)
        'subscriptionLine': subscriptionLine?.toJson(),
      if (agentSwitch != null) 'agentSwitch': agentSwitch?.toJson(),
      if (lostConnection != null) 'lostConnection': lostConnection?.toJson(),
      if (failureCause != null) 'failureCause': failureCause?.toJson(),
      if (fromTranscript != null) 'fromTranscript': fromTranscript,
      if (threadId != null) 'threadId': threadId,
      if (failure != null) 'failure': failure,
      if (lead != null) 'lead': lead?.toJson(),
      if (runId != null) 'runId': runId,
      if (runAt != null) 'runAt': runAt,
      if (ran != null) 'ran': ran?.toJson(),
      if (encrypted != null) 'encrypted': encrypted,
      if (sendId != null) 'sendId': sendId,
      'at': at.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatItem',
      'id': id,
      'kind': kind.toJson(),
      if (messageId != null) 'messageId': messageId,
      if (text != null) 'text': text,
      'truncated': truncated,
      if (wholeLength != null) 'wholeLength': wholeLength,
      if (wholeAt != null) 'wholeAt': wholeAt,
      if (toolName != null) 'toolName': toolName,
      if (toolKind != null) 'toolKind': toolKind?.toJson(),
      if (toolAsCalled != null) 'toolAsCalled': toolAsCalled,
      if (toolCallId != null) 'toolCallId': toolCallId,
      if (toolSummary != null) 'toolSummary': toolSummary,
      if (toolSummaryCode != null) 'toolSummaryCode': toolSummaryCode,
      if (toolFiles != null) 'toolFiles': toolFiles?.toJson(),
      if (artifactUrl != null) 'artifactUrl': artifactUrl,
      if (artifactTitle != null) 'artifactTitle': artifactTitle,
      'running': running,
      if (noStep != null) 'noStep': noStep,
      if (waitsOn != null) 'waitsOn': waitsOn,
      if (waitsOnCode != null) 'waitsOnCode': waitsOnCode,
      'queued': queued,
      'held': held,
      if (was != null) 'was': was,
      if (fromAsk != null) 'fromAsk': fromAsk,
      if (toYou != null) 'toYou': toYou,
      if (notSent != null) 'notSent': notSent,
      if (chips != null)
        'chips': chips?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (ruddrResume != null) 'ruddrResume': ruddrResume,
      if (goalLine != null) 'goalLine': goalLine?.toJsonForProtocol(),
      if (routine != null) 'routine': routine?.toJsonForProtocol(),
      if (disk != null) 'disk': disk?.toJsonForProtocol(),
      if (fromMemory != null) 'fromMemory': fromMemory,
      if (pauseWhy != null) 'pauseWhy': pauseWhy,
      if (images != null) 'images': images?.toJson(),
      if (fromTerminal != null) 'fromTerminal': fromTerminal,
      if (fromName != null) 'fromName': fromName,
      if (fromChatId != null) 'fromChatId': fromChatId,
      if (toName != null) 'toName': toName,
      if (toChatId != null) 'toChatId': toChatId,
      if (result != null) 'result': result,
      if (compactionCause != null) 'compactionCause': compactionCause?.toJson(),
      if (contextBefore != null) 'contextBefore': contextBefore,
      if (contextAfter != null) 'contextAfter': contextAfter,
      if (compactionUnit != null) 'compactionUnit': compactionUnit,
      if (compactionFocus != null) 'compactionFocus': compactionFocus,
      if (compactionSeen != null) 'compactionSeen': compactionSeen,
      if (decisionId != null) 'decisionId': decisionId,
      if (entry != null) 'entry': entry?.toJsonForProtocol(),
      if (stateBlock != null) 'stateBlock': stateBlock,
      if (pageId != null) 'pageId': pageId,
      if (pageEntry != null) 'pageEntry': pageEntry?.toJsonForProtocol(),
      if (issue != null) 'issue': issue?.toJsonForProtocol(),
      if (approval != null) 'approval': approval?.toJsonForProtocol(),
      if (approvalEnd != null) 'approvalEnd': approvalEnd?.toJson(),
      if (wentAt != null) 'wentAt': wentAt?.toJson(),
      if (stop != null) 'stop': stop?.toJsonForProtocol(),
      if (runsOn != null) 'runsOn': runsOn?.toJsonForProtocol(),
      if (subscriptionLine != null)
        'subscriptionLine': subscriptionLine?.toJsonForProtocol(),
      if (agentSwitch != null) 'agentSwitch': agentSwitch?.toJsonForProtocol(),
      if (lostConnection != null)
        'lostConnection': lostConnection?.toJsonForProtocol(),
      if (threadId != null) 'threadId': threadId,
      if (failure != null) 'failure': failure,
      if (lead != null) 'lead': lead?.toJsonForProtocol(),
      if (runId != null) 'runId': runId,
      if (runAt != null) 'runAt': runAt,
      if (ran != null) 'ran': ran?.toJsonForProtocol(),
      if (encrypted != null) 'encrypted': encrypted,
      if (sendId != null) 'sendId': sendId,
      'at': at.toJson(),
    };
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedChatItem$goalLine extends _is.UndefinedSentinel
    implements _iswh75i2.GoalLine {
  const _UndefinedChatItem$goalLine();
}

class _UndefinedChatItem$routine extends _is.UndefinedSentinel
    implements _ic15lqp3.RoutineLine {
  const _UndefinedChatItem$routine();
}

class _UndefinedChatItem$disk extends _is.UndefinedSentinel
    implements _ildqwbkd.DiskTrouble {
  const _UndefinedChatItem$disk();
}

class _UndefinedChatItem$entry extends _is.UndefinedSentinel
    implements _i4s7w8oo.DecisionEntry {
  const _UndefinedChatItem$entry();
}

class _UndefinedChatItem$pageEntry extends _is.UndefinedSentinel
    implements _i4e4nqib.PageEntry {
  const _UndefinedChatItem$pageEntry();
}

class _UndefinedChatItem$issue extends _is.UndefinedSentinel
    implements _imstufhz.IssueGiven {
  const _UndefinedChatItem$issue();
}

class _UndefinedChatItem$approval extends _is.UndefinedSentinel
    implements _icl7p5qt.ApprovalRequest {
  const _UndefinedChatItem$approval();
}

class _UndefinedChatItem$stop extends _is.UndefinedSentinel
    implements _il3hz2r7.StopLine {
  const _UndefinedChatItem$stop();
}

class _UndefinedChatItem$runsOn extends _is.UndefinedSentinel
    implements _iqoq7scq.RunsOn {
  const _UndefinedChatItem$runsOn();
}

class _UndefinedChatItem$subscriptionLine extends _is.UndefinedSentinel
    implements _iu9wy5q0.SubscriptionLine {
  const _UndefinedChatItem$subscriptionLine();
}

class _UndefinedChatItem$agentSwitch extends _is.UndefinedSentinel
    implements _iy4dxirs.AgentSwitch {
  const _UndefinedChatItem$agentSwitch();
}

class _UndefinedChatItem$lostConnection extends _is.UndefinedSentinel
    implements _i7d996wz.LostConnectionLine {
  const _UndefinedChatItem$lostConnection();
}

class _UndefinedChatItem$lead extends _is.UndefinedSentinel
    implements _i22l2xzg.ChatPageLead {
  const _UndefinedChatItem$lead();
}

class _UndefinedChatItem$ran extends _is.UndefinedSentinel
    implements _ikkby6cv.CallRun {
  const _UndefinedChatItem$ran();
}

class _ChatItemImpl extends ChatItem {
  const _ChatItemImpl({
    required String id,
    required _it44mc1y.ChatItemKind kind,
    String? messageId,
    String? text,
    required bool truncated,
    int? wholeLength,
    String? wholeAt,
    String? toolName,
    _iqir2qds.ToolKind? toolKind,
    String? toolAsCalled,
    String? toolCallId,
    String? toolSummary,
    bool? toolSummaryCode,
    List<String>? toolFiles,
    String? artifactUrl,
    String? artifactTitle,
    String? artifactPath,
    int? artifactVersion,
    required bool running,
    bool? noStep,
    String? waitsOn,
    bool? waitsOnCode,
    required bool queued,
    bool? held,
    String? was,
    bool? fromAsk,
    bool? toYou,
    String? notSent,
    List<_ilm8ku4h.MessageChip>? chips,
    bool? ruddrResume,
    _iswh75i2.GoalLine? goalLine,
    _ic15lqp3.RoutineLine? routine,
    _ildqwbkd.DiskTrouble? disk,
    bool? fromMemory,
    String? pauseWhy,
    List<String>? images,
    String? fromTerminal,
    String? fromName,
    int? fromChatId,
    String? toName,
    int? toChatId,
    String? result,
    _i2r63wp3.CompactionCause? compactionCause,
    int? contextBefore,
    int? contextAfter,
    String? compactionUnit,
    String? compactionFocus,
    bool? compactionSeen,
    int? decisionId,
    _i4s7w8oo.DecisionEntry? entry,
    String? stateBlock,
    int? pageId,
    _i4e4nqib.PageEntry? pageEntry,
    _imstufhz.IssueGiven? issue,
    _icl7p5qt.ApprovalRequest? approval,
    _igfy4vhk.ApprovalEnd? approvalEnd,
    DateTime? wentAt,
    _il3hz2r7.StopLine? stop,
    _iqoq7scq.RunsOn? runsOn,
    _iu9wy5q0.SubscriptionLine? subscriptionLine,
    _iy4dxirs.AgentSwitch? agentSwitch,
    _i7d996wz.LostConnectionLine? lostConnection,
    _ip0x67ji.InterruptionCause? failureCause,
    bool? fromTranscript,
    int? threadId,
    String? failure,
    _i22l2xzg.ChatPageLead? lead,
    String? runId,
    int? runAt,
    _ikkby6cv.CallRun? ran,
    bool? encrypted,
    String? sendId,
    required DateTime at,
  }) : super._(
         id: id,
         kind: kind,
         messageId: messageId,
         text: text,
         truncated: truncated,
         wholeLength: wholeLength,
         wholeAt: wholeAt,
         toolName: toolName,
         toolKind: toolKind,
         toolAsCalled: toolAsCalled,
         toolCallId: toolCallId,
         toolSummary: toolSummary,
         toolSummaryCode: toolSummaryCode,
         toolFiles: toolFiles,
         artifactUrl: artifactUrl,
         artifactTitle: artifactTitle,
         artifactPath: artifactPath,
         artifactVersion: artifactVersion,
         running: running,
         noStep: noStep,
         waitsOn: waitsOn,
         waitsOnCode: waitsOnCode,
         queued: queued,
         held: held,
         was: was,
         fromAsk: fromAsk,
         toYou: toYou,
         notSent: notSent,
         chips: chips,
         ruddrResume: ruddrResume,
         goalLine: goalLine,
         routine: routine,
         disk: disk,
         fromMemory: fromMemory,
         pauseWhy: pauseWhy,
         images: images,
         fromTerminal: fromTerminal,
         fromName: fromName,
         fromChatId: fromChatId,
         toName: toName,
         toChatId: toChatId,
         result: result,
         compactionCause: compactionCause,
         contextBefore: contextBefore,
         contextAfter: contextAfter,
         compactionUnit: compactionUnit,
         compactionFocus: compactionFocus,
         compactionSeen: compactionSeen,
         decisionId: decisionId,
         entry: entry,
         stateBlock: stateBlock,
         pageId: pageId,
         pageEntry: pageEntry,
         issue: issue,
         approval: approval,
         approvalEnd: approvalEnd,
         wentAt: wentAt,
         stop: stop,
         runsOn: runsOn,
         subscriptionLine: subscriptionLine,
         agentSwitch: agentSwitch,
         lostConnection: lostConnection,
         failureCause: failureCause,
         fromTranscript: fromTranscript,
         threadId: threadId,
         failure: failure,
         lead: lead,
         runId: runId,
         runAt: runAt,
         ran: ran,
         encrypted: encrypted,
         sendId: sendId,
         at: at,
       );

  /// Returns a shallow copy of this [ChatItem]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ChatItem copyWith({
    String? id,
    _it44mc1y.ChatItemKind? kind,
    Object? messageId = _Undefined,
    Object? text = _Undefined,
    bool? truncated,
    Object? wholeLength = _Undefined,
    Object? wholeAt = _Undefined,
    Object? toolName = _Undefined,
    Object? toolKind = _Undefined,
    Object? toolAsCalled = _Undefined,
    Object? toolCallId = _Undefined,
    Object? toolSummary = _Undefined,
    Object? toolSummaryCode = _Undefined,
    List<String>? toolFiles = const _is.$UndefinedList<String>(),
    Object? artifactUrl = _Undefined,
    Object? artifactTitle = _Undefined,
    Object? artifactPath = _Undefined,
    Object? artifactVersion = _Undefined,
    bool? running,
    Object? noStep = _Undefined,
    Object? waitsOn = _Undefined,
    Object? waitsOnCode = _Undefined,
    bool? queued,
    bool? held,
    Object? was = _Undefined,
    Object? fromAsk = _Undefined,
    Object? toYou = _Undefined,
    Object? notSent = _Undefined,
    List<_ilm8ku4h.MessageChip>? chips =
        const _is.$UndefinedList<_ilm8ku4h.MessageChip>(),
    Object? ruddrResume = _Undefined,
    _iswh75i2.GoalLine? goalLine = const _UndefinedChatItem$goalLine(),
    _ic15lqp3.RoutineLine? routine = const _UndefinedChatItem$routine(),
    _ildqwbkd.DiskTrouble? disk = const _UndefinedChatItem$disk(),
    Object? fromMemory = _Undefined,
    Object? pauseWhy = _Undefined,
    List<String>? images = const _is.$UndefinedList<String>(),
    Object? fromTerminal = _Undefined,
    Object? fromName = _Undefined,
    Object? fromChatId = _Undefined,
    Object? toName = _Undefined,
    Object? toChatId = _Undefined,
    Object? result = _Undefined,
    Object? compactionCause = _Undefined,
    Object? contextBefore = _Undefined,
    Object? contextAfter = _Undefined,
    Object? compactionUnit = _Undefined,
    Object? compactionFocus = _Undefined,
    Object? compactionSeen = _Undefined,
    Object? decisionId = _Undefined,
    _i4s7w8oo.DecisionEntry? entry = const _UndefinedChatItem$entry(),
    Object? stateBlock = _Undefined,
    Object? pageId = _Undefined,
    _i4e4nqib.PageEntry? pageEntry = const _UndefinedChatItem$pageEntry(),
    _imstufhz.IssueGiven? issue = const _UndefinedChatItem$issue(),
    _icl7p5qt.ApprovalRequest? approval = const _UndefinedChatItem$approval(),
    Object? approvalEnd = _Undefined,
    DateTime? wentAt = const _is.$UndefinedDateTime(),
    _il3hz2r7.StopLine? stop = const _UndefinedChatItem$stop(),
    _iqoq7scq.RunsOn? runsOn = const _UndefinedChatItem$runsOn(),
    _iu9wy5q0.SubscriptionLine? subscriptionLine =
        const _UndefinedChatItem$subscriptionLine(),
    _iy4dxirs.AgentSwitch? agentSwitch = const _UndefinedChatItem$agentSwitch(),
    _i7d996wz.LostConnectionLine? lostConnection =
        const _UndefinedChatItem$lostConnection(),
    Object? failureCause = _Undefined,
    Object? fromTranscript = _Undefined,
    Object? threadId = _Undefined,
    Object? failure = _Undefined,
    _i22l2xzg.ChatPageLead? lead = const _UndefinedChatItem$lead(),
    Object? runId = _Undefined,
    Object? runAt = _Undefined,
    _ikkby6cv.CallRun? ran = const _UndefinedChatItem$ran(),
    Object? encrypted = _Undefined,
    Object? sendId = _Undefined,
    DateTime? at,
  }) {
    return ChatItem(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      messageId: messageId is String? ? messageId : this.messageId,
      text: text is String? ? text : this.text,
      truncated: truncated ?? this.truncated,
      wholeLength: wholeLength is int? ? wholeLength : this.wholeLength,
      wholeAt: wholeAt is String? ? wholeAt : this.wholeAt,
      toolName: toolName is String? ? toolName : this.toolName,
      toolKind: toolKind is _iqir2qds.ToolKind? ? toolKind : this.toolKind,
      toolAsCalled: toolAsCalled is String? ? toolAsCalled : this.toolAsCalled,
      toolCallId: toolCallId is String? ? toolCallId : this.toolCallId,
      toolSummary: toolSummary is String? ? toolSummary : this.toolSummary,
      toolSummaryCode: toolSummaryCode is bool?
          ? toolSummaryCode
          : this.toolSummaryCode,
      toolFiles: toolFiles is _is.UndefinedSentinel
          ? this.toolFiles?.map((e0) => e0).toList()
          : toolFiles,
      artifactUrl: artifactUrl is String? ? artifactUrl : this.artifactUrl,
      artifactTitle: artifactTitle is String?
          ? artifactTitle
          : this.artifactTitle,
      artifactPath: artifactPath is String? ? artifactPath : this.artifactPath,
      artifactVersion: artifactVersion is int?
          ? artifactVersion
          : this.artifactVersion,
      running: running ?? this.running,
      noStep: noStep is bool? ? noStep : this.noStep,
      waitsOn: waitsOn is String? ? waitsOn : this.waitsOn,
      waitsOnCode: waitsOnCode is bool? ? waitsOnCode : this.waitsOnCode,
      queued: queued ?? this.queued,
      held: held ?? this.held,
      was: was is String? ? was : this.was,
      fromAsk: fromAsk is bool? ? fromAsk : this.fromAsk,
      toYou: toYou is bool? ? toYou : this.toYou,
      notSent: notSent is String? ? notSent : this.notSent,
      chips: chips is _is.UndefinedSentinel
          ? this.chips?.map((e0) => e0.copyWith()).toList()
          : chips,
      ruddrResume: ruddrResume is bool? ? ruddrResume : this.ruddrResume,
      goalLine: goalLine is _is.UndefinedSentinel
          ? this.goalLine?.copyWith()
          : goalLine,
      routine: routine is _is.UndefinedSentinel
          ? this.routine?.copyWith()
          : routine,
      disk: disk is _is.UndefinedSentinel ? this.disk?.copyWith() : disk,
      fromMemory: fromMemory is bool? ? fromMemory : this.fromMemory,
      pauseWhy: pauseWhy is String? ? pauseWhy : this.pauseWhy,
      images: images is _is.UndefinedSentinel
          ? this.images?.map((e0) => e0).toList()
          : images,
      fromTerminal: fromTerminal is String? ? fromTerminal : this.fromTerminal,
      fromName: fromName is String? ? fromName : this.fromName,
      fromChatId: fromChatId is int? ? fromChatId : this.fromChatId,
      toName: toName is String? ? toName : this.toName,
      toChatId: toChatId is int? ? toChatId : this.toChatId,
      result: result is String? ? result : this.result,
      compactionCause: compactionCause is _i2r63wp3.CompactionCause?
          ? compactionCause
          : this.compactionCause,
      contextBefore: contextBefore is int? ? contextBefore : this.contextBefore,
      contextAfter: contextAfter is int? ? contextAfter : this.contextAfter,
      compactionUnit: compactionUnit is String?
          ? compactionUnit
          : this.compactionUnit,
      compactionFocus: compactionFocus is String?
          ? compactionFocus
          : this.compactionFocus,
      compactionSeen: compactionSeen is bool?
          ? compactionSeen
          : this.compactionSeen,
      decisionId: decisionId is int? ? decisionId : this.decisionId,
      entry: entry is _is.UndefinedSentinel ? this.entry?.copyWith() : entry,
      stateBlock: stateBlock is String? ? stateBlock : this.stateBlock,
      pageId: pageId is int? ? pageId : this.pageId,
      pageEntry: pageEntry is _is.UndefinedSentinel
          ? this.pageEntry?.copyWith()
          : pageEntry,
      issue: issue is _is.UndefinedSentinel ? this.issue?.copyWith() : issue,
      approval: approval is _is.UndefinedSentinel
          ? this.approval?.copyWith()
          : approval,
      approvalEnd: approvalEnd is _igfy4vhk.ApprovalEnd?
          ? approvalEnd
          : this.approvalEnd,
      wentAt: wentAt is _is.UndefinedSentinel ? this.wentAt : wentAt,
      stop: stop is _is.UndefinedSentinel ? this.stop?.copyWith() : stop,
      runsOn: runsOn is _is.UndefinedSentinel
          ? this.runsOn?.copyWith()
          : runsOn,
      subscriptionLine: subscriptionLine is _is.UndefinedSentinel
          ? this.subscriptionLine?.copyWith()
          : subscriptionLine,
      agentSwitch: agentSwitch is _is.UndefinedSentinel
          ? this.agentSwitch?.copyWith()
          : agentSwitch,
      lostConnection: lostConnection is _is.UndefinedSentinel
          ? this.lostConnection?.copyWith()
          : lostConnection,
      failureCause: failureCause is _ip0x67ji.InterruptionCause?
          ? failureCause
          : this.failureCause,
      fromTranscript: fromTranscript is bool?
          ? fromTranscript
          : this.fromTranscript,
      threadId: threadId is int? ? threadId : this.threadId,
      failure: failure is String? ? failure : this.failure,
      lead: lead is _is.UndefinedSentinel ? this.lead?.copyWith() : lead,
      runId: runId is String? ? runId : this.runId,
      runAt: runAt is int? ? runAt : this.runAt,
      ran: ran is _is.UndefinedSentinel ? this.ran?.copyWith() : ran,
      encrypted: encrypted is bool? ? encrypted : this.encrypted,
      sendId: sendId is String? ? sendId : this.sendId,
      at: at ?? this.at,
    );
  }
}
