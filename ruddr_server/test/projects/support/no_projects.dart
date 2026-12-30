import 'package:ruddr_server/src/generated/protocol.dart';

import '../../integration/test_tools/serverpod_test_tools.dart';

/// Leaves [builder]'s database with no project, chat, decision, page or review:
/// a file whose writes stay, its rollback off, starts each test as its Given
/// says, with none of the test's before it (mechanics only).
Future<void> noProjects(TestSessionBuilder builder) async {
  final session = builder.build();
  await Decision.db.deleteWhere(session, where: (t) => t.id > 0);
  // A review names its page by its id, which the next test's page takes again.
  await Review.db.deleteWhere(session, where: (t) => t.id > 0);
  await Page.db.deleteWhere(session, where: (t) => t.id > 0);
  await Chat.db.deleteWhere(session, where: (t) => t.id > 0);
  await Project.db.deleteWhere(session, where: (t) => t.id > 0);
}
