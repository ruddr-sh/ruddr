import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/team.dart';

import 'app.dart';
import 'motion.dart';
import 'phone.dart';
import 'state_strip.dart';

// A coordinator's chat whose team's strip can't show each of its rows at
// once in most windows (L599).

/// The coordinator's chat.
const buildTeam = ChatId(5);

final _at = DateTime.utc(2026, 12, 24, 15);

/// The coordinator with the members numbered [from] up to [to], the oldest
/// first, each at rest and named after its number: member 1, member 2.
List<Chat> teamOf({int from = 1, required int to}) => [
  Chat(
    id: buildTeam,
    name: 'Build team',
    project: 'atlas',
    projectId: const ProjectId(1),
    latest: 'Lands the units',
    latestAt: _at,
    agentId: 'lead',
    seed: 'lead',
    members: [
      for (var n = from; n <= to; n++)
        Member(chat: ChatId(100 + n), name: 'member $n'),
    ],
  ),
  for (var n = from; n <= to; n++)
    Chat(
      id: ChatId(100 + n),
      name: 'member $n',
      project: 'atlas',
      projectId: const ProjectId(1),
      latest: 'Read the brief',
      latestAt: _at.subtract(Duration(minutes: n)),
      status: 'Reads the brief of its unit',
      agentId: 'agent $n',
      seed: 'seed $n',
      coordinator: buildTeam,
      memberName: 'member $n',
    ),
];

/// A fake server with [chats], the coordinator's thread longer than any
/// window's.
FakeBackend teamBackend(List<Chat> chats) => FakeBackend(
  chats: chats,
  threads: {
    buildTeam: [
      for (var n = 1; n <= 40; n++)
        AgentMessage(
          id: 'said $n',
          at: _at.subtract(Duration(minutes: 90 - 2 * n)),
          text: 'Unit $n landed, and its member is on the next one.',
        ),
    ],
  },
);

/// Starts the app on [backend] in a desktop window of [window], and opens
/// the coordinator's chat and its team's strip.
Future<void> openTeamIn(
  WidgetTester tester,
  FakeBackend backend, {
  required Size window,
}) async {
  setWindowSize(tester, window);
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(_at),
  );
  await showChat(tester, buildTeam);
  await openTeamStrip(tester);
}

/// Turns the wheel [by] points down over the team's strip, and lets its
/// rows come to rest.
Future<void> scrollStrip(WidgetTester tester, {required double by}) async {
  await turnWheel(tester, tester.getCenter(find.byType(TeamStrip)), by);
  await settle(tester);
}
