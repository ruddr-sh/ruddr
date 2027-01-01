import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/pull_standing.dart';
import 'package:ruddr_flutter/src/model/review.dart'
    show PullChecks, ReviewClose, ReviewGroup;
import 'package:ruddr_flutter/src/model/state.dart' show UnitStatus;
import 'package:ruddr_flutter/src/model/work.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'server_backend_test.dart' show backendOver;

// A project's work on the wire (A115; S130's `reviews.work`): its
// snapshot's rows, each as Code draws it, then a row that changes, one that
// goes, and a kind of row the app doesn't know yet; read once the server's
// reading ends (S159).

/// kestrel's id on the server.
const kestrel = 3;

/// [rows] as Code reads them: each row's key, kind, chat, page, faces,
/// folders, units, files and lines, and group.
List<String> rowsOf(List<WorkRow> rows) => [
  for (final row in rows)
    [
      row.key,
      row.kind.name,
      'chat ${row.chat.value}',
      'page ${row.page?.value}',
      'faces ${[for (final face in row.faces) face.value].join(' ')}',
      for (final folder in row.folders)
        '${folder.name} ${folder.branch}${folder.uncommitted ? ' uncommitted' : ''}',
      ...row.units,
      '${row.files} +${row.added} -${row.removed}',
      row.group.name,
    ].join(', '),
];

void main() {
  group("Given the server watching kestrel's work,", () {
    late FakeApi api;
    late Heard<WorkRows> work;

    setUp(() async {
      api = FakeApi();
      work = Heard(backendOver(api).watchWork(const ProjectId(kestrel)));
      await pumpEventQueue();
    });

    test('when its snapshot comes, '
        'then the app has each row as Code draws it.', () async {
      api.workStreams[kestrel]!.last.add(
        wire.WorkEvent(
          kind: wire.WorkEventKind.snapshot,
          rows: [
            wire.WorkRow(
              key: 'chat:31',
              kind: wire.WorkRowKind.chat,
              chatId: 31,
              pageId: 41,
              faces: [31],
              folders: [
                wire.WorkFolder(
                  name: 'kestrel-optimizer',
                  branch: 'measure-tokens',
                  uncommitted: false,
                ),
                wire.WorkFolder(
                  name: 'kestrel',
                  branch: 'projects',
                  uncommitted: true,
                ),
              ],
              units: [],
              files: 4,
              added: 219,
              removed: 1,
              group: wire.ReviewGroup.waitingOnYou,
            ),
            wire.WorkRow(
              key: 'team:3',
              kind: wire.WorkRowKind.team,
              chatId: 3,
              faces: [3, 32],
              folders: [
                wire.WorkFolder(
                  name: 'kestrel',
                  branch: 'projects',
                  uncommitted: false,
                ),
              ],
              units: ['A110', 'S125'],
              files: 61,
              added: 3100,
              removed: 240,
              group: wire.ReviewGroup.toReview,
            ),
          ],
        ),
      );
      final rows = (await work.next).rows;

      expect(rowsOf(rows), [
        'chat:31, chat, chat 31, page 41, faces 31, kestrel-optimizer measure-tokens, kestrel projects uncommitted, 4 +219 -1, waitingOnYou',
        'team:3, team, chat 3, page null, faces 3 32, kestrel projects, A110, S125, 61 +3100 -240, toReview',
      ]);
    });

    test(
      "when its snapshot comes with Optimizer's row waiting on you for its agent's answer to your note, "
      'then the app has the row waiting on you for that answer.',
      () async {
        api.workStreams[kestrel]!.last.add(
          wire.WorkEvent(
            kind: wire.WorkEventKind.snapshot,
            rows: [
              wire.WorkRow(
                key: 'chat:31',
                kind: wire.WorkRowKind.chat,
                chatId: 31,
                pageId: 41,
                faces: [31],
                folders: [],
                units: [],
                files: 4,
                added: 219,
                removed: 1,
                group: wire.ReviewGroup.waitingOnYou,
                waits: wire.WorkWaits.answer,
              ),
            ],
          ),
        );
        final row = (await work.next).rows.single;

        expect(
          (row.group, row.waits),
          (ReviewGroup.waitingOnYou, WorkWaits.answer),
        );
      },
    );

    test(
      "when its snapshot comes with Design pages' reviews of #212, whose checks and whose move it is are known, of #213, where neither is yet, and of #214, with nothing of its PR, "
      "then the app has each PR's state, and its checks and whose move it is where they're known.",
      () async {
        api.workStreams[kestrel]!.last.add(
          wire.WorkEvent(
            kind: wire.WorkEventKind.snapshot,
            rows: [
              wire.WorkRow(
                key: 'pr:7',
                kind: wire.WorkRowKind.pr,
                chatId: 3,
                pageId: 7,
                faces: [3],
                folders: [],
                units: [],
                title: 'Pick a model from the list',
                files: 9,
                added: 412,
                removed: 96,
                group: wire.ReviewGroup.toReview,
                pull: wire.ReviewPull(
                  state: wire.PullRequestState.open,
                  checks: 48,
                  runningChecks: 2,
                  failedChecks: 3,
                  cancelledChecks: 1,
                  failingCheck: 'build (safari)',
                  move: 'Changes requested',
                  onYou: true,
                  approved: false,
                ),
              ),
              wire.WorkRow(
                key: 'pr:8',
                kind: wire.WorkRowKind.pr,
                chatId: 3,
                pageId: 8,
                faces: [3],
                folders: [],
                units: [],
                title: 'Pick a model from the list',
                files: 9,
                added: 412,
                removed: 96,
                group: wire.ReviewGroup.toReview,
                pull: wire.ReviewPull(
                  state: wire.PullRequestState.draft,
                  onYou: false,
                  approved: false,
                ),
              ),
              wire.WorkRow(
                key: 'pr:9',
                kind: wire.WorkRowKind.pr,
                chatId: 3,
                pageId: 9,
                faces: [3],
                folders: [],
                units: [],
                title: 'Pick a model from the list',
                files: 9,
                added: 412,
                removed: 96,
                group: wire.ReviewGroup.toReview,
              ),
            ],
          ),
        );
        final rows = (await work.next).rows;

        expect(
          [for (final row in rows) row.pull],
          const [
            ReviewPull(
              state: PullState.open,
              checks: PullChecks(
                checks: 48,
                runningChecks: 2,
                failedChecks: 3,
                cancelledChecks: 1,
                failingCheck: 'build (safari)',
              ),
              move: 'Changes requested',
              yourMove: true,
            ),
            ReviewPull(state: PullState.draft),
            null,
          ],
        );
      },
    );

    test(
      "when its snapshot comes with Design pages' review of PR #212 closed as the PR merged, and Brief's of PR #213 as the PR closed unmerged, both under Reviewed, "
      'then the app has them under Reviewed, one merged, the other closed.',
      () async {
        api.workStreams[kestrel]!.last.add(
          wire.WorkEvent(
            kind: wire.WorkEventKind.snapshot,
            rows: [
              wire.WorkRow(
                key: 'pr:7',
                kind: wire.WorkRowKind.pr,
                chatId: 3,
                pageId: 7,
                faces: [3],
                folders: [],
                units: [],
                title: 'Pick a model from the list',
                files: 2,
                added: 9,
                removed: 1,
                group: wire.ReviewGroup.reviewed,
                closed: wire.ReviewClose.merged,
              ),
              wire.WorkRow(
                key: 'pr:8',
                kind: wire.WorkRowKind.pr,
                chatId: 9,
                pageId: 8,
                faces: [9],
                folders: [],
                units: [],
                title: 'Keep the brief short',
                files: 1,
                added: 3,
                removed: 0,
                group: wire.ReviewGroup.reviewed,
                closed: wire.ReviewClose.closed,
              ),
            ],
          ),
        );
        final rows = (await work.next).rows;

        expect(
          [for (final row in rows) (row.key, row.group, row.closed)],
          [
            ('pr:7', ReviewGroup.reviewed, ReviewClose.merged),
            ('pr:8', ReviewGroup.reviewed, ReviewClose.closed),
          ],
        );
      },
    );

    test('when its snapshot comes, empty, '
        'then the app has no row, not read yet.', () async {
      api.workStreams[kestrel]!.last.add(
        wire.WorkEvent(kind: wire.WorkEventKind.snapshot, rows: []),
      );
      final told = await work.next;

      expect([told.rows, told.read], [isEmpty, false]);
    });

    test('when its snapshot comes, empty, then its reading ends, '
        'then the app has no row, read.', () async {
      api.workStreams[kestrel]!.last
        ..add(wire.WorkEvent(kind: wire.WorkEventKind.snapshot, rows: []))
        ..add(wire.WorkEvent(kind: wire.WorkEventKind.read));
      await work.next;
      final told = await work.next;

      expect([told.rows, told.read], [isEmpty, true]);
    });

    test('when a row changes after its snapshot, '
        'then the app has it in its place, as it is now.', () async {
      api.workStreams[kestrel]!.last
        ..add(
          wire.WorkEvent(
            kind: wire.WorkEventKind.snapshot,
            rows: [
              wire.WorkRow(
                key: 'chat:31',
                kind: wire.WorkRowKind.chat,
                chatId: 31,
                pageId: 41,
                faces: [31],
                folders: [
                  wire.WorkFolder(
                    name: 'kestrel-optimizer',
                    branch: 'measure-tokens',
                    uncommitted: false,
                  ),
                  wire.WorkFolder(
                    name: 'kestrel',
                    branch: 'projects',
                    uncommitted: true,
                  ),
                ],
                units: [],
                files: 4,
                added: 219,
                removed: 1,
                group: wire.ReviewGroup.waitingOnYou,
              ),
              wire.WorkRow(
                key: 'team:3',
                kind: wire.WorkRowKind.team,
                chatId: 3,
                faces: [3, 32],
                folders: [
                  wire.WorkFolder(
                    name: 'kestrel',
                    branch: 'projects',
                    uncommitted: false,
                  ),
                ],
                units: ['A110', 'S125'],
                files: 61,
                added: 3100,
                removed: 240,
                group: wire.ReviewGroup.toReview,
              ),
            ],
          ),
        )
        ..add(
          wire.WorkEvent(
            kind: wire.WorkEventKind.changed,
            row: wire.WorkRow(
              key: 'chat:31',
              kind: wire.WorkRowKind.chat,
              chatId: 31,
              pageId: 41,
              faces: [31],
              folders: [
                wire.WorkFolder(
                  name: 'kestrel-optimizer',
                  branch: 'measure-tokens',
                  uncommitted: false,
                ),
                wire.WorkFolder(
                  name: 'kestrel',
                  branch: 'projects',
                  uncommitted: true,
                ),
              ],
              units: [],
              files: 5,
              added: 230,
              removed: 1,
              group: wire.ReviewGroup.reviewed,
            ),
          ),
        );
      await work.next;
      final rows = (await work.next).rows;

      expect(rowsOf(rows), [
        'chat:31, chat, chat 31, page 41, faces 31, kestrel-optimizer measure-tokens, kestrel projects uncommitted, 5 +230 -1, reviewed',
        'team:3, team, chat 3, page null, faces 3 32, kestrel projects, A110, S125, 61 +3100 -240, toReview',
      ]);
    });

    test(
      'when its snapshot says which issues a PR closes, one of them of another repository, and whose it is, '
      "then the app has each issue, by its number, its title and whether it's open, the other repository's by its name too, and the member.",
      () async {
        api.workStreams[kestrel]!.last.add(
          wire.WorkEvent(
            kind: wire.WorkEventKind.snapshot,
            rows: [
              wire.WorkRow(
                key: 'pr:493',
                kind: wire.WorkRowKind.pr,
                chatId: 3,
                faces: [3],
                folders: [],
                units: [],
                files: 4,
                added: 61,
                removed: 12,
                group: wire.ReviewGroup.toReview,
                memberChatId: 32,
                closes: [
                  wire.PullRequestIssue(
                    number: 477,
                    title: 'Two berths share one number',
                    open: true,
                    comments: 0,
                    labels: [],
                    openedAt: DateTime.utc(2026, 11, 18),
                  ),
                  wire.PullRequestIssue(
                    repository: 'tide-dev/kestrel_docs',
                    number: 5,
                    title: 'The map has no legend',
                    open: false,
                    comments: 2,
                    labels: [],
                    openedAt: DateTime.utc(2026, 11, 12),
                  ),
                ],
              ),
            ],
          ),
        );
        final row = (await work.next).rows.single;

        expect(row.closes, const [
          WorkIssue(
            number: 477,
            title: 'Two berths share one number',
            open: true,
          ),
          WorkIssue(
            repository: 'tide-dev/kestrel_docs',
            number: 5,
            title: 'The map has no legend',
            open: false,
          ),
        ]);
        expect(row.member, const ChatId(32));
      },
    );

    test(
      "when its snapshot says which of a team's units have something to read, "
      'then the app has each, whose it is, where it stands, its checks while they run and why it waits on you, and how many more there are.',
      () async {
        api.workStreams[kestrel]!.last.add(
          wire.WorkEvent(
            kind: wire.WorkEventKind.snapshot,
            rows: [
              wire.WorkRow(
                key: 'team:3',
                kind: wire.WorkRowKind.team,
                chatId: 3,
                faces: [3, 32],
                folders: [],
                units: ['A110', 'S125', 'L167', 'L168'],
                files: 61,
                added: 3100,
                removed: 240,
                group: wire.ReviewGroup.toReview,
                closes: [],
                unitRows: [
                  wire.WorkUnit(
                    name: 'A110',
                    title: 'The map keeps its place',
                    memberChatId: 32,
                    status: wire.UnitStatus.review,
                    waits: wire.WorkWaits.answer,
                  ),
                  wire.WorkUnit(
                    name: 'S125',
                    title: 'Depths come with their chart',
                    status: wire.UnitStatus.passed,
                    checks: 48,
                    runningChecks: 17,
                  ),
                ],
                moreUnits: 2,
              ),
            ],
          ),
        );
        final row = (await work.next).rows.single;

        expect(row.unitRows, const [
          WorkUnit(
            name: 'A110',
            title: 'The map keeps its place',
            member: ChatId(32),
            status: UnitStatus.review,
            waits: WorkWaits.answer,
          ),
          WorkUnit(
            name: 'S125',
            title: 'Depths come with their chart',
            status: UnitStatus.passed,
            checks: PullChecks(checks: 48, runningChecks: 17),
          ),
        ]);
        expect(row.moreUnits, 2);
      },
    );

    test('when a server from before S1027 sends a row, '
        'then the app knows no mark for it.', () async {
      api.workStreams[kestrel]!.last.add(
        wire.WorkEvent(
          kind: wire.WorkEventKind.snapshot,
          rows: [
            wire.WorkRow(
              key: 'chat:31',
              kind: wire.WorkRowKind.chat,
              chatId: 31,
              faces: [31],
              folders: [],
              units: [],
              files: 4,
              added: 219,
              removed: 1,
              group: wire.ReviewGroup.toReview,
            ),
          ],
        ),
      );
      final row = (await work.next).rows.single;

      expect(row.ledByMark, isFalse);
    });

    test('when a row goes after its snapshot, '
        'then the app has the others alone.', () async {
      api.workStreams[kestrel]!.last
        ..add(
          wire.WorkEvent(
            kind: wire.WorkEventKind.snapshot,
            rows: [
              wire.WorkRow(
                key: 'chat:31',
                kind: wire.WorkRowKind.chat,
                chatId: 31,
                faces: [31],
                folders: [],
                units: [],
                files: 4,
                added: 219,
                removed: 1,
                group: wire.ReviewGroup.waitingOnYou,
              ),
              wire.WorkRow(
                key: 'team:3',
                kind: wire.WorkRowKind.team,
                chatId: 3,
                faces: [3],
                folders: [],
                units: [],
                files: 61,
                added: 3100,
                removed: 240,
                group: wire.ReviewGroup.toReview,
              ),
            ],
          ),
        )
        ..add(wire.WorkEvent(kind: wire.WorkEventKind.removed, key: 'chat:31'));
      await work.next;
      final rows = (await work.next).rows;

      expect([for (final row in rows) row.key], ['team:3']);
    });

    test('when its snapshot holds a row of a kind the app doesn\'t know yet, '
        'then the app has the others alone.', () async {
      api.workStreams[kestrel]!.last.add(
        wire.WorkEvent(
          kind: wire.WorkEventKind.snapshot,
          rows: [
            wire.WorkRow(
              key: 'chat:31',
              kind: wire.WorkRowKind.chat,
              chatId: 31,
              faces: [31],
              folders: [],
              units: [],
              files: 4,
              added: 219,
              removed: 1,
              group: wire.ReviewGroup.waitingOnYou,
            ),
            wire.WorkRow(
              key: 'later:1',
              kind: wire.WorkRowKind.unknown,
              chatId: 3,
              faces: [3],
              folders: [],
              units: [],
              files: 0,
              added: 0,
              removed: 0,
              group: wire.ReviewGroup.toReview,
            ),
          ],
        ),
      );
      final rows = (await work.next).rows;

      expect([for (final row in rows) row.key], ['chat:31']);
    });

    test(
      'when its snapshot holds a local branch\'s review, '
      'then the app has it as a branch\'s, its chat\'s, with its repository\'s folder and its branch.',
      () async {
        api.workStreams[kestrel]!.last.add(
          wire.WorkEvent(
            kind: wire.WorkEventKind.snapshot,
            rows: [
              wire.WorkRow(
                key: 'branch:44',
                kind: wire.WorkRowKind.branch,
                chatId: 31,
                pageId: 44,
                faces: [31],
                folders: [
                  wire.WorkFolder(
                    name: 'basalt',
                    branch: 'pebble-sync',
                    uncommitted: false,
                  ),
                ],
                units: [],
                files: 3,
                added: 120,
                removed: 8,
                group: wire.ReviewGroup.toReview,
              ),
            ],
          ),
        );
        final rows = (await work.next).rows;

        expect(rowsOf(rows), [
          'branch:44, branch, chat 31, page 44, faces 31, basalt pebble-sync, 3 +120 -8, toReview',
        ]);
      },
    );
  });

  test(
    "Given the server watching kestrel's work, "
    "when it refuses the watch, as for a project it doesn't have, "
    'then the watch fails with its words, a refusal trying again cannot change.',
    () async {
      final api = FakeApi();
      final failed = backendOver(api)
          .watchWork(const ProjectId(kestrel))
          .first
          .then<Object?>((_) => null, onError: (Object error) => error);
      await pumpEventQueue();

      api.workStreams[kestrel]!.last.addError(
        wire.AgentException(
          kind: wire.AgentErrorKind.notFound,
          message: 'no project 3',
        ),
      );
      final error = await failed.timeout(const Duration(seconds: 5));

      expect(
        switch (error) {
          Refused(:final reason, :final passes) => (reason, passes),
          _ => error,
        },
        ('No project 3.', false),
      );
    },
  );

  test(
    "Given the server watching kestrel's work, "
    'when it refuses the watch while hc is unavailable, '
    'then the watch fails with its words, a refusal trying again can change.',
    () async {
      final api = FakeApi();
      final failed = backendOver(api)
          .watchWork(const ProjectId(kestrel))
          .first
          .then<Object?>((_) => null, onError: (Object error) => error);
      await pumpEventQueue();

      api.workStreams[kestrel]!.last.addError(
        wire.AgentException(
          kind: wire.AgentErrorKind.unavailable,
          message: 'hc is unavailable',
        ),
      );
      final error = await failed.timeout(const Duration(seconds: 5));

      expect(
        switch (error) {
          Refused(:final reason, :final passes) => (reason, passes),
          _ => error,
        },
        ('hc is unavailable.', true),
      );
    },
  );
}
