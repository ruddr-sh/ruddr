import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/routine.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import 'fixtures.dart';

// What design page 117 v2 draws of a chat's routines, made up: Marketing, in
// Larch, whose agent writes the week's posts every Sunday at 10:00, as that
// Sunday's posts are ready.

abstract final class RoutinesPage {
  /// When the page is drawn: Sunday 27 December 2026, at 10:16.
  static final drawnAt = DateTime(2026, 12, 27, 10, 16);

  static final marketing = Chat(
    id: const ChatId(31),
    name: 'Marketing',
    project: Projects.larch.name,
    projectId: Projects.larch.id,
    palette: Projects.larch.palette,
    folder: '~/code/Larch',
    latest: "The week's posts are ready to read, Monday to Friday.",
    latestAt: DateTime(2026, 12, 27, 10, 15),
    seed: 'mk17',
  );

  static final posts = Routine(
    id: const RoutineId(1),
    chat: marketing.id,
    name: "The week's posts",
    instructions:
        "Write the week's posts, Monday to Friday, from what shipped since "
        'the last ones.\n\n'
        'Open a decision with them, each as it will go out. Post nothing '
        "before it's answered.",
    runs: 'Sundays at 10:00',
    nextAt: DateTime(2027, 1, 3, 10),
  );

  static final visits = Routine(
    id: const RoutineId(2),
    chat: marketing.id,
    name: 'Stars and visits',
    instructions: 'Count the stars and the visits since last Friday.',
    runs: 'Fridays at 18:00',
    active: false,
  );

  static final thread = <ThreadItem>[
    AgentMessage(
      id: 'm1',
      at: DateTime(2026, 12, 25, 16, 20),
      text: 'The stars page is up, and its numbers read from GitHub each hour.',
    ),
    YourMessage(
      id: 'm2',
      at: DateTime(2026, 12, 25, 16, 31),
      text: 'Good. Leave the post about it for next week.',
    ),
    RoutineLine(
      id: 'm3',
      at: DateTime(2026, 12, 25, 16, 33),
      step: RoutineStep.changed,
      name: "The week's posts",
      runs: 'Sundays at 10:00',
    ),
    RoutineRun(
      id: 'm4',
      at: DateTime(2026, 12, 27, 10),
      name: "The week's posts",
    ),
    AgentMessage(
      id: 'm5',
      at: DateTime(2026, 12, 27, 10, 15),
      text:
          "The week's posts are ready to read, Monday to Friday, and the "
          "stars page is Friday's. The decision holds each one as it will go "
          'out.',
    ),
  ];

  /// Marketing with [posts] alone, run at [runs], each run starting its chat
  /// fresh, as rule 4 says it (L580).
  static FakeBackend fresh({required String runs}) => FakeBackend(
    chats: [marketing, ...ChatState.chats],
    routines: [
      Routine(
        id: posts.id,
        chat: posts.chat,
        name: posts.name,
        instructions: posts.instructions,
        runs: runs,
        nextAt: posts.nextAt,
        startsFresh: true,
      ),
    ],
    threads: {marketing.id: thread},
  );

  /// Marketing with both its routines, among the shell's chats.
  static FakeBackend backend() => FakeBackend(
    chats: [marketing, ...ChatState.chats],
    routines: [posts, visits],
    threads: {marketing.id: thread},
  );
}

/// What the page draws of a project's routines in its Overview, made up as
/// Larch's, at 14:31 on Friday 6 November 2026, its chats Search and Home.
abstract final class ProjectRoutinesPage {
  static final slowTests = Routine(
    id: const RoutineId(11),
    chat: ChatState.search.id,
    name: 'The slow tests',
    instructions: 'Run the slow tests, and say what fails.',
    runs: 'Every day at 02:00',
    nextAt: DateTime(2026, 11, 7, 2),
  );

  static final relays = Routine(
    id: const RoutineId(12),
    chat: ChatState.home.id,
    name: "The relays' night",
    instructions: 'Read what failed on the relays since yesterday.',
    runs: 'Every day at 08:00',
    nextAt: DateTime(2026, 11, 7, 8),
  );

  static final posts = Routine(
    id: const RoutineId(13),
    chat: ChatState.search.id,
    name: "The week's posts",
    instructions: "Write the week's posts, Monday to Friday.",
    runs: 'Sundays at 10:00',
    nextAt: DateTime(2026, 11, 8, 10),
  );

  static final stores = Routine(
    id: const RoutineId(14),
    chat: ChatState.home.id,
    name: 'What the stores say',
    instructions: "Sum up the month's reviews in the stores.",
    runs: 'The 1st of each month at 09:00',
    nextAt: DateTime(2026, 12, 1, 9),
  );

  static final visits = Routine(
    id: const RoutineId(15),
    chat: ChatState.search.id,
    name: 'Stars and visits',
    instructions: 'Count the stars and the visits since last Friday.',
    runs: 'Fridays at 18:00',
    active: false,
  );
}
