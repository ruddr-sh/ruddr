import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import 'fixtures.dart';

// Chats in no project (agents.md, *Chats with no project*; design page 64,
// A232), made up as the page's are: Trip plans, in a folder of its own
// under No project's, among the shell's chats.

abstract final class NoProject {
  /// Trip plans, in no project, at rest after its agent's last words, at
  /// 14:12, in its own folder, as the server places it (S353).
  static final tripPlans = Chat(
    id: const ChatId(12),
    name: 'Trip plans',
    project: '',
    palette: ProjectPalette.noProject,
    folder: '$noProjectFolder/12',
    latest: 'Two routes drafted, both with a night train.',
    latestAt: DateTime(2026, 11, 6, 14, 12),
    seed: 'nq41',
  );

  /// Trip plans' thread: your ask, and its agent's two routes.
  static final tripPlansThread = <ThreadItem>[
    YourMessage(
      id: 'trip-1',
      at: DateTime(2026, 11, 6, 14, 4),
      text: 'Plan three days in Porto by train, leaving Friday.',
    ),
    AgentMessage(
      id: 'trip-2',
      at: DateTime(2026, 11, 6, 14, 12),
      text:
          'Two routes drafted, both with a night train: one through Madrid, '
          "one through Vigo. They're in `plan.md`, in this chat's folder.",
    ),
  ];

  /// The shell's chats, with Trip plans among them, and its thread.
  static FakeBackend backend() => FakeBackend(
    chats: [...ChatState.chats, tripPlans],
    threads: {tripPlans.id: tripPlansThread},
  );
}
