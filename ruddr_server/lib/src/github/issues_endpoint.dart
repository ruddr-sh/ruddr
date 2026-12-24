import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// The issues of a project's repository on GitHub (S569; github.md, *Pull
/// requests, Collaborators*): an issue a PR closes at a glance, read as
/// your gh login, and your reply to it, kept as a draft until Post sends
/// it, as Post alone writes to GitHub (AGENTS.md, *GitHub*); and its open
/// issues, as its Issues view lists them, from the server's copy of them
/// (S579; github.md, *Issues*), Find over it, and Start, which gives one
/// to a chat. Errors are [AgentException]s.
class IssuesEndpoint extends Endpoint {
  /// Every call takes a token (S446; SPEC §15), as Serverpod's dispatch
  /// checks it: yours, a paired app's, which each call checks
  /// ([OwnerVoice]), or an agent's own, which each one refuses.
  @override
  bool get requireLogin => true;

  /// Project [projectId]'s issue [number] at a glance: as GitHub has it,
  /// its head, its opening post and its comments, read as the first watch
  /// opens and again as the PRs' lanes find it moved, with your reply
  /// waiting for Post, then again each time either moves. It ends once the
  /// project reads another repository on GitHub (S673), whose issue
  /// [number] it is when opened again. A project with no repository on
  /// GitHub, or a first read GitHub refused, is an error on the stream.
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

  /// Project [projectId]'s open issues: a snapshot of the server's copy,
  /// with each tab's look, then each row as it changes, comes or goes, a
  /// look as a device moves one, and a reach as each read of GitHub ends.
  /// It reads GitHub as it opens and while it's open, as the PRs are read
  /// (github.md, *Reads and refresh*). With GitHub out of reach, the copy
  /// streams as it is, after a restart too. A project with no repository
  /// on GitHub, or none you can read, is an error on the stream, as the
  /// PRs'.
  Stream<IssuesEvent> watchOpen(Session session, int projectId) =>
      RuddrServices.ownerVoice.checkedStream(
        session,
        () => RuddrServices.reviews.openIssues(projectId),
      );

  /// You left [tab] of project [projectId]'s Issues view, having been shown
  /// what came up to [upTo], the latest `othersAt` among the rows it showed:
  /// its look moves there, never back, for every device
  /// ([IssuesEventKind.looked]). An agent's process is refused.
  Future<void> lookedAt(
    Session session,
    int projectId,
    IssueTab tab,
    DateTime upTo,
  ) => RuddrServices.ownerVoice.speak(session, () async {
    await RuddrServices.reviews.lookedAtIssues(projectId, tab, upTo);
  });

  /// Find, in [tab] of project [projectId]'s Issues view: the issues of the
  /// copy whose number, title, author, label, or the text of their post or
  /// a comment holds [words], whatever their case, each with where it
  /// matched, the latest first.
  Future<List<IssueFound>> find(
    Session session,
    int projectId,
    IssueTab tab,
    String words,
  ) => RuddrServices.ownerVoice.checked(
    session,
    () => RuddrServices.reviews.findIssues(projectId, tab, words),
  );

  /// Start, given to one of the project's chats: chat [chatId] gets one
  /// message as yours, [ask] as the box has it, then the issue's number,
  /// its address and its text as it stands, and the issue is linked to
  /// that chat. Nothing is written on GitHub. An issue already linked to
  /// another chat is refused (`invalid`, naming that chat). An agent's
  /// process is refused.
  Future<void> giveTo(
    Session session,
    int projectId,
    int number,
    int chatId,
    String ask,
  ) => RuddrServices.ownerVoice.speak(session, () async {
    await RuddrServices.reviews.giveIssueTo(projectId, number, chatId, ask);
  });

  /// Start on New coordinator: launches [request] as `agents.launch` takes
  /// it, its role, agent, model and effort as the card picked them, with
  /// [LaunchRequest.task] holding the box's ask. The server sets the folder
  /// (the project's), the name (the issue's title) and the task (the
  /// message [giveTo] sends, made from that ask), and links the issue to
  /// the new chat. The new chat comes on `chats.watch`, and the row's
  /// `chatId` on [watchOpen]. An agent's process is refused.
  Future<void> startCoordinator(
    Session session,
    int projectId,
    int number,
    LaunchRequest request,
  ) => RuddrServices.ownerVoice.speak(session, () async {
    await RuddrServices.reviews.startIssueCoordinator(
      projectId,
      number,
      request,
    );
  });

  /// Undo of [giveTo] or [startCoordinator]: the issue is linked to no
  /// chat, and the message stays sent. A coordinator [startCoordinator]
  /// started for it is stopped and its chat deleted. An agent's process is
  /// refused.
  Future<void> takeBack(Session session, int projectId, int number) =>
      RuddrServices.ownerVoice.speak(session, () async {
        await RuddrServices.reviews.takeIssueBack(projectId, number);
      });
}
