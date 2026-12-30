import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';
import '../transcripts/team_calls.dart';
import 'found_lines.dart';
import 'member_answers.dart';

/// The agents' CLI, `ruddr agent` and `ruddr worktree` (SPEC §20): each
/// call carries the calling agent's token, from its RUDDR_TOKEN, and acts
/// in that chat's team. Errors are [AgentException]s; a token of no live
/// chat is `unauthorized`.
class TeamEndpoint extends Endpoint {
  /// Starts a member in [role] with [task] as its first message, named
  /// [name] or after the role, in the worktree of [worktree] if given, on
  /// [model] and [effort] if given, else its role's (L351). Returns the
  /// CLI's line, its name and its chat ([startedLine]), or that it waits, as
  /// all is paused ([startWaitsLine]; S696), and what it runs on where its
  /// role's agent isn't here (A652).
  Future<String> start(
    Session session,
    String token,
    String role,
    String? name,
    String? worktree,
    String task, {
    String? model,
    String? effort,
  }) async {
    final started = await RuddrServices.team.startMember(
      token,
      role: role,
      task: task,
      name: name,
      worktree: worktree,
      model: model,
      effort: effort,
    );
    return RuddrServices.team.agents.heldByAll(started.chatId)
        ? startWaitsLine(
            started.name,
            started.chatId,
            besides: started.besides,
          )
        : startedLine(started.name, started.chatId, besides: started.besides);
  }

  /// `ruddr agent start` with `--session`, `--name`, and `--agent` (or
  /// `--codex`) or `--stop` when given: brings [sessionId], of [kind], in
  /// as a member of the caller's team, named [name] in [role] (S54).
  /// Returns the CLI's line, once hc runs its agent (S693), whose chat tells
  /// the rest: `starting <name>, chat <id>`,
  /// `<name> is in already, chat <id>` or `replayed <name>, chat <id>`; or,
  /// for a session that ran nowhere, that it's in at rest ([restsLine];
  /// S944).
  Future<String> bringIn(
    Session session,
    String token,
    String role,
    String name,
    String sessionId,
    AgentKind kind,
    bool stop,
  ) async {
    final brought = await RuddrServices.team.bringInMember(
      token,
      role: role,
      name: name,
      session: sessionId,
      kind: kind,
      stop: stop,
    );
    final (who, chat) = (brought.name, brought.chatId);
    if (RuddrServices.team.agents.heldByAll(chat)) {
      return startWaitsLine(who, chat, comesIn: true);
    }
    return switch (brought.outcome) {
      BringInOutcome.alreadyIn => '$who is in already, chat $chat',
      BringInOutcome.replayed => 'replayed $who, chat $chat',
      BringInOutcome.broughtIn when RuddrServices.team.agents.asleep(chat) =>
        restsLine(who, chat),
      BringInOutcome.broughtIn ||
      BringInOutcome.unknown => 'starting $who, chat $chat',
    };
  }

  /// `ruddr agent found` (S565): what the caller's project's Bring in
  /// shows, its sessions by repository (TeamService.foundOf). Returns the
  /// CLI's lines ([foundLines]).
  Future<String> found(Session session, String token) async {
    final (:inProject, :repositories) = await RuddrServices.team.foundOf(
      token,
    );
    return foundLines(inProject: inProject, repositories: repositories);
  }

  /// `ruddr agent bring` (S565): brings [sessionId], one the caller's
  /// project's Bring in lists, in as a chat of its own, the app's way,
  /// named [name] when given (TeamService.bringFound). Returns the CLI's
  /// line, how it's coming too ([broughtLine]).
  Future<String> bring(
    Session session,
    String token,
    String sessionId,
    String? name,
  ) async {
    final (:start, :shown) = await RuddrServices.team.bringFound(
      token,
      sessionId,
      name: name,
    );
    return RuddrServices.team.agents.heldByAll(start.chatId)
        ? startWaitsLine(shown, start.chatId, comesIn: true)
        : broughtLine(start, shown);
  }

  /// Types [text] into the agent of the team's [name], or of any chat by
  /// its number, as `chat:5` (S68), as from the caller. Returns the CLI's
  /// line, that name and its chat, and what the message waits for where
  /// nobody reads it yet ([sentLine]).
  Future<String> send(
    Session session,
    String token,
    String name,
    String text,
  ) async {
    final chatId = await RuddrServices.team.send(token, name, text);
    return sentLine(
      name,
      chatId,
      waits: RuddrServices.team.agents.theirsWaitFor(chatId),
    );
  }

  /// `ruddr agent deny`: denies the caller's member [name]'s Allow?
  /// [approvalId] with [reason] (S55). Returns the CLI's line
  /// ([MemberAnswers.deny]).
  Future<String> deny(
    Session session,
    String token,
    String name,
    String approvalId,
    String reason,
  ) => RuddrServices.memberAnswers.deny(token, name, approvalId, reason);

  /// `ruddr agent forward`: puts the caller's member [name]'s Allow? or
  /// stop [item] in Needs you with [note] (S55). Returns the CLI's line
  /// ([MemberAnswers.forward]).
  Future<String> forward(
    Session session,
    String token,
    String name,
    String item,
    String note,
  ) => RuddrServices.memberAnswers.forward(token, name, item, note);

  /// The caller's team, and what each is doing: with each member's unit in
  /// hand, its queue and its context (S79; Units.withWork).
  Future<List<TeamMemberView>> list(Session session, String token) async =>
      RuddrServices.units.withWork(await RuddrServices.team.list(token));

  /// `ruddr team check` (agents-cli/p1 2): after an edit of `team.yaml`
  /// or a role, each member's lane and reviewer as they read now, with
  /// where they come from; refused, naming each file it can't read
  /// (Units.checkTeam).
  Future<String> check(Session session, String token) =>
      RuddrServices.units.checkTeam(token);

  /// `ruddr agent peek`: the caller's member [name]'s last lines, as its
  /// terminal shows them now, under a line naming it, its state, its unit
  /// in hand and its shells running (L350; Units.peek), so no agent
  /// reaches into hc.
  Future<String> peek(Session session, String token, String name) =>
      RuddrServices.units.peek(token, name);

  /// Stops the caller's member [name]; false when it had ended.
  Future<bool> stop(Session session, String token, String name) =>
      RuddrServices.team.stop(token, name);

  /// `ruddr agent detach`: makes the caller's member [name]'s chat a chat
  /// of its own, in its own folder's project (S67). Returns the CLI's
  /// line, as `detached review, chat 18`.
  Future<String> detach(Session session, String token, String name) =>
      RuddrServices.team.detach(token, name);

  /// `ruddr agent fresh`: starts the caller's member [name] fresh (S101),
  /// a new session in its chat from its role's instructions alone, its
  /// earlier session kept. Returns the CLI's line, as `started review
  /// fresh, chat 18`.
  Future<String> fresh(Session session, String token, String name) =>
      RuddrServices.team.fresh(token, name);

  /// `ruddr agent compact`: compacts the caller's member [name] at its
  /// turn's end, keeping [focus] (S165), what comes for it once its
  /// `/compact` is typed going in after (S296); no agent compacts itself
  /// (S175), so a member's call, or one with no [name], is refused.
  /// Returns the CLI's line, as `review compacts at its turn's end, chat
  /// 18` (TeamService.compact).
  Future<String> compact(
    Session session,
    String token,
    String? name,
    String focus,
  ) => RuddrServices.team.compact(token, name, focus);

  /// `ruddr agent role`: gives the caller's member [name] [role] (S133),
  /// which its agent takes at its next idle moment, relaunched on its own
  /// session, model and effort. Returns the CLI's line, as `parser takes
  /// reviewer at its next idle moment, chat 18`.
  Future<String> role(
    Session session,
    String token,
    String name,
    String role,
  ) => RuddrServices.team.role(token, name, role);

  /// `ruddr agent pick`: has the caller's member [name] run on [model], by
  /// its name in its agent's list, at [effort], or at its own effort when
  /// that's left out (L213), as the owner's pick on its card does. Returns
  /// the CLI's line, as `reviewer runs on sol · xhigh from its next idle
  /// moment, chat 18`.
  Future<String> pick(
    Session session,
    String token,
    String name,
    String model,
    String? effort,
  ) => RuddrServices.team.pick(token, name, model, effort: effort);

  /// `ruddr agent pick --subscription`: moves the caller's member [name]
  /// to [subscription], by its name as Machine lists it, at its next rest
  /// (S221), as the owner's pick on its card does. Returns the CLI's line,
  /// as `reviewer moves to Second at its next rest, chat 18`.
  Future<String> pickSubscription(
    Session session,
    String token,
    String name,
    String subscription,
  ) => RuddrServices.team.pickSubscription(token, name, subscription);

  /// `ruddr agent pick --subscription --pin`: moves the caller's member
  /// [name] to [subscription], as [pickSubscription] does, and pins it
  /// there (S777), as the owner's pin on its card does; one there already
  /// is only pinned. Returns the CLI's line, as `reviewer moves to Second
  /// at its next rest, pinned there, chat 18`, or `reviewer is pinned to
  /// Second, chat 18`.
  Future<String> pinSubscription(
    Session session,
    String token,
    String name,
    String subscription,
  ) => RuddrServices.team.pinSubscription(token, name, subscription);

  /// `ruddr agent pick --no-pin`: unpins the caller's member [name] from
  /// its subscription, moving nothing (S777). Returns the CLI's line, as
  /// `reviewer is unpinned from Second, chat 18`.
  Future<String> unpinSubscription(
    Session session,
    String token,
    String name,
  ) => RuddrServices.team.unpinSubscription(token, name);

  /// `ruddr agent pick --agent`: moves the caller's member [name] to
  /// [agent], `codex`, with its next message, on [model] and [effort], each
  /// the server's choice when left out (S650), as the owner's pick on its
  /// card does. Returns the CLI's line, as `reviewer moves to Codex · sol ·
  /// high with its next message, chat 18`.
  Future<String> pickAgent(
    Session session,
    String token,
    String name,
    String agent,
    String? model,
    String? effort,
  ) => RuddrServices.team.pickAgent(
    token,
    name,
    agent,
    model: model,
    effort: effort,
  );

  /// The worktree of [branch] beside the caller's repository, made when
  /// missing. Returns its path.
  Future<String> addWorktree(Session session, String token, String branch) =>
      RuddrServices.team.addWorktree(token, branch);
}
