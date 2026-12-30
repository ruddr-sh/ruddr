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

/// What a chat item draws (SPEC §9.4, §9.5, §12.2).
enum ChatItemKind implements _isc.SerializableModel {
  userText,
  assistantText,
  thinking,
  toolCall,
  toolResult,
  artifact,
  notice,
  tooLarge,
  compaction,

  /// A message another agent sent this one through hc (SPEC §9.4): never
  /// yours, never queued.
  fromAgent,

  /// Team lines (SPEC §19, §20; the shell page's team state): the agent's
  /// own call of the agents' CLI, drawn as one information line in place
  /// of its tool call, its result paired by toolCallId. A start of a
  /// member ("Started reviewer"): toName, toChatId, and the task in text.
  startedAgent,

  /// A message to a member, or to the coordinator ("To reviewer"):
  /// toName, toChatId, and the message in text.
  toAgent,

  /// A worktree made beside the repository: the branch in text.
  madeWorktree,

  /// A member started fresh by its coordinator (S178; "Started reviewer
  /// fresh"): toName and toChatId, no text.
  freshAgent,

  /// Your housekeeping, done on your ask (S358; SPEC §20, Your
  /// housekeeping, when you ask; design page 46, house a): what the
  /// server changed for an agent's call of `ruddr chat` or `ruddr
  /// project`, from its records ([HouseLine]), not the transcript, at
  /// `at`, in the calling agent's chat, once the change succeeded; none
  /// for one refused. The agent's call stays its tool call. A chat's
  /// rename ("Renamed this chat to “Payments” · on your ask"): the name
  /// the chat showed on the list just before in toName, a member's name
  /// in its team for a member, else yours for it, else its agent's title,
  /// else null, and null for the caller's own;
  /// the chat it renamed in toChatId, the caller's own included; the name
  /// in text, empty for one cleared.
  renamedChat,

  /// A chat's archive: toName and toChatId as a rename's, the name it had,
  /// no text.
  archivedChat,

  /// A chat's delete: toName and toChatId as a rename's, the name it had,
  /// no text.
  deletedChat,

  /// A project made: its folder as the call named it in toName, as it had
  /// no name before, and the name piped in, empty for its folder's, in
  /// text.
  madeProject,

  /// A project's rename: the project's name as Projects showed it just
  /// before in toName, and its new name in text.
  renamedProject,

  /// A project's colour: the project's name as a rename's, and its
  /// colour, `#rrggbb`, in text.
  recolouredProject,

  /// A project's archive, its reopening and its delete (S837): the project's
  /// name as a rename's, no text.
  archivedProject,
  reopenedProject,
  deletedProject,

  /// A note written on a project: the project's name as a rename's, and
  /// the note's title, its first line, in text.
  wroteNote,

  /// An agent's pause and its resume (SPEC §21), at `at`, from the
  /// server's records, not the transcript, in its own chat alone. A server
  /// before A482 sent a member's to its coordinator's chat too, with the
  /// member's name in toName.
  paused,
  resumed,

  /// A decision its agent opened in this chat (SPEC §25; decisions.md),
  /// at `at`, its open time, from the server's records: the card, which
  /// the app keeps current from the decision, by decisionId; with id
  /// `decision:<id>`.
  decisionCard,

  /// A line for one of your notes or answers on the chat's decision, or
  /// for one of its patches, at its time, from the decision's thread: the
  /// entry in entry, never a copy of the talk; with id
  /// `decision:<id>:n1` for a note or an answer, `decision:<id>:v2` for
  /// a patch. The settle, links and replies get none.
  decisionLine,

  /// Lines of the chat's state (quiet.md, Only your words and the agent's
  /// replies to them are bubbles): the agent's own `ruddr state set` or
  /// `ruddr state drop`, in a taught form, drawn as one line in place of
  /// its tool call, its result paired by toolCallId as a team line's. A
  /// set ("Updated S24"): the block in stateBlock, its new line in text,
  /// null for a blank one.
  stateUpdated,

  /// A drop ("Dropped S24"): the block in stateBlock, its last line in
  /// text.
  stateDropped,

  /// An Allow? that went (S31), from the server's records, never the
  /// transcript: at `at`, when the server first listed it pending, so it
  /// stands where its card was, under the call it asked about. Its request
  /// in approval, what became of it in approvalEnd, and when it went in
  /// wentAt; with id `approval:<id>`. One still pending is its card, never
  /// a line.
  approval,

  /// A page its agent put on this chat (S52; decisions.md, A page in the
  /// app), at `at`, when the chat took it, from the server's records: the
  /// card, which the app keeps current from the page, by pageId; with id
  /// `page:<id>`.
  pageCard,

  /// A line for one of your notes or writes on the chat's page, or for one
  /// of its versions, at its time, from the page's thread: the entry in
  /// pageEntry, never a copy of the talk; with id `page:<id>:n3` for a
  /// note or a write, `page:<id>:v2` for a version. Replies and resolves
  /// get none.
  pageLine,

  /// Where its agent came to run on what you picked (S85; picker.md, When
  /// a pick applies: "Opus · high from here"), from the server's records:
  /// at `at`, when its session took it; the pick in runsOn; with id
  /// `pick:<id>`.
  runsOn,

  /// A thread of the chat (S94; threads.md, The chat shows its line
  /// alone), from the server's records: its line, which the app keeps
  /// current from the thread, by threadId; with id `thread:<id>`, at the
  /// time of the message it started from, else when it was started.
  threadLine,

  /// Where its agent started fresh (S101; agents.md, Start fresh): a new
  /// session in the same chat from its role's instructions alone, the
  /// earlier messages above it; from the server's records, at `at`, when
  /// the new session's agent came in, with id `fresh:<id>`, in its own
  /// chat alone: its coordinator's shows the call (freshAgent; S178). Undo
  /// takes it away.
  startedFresh,

  /// A progress note (L220; SPEC §9.5; other-agents.md, part 3): the
  /// agent's words between its steps, as the agent labels them, Codex's
  /// `AgentMessage` with `phase: commentary`, in text: a line of the run,
  /// never a reply, so the chat's row, when it last answered and the
  /// summary leave it out.
  progressNote,

  /// A usage limit that stopped its agent's turn (S204; subscriptions.md,
  /// The switch, at the limit), from the server's records (ChatSwitch), at
  /// `at`, when it was read: which subscription ran out, which window and
  /// when it resets, in subscriptionLine. It takes the place of Claude's
  /// own line of it, by that line's id.
  limitReached,

  /// Where its agent's process came back on another subscription, its
  /// session as it ran (S204): from the server's records, at `at`, with
  /// id `switch:<id>`; the subscription and what it runs on in
  /// subscriptionLine.
  switchedSubscription,

  /// Where its agent moved onto a newer Claude Code or Codex (S147;
  /// agents.md, Onto a new Claude Code or Codex), Ruddr's line: from the
  /// server's records, at `at`, when it came back on it, with id
  /// `move:<id>`; the program and its version in text, "Claude Code
  /// 2.1.330". One that couldn't come back has why in failure, at when
  /// it couldn't.
  newVersion,

  /// A lost connection or capacity that stopped its agent's turn, and
  /// Ruddr's tries since (S244; agents.md, Auto resume, In the chat,
  /// once): from the server's records (ChatLostConnection), at `at`, when
  /// the turn stopped, with id `lost:<id>`; the run in lostConnection. It
  /// stands for what each try drew, the agent's own error and Ruddr's
  /// resume, which the chat's pages and live items leave out, and is told
  /// again in place as each try goes in, fails or gets through.
  lostConnection,

  /// Where you pinned its chat to its subscription, or unpinned it, or
  /// picked another for it to move to at its next rest (S221;
  /// subscriptions.md, Pin a subscription): from the server's records
  /// (ChatSwitch), at `at`, with id `switch:<id>`; the subscription, whether
  /// it pinned or unpinned, whether it picked, and who, in
  /// subscriptionLine. "Pinned to `Second` subscription · by you, 11:12",
  /// "Unpinned from `Second` subscription · by you, 11:14", "Moves to
  /// `Main` subscription at its next rest · by you, 11:12". And where its
  /// subscription went from under it (S779): "The subscription `Second`
  /// was removed. This chat runs on Main from its next start."
  subscriptionChoice,

  /// What a usage limit's hold waits for, each time its rules decide it
  /// (S221; the limits page's `#desk`): from the server's records
  /// (ChatSwitch), at `at`, with id `switch:<id>`; what it waits for, the
  /// subscription it names and when it goes on, in subscriptionLine.
  /// "Waits for `Second`'s 5 hours · goes on at 11:00", "No subscription
  /// has room · waits until Sun 01:00". It stays once the chat goes on or
  /// moves.
  limitWait,

  /// The lines of a run a chat's model, or its fill, doesn't hold (A170;
  /// chat.md, A chat opens filled): a run there holds its last four lines,
  /// what it shows open, and this one stands for those before them, from
  /// the run's first, which its id names after `rest:`. Its wholeLength
  /// is how many lines it stands for; its wholeAt, the chat.history cursor
  /// whose pages, read back, reach them all; its lead, where the turns
  /// stand after them. Never on a page.
  runRest,

  /// Where the chat moved to another agent with a message (S650;
  /// other-agents.md, *A chat moves to another agent*): from the server's
  /// records (ChatHandover), at `at`, with id `handover:<id>`; from which
  /// agent to which, and what the new one runs on, in agentSwitch.
  /// "Switched from Claude to `Codex` · sol, high". An app from before it
  /// shows it as a line it doesn't know.
  switchedAgent,

  /// A routine set, changed, turned off or on, or deleted (S682;
  /// routines.md, *Setting one*), by its agent or by you: from the server's
  /// records, at `at`, with id `routine:<id>`; what it tells in routine.
  routine,

  /// A run of a routine (S682; routines.md, *A run*), which opens its turn
  /// at `at`: its name, and when it was due where that's another moment, in
  /// routine. It's what Ruddr typed into its agent, never your message.
  routineRun,

  /// An ask of yours that went in with the words its box came with (S900;
  /// github.md, *Ask an agent*): a review, one of its checks or an issue you
  /// gave this chat's agent. It draws nothing, as you wrote none of it, and
  /// opens a turn of yours, as a routine's run does. One you wrote words in
  /// is those words, a message of yours as any other.
  yourAsk,

  /// A stop of its agent, once it's over (S747; chat.md): from the server's
  /// records (ChatStop), at `at`, when it began; why it stopped and which
  /// agent in stop, and when it was over in wentAt. One that stands is its
  /// row's card, never a line, and gives way to its line by the id both
  /// have: `stop:<ms>`, by its row's stoppedAt.
  stopped,

  /// When your PC's disk took no writes (S749; loading.md, A disk that takes
  /// no writes), in each chat something was lost in: from the server's
  /// records, at `at`, when it was back, with id `disk:<id>`; from when to
  /// when in disk. "Your PC's disk took no writes from 21:39 to 22:10".
  diskOutage,

  /// An issue Start gave this chat (A688; github.md, *Issues*), at `at`,
  /// when you pressed Start, from the server's records (IssueChat): the
  /// issue in issue; with id `issue:<id>`. Its card, as a review's is a
  /// [pageCard]'s. Undo takes it away.
  issueCard,

  /// Its agent's lone `·`, by which it says that it has nothing for you
  /// (S966; quiet.md, The lone `·`). It draws nothing and never ends a
  /// run, but it ends its turn, as the agent's words do: what comes next
  /// may begin another. An app from before it doesn't know it, and draws
  /// what it drew.
  quietEnd,

  /// What went into its agent with no line of its own in the chat (S966;
  /// quiet.md, *Whose turn it is*): what Ruddr typed by itself, as a unit's
  /// step, or a note or an answer of yours that a page or a decision holds;
  /// or the end of a job whose agent draws none, as Antigravity's. It draws
  /// nothing and never ends a run, but it may begin a turn, one you didn't
  /// start, as a member's mail does. An app from before it doesn't know it,
  /// and draws what it drew.
  quietStart,
  unknown;

  static ChatItemKind fromJson(String name) {
    switch (name) {
      case 'userText':
        return ChatItemKind.userText;
      case 'assistantText':
        return ChatItemKind.assistantText;
      case 'thinking':
        return ChatItemKind.thinking;
      case 'toolCall':
        return ChatItemKind.toolCall;
      case 'toolResult':
        return ChatItemKind.toolResult;
      case 'artifact':
        return ChatItemKind.artifact;
      case 'notice':
        return ChatItemKind.notice;
      case 'tooLarge':
        return ChatItemKind.tooLarge;
      case 'compaction':
        return ChatItemKind.compaction;
      case 'fromAgent':
        return ChatItemKind.fromAgent;
      case 'startedAgent':
        return ChatItemKind.startedAgent;
      case 'toAgent':
        return ChatItemKind.toAgent;
      case 'madeWorktree':
        return ChatItemKind.madeWorktree;
      case 'freshAgent':
        return ChatItemKind.freshAgent;
      case 'renamedChat':
        return ChatItemKind.renamedChat;
      case 'archivedChat':
        return ChatItemKind.archivedChat;
      case 'deletedChat':
        return ChatItemKind.deletedChat;
      case 'madeProject':
        return ChatItemKind.madeProject;
      case 'renamedProject':
        return ChatItemKind.renamedProject;
      case 'recolouredProject':
        return ChatItemKind.recolouredProject;
      case 'archivedProject':
        return ChatItemKind.archivedProject;
      case 'reopenedProject':
        return ChatItemKind.reopenedProject;
      case 'deletedProject':
        return ChatItemKind.deletedProject;
      case 'wroteNote':
        return ChatItemKind.wroteNote;
      case 'paused':
        return ChatItemKind.paused;
      case 'resumed':
        return ChatItemKind.resumed;
      case 'decisionCard':
        return ChatItemKind.decisionCard;
      case 'decisionLine':
        return ChatItemKind.decisionLine;
      case 'stateUpdated':
        return ChatItemKind.stateUpdated;
      case 'stateDropped':
        return ChatItemKind.stateDropped;
      case 'approval':
        return ChatItemKind.approval;
      case 'pageCard':
        return ChatItemKind.pageCard;
      case 'pageLine':
        return ChatItemKind.pageLine;
      case 'runsOn':
        return ChatItemKind.runsOn;
      case 'threadLine':
        return ChatItemKind.threadLine;
      case 'startedFresh':
        return ChatItemKind.startedFresh;
      case 'progressNote':
        return ChatItemKind.progressNote;
      case 'limitReached':
        return ChatItemKind.limitReached;
      case 'switchedSubscription':
        return ChatItemKind.switchedSubscription;
      case 'newVersion':
        return ChatItemKind.newVersion;
      case 'lostConnection':
        return ChatItemKind.lostConnection;
      case 'subscriptionChoice':
        return ChatItemKind.subscriptionChoice;
      case 'limitWait':
        return ChatItemKind.limitWait;
      case 'runRest':
        return ChatItemKind.runRest;
      case 'switchedAgent':
        return ChatItemKind.switchedAgent;
      case 'routine':
        return ChatItemKind.routine;
      case 'routineRun':
        return ChatItemKind.routineRun;
      case 'yourAsk':
        return ChatItemKind.yourAsk;
      case 'stopped':
        return ChatItemKind.stopped;
      case 'diskOutage':
        return ChatItemKind.diskOutage;
      case 'issueCard':
        return ChatItemKind.issueCard;
      case 'quietEnd':
        return ChatItemKind.quietEnd;
      case 'quietStart':
        return ChatItemKind.quietStart;
      case 'unknown':
        return ChatItemKind.unknown;
      default:
        return ChatItemKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
