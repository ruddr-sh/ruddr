import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// A project's open pull requests, as its PRs view lists them in their
/// Collaborators and Community lanes (S556; github.md, *PR lanes and a
/// project's PRs*), read from GitHub as your gh login, which nothing here
/// writes to. Errors are [AgentException]s.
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
