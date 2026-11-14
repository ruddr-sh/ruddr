import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// The agents of the chats (SPEC §12.3). Errors are [AgentException]s.
class AgentsEndpoint extends Endpoint {
  /// The fleet: a snapshot, then changes, and a fresh snapshot after each
  /// hc resync.
  Stream<FleetEvent> watchFleet(Session session) =>
      RuddrServices.agents.watchFleet();

  /// Starts a chat's agent with the §8 recipe, and creates its chat row;
  /// with a session, resumes it in the new chat (§8.5). One with a first
  /// task, your first message, or its images (S72), refuses an agent's
  /// process (§20, Only the app speaks for you).
  Future<AgentView> launch(Session session, LaunchRequest request) async {
    if ((request.task?.trim().isNotEmpty ?? false) ||
        (request.images?.isNotEmpty ?? false)) {
      await RuddrServices.ownerVoice.check(session);
    }
    return RuddrServices.agents.launch(request);
  }

  /// Brings [request]'s session in (§8.5), again as often as it's asked:
  /// into a new chat, or the chat that holds it, its agent there already
  /// or its stuck launch gone again. Says which it did.
  Future<BringInResult> bringIn(Session session, LaunchRequest request) =>
      RuddrServices.agents.bringIn(request);

  /// Your sessions no chat holds, by repository, running or not (S100;
  /// agents.md, A first start shows your running agents): each with its
  /// title, how it stands, where it runs and its face's seed.
  Future<List<FoundRepository>> found(Session session) =>
      RuddrServices.found.list();

  /// Brings a found session in, the app's way (S100; agents.md, No form):
  /// answers once its chat stands, with how it's coming, and the rest goes
  /// on, the chat's row telling it; with [LaunchRequest.coordinatorChatId],
  /// as that chat's member. Yours alone: an agent's process is refused
  /// (§20, Only the app speaks for you), as it stops what runs elsewhere.
  Future<BringInStart> bringInFound(
    Session session,
    LaunchRequest request,
  ) async {
    await RuddrServices.ownerVoice.check(session);
    return request.coordinatorChatId == null
        ? RuddrServices.agents.beginBringIn(request)
        : RuddrServices.team.bringInDropped(request);
  }

  /// The sessions of [kind] in [folder] that no chat holds, newest first,
  /// at most 20, for `bring_in.dart --list` (§8.5).
  Future<List<AgentSession>> sessions(
    Session session,
    AgentKind kind,
    String folder,
  ) => RuddrServices.agents.sessions(kind, folder);

  /// Sends [text] straight in (D11); with [interrupt], stops the turn first.
  /// Your message: an agent's process is refused (§20, Only the app speaks
  /// for you).
  Future<void> send(
    Session session,
    String agentId,
    String text, {
    bool? interrupt,
  }) async {
    await RuddrServices.ownerVoice.check(session);
    await RuddrServices.agents.send(
      agentId,
      text,
      interrupt: interrupt ?? false,
    );
  }

  /// Presses the agent's stop key, as you: an agent's process is refused.
  Future<void> interrupt(Session session, String agentId) async {
    await RuddrServices.ownerVoice.check(session);
    return RuddrServices.agents.interrupt(agentId);
  }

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

  /// Presses one key in the agent's terminal: a character, or `enter`,
  /// `esc`, `tab`, `shift+tab`, `backspace`, `up`, `down`, `left`, `right` or
  /// `ctrl+c`. As you: an agent's process is refused.
  Future<void> keys(Session session, String agentId, String key) async {
    await RuddrServices.ownerVoice.check(session);
    return RuddrServices.agents.keys(agentId, key);
  }

  /// Ends the agent's program and removes its terminal.
  Future<void> stop(Session session, String agentId) =>
      RuddrServices.agents.stop(agentId);

  /// Pauses chat [chatId]'s agent (§21): once its turn ends, compacted when
  /// its context is over 150k, its terminal ends and its session stays. A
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

  /// Pause all, the handbrake (§21; shell.md, A handbrake, not a button):
  /// refused while any agent is blocked, on an Allow? or its own dialog,
  /// naming each; else every running agent pauses at once, each as [pause]
  /// pauses one, a coordinator beside its members, its chat's row holding
  /// `inPauseAll` and telling its steps. With [now], each turn is
  /// interrupted, and a Pause all that waits joins in. Answers once the
  /// pauses are under way.
  Future<void> pauseAll(Session session, {bool? now}) =>
      RuddrServices.pauses.pauseAll(now: now ?? false);

  /// Resume all, and Pause all's Cancel (§21): ends the Pause all, calling
  /// off each pause short of its mark, and resumes every agent it stopped,
  /// or stops at its mark, each with its session in its folder, on its
  /// model and effort, coordinators before their members. Answers those
  /// chats, for the app to reopen their panels, as their resumes go on.
  Future<List<int>> resumeAll(Session session) =>
      RuddrServices.pauses.resumeAll();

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
  ) async {
    await RuddrServices.ownerVoice.check(session);
    await RuddrServices.picks.pick(chatId, model: model, effort: effort);
  }

  /// Gives [text] to chat [chatId]'s agent (§21): straight in while it is
  /// live and nothing waits, as [send]; else kept until it takes it, after
  /// what waits, and a paused agent resumes for it. Returns whether it
  /// waits. Your message: an agent's process is refused (§20, Only the app
  /// speaks for you), and reaches a chat with `ruddr agent send chat:<n>`.
  /// Its [images] are saved in the chat's folder, and the agent gets each
  /// one's path on a line of its own after the words (S72); one over 20 MB,
  /// or not a PNG, JPEG, GIF or WebP by its bytes, refuses the message.
  Future<bool> sendToChat(
    Session session,
    int chatId,
    String text, {
    List<ChatImage>? images,
  }) async {
    await RuddrServices.ownerVoice.check(session);
    return RuddrServices.agents.sendToChat(
      chatId,
      text,
      images: images ?? const [],
    );
  }

  /// Cancels chat [chatId]'s waiting message [messageId], the id its item
  /// has, before it is marked going in (§21).
  Future<void> cancel(Session session, int chatId, String messageId) =>
      RuddrServices.agents.cancelHeld(chatId, messageId);
}
