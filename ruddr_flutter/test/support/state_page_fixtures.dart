import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/files.dart';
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

  /// Line [version] of an item, written at [hour]:[minute], telling a step
  /// of the unit named [unit] (S331).
  static StateLine unitLine(
    int version,
    int hour,
    int minute,
    String text, {
    required String unit,
  }) =>
      StateLine(version: version, text: text, at: at(hour, minute), unit: unit);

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

  /// A step of a unit, taken at [hour]:[minute] by [by], in [round].
  static UnitStep step(
    UnitStepKind kind,
    int hour,
    int minute,
    String by, {
    int round = 1,
  }) => UnitStep(at: at(hour, minute), kind: kind, by: by, round: round);

  /// A unit of Sync v2's team, built by its implementer and reviewed by its
  /// reviewer.
  static StateUnit unit(
    String name,
    String title, {
    StateKind kind = StateKind.feature,
    required UnitStatus status,
    String? afterLand,
    String? heldUntil,
    String? goesInWith,
    bool reports = false,
    required int place,
    String? item,
    List<UnitStep> steps = const [],
  }) => StateUnit(
    name: name,
    title: title,
    kind: kind,
    member: 'implementer',
    reviewer: 'reviewer',
    status: status,
    afterLand: afterLand,
    heldUntil: heldUntil,
    goesInWith: goesInWith,
    reports: reports,
    place: place,
    item: item,
    steps: steps,
  );

  /// Conflict resolution in its third round's review, after two rounds of
  /// fixes (design page 8, G).
  static final conflictsUnit = unit(
    'A1',
    'Conflict resolution',
    status: UnitStatus.review,
    place: 1,
    item: conflicts.id,
    steps: [
      step(UnitStepKind.added, 9, 0, 'coordinator'),
      step(UnitStepKind.started, 15, 15, 'implementer'),
      step(UnitStepKind.done, 16, 30, 'implementer'),
      step(UnitStepKind.findings, 17, 10, 'reviewer'),
      step(UnitStepKind.done, 17, 45, 'implementer', round: 2),
      step(UnitStepKind.findings, 18, 12, 'reviewer', round: 2),
      step(UnitStepKind.done, 18, 38, 'implementer', round: 3),
    ],
  );

  /// Batch uploads, waiting on your batch size since 18:38.
  static final batchesUnit = unit(
    'A2',
    'Batch uploads',
    status: UnitStatus.working,
    place: 2,
    item: batches.id,
    steps: [
      step(UnitStepKind.added, 9, 5, 'coordinator'),
      step(UnitStepKind.started, 17, 50, 'implementer'),
      step(UnitStepKind.blocked, 18, 38, 'implementer'),
    ],
  );

  /// The empty table's crash, passed and waiting to land.
  static final emptyTableUnit = unit(
    'A3',
    'Crash on an empty table',
    kind: StateKind.fix,
    status: UnitStatus.passed,
    place: 3,
    item: emptyTable.id,
    steps: [
      step(UnitStepKind.added, 9, 10, 'coordinator'),
      step(UnitStepKind.started, 16, 32, 'implementer'),
      step(UnitStepKind.done, 17, 8, 'implementer'),
      step(UnitStepKind.passed, 17, 25, 'reviewer'),
    ],
  );

  /// Retry backoff, landed at 16:50.
  static final retryUnit = unit(
    'A4',
    'Retry backoff',
    kind: StateKind.fix,
    status: UnitStatus.landed,
    place: 4,
    item: retryToday.id,
    steps: [
      step(UnitStepKind.added, 9, 15, 'coordinator'),
      step(UnitStepKind.started, 14, 30, 'implementer'),
      step(UnitStepKind.done, 15, 10, 'implementer'),
      step(UnitStepKind.passed, 15, 30, 'reviewer'),
      step(UnitStepKind.landed, 16, 50, 'ruddr'),
    ],
  );

  /// The implementer's queue, in its order: one more than its Next fits.
  static final batchRetriesUnit = unit(
    'A5',
    'Batch retries',
    status: UnitStatus.queued,
    place: 5,
    item: batchRetries.id,
    steps: [step(UnitStepKind.added, 9, 20, 'coordinator')],
  );
  static final schemaUnit = unit(
    'A6',
    'Schema export',
    status: UnitStatus.queued,
    place: 6,
    item: schema.id,
    steps: [step(UnitStepKind.added, 9, 25, 'coordinator')],
  );
  static final offlineBannerUnit = unit(
    'A7',
    'Offline banner wraps',
    kind: StateKind.fix,
    status: UnitStatus.queued,
    place: 7,
    item: offlineBanner.id,
    steps: [step(UnitStepKind.added, 9, 30, 'coordinator')],
  );
  static final csvUnit = unit(
    'A8',
    'Export to CSV',
    status: UnitStatus.queued,
    place: 8,
    item: csv.id,
    steps: [step(UnitStepKind.added, 9, 35, 'coordinator')],
  );

  /// A unit up next whose title is long, as this repository's A110 is
  /// (L166): its block, as a bar, cuts it short.
  static final cardsAroundUnit = unit(
    'A110',
    'A card opens around your pointer, and the cards settle only once it '
        "leaves: the threads' panel and a page's margin",
    status: UnitStatus.queued,
    place: 1,
    steps: [step(UnitStepKind.added, 12, 7, 'coordinator')],
  );

  /// Retry backoff's item, done as its unit landed.
  static final retryToday = StateBlock(
    id: 'backoff',
    title: 'Retry backoff',
    lines: [
      line(3, 16, 50, 'Landed on main'),
      line(2, 15, 30, 'Passed its review'),
      line(1, 14, 30, 'Started on the cap'),
    ],
    changedAt: at(16, 50),
    droppedAt: at(16, 50),
  );

  /// The items of the implementer's queue after Batch uploads.
  static final batchRetries = StateBlock(
    id: 'batch-retries',
    title: 'Batch retries',
    kind: StateKind.feature,
    upNext: true,
    lines: [line(1, 9, 20, 'After batch uploads')],
    changedAt: at(9, 20),
  );
  static final offlineBanner = StateBlock(
    id: 'offline-banner',
    title: 'Offline banner wraps',
    upNext: true,
    lines: [line(1, 9, 30, 'On narrow windows')],
    changedAt: at(9, 30),
  );
  static final csv = StateBlock(
    id: 'csv',
    title: 'Export to CSV',
    kind: StateKind.feature,
    upNext: true,
    lines: [line(1, 9, 35, 'After schema export')],
    changedAt: at(9, 35),
  );

  /// 0.9.2 released at 15:40.
  static final releasedToday = StateBlock(
    id: 'released',
    title: 'Released',
    kind: StateKind.fact,
    lines: [line(1, 15, 40, '0.9.2 on pub.dev')],
    changedAt: at(15, 40),
  );

  /// Sync v2's state with its team's units (the page's gtoday): Today and
  /// Next over the flags and the routine, four items new to you since
  /// 16:30, Conflict resolution, Batch uploads, Retry backoff and the slow
  /// CI, and its panel last closed at 16:30, where the dashed line stands.
  static final today = toldOf(
    StateView(
      blocks: [
        headline,
        tempFolder,
        conflicts,
        retryToday,
        emptyTable,
        batches,
        schema,
        batchRetries,
        offlineBanner,
        csv,
        slowCi,
        releasedToday,
        exampleApp,
        ci,
      ],
      units: [
        conflictsUnit,
        batchesUnit,
        emptyTableUnit,
        retryUnit,
        batchRetriesUnit,
        schemaUnit,
        offlineBannerUnit,
        csvUnit,
      ],
      seenAt: readAt,
      closedAt: readAt,
    ),
  );

  /// Where each build is installed, the one fact a team's chat holds since
  /// S367, which the install scripts write (state.md, *What the agent
  /// writes*).
  static final installed = StateBlock(
    id: 'installed-now',
    title: 'Installed',
    kind: StateKind.fact,
    lines: [line(1, 18, 30, 'server b382eea · phone b382eea')],
    changedAt: at(18, 30),
  );

  /// A fact titled Installed under an id of its own, as an agent might
  /// write by hand: not the one the install scripts write (A288).
  static final installedByHand = StateBlock(
    id: 'installed-by-hand',
    title: 'Installed',
    kind: StateKind.fact,
    lines: [line(1, 17, 0, 'server 0c1d2e3')],
    changedAt: at(17, 0),
  );

  /// Sync v2's state with its team's units as [today] has it, Installed its
  /// one fact, in the place of the routine's others.
  static final todayInstalled = today.copyWith(
    blocks: [
      for (final block in today.blocks)
        if (block.kind != StateKind.fact) block,
      installed,
    ],
  );

  /// Grok replaces Cursor, an item with three units under it (page 47's
  /// hist): each unit's steps a line naming it, the latest first, among
  /// the item's own words.
  static final grok = StateBlock(
    id: 'grok',
    title: 'Grok replaces Cursor',
    kind: StateKind.feature,
    members: [Member(chat: implementer.id, name: 'implementer')],
    lines: [
      unitLine(9, 18, 30, 'S317 · implementer works on it', unit: 'S317'),
      unitLine(8, 18, 10, 'S316 · passed, round 2', unit: 'S316'),
      unitLine(7, 17, 40, 'S316 · in review, round 2 · reviewer', unit: 'S316'),
      unitLine(6, 16, 20, 'S316 · in review, round 1 · reviewer', unit: 'S316'),
      unitLine(5, 15, 10, 'S318 · queued for implementer', unit: 'S318'),
      unitLine(4, 15, 5, 'S317 · queued for implementer', unit: 'S317'),
      unitLine(3, 15, 0, 'S316 · implementer works on it', unit: 'S316'),
      unitLine(2, 14, 50, 'S316 · queued for implementer', unit: 'S316'),
      line(1, 14, 45, "Hold the Cursor CLI's work: Grok's CLI replaces it"),
    ],
    changedAt: at(18, 30),
  );

  /// Grok's models in the agents' contract, passed and waiting to land.
  static final grokModelsUnit = unit(
    'S316',
    "Grok's models in the agents' contract",
    status: UnitStatus.passed,
    place: 1,
    item: grok.id,
    steps: [
      step(UnitStepKind.added, 14, 50, 'coordinator'),
      step(UnitStepKind.started, 15, 0, 'implementer'),
      step(UnitStepKind.done, 16, 20, 'implementer'),
      step(UnitStepKind.findings, 17, 0, 'reviewer'),
      step(UnitStepKind.done, 17, 40, 'implementer', round: 2),
      step(UnitStepKind.passed, 18, 10, 'reviewer', round: 2),
    ],
  );

  /// Grok's sessions resume as they ran, at work since 18:30.
  static final grokResumeUnit = unit(
    'S317',
    "Grok's sessions resume as they ran",
    status: UnitStatus.working,
    place: 2,
    item: grok.id,
    steps: [
      step(UnitStepKind.added, 15, 5, 'coordinator'),
      step(UnitStepKind.started, 18, 30, 'implementer'),
    ],
  );

  /// Grok's account, up next, the one queued.
  static final grokAccountUnit = unit(
    'S318',
    "Grok's account: its models, usage, version, log in, skills and commands",
    status: UnitStatus.queued,
    place: 3,
    item: grok.id,
    steps: [step(UnitStepKind.added, 15, 10, 'coordinator')],
  );

  /// Sync v2's state with Grok replaces Cursor and its three units, S318 up
  /// next in the implementer's order.
  static final grokItem = toldOf(
    StateView(
      blocks: [headline, grok],
      units: [grokModelsUnit, grokResumeUnit, grokAccountUnit],
      seenAt: readAt,
      closedAt: readAt,
    ),
  );

  /// Sync v2's state with Grok replaces Cursor as [grokItem] has it, S318's
  /// own steps grown long enough to stand past the phone's sheet's fold:
  /// twelve rounds of review, each round's findings after it, the latest
  /// first, over the item's history.
  static final grokLong = toldOf(
    StateView(
      blocks: [
        headline,
        StateBlock(
          id: grok.id,
          title: grok.title,
          kind: grok.kind,
          members: grok.members,
          lines: [
            for (var round = 12; round >= 1; round--) ...[
              unitLine(
                9 + 2 * round,
                19,
                4 * round + 2,
                "S318 · round $round's findings · implementer fixes them",
                unit: 'S318',
              ),
              unitLine(
                8 + 2 * round,
                19,
                4 * round,
                'S318 · in review, round $round · reviewer',
                unit: 'S318',
              ),
            ],
            ...grok.lines,
          ],
          changedAt: at(19, 50),
        ),
      ],
      units: [grokModelsUnit, grokResumeUnit, grokAccountUnit],
      seenAt: readAt,
      closedAt: readAt,
    ),
  );

  /// The empty table's crash, its guard and test built after the reviewer
  /// took Conflict resolution's re-review, waiting for its review (the
  /// page's A dot a unit).
  static final emptyTableReview = unit(
    'A3',
    'Crash on an empty table',
    kind: StateKind.fix,
    status: UnitStatus.review,
    place: 3,
    item: emptyTable.id,
    steps: [
      step(UnitStepKind.added, 9, 10, 'coordinator'),
      step(UnitStepKind.started, 18, 39, 'implementer'),
      step(UnitStepKind.done, 18, 44, 'implementer'),
    ],
  );

  /// Export to CSV, built after it, waiting for its review after it.
  static final csvReview = unit(
    'A8',
    'Export to CSV',
    status: UnitStatus.review,
    place: 8,
    item: csv.id,
    steps: [
      step(UnitStepKind.added, 9, 35, 'coordinator'),
      step(UnitStepKind.started, 18, 45, 'implementer'),
      step(UnitStepKind.done, 18, 48, 'implementer'),
    ],
  );

  /// Sync v2's state as its team's strip draws it (the page's A dot a
  /// unit): the reviewer on Conflict resolution's re-review, with Crash on
  /// an empty table and Export to CSV waiting for it, and the implementer
  /// on Batch uploads, which waits on your batch size, with Schema export
  /// after it.
  static final team = toldOf(
    StateView(
      blocks: [
        headline,
        tempFolder,
        conflicts,
        emptyTable,
        batches,
        schema,
        csv,
        slowCi,
        releasedToday,
        exampleApp,
        ci,
      ],
      units: [
        conflictsUnit,
        batchesUnit,
        emptyTableReview,
        schemaUnit,
        csvReview,
      ],
      seenAt: readAt,
      closedAt: readAt,
    ),
  );

  /// A unit of Sync v2's team that passed its review, waiting to land.
  static StateUnit passed(
    String name,
    String title, {
    StateKind kind = StateKind.feature,
    required int place,
  }) => unit(name, title, kind: kind, status: UnitStatus.passed, place: place);

  /// A land of [units] (S367), queued at [queued], its check under way
  /// since [checking] when given, saying nothing new since [quiet] when given.
  static StateLand land(
    List<StateUnit> units, {
    required DateTime queued,
    DateTime? checking,
    DateTime? quiet,
  }) => StateLand(
    key: units.first.name,
    units: [
      for (final unit in units)
        StateLandUnit(name: unit.name, title: unit.title, kind: unit.kind),
    ],
    checking: checking != null,
    checkingAt: checking,
    quietSince: quiet,
    queuedAt: queued,
  );

  /// Six units passed after Crash on an empty table, each waiting its land.
  static final retryJitterUnit = passed(
    'A9',
    'Retry jitter',
    kind: StateKind.fix,
    place: 9,
  );
  static final uploadResumeUnit = passed('A10', 'Upload resume', place: 10);
  static final deltaSyncUnit = passed('A11', 'Delta sync', place: 11);
  static final conflictLogUnit = passed('A12', 'Conflict log', place: 12);
  static final batchMetricsUnit = passed(
    'A13',
    'Batch metrics',
    kind: StateKind.fix,
    place: 13,
  );
  static final schemaCacheUnit = passed('A14', 'Schema cache', place: 14);

  /// Sync v2's state with its land queue (S367; design page 47's To land):
  /// Crash on an empty table's land checked since 18:40, queued at 17:30,
  /// then six lands waiting their turn, queued at 17:30, 15:20, 11:40,
  /// 12:10, 9:50 and 10:30, in that order.
  static final landing = today.copyWith(
    units: [
      ...today.units,
      retryJitterUnit,
      uploadResumeUnit,
      deltaSyncUnit,
      conflictLogUnit,
      batchMetricsUnit,
      schemaCacheUnit,
    ],
    lands: [
      land([emptyTableUnit], queued: at(17, 30), checking: at(18, 40)),
      land([retryJitterUnit], queued: at(17, 30)),
      land([uploadResumeUnit], queued: at(15, 20)),
      land([deltaSyncUnit], queued: at(11, 40)),
      land([conflictLogUnit], queued: at(12, 10)),
      land([batchMetricsUnit], queued: at(9, 50)),
      land([schemaCacheUnit], queued: at(10, 30)),
    ],
  );

  /// [landing], the check of Crash on an empty table's land saying nothing new
  /// since 14:05 (S905).
  static final landingQuiet = landing.copyWith(
    lands: [
      land(
        [emptyTableUnit],
        queued: at(12, 10),
        checking: at(13, 40),
        quiet: at(14, 5),
      ),
      ...landing.lands.skip(1),
    ],
  );

  /// [landing] once Crash on an empty table and Retry jitter landed, at
  /// 18:45 and 18:50, Upload resume's land checked since 18:51, the four
  /// after it waiting their turn.
  static final jitterLanded = landing.copyWith(
    units: [
      for (final each in landing.units)
        if ({emptyTableUnit.name: 45, retryJitterUnit.name: 50}[each.name]
            case final minute?)
          unit(
            each.name,
            each.title,
            kind: each.kind,
            status: UnitStatus.landed,
            place: each.place,
            item: each.item,
            steps: [
              ...each.steps,
              step(UnitStepKind.landed, 18, minute, 'ruddr'),
            ],
          )
        else
          each,
    ],
    lands: [
      land([uploadResumeUnit], queued: at(15, 20), checking: at(18, 51)),
      ...landing.lands.skip(3),
    ],
  );

  /// [landing], Schema export queued after A3's land, Crash on an empty
  /// table's, being checked, and Offline banner wraps held until it lands
  /// (S407).
  static final waitingOnA3 = landing.copyWith(
    units: [
      for (final each in landing.units)
        if (each.name == schemaUnit.name)
          unit(
            each.name,
            each.title,
            status: UnitStatus.queued,
            afterLand: 'A3',
            place: each.place,
            item: each.item,
            steps: each.steps,
          )
        else if (each.name == offlineBannerUnit.name)
          unit(
            each.name,
            each.title,
            kind: each.kind,
            status: UnitStatus.held,
            heldUntil: 'A3',
            place: each.place,
            item: each.item,
            steps: each.steps,
          )
        else
          each,
    ],
  );

  /// Flaky test, Basalt upkeep's agent on its own, at work.
  static final flaky = Chat(
    id: const ChatId(95),
    name: 'Flaky test',
    project: Projects.basalt.name,
    projectId: Projects.basalt.id,
    palette: Projects.basalt.palette,
    folder: Projects.basalt.folder,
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

  /// Sync v2's second implementer, idle, its lane under the implementer's.
  static final implementer2 = TeamState.member(
    id: 96,
    name: 'implementer-2',
    of: _syncV2,
    kind: AgentKind.claude,
    seed: 'ak4p',
    agentId: 't96',
    word: 'idle',
  );

  /// Sync v2's second reviewer, idle, its lane the last.
  static final reviewer2 = TeamState.member(
    id: 97,
    name: 'reviewer-2',
    of: _syncV2,
    kind: AgentKind.codex,
    seed: 'aw2m',
    agentId: 't97',
    word: 'idle',
  );

  /// Sync v2 with two more members idle in its team, their lanes last,
  /// beside Flaky test: its Today and Next taller by their two lanes.
  static final widerTeam = [
    syncV2.copyWith(
      members: [
        ...syncV2.members,
        Member(chat: implementer2.id, name: implementer2.name),
        Member(chat: reviewer2.id, name: reviewer2.name),
      ],
    ),
    reviewer,
    implementer,
    implementer2,
    reviewer2,
    flaky,
  ];

  /// Sync v2 working on its own, with no team, beside Flaky test: its state
  /// is then a list of items to read, as a team's is not (state-r3/p1 A).
  /// The chats that were its members stay, as agents of its project.
  static final alone = [
    syncV2.copyWith(members: const []),
    reviewer,
    implementer,
    flaky,
  ];

  /// The page's backend: Sync v2 and its team, Flaky test, or [chats] when
  /// given, the batch size's decision, and Sync v2's state as you come back
  /// to it unless [state] is given, with the states of [others] when given.
  static FakeBackend backend({
    StateView? state,
    List<Chat>? chats,
    Map<ChatId, StateView> others = const {},
    List<FilesWorktree> worktrees = const [],
    List<FilesFile> files = const [],
  }) => FakeBackend(
    chats: chats ?? [syncV2, reviewer, implementer, flaky],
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
    states: {syncV2.id: state ?? coming, flaky.id: small, ...others},
    worktrees: {syncV2.projectId!: worktrees},
    files: files,
  );
}
