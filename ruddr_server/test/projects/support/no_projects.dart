import 'package:ruddr_server/src/generated/protocol.dart';

import '../../integration/test_tools/serverpod_test_tools.dart';

/// Leaves [builder]'s database with no project, nor anything of one's, as its
/// chats, decisions, pages, reviews and Collaborators: a file whose writes stay,
/// its rollback off, starts each test as its Given says, with none of the
/// test's before it (mechanics only).
Future<void> noProjects(TestSessionBuilder builder) async {
  final session = builder.build();
  await Decision.db.deleteWhere(session, where: (t) => t.id > 0);
  // A review names its page by its id, which the next test's page takes again.
  await Review.db.deleteWhere(session, where: (t) => t.id > 0);
  await Page.db.deleteWhere(session, where: (t) => t.id > 0);
  await Chat.db.deleteWhere(session, where: (t) => t.id > 0);
  await Project.db.deleteWhere(session, where: (t) => t.id > 0);
  // What names a project by its id alone, which the next test's takes again.
  await CollaboratorLogin.db.deleteWhere(session, where: (t) => t.id > 0);
  await PullRequestPin.db.deleteWhere(session, where: (t) => t.id > 0);
  await PullRequestIgnore.db.deleteWhere(session, where: (t) => t.id > 0);
  await WorkKept.db.deleteWhere(session, where: (t) => t.id > 0);
  await IssueReplyDraft.db.deleteWhere(session, where: (t) => t.id > 0);
  await IssueYours.db.deleteWhere(session, where: (t) => t.id > 0);
  await IssueChat.db.deleteWhere(session, where: (t) => t.id > 0);
  await RuleRow.db.deleteWhere(session, where: (t) => t.id > 0);
}
