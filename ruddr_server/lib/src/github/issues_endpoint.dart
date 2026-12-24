import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// The issues of a project's repository on GitHub (S569; github.md, *Pull
/// requests, Collaborators*): an issue a PR closes at a glance, read as
/// your gh login, and your reply to it, kept as a draft until Post sends
/// it, as Post alone writes to GitHub (AGENTS.md, *GitHub*). Errors are
/// [AgentException]s.
class IssuesEndpoint extends Endpoint {
  /// Every call takes a token (S446; SPEC §15), as Serverpod's dispatch
  /// checks it: yours, a paired app's, which each call checks
  /// ([OwnerVoice]), or an agent's own, which each one refuses.
  @override
  bool get requireLogin => true;

  /// Project [projectId]'s issue [number] at a glance: as GitHub has it,
  /// its head, its opening post and its comments, read as the first watch
  /// opens and again as the PRs' lanes find it moved, with your reply
  /// waiting for Post, then again each time either moves. A project with
  /// no repository on GitHub, or a first read GitHub refused, is an error
  /// on the stream.
  Stream<IssueGlance> watch(Session session, int projectId, int number) =>
      RuddrServices.ownerVoice.checkedStream(
        session,
        () => RuddrServices.reviews.issue(projectId, number),
      );

  /// Keeps [words] as your reply to project [projectId]'s issue [number],
  /// its one draft, in place of one that stands, for every device: nothing
  /// reaches GitHub until Post. Blank words are refused. An agent's
  /// process is refused.
  Future<void> reply(
    Session session,
    int projectId,
    int number,
    String words,
  ) => RuddrServices.ownerVoice.speak(session, () async {
    await RuddrServices.reviews.replyToIssue(projectId, number, words);
  });

  /// Discards your reply to project [projectId]'s issue [number]: it never
  /// reaches GitHub. An agent's process is refused.
  Future<void> discardReply(Session session, int projectId, int number) =>
      RuddrServices.ownerVoice.speak(session, () async {
        await RuddrServices.reviews.discardIssueReply(projectId, number);
      });

  /// Post's sheet for your reply to project [projectId]'s issue [number],
  /// read again as it opens: as whom it's sent, to which repository, whom
  /// GitHub notifies, the issue's author and those who commented, never
  /// you, and its words. With no reply waiting, it's refused.
  Future<IssuePostSheet> postSheet(
    Session session,
    int projectId,
    int number,
  ) => RuddrServices.ownerVoice.checked(
    session,
    () => RuddrServices.reviews.issuePostSheet(projectId, number),
  );

  /// Post, on your click on its sheet: your reply to project [projectId]'s
  /// issue [number] goes to GitHub as your comment on it, once, while it
  /// reads [words], the sheet's; then no draft stands, and the issue's
  /// glance reads it among its comments. One GitHub refuses, or whose
  /// words moved since the sheet read them, stays your draft, refused in
  /// GitHub's words or the server's. An agent's process is refused.
  Future<void> post(
    Session session,
    int projectId,
    int number,
    String words,
  ) => RuddrServices.ownerVoice.speak(session, () async {
    await RuddrServices.reviews.postIssueReply(projectId, number, words: words);
  });
}
