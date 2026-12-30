import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// A project's open pull requests, as its PRs view lists them in their
/// Collaborators and Community lanes (S556; github.md, *PR lanes and a
/// project's PRs*), read from GitHub as your gh login; and what you do to one
/// there, by your click alone (S1006; review.md, *A pull request's own actions
/// stand where each shows*). Errors are [AgentException]s.
class PullRequestsEndpoint extends Endpoint {
  /// Every call takes a token (S446; SPEC §15), as Serverpod's dispatch
  /// checks it: yours, a paired app's, which each call checks
  /// ([OwnerVoice]), or an agent's own, which each one refuses.
  @override
  bool get requireLogin => true;

  /// Project [projectId]'s open PRs: a snapshot of the rows the server's
  /// copy holds, kept over a restart, then each row as it changes, comes or
  /// goes, read from GitHub as the view opens and every minute while it's
  /// open, `read` once the first reading ends, and a reach as each read
  /// does: whether it reached GitHub, and when the copy last matched it. A
  /// project with no repository on GitHub, or a GitHub that refused the
  /// first read with no copy yet, is an error on the stream.
  Stream<PullRequestEvent> watch(Session session, int projectId) =>
      RuddrServices.ownerVoice.checkedStream(
        session,
        () => RuddrServices.reviews.pullRequests(projectId),
      );

  /// Pins project [projectId]'s open PR [number] after those pinned, or
  /// with [pinned] false unpins it, for every device. An agent's process
  /// is refused.
  Future<void> pin(Session session, int projectId, int number, bool pinned) =>
      RuddrServices.ownerVoice.speak(session, () async {
        await RuddrServices.reviews.pinPullRequest(
          projectId,
          number,
          pinned: pinned,
        );
      });

  /// Ignores project [projectId]'s open PR [number], or with [ignored] false
  /// brings it back, for every device: its row says so, its pin gone, until
  /// your review is asked for again on GitHub, of you or of a team you're in.
  /// An agent's process is refused.
  Future<void> ignore(
    Session session,
    int projectId,
    int number,
    bool ignored,
  ) => RuddrServices.ownerVoice.speak(session, () async {
    await RuddrServices.reviews.ignorePullRequest(
      projectId,
      number,
      ignored: ignored,
    );
  });

  /// Does [act] to the pull request at [on] on GitHub, as you (S1006): its
  /// draft marked ready, or it's turned back into one, it's closed, or opened
  /// again. A close's [word] goes first, as your comment: where GitHub doesn't
  /// take it, nothing is closed. Returns how it stands then, which its review
  /// and its project's list are told too: a closed one leaves the list, and
  /// closes its review as its close on GitHub does; one opened again brings
  /// both back. One that stands so already is done.
  ///
  /// It fails with [AgentException]: `notFound` for no such review or project,
  /// or a pull request GitHub doesn't find; `invalid` for a review of no PR, a
  /// project with no repository there, an [act] GitHub doesn't let you do, or
  /// isn't one of these; `failed` with GitHub's
  /// own words for what it refused, and for one it didn't answer; and
  /// `unavailable` with GitHub off on this server. An agent's process is
  /// refused before GitHub is asked anything.
  Future<PullRequestStanding> act(
    Session session,
    PullRequestPlace on,
    PullRequestAct act, {
    String? word,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.reviews.pullAct(on, act, word: word);
  });

  /// Asks [people], by their GitHub logins, and [teams], by their slugs, for
  /// their review of the pull request at [on], as you (S1006): someone who
  /// reviewed it already is asked again. Who was asked stays asked. Returns,
  /// tells and fails as [act] does. An agent's process is refused.
  Future<PullRequestStanding> ask(
    Session session,
    PullRequestPlace on,
    List<String> people,
    List<String> teams,
  ) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.reviews.askForReview(
      on,
      people: people,
      teams: teams,
    );
  });

  /// Takes back the ask for a review of the pull request at [on] from
  /// [people] and [teams], named as [ask] takes them (S1006). Returns, tells
  /// and fails as [act] does. An agent's process is refused.
  Future<PullRequestStanding> takeBack(
    Session session,
    PullRequestPlace on,
    List<String> people,
    List<String> teams,
  ) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.reviews.takeAskBack(
      on,
      people: people,
      teams: teams,
    );
  });

  /// Whose review of the pull request at [on] you can ask for (S1006): with
  /// [find] blank, whom GitHub suggests, by who changed or commented on its
  /// files before; else who its words find among those with access to its
  /// repository, then its organization's teams, 20 of each at most. Its author
  /// is never among them. Read from GitHub as you ask. Fails as [act] does.
  /// An agent's process is refused.
  Future<List<PullRequestPerson>> people(
    Session session,
    PullRequestPlace on,
    String find,
  ) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.reviews.pullPeople(on, find);
  });

  /// Project [projectId]'s Collaborators list (A385's sheet): the list
  /// whole, its members from GitHub and those you added, then again as a
  /// login comes, goes or moves.
  Stream<CollaboratorsEvent> collaborators(Session session, int projectId) =>
      RuddrServices.ownerVoice.checkedStream(
        session,
        () => RuddrServices.reviews.collaborators(projectId),
      );

  /// Adds [login] to project [projectId]'s Collaborators list, under Added
  /// by you, for every device. An agent's process is refused.
  Future<void> addCollaborator(Session session, int projectId, String login) =>
      RuddrServices.ownerVoice.speak(session, () async {
        await RuddrServices.reviews.addCollaborator(projectId, login);
      });

  /// Takes [login] off project [projectId]'s Collaborators list, a member
  /// from GitHub's or one you added, for every device. An agent's process
  /// is refused.
  Future<void> removeCollaborator(
    Session session,
    int projectId,
    String login,
  ) => RuddrServices.ownerVoice.speak(session, () async {
    await RuddrServices.reviews.removeCollaborator(projectId, login);
  });
}
