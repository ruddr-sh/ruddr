import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import 'agent_programs.dart';
import '../services.dart';
import '../pairing/pairing.dart' show Pairing;

/// The agents of the chats (SPEC §12.3). Errors are [AgentException]s.
class AgentsEndpoint extends Endpoint {
  /// Yours alone (S446; SPEC §15): every call and stream takes a paired
  /// app's token, as Serverpod's dispatch checks it.
  @override
  Set<Scope> get requiredScopes => {Pairing.owner};

  /// The fleet: a snapshot, then changes, and a fresh snapshot after each
  /// hc resync.
  Stream<FleetEvent> watchFleet(Session session) =>
      RuddrServices.agents.watchFleet();

  /// Starts a chat's agent with the §8 recipe, and creates its chat row;
  /// with a session, resumes it in the new chat (§8.5). One with a first
  /// task, your first message, or its images (S72), refuses an agent's
  /// process (§20, Only the app speaks for you). With the app's [sendId]
  /// for it, it launches once, through a restart (S629): a launch of an id
  /// sent before returns its chat's agent, and the chat's row carries the
  /// id, on every event of it. The box of that new chat's draft, kept by the
  /// same id (S748; `drafts.set`), is its chat's from then on.
  Future<AgentView> launch(
    Session session,
    LaunchRequest request, {
    String? sendId,
  }) =>
      (request.task?.trim().isNotEmpty ?? false) ||
          (request.images?.isNotEmpty ?? false)
      ? RuddrServices.ownerVoice.speak(
          session,
          () => _launched(request, sendId),
        )
      : _launched(request, sendId);

  Future<AgentView> _launched(LaunchRequest request, String? sendId) =>
      sendId == null
      ? RuddrServices.agents.launch(request)
      : RuddrServices.drafts.launching(
          request,
          sendId,
          () => RuddrServices.agents.launch(request, sendId: sendId),
        );

  /// Each agent's descriptor (S180; other-agents.md, *The contract*): its
  /// kind, its name, its mark and what it can do of what an agent may
  /// lack, whether it's on this machine and signed in (A652), in the
  /// registry's order, which the app reads once as it starts (A147), and
  /// `chats.watchList` tells again as they change (S534).
  Future<List<AgentDescriptor>> descriptors(Session session) async =>
      descriptorsOf(
        RuddrServices.modelsIfSet?.reads,
        here: RuddrServices.agentsIfSet?.here,
      );

  /// Your sessions no chat holds, by repository, running or not (S100;
  /// agents.md, A first start shows your running agents): each with its
  /// title, how it stands, where it runs and its face's seed. At once, as
  /// the server last read them, while it reads them again (S174).
  Future<List<FoundRepository>> found(Session session) =>
      RuddrServices.found.list();

  /// [found]'s list, then all of it again each time it changes, as a
  /// newer read finds it or a session coming in leaves it (S174), for
  /// Bring in while it's open.
  Stream<FoundEvent> watchFound(Session session) => RuddrServices.found.watch();

  /// Brings a found session in, the app's way (S100; agents.md, No form):
  /// answers once its chat stands, with how it's coming, and the rest goes
  /// on, the chat's row telling it; with [LaunchRequest.coordinatorChatId],
  /// as that chat's member. Yours alone: an agent's process is refused
  /// (§20, Only the app speaks for you), as it stops what runs elsewhere.
  Future<BringInStart> bringInFound(
    Session session,
    LaunchRequest request,
  ) => RuddrServices.ownerVoice.speak(session, () async {
    return request.coordinatorChatId == null
        ? RuddrServices.agents.beginBringIn(request)
        : RuddrServices.team.bringInDropped(request);
  });

  /// Sends [text] straight in (D11); with [interrupt], stops the turn first.
  /// Your message: an agent's process is refused (§20, Only the app speaks
  /// for you). Its [chips] reach the agent in its own form (S230), and one
  /// that starts with a command its terminal keeps is refused.
  Future<void> send(
    Session session,
    String agentId,
    String text, {
    bool? interrupt,
    List<MessageChip>? chips,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    await RuddrServices.agents.send(
      agentId,
      text,
      interrupt: interrupt ?? false,
      chips: chips ?? const [],
    );
  });

  /// What a box in chat [chatId] lists for its agent (S230; shortcuts.md):
  /// its skills and commands, as the agent itself lists them in the chat's
  /// folder and role, the commands its terminal keeps apart; the kept
  /// answer at once, then a fresh one when the chat's session's wasn't
  /// asked yet, and so again as the chat starts a new session or takes
  /// another role, each in its envelope (SPEC §12.1). It stays open until
  /// the app leaves it: its end is a drop, after which the app watches
  /// again (A376).
  Stream<ShortcutsEvent> watchShortcuts(Session session, int chatId) =>
      RuddrServices.agents.watchShortcuts(chatId).map(_listed);

  /// What a new chat's box lists for its [kind] of agent in [folder], in
  /// [role], project [projectId]'s own when it has one (S230), as
  /// [watchShortcuts] gives a chat's, and open as it stays, with no session
  /// to follow.
  Stream<ShortcutsEvent> watchShortcutsFor(
    Session session,
    AgentKind kind,
    String folder, {
    String? role,
    int? projectId,
  }) => RuddrServices.agents
      .watchShortcutsFor(kind, folder, role: role, projectId: projectId)
      .map(_listed);

  /// [shortcuts] as a box's lists' event.
  static ShortcutsEvent _listed(ChatShortcuts shortcuts) =>
      ShortcutsEvent(kind: ShortcutsEventKind.lists, shortcuts: shortcuts);

  /// Presses the agent's stop key, as you: an agent's process is refused.
  Future<void> interrupt(Session session, String agentId) =>
      RuddrServices.ownerVoice.speak(session, () async {
        return RuddrServices.agents.interrupt(agentId);
      });

  /// Pulls chat [chatId]'s queued messages back, as Up does in Claude's box
  /// (S57): answers your messages that came back, oldest first, joined with
  /// a line break, with the images they carried (S72), and leaves Claude's
  /// box empty; null when none came back.
  /// Refused for a Codex chat (`invalid`), with no live agent (`stopped`),
  /// while a dialog is open (`blocked`), and when Claude's box holds text
  /// typed in its terminal (`failed`).
  Future<PulledMessages?> pullQueue(Session session, int chatId) =>
      RuddrServices.pulls.pull(chatId);

  /// The agent's screen as text and when it was read, for the screen view;
  /// the app asks every second while it's open.
  Future<ScreenView> screen(Session session, String agentId) =>
      RuddrServices.agents.screen(agentId);

  /// Chat [chatId]'s live terminal, for the screen view of an app from
  /// before S228, which tells no size (S142; shell.md, The agent's live
  /// terminal): its size, then its output from hc's history and the screen
  /// now on, raw, for a terminal emulator, a new size before the output
  /// drawn at it, and its end when its program ends. It only watches: what
  /// you type goes by [keys] and [send], and this watch never resizes the
  /// agent's terminal. [sizedTerminal] is the app's since.
  ///
  /// The app sends in [drawn] how many bytes of output it has drawn, in
  /// all, as it draws them: past a mebibyte sent and not drawn, the server
  /// sends no more until it catches up, and hc then paints the screen
  /// afresh, its output starting with CAN (0x18). Closing the stream lets
  /// hc's viewer go. Only the app watches: an agent's process is refused,
  /// as a terminal shows whatever its agent saw (§20, Only the app speaks
  /// for you).
  Stream<TerminalEvent> terminal(
    Session session,
    int chatId,
    Stream<int> drawn,
  ) async* {
    await RuddrServices.ownerVoice.check(session);
    yield* RuddrServices.agents.terminal(chatId, drawn);
  }

  /// Chat [chatId]'s live terminal, sized by the views open on it (S228;
  /// terminal.md, *Its size*): as [terminal] streams it, each size saying
  /// whether it's narrower than the agent's screen's readers need
  /// (`narrow`, under 100 columns).
  ///
  /// [view] tells the view's size in cells at its font, first as it opens
  /// and again as it changes, and how many bytes of output it has drawn,
  /// as [terminal]'s `drawn` does. The terminal takes the size of the
  /// narrowest view open on it, whole, and with none, hc's own, 200 × 120.
  /// The watch starts once [view] told its first size, so hc's history and
  /// the first paint come at the terminal's new size.
  ///
  /// The view that holds the keys tells in [view] what it types, as bytes
  /// (`input`), as a terminal sends a key press or a paste in the program's
  /// modes (terminal/p2 A; terminal.md, *Your keys reach the program as
  /// bytes*). The server types them in order through the terminal's one
  /// sizer, never [keys], so the narrowest view keeps the size. Refused,
  /// and only the app watches and types, as [terminal].
  Stream<TerminalEvent> sizedTerminal(
    Session session,
    int chatId,
    Stream<TerminalView> view,
  ) async* {
    await RuddrServices.ownerVoice.check(session);
    yield* RuddrServices.agents.sizedTerminal(chatId, view);
  }

  /// Presses one key in the agent's terminal: a character, or `enter`,
  /// `esc`, `tab`, `shift+tab`, `backspace`, `up`, `down`, `left`, `right` or
  /// `ctrl+c`. As you: an agent's process is refused.
  Future<void> keys(Session session, String agentId, String key) =>
      RuddrServices.ownerVoice.speak(session, () async {
        return RuddrServices.agents.keys(agentId, key);
      });

  /// Ends the agent's program and removes its terminal.
  Future<void> stop(Session session, String agentId) =>
      RuddrServices.agents.stop(agentId, byYou: true);

  /// Pauses chat [chatId]'s agent (§21): once its step ends, a minute from
  /// now at the latest, its terminal ends and its session stays. A
  /// coordinator's members pause first. With [now], it doesn't wait for the
  /// turn's end, and joins a pause that does. Answers once the pause is
  /// under way, its refusals at once (The calls answer at once); the
  /// chat's row says pausing until its agent is paused.
  Future<void> pause(Session session, int chatId, {bool? now}) =>
      RuddrServices.pauses.begin(chatId, now: now ?? false);

  /// Resumes chat [chatId]'s paused agent with its session, in its folder
  /// (§21); a coordinator's members stay paused. Returns its agent.
  Future<AgentView> resume(Session session, int chatId) =>
      RuddrServices.agents.resume(chatId);

  /// Start fresh (S101; agents.md, A chat's menu): chat [chatId]'s agent
  /// starts a new session in the same chat, its name, face, place, role,
  /// model and effort kept, from its role's instructions alone; a running
  /// one ends at once, unless its own work runs on, its background shells:
  /// then it starts fresh at its next rest once they end, and the agent
  /// returned, as it runs, says so (AgentView.freshAtRest; L445). The
  /// earlier session stays Claude's or Codex's, and the chat keeps it for
  /// [undoFresh] until its next Start fresh. Its line shows once the new
  /// agent is in; a member's coordinator is told.
  /// Returns the new agent, or the one that waits.
  Future<AgentView> startFresh(Session session, int chatId) =>
      RuddrServices.agents.startFresh(chatId);

  /// Undo of chat [chatId]'s latest Start fresh (S101), which the app
  /// offers while its toast shows: the fresh agent ends, and the session it
  /// left resumes; the fresh session's messages and its line leave the
  /// chat. Returns the agent resumed.
  Future<AgentView> undoFresh(Session session, int chatId) =>
      RuddrServices.agents.undoFresh(chatId);

  /// Archive (S101; agents.md, A chat's menu, Archived chats): chat
  /// [chatId] goes to the list's foot, its row's `archivedAt` set, its
  /// agent paused as [pause] pauses it, a coordinator's members with it.
  /// Answers with nothing once its pauses are under way (L476).
  Future<void> archive(Session session, int chatId) async {
    await RuddrServices.pauses.archive(chatId);
  }

  /// Reopen (S101; agents.md, Archived chats): chat [chatId] leaves the
  /// list's foot, a coordinator's members with it, each resuming its
  /// session, the coordinator first. Answers once each is back.
  Future<void> reopen(Session session, int chatId) =>
      RuddrServices.pauses.reopen(chatId);

  /// New team from [template] in [cwd] (S101; agents.md, Templates): its
  /// coordinator, then each member, idle, each in its role, as the
  /// template, as the sheet left it, gives them: each chat with the face
  /// the sheet showed it with, and the coordinator's chat [name] (S108).
  /// Returns the coordinator's agent.
  Future<AgentView> startTeam(
    Session session,
    String cwd,
    TeamTemplate template, {
    String? name,
  }) => RuddrServices.team.startTeam(cwd, template, name: name);

  /// Pause all, the handbrake (§21; shell.md, A handbrake, not a button):
  /// refused while any agent is blocked, on an Allow? or its own dialog,
  /// naming each; else every running agent pauses at once, each as [pause]
  /// pauses one, a coordinator beside its members, its chat's row holding
  /// `inPauseAll` and telling its steps. With [now], each turn is
  /// interrupted, and a Pause all that waits joins in. With [compactFirst]
  /// (S708), each whose context is over 150k compacts once its step ends,
  /// then stops, with no limit but a [now] after it. Answers once the
  /// pauses are under way.
  Future<void> pauseAll(Session session, {bool? now, bool? compactFirst}) =>
      RuddrServices.pauses.pauseAll(
        now: now ?? false,
        compactFirst: compactFirst ?? false,
      );

  /// What Pause all's sheet reads beside the chats' rows (S699), now, then
  /// at each change: by when the last agent stops, while it pauses, whether
  /// it compacts large contexts first, the chats brought back, until all
  /// are, by a restart of the machine too, and whether one brings them back
  /// (S700).
  Stream<PauseAllTold> watchPauseAll(Session session) =>
      RuddrServices.pauses.watchAll();

  /// Whether the agents a Pause all holds resume by themselves once the
  /// machine has restarted (S700; shell.md, A handbrake, not a button): the
  /// sheet's switch, [on] until you turn it off, before the pull or while it
  /// stands, and kept for the next. Every app is told ([watchPauseAll]).
  Future<void> setResumesAfterRestart(Session session, bool on) =>
      RuddrServices.pauses.setResumesAfterRestart(on);

  /// Resume all, and Pause all's Cancel (§21): ends the Pause all, calling
  /// off each pause short of its mark, and resumes every agent it stopped,
  /// or stops at its mark, each with its session in its folder, on its
  /// model and effort, coordinators before their members. Answers those
  /// chats, for the app to reopen their panels, as their resumes go on.
  Future<List<int>> resumeAll(Session session) =>
      RuddrServices.pauses.resumeAll();

  /// Resume (S146; agents.md, Auto resume): tries chat [chatId]'s
  /// interrupted agent now, "Continue where you stopped.", a minute after
  /// another of its cause; one past its 6 hours too, which count again
  /// from now. Answers once its row says when. Your voice: an agent's
  /// process is refused (§20, Only the app speaks for you); a chat with no
  /// interruption is refused as invalid.
  Future<void> resumeInterrupted(Session session, int chatId) =>
      RuddrServices.ownerVoice.speak(session, () async {
        await RuddrServices.autoResume.resumeNow(chatId);
      });

  /// Resume all now (S146; agents.md, One place for all of them): tries
  /// every interrupted agent now, those of one cause a minute apart, those
  /// past their 6 hours too. Answers their chats, in the order they're
  /// tried, once their rows say when. Your voice, as [resumeInterrupted].
  Future<List<int>> resumeAllInterrupted(Session session) =>
      RuddrServices.ownerVoice.speak(session, () async {
        return RuddrServices.autoResume.resumeAll();
      });

  /// Update all now (S147; agents.md, Onto a new Claude Code or Codex):
  /// every agent on an older Claude Code or Codex than the one installed
  /// moves onto it, those resting now a minute apart; one working or
  /// blocked follows at its rest. Answers the chats resting now that move,
  /// in the order they go. Your voice, as [resumeInterrupted].
  Future<List<int>> updateAll(Session session) =>
      RuddrServices.ownerVoice.speak(session, () async {
        return RuddrServices.versionMoves.updateAll();
      });

  /// Each agent's models and efforts, for a chat's card (S85; picker.md,
  /// The lists): the server's settings' (config/models.yaml), each model
  /// by its name, then any model a role's file names that none of them is;
  /// and its own default, what a session with none named runs on (S98).
  Future<List<AgentModels>> models(Session session) =>
      RuddrServices.models.lists();

  /// Has chat [chatId]'s agent run on [model], by its name in its agent's
  /// list, at [effort] (S85; picker.md, When a pick applies, p9 D): an idle
  /// one at once, a working one at its turn's end, each compacted, then
  /// the agent's own commands typed into its session; a paused one at its
  /// resume, in its command; then every resume keeps what the session
  /// runs. A pick of what it runs on takes away the one waiting. Answers
  /// once the chat's row says the pick waiting. Your voice: an agent's
  /// process is refused (§20, Only the app speaks for you); a model or
  /// effort its agent's lists don't have is refused as invalid.
  Future<void> pick(
    Session session,
    int chatId,
    String model,
    String effort,
  ) => RuddrServices.ownerVoice.speak(session, () async {
    await RuddrServices.picks.pick(chatId, model: model, effort: effort);
  });

  /// Moves chat [chatId] to another agent with its next message (S650;
  /// other-agents.md, *A chat moves to another agent*): [next] waits on the
  /// chat, on every device and across a restart, and starts nothing; your
  /// message, a note, an answer or another agent's mail moves it, its
  /// agent ending its turn first. What [next] leaves out is the server's
  /// choice, which the chat's row names (ChatListRow.nextAgent): what that
  /// agent kept, for one the chat had, else what a new chat of it starts
  /// on. The chat's own agent takes the one waiting back. Picked while the
  /// chat is on its way to another agent, whose first message isn't in,
  /// [next] is where it goes instead, what waits going with it, or, for the
  /// agent it was leaving, that one has it back (S746). Your voice: an
  /// agent's process is refused (§20); a model, effort, role or
  /// subscription it can't take is refused as invalid, and so is an agent
  /// that can't take a chat on its way now.
  Future<void> pickAgent(
    Session session,
    int chatId,
    NextAgent next,
  ) => RuddrServices.ownerVoice.speak(session, () async {
    await RuddrServices.agents.pickAgent(chatId, next);
  });

  /// Has chat [chatId]'s agent move to subscription [subscriptionId],
  /// Main's for null, at its next rest (S221; subscriptions.md, Pin a
  /// subscription), its session, model and effort as they ran; one a usage
  /// limit holds moves now, one paused at its resume. A pick of the one it
  /// runs on takes away the one waiting. Its line says it, by you. Your
  /// voice: an agent's process is refused (§20). A subscription with no
  /// week left is refused as invalid, with when it resets.
  Future<void> pickSubscription(
    Session session,
    int chatId,
    int? subscriptionId,
  ) => RuddrServices.ownerVoice.speak(session, () async {
    await RuddrServices.agents.pickSubscription(chatId, subscriptionId);
  });

  /// Pins chat [chatId] to the subscription its agent runs on, or, with
  /// [pinned] false, unpins it (S221; subscriptions.md, Pin a
  /// subscription): the pin holds it there through every limit, each
  /// waiting for its reset, and no rule moves it; an unpin lets the rules
  /// decide again at once. Its line says it, by you. Your voice: an
  /// agent's process is refused (§20).
  Future<void> pinSubscription(
    Session session,
    int chatId,
    bool pinned,
  ) => RuddrServices.ownerVoice.speak(session, () async {
    await RuddrServices.agents.pinSubscription(chatId, pinned: pinned);
  });

  /// Gives [text] to chat [chatId]'s agent (§21): straight in while it is
  /// live and nothing waits, as [send]; else kept until it takes it, after
  /// what waits, and a paused agent resumes for it; so does an ended one
  /// that isn't archived, on the session it ran last, else it's refused as
  /// having none (S111). Returns whether it waits. Your message: an
  /// agent's process is refused (§20, Only the app speaks for you), and
  /// reaches a chat with `ruddr agent send chat:<n>`.
  /// Its [images] are saved in the chat's folder, and the agent gets each
  /// one's path on a line of its own after the words (S72); one over 20 MB,
  /// or not a PNG, JPEG, GIF or WebP by its bytes, refuses the message.
  /// Taken, it clears the chat's draft on every device (§6), unless it
  /// [keepsDraft], as a message the app sends for a note does (L156).
  /// Its [chips], the skills, commands and files you picked in it, reach
  /// the agent in its own form, a file as its path (S230); one that starts
  /// with a command its agent's terminal keeps is refused, and never
  /// reaches it. With the app's [sendId] for it, it's typed once, through
  /// a restart (S301): a send of an id sent before types nothing, and
  /// answers as the first did. One that [stopsLoop], the strip's Stop of
  /// the chat's loop, `Stop the loop "<its words>".` (S531; goals.md), is
  /// marked so in its send's record: its own line draws as the loop's
  /// stop, by you, and no bubble.
  Future<bool> sendToChat(
    Session session,
    int chatId,
    String text, {
    List<ChatImage>? images,
    bool? keepsDraft,
    List<MessageChip>? chips,
    String? sendId,
    bool? stopsLoop,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.agents.sendToChat(
      chatId,
      text,
      images: images ?? const [],
      keepsDraft: keepsDraft ?? false,
      chips: chips ?? const [],
      sendId: sendId,
      stopsLoop: stopsLoop ?? false,
    );
  });

  /// What became of the message the app sent with [sendId] (S307;
  /// startup.md, *A message is on its way until a caught-up server
  /// confirms or refuses it*): `typed`, with the chat item its own line in
  /// the transcript became; `saved`, on its way, typed after a restart
  /// too; `refused`, with why; or `none`, no record of it, which, asked
  /// once its chat is caught up (ChatModel.caughtUp), means it never
  /// reached the server, and the app sends it again.
  Future<SendFate> sendFate(Session session, String sendId) =>
      RuddrServices.agents.sendOnce.fateOf(sendId);

  /// Cancels chat [chatId]'s waiting message [messageId], the id its item
  /// has, before it is marked going in (§21); or takes out one Not sent
  /// ([ChatItem.notSent]; S766), as Edit does to put it back in its box:
  /// once, `notFound` for one taken out already.
  Future<void> cancel(Session session, int chatId, String messageId) =>
      RuddrServices.agents.cancelHeld(chatId, messageId);

  /// Sends chat [chatId]'s message [messageId], the id its item has, again:
  /// one that never went in, as its agent ended first ([ChatItem.notSent];
  /// S766), as the server kept it, its images and your picks with it, so any
  /// device can. It goes as your message does, starting an agent that ended,
  /// and answers whether it waits; refused, it throws as [sendToChat], and
  /// its item stays, with the new reason. Yours alone: an agent's process is
  /// refused.
  Future<bool> sendAgain(Session session, int chatId, String messageId) =>
      RuddrServices.ownerVoice.speak(
        session,
        () => RuddrServices.agents.sendAgain(chatId, messageId),
      );
}
