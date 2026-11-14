import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import 'fixtures.dart';
import 'quiet_fixtures.dart';

/// Design page 8's A (`design/state/index.html`, v10), the one list, in its
/// own words: Sync v2, pebble_sync's coordinator, with no units, its
/// reviewer on Conflict resolution and its implementer on Batch uploads,
/// read at 16:30 and drawn at 18:51; and Flaky test, one agent on one fix.
/// Its items are made up, as the page's are.
abstract final class StatePage {
  /// When the page's states were drawn.
  static final drawnAt = at(18, 51);

  /// When you last read Sync v2's state all.
  static final readAt = at(16, 30);

  /// [hour]:[minute] on the day the page draws.
  static DateTime at(int hour, int minute) =>
      DateTime(2026, 11, 14, hour, minute);

  /// Line [version] of an item, written at [hour]:[minute].
  static StateLine line(int version, int hour, int minute, String text) =>
      StateLine(version: version, text: text, at: at(hour, minute));

  static final _syncV2 = Chat(
    id: const ChatId(90),
    name: 'Sync v2',
    project: Projects.pebbleSync.name,
    projectId: Projects.pebbleSync.id,
    palette: Projects.pebbleSync.palette,
    folder: Projects.pebbleSync.folder,
    seed: 'aa53',
  );

  /// At work on Conflict resolution's re-review.
  static final reviewer = TeamState.member(
    id: 91,
    name: 'reviewer',
    title: 'Re-review conflict resolution',
    of: _syncV2,
    kind: AgentKind.codex,
    seed: 'aqx7',
    agentId: 't91',
    state: AgentState.working,
    word: 'working',
    status: 'Re-review of the two fixes',
  ).copyWith(running: true);

  /// Waiting on your batch size.
  static final implementer = TeamState.member(
    id: 92,
    name: 'implementer',
    title: 'Batch uploads',
    of: _syncV2,
    kind: AgentKind.claude,
    seed: 'ajuy',
    agentId: 't92',
    word: 'idle',
  );

  /// Sync v2, its team's coordinator.
  static final syncV2 = Chat(
    id: _syncV2.id,
    name: _syncV2.name,
    project: _syncV2.project,
    projectId: _syncV2.projectId,
    palette: _syncV2.palette,
    folder: _syncV2.folder,
    seed: _syncV2.seed,
    agentId: 't90',
    latest: 'Conflict resolution is in re-review',
    latestAt: at(18, 40),
    members: [
      Member(chat: reviewer.id, name: 'reviewer'),
      Member(chat: implementer.id, name: 'implementer'),
    ],
  );

  /// The implementer's question on Batch uploads, waiting on you.
  static final batchSize = Decision(
    id: const DecisionId(93),
    project: Projects.pebbleSync.id,
    topic: 'batches',
    code: 'p1',
    chat: implementer.id,
    state: DecisionState.waiting,
    kind: DecisionKind.one,
    latestVersion: 1,
    question: '500 or 1000 per batch?',
    openedAt: at(18, 12),
  );

  static const batchSizeView = DecisionView(
    version: 1,
    blocks: [
      DecisionBlock(id: 'q', text: '500 or 1000 per batch?'),
      DecisionBlock(
        id: 'ctx',
        text: 'A bigger batch takes fewer round trips and a longer retry.',
      ),
    ],
  );

  /// The headline, its lead in bold.
  static final headline = StateBlock(
    id: StateBlock.now,
    lines: [
      line(
        9,
        18,
        40,
        'Conflict resolution is in re-review: after two fixes; batch uploads '
        'waits on your batch size',
      ),
    ],
    changedAt: at(18, 40),
  );

  /// A feature under way, its reviewer on it, its five steps.
  static final conflicts = StateBlock(
    id: 'conflicts',
    title: 'Conflict resolution',
    kind: StateKind.feature,
    members: [Member(chat: reviewer.id, name: 'reviewer')],
    lines: [
      line(5, 18, 40, 'Re-review of the two fixes, by the reviewer'),
      line(
        4,
        18,
        2,
        "Review asked for two: a merge that drops a field, and a test that "
        "can't fail",
      ),
      line(
        3,
        17,
        48,
        'Moved to review: the server half passed its checks, the app half is '
        'wired',
      ),
      line(
        2,
        15,
        10,
        'Built: last-writer-wins per field, with the losing '
        'values kept',
      ),
      line(1, 13, 30, 'Designed: per-field merges, as you chose'),
    ],
    changedAt: at(18, 40),
  );

  /// A feature under way that waits on your batch size.
  static final batches = StateBlock(
    id: 'batches',
    title: 'Batch uploads',
    kind: StateKind.feature,
    members: [Member(chat: implementer.id, name: 'implementer')],
    lines: [
      line(2, 18, 12, 'Server half built.'),
      line(1, 16, 50, 'Started on the server half'),
    ],
    changedAt: at(18, 12),
    waits: StateWait(
      decision: batchSize.id,
      question: '500 or 1000 per batch?',
    ),
  );

  /// A fix under way, nothing new on it since you read it.
  static final emptyTable = StateBlock(
    id: 'empty-table',
    title: 'Crash on an empty table',
    lines: [
      line(
        2,
        16,
        5,
        'Next for the reviewer: a guard, and a test that fails '
        'without it',
      ),
      line(1, 15, 20, 'Reproduced on a fresh database'),
    ],
    changedAt: at(16, 5),
  );

  /// A feature up next.
  static final schema = StateBlock(
    id: 'schema',
    title: 'Schema export',
    kind: StateKind.feature,
    upNext: true,
    lines: [line(1, 14, 0, 'After batch uploads')],
    changedAt: at(14, 0),
  );

  /// A fix done since you read it.
  static final backoff = StateBlock(
    id: 'backoff',
    title: 'Retry backoff caps at 30 s',
    lines: [
      line(3, 17, 30, 'Merged to main'),
      line(2, 16, 10, 'Passed its review'),
      line(1, 14, 40, 'Built: the cap, and a test at 31 s'),
    ],
    changedAt: at(17, 30),
    droppedAt: at(17, 30),
  );

  /// A feature done before you read it.
  static final deltas = StateBlock(
    id: 'deltas',
    title: 'Deltas for long lists',
    kind: StateKind.feature,
    lines: [line(2, 12, 10, 'Merged to main')],
    changedAt: at(12, 10),
    droppedAt: at(12, 10),
  );

  /// A fix done before you read it.
  static final skew = StateBlock(
    id: 'skew',
    title: 'Clock skew guard',
    lines: [line(1, 11, 5, 'Merged to main')],
    changedAt: at(11, 5),
    droppedAt: at(11, 5),
  );

  /// A flag raised before you read it.
  static final tempFolder = StateBlock(
    id: 'temp-folder',
    title: 'A test leaves a temp folder',
    kind: StateKind.flag,
    lines: [line(1, 15, 0, 'In the sync tests; it goes at the next boot')],
    changedAt: at(15, 0),
  );

  /// A flag raised since you read it.
  static final slowCi = StateBlock(
    id: 'slow-ci',
    title: 'Windows CI is twice as slow',
    kind: StateKind.flag,
    lines: [line(1, 18, 20, "Since Monday's runner image; nothing fails")],
    changedAt: at(18, 20),
  );

  /// The routine's facts, each a pill.
  static final released = StateBlock(
    id: 'released',
    title: 'Released',
    kind: StateKind.fact,
    lines: [line(1, 17, 35, '0.9.2 on pub.dev')],
    changedAt: at(17, 35),
  );
  static final exampleApp = StateBlock(
    id: 'example-app',
    title: 'Example app',
    kind: StateKind.fact,
    lines: [line(1, 17, 40, '0.9.2 on your phone and Windows')],
    changedAt: at(17, 40),
  );
  static final ci = StateBlock(
    id: 'ci',
    title: 'CI on main',
    kind: StateKind.fact,
    lines: [line(1, 18, 0, 'passing')],
    changedAt: at(18, 0),
  );

  /// Sync v2's state coming back (the page's anew): four items new to you
  /// since 16:30, Conflict resolution, Batch uploads, Retry backoff under
  /// Done and the slow CI under Flags, in the order each was first written.
  static final coming = toldOf(
    StateView(
      blocks: [
        headline,
        skew,
        deltas,
        tempFolder,
        conflicts,
        backoff,
        emptyTable,
        batches,
        schema,
        slowCi,
        released,
        exampleApp,
        ci,
      ],
      seenAt: readAt,
    ),
  );

  /// Flaky test, Basalt upkeep's agent on its own, at work.
  static final flaky = Chat(
    id: const ChatId(95),
    name: 'Flaky test',
    project: Projects.serverpod.name,
    projectId: Projects.serverpod.id,
    palette: Projects.serverpod.palette,
    folder: Projects.serverpod.folder,
    seed: 'acag',
    agentId: 't95',
    state: AgentState.working,
    word: 'working',
    latest: 'Reproduced 3 in 50 runs',
    latestAt: at(16, 5),
  ).copyWith(running: true);

  /// Flaky test's state (the page's asmall): its fix under way, new to you
  /// since 15:40, and one done.
  static final small = toldOf(
    StateView(
      blocks: [
        StateBlock(
          id: StateBlock.now,
          lines: [
            line(
              3,
              16,
              5,
              "Reproduced 3 in 50 runs: under load; narrowing to the pool's "
              'timeout',
            ),
          ],
          changedAt: at(16, 5),
        ),
        StateBlock(
          id: 'pool-size',
          title: 'Pool size from the environment',
          lines: [line(1, 14, 20, 'Merged to main')],
          changedAt: at(14, 20),
          droppedAt: at(14, 20),
        ),
        StateBlock(
          id: 'pool-flake',
          title: 'Why the pool test flakes',
          members: [Member(chat: flaky.id, name: 'Flaky test')],
          lines: [
            line(
              2,
              16,
              5,
              "Reproduced 3 in 50 runs under load; the pool's timeout is next",
            ),
            line(1, 15, 10, 'Started on it'),
          ],
          changedAt: at(16, 5),
        ),
      ],
      seenAt: at(15, 40),
    ),
  );

  /// The page's backend: Sync v2 and its team, Flaky test, the batch
  /// size's decision, and Sync v2's state as you come back to it unless
  /// [state] is given.
  static FakeBackend backend({StateView? state}) => FakeBackend(
    chats: [syncV2, reviewer, implementer, flaky],
    projects: Projects.all,
    threads: {
      syncV2.id: [
        YourMessage(
          id: 'state-you',
          at: at(16, 28),
          text:
              'Ship conflict resolution once it passes review, then batch '
              'uploads.',
        ),
      ],
      flaky.id: const [],
    },
    decisions: [batchSize],
    decisionViews: {batchSize.id: batchSizeView},
    states: {syncV2.id: state ?? coming, flaky.id: small},
  );
}
