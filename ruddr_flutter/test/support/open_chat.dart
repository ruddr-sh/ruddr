import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';

import 'app.dart';
import 'large_team.dart' show largeTeamAt;
import 'motion.dart';
import 'phone.dart' show setWindowSize;

/// A chat at rest whose news came three hours before the window shows it,
/// archived at [archivedAt], if at all.
Chat chatAtRest(int id, {required String name, DateTime? archivedAt}) {
  final at = largeTeamAt.subtract(const Duration(hours: 3));
  return Chat(
    id: ChatId(id),
    name: name,
    project: 'atlas',
    projectId: const ProjectId(1),
    agentId: archivedAt == null ? 't$id' : null,
    latest: 'Reads the brief',
    latestAt: at,
    newsAt: at,
    seed: 'rest$id',
    archivedAt: archivedAt,
  );
}

/// Shows [chats] on the desktop, [open] open.
Future<FakeBackend> openOn(
  WidgetTester tester,
  List<Chat> chats, {
  required ChatId open,
}) async {
  setWindowSize(tester, const Size(1600, 1000));
  final backend = FakeBackend(chats: chats);
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(largeTeamAt),
  );
  await showChat(tester, open);
  await tester.pump(motionLimit);
  return backend;
}
