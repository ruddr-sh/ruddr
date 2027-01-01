import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'server_backend_test.dart' show backendOver;

// A project's open PRs on the wire (S556; A381's view over the server's
// `pullRequests.watch` and `pullRequests.pin`): its snapshot's rows, each
// as its row draws it, then a row that changes, one that goes, and one of
// a lane the app doesn't know yet; read once the server's first reading
// of GitHub ends; and a pin.

/// harbor's id on the server.
const harbor = 3;

/// Open PR [number], [title] by [author], in [lane], tagged [move], closing
/// [closes] of its own repository and [elsewhere] of others, whether you
/// [ignored] it, as the server sends it, none from one before Ignore, its load,
/// CI and the rest a row's that none of these cases reads.
wire.PullRequestRow pullRow(
  int number, {
  required String title,
  required String author,
  required wire.PullRequestLane lane,
  required String move,
  List<wire.PullRequestIssue> closes = const [],
  List<wire.PullRequestIssue>? elsewhere,
  bool? ignored,
}) => wire.PullRequestRow(
  number: number,
  title: title,
  author: author,
  avatarUrl: 'https://avatars.example/$author',
  byYou: false,
  closes: closes,
  closesElsewhere: elsewhere,
  lane: lane,
  draft: false,
  dependabot: false,
  move: move,
  onYou: false,
  requestedAgain: false,
  lines: 12,
  files: 1,
  generatedLines: 0,
  uncounted: false,
  checks: 0,
  runningChecks: 0,
  failedChecks: 0,
  openedAt: DateTime.utc(2026, 12, 9, 9),
  ignored: ignored,
  reviewPending: false,
);

/// Issue #7, harbor's own or [repository]'s.
wire.PullRequestIssue issueSeven({String? repository}) => wire.PullRequestIssue(
  repository: repository,
  number: 7,
  title: 'Moorings drift',
  open: true,
  comments: 3,
  labels: const [],
  openedAt: DateTime.utc(2026, 12, 1, 12),
);

/// The issues each of [pulls]' rows closes, each by its number after its
/// repository where it's another's.
List<String> closesOf(PullRequests pulls) => [
  for (final pull in pulls.rows)
    [
      for (final issue in pull.closes)
        '${issue.repository ?? ''}#${issue.number}',
    ].join(' '),
];

/// [pulls]' rows, each its number, tag and lane.
List<(int, String, PullRequestLane)> tagsOf(PullRequests pulls) => [
  for (final pull in pulls.rows) (pull.number, pull.move, pull.lane),
];

void main() {
  group("Given the server watching harbor's open PRs,", () {
    late FakeApi api;
    late Heard<PullRequests> pulls;

    setUp(() async {
      api = FakeApi();
      pulls = Heard(
        backendOver(api).watchPullRequests(const ProjectId(harbor)),
      );
      await pumpEventQueue();
    });

    test(
      'when its snapshot comes with mira\'s #11, '
      'then the app has it as its row draws it, every field the server\'s.',
      () async {
        api.pullRequestStreams[harbor]!.last.add(
          wire.PullRequestEvent(
            kind: wire.PullRequestEventKind.snapshot,
            rows: [
              wire.PullRequestRow(
                number: 11,
                title: 'Moor the ferries',
                author: 'mira',
                avatarUrl: 'https://avatars.example/mira',
                byYou: false,
                closes: [
                  wire.PullRequestIssue(
                    number: 7,
                    title: 'Moorings drift',
                    open: true,
                    comments: 3,
                    labels: ['bug'],
                    openedAt: DateTime.utc(2026, 12, 1, 12),
                  ),
                ],
                lane: wire.PullRequestLane.collaborators,
                draft: false,
                dependabot: false,
                move: 'Review requested again',
                onYou: true,
                requestedAgain: true,
                lines: 492,
                files: 32,
                generatedLines: 120,
                uncounted: true,
                checks: 481,
                runningChecks: 3,
                failedChecks: 2,
                cancelledChecks: 1,
                failingCheck: 'test',
                openedAt: DateTime.utc(2026, 12, 9, 9),
                pin: 1,
                reviewPending: true,
              ),
            ],
          ),
        );
        final read = await pulls.next;

        expect(
          read,
          PullRequests([
            PullRequest(
              number: 11,
              title: 'Moor the ferries',
              author: 'mira',
              avatarUrl: 'https://avatars.example/mira',
              closes: [
                PullRequestIssue(
                  number: 7,
                  title: 'Moorings drift',
                  comments: 3,
                  labels: ['bug'],
                  openedAt: DateTime.utc(2026, 12, 1, 12),
                ),
              ],
              lane: PullRequestLane.collaborators,
              move: 'Review requested again',
              onYou: true,
              requestedAgain: true,
              lines: 492,
              files: 32,
              generatedLines: 120,
              uncounted: true,
              checks: 481,
              runningChecks: 3,
              failedChecks: 2,
              cancelledChecks: 1,
              failingCheck: 'test',
              openedAt: DateTime.utc(2026, 12, 9, 9),
              pin: 1,
              reviewPending: true,
            ),
          ], read: false),
        );
      },
    );

    test(
      "when its snapshot comes with #11, closing harbor's #7 and, elsewhere, tide-dev/tide's #7, "
      "then the app has both, tide's with its repository (A807).",
      () async {
        api.pullRequestStreams[harbor]!.last.add(
          wire.PullRequestEvent(
            kind: wire.PullRequestEventKind.snapshot,
            rows: [
              pullRow(
                11,
                title: 'Moor the ferries',
                author: 'mira',
                lane: wire.PullRequestLane.collaborators,
                move: 'Review requested',
                closes: [issueSeven()],
                elsewhere: [issueSeven(repository: 'tide-dev/tide')],
              ),
            ],
          ),
        );
        final read = await pulls.next;

        expect(closesOf(read), ['#7 tide-dev/tide#7']);
      },
    );

    test(
      "when its snapshot comes with #11, closing harbor's #7, not saying which of others, "
      "and #11 is told again with tide-dev/tide's #7, "
      "then the app has harbor's alone, then both (A807).",
      () async {
        api.pullRequestStreams[harbor]!.last
          ..add(
            wire.PullRequestEvent(
              kind: wire.PullRequestEventKind.snapshot,
              rows: [
                pullRow(
                  11,
                  title: 'Moor the ferries',
                  author: 'mira',
                  lane: wire.PullRequestLane.collaborators,
                  move: 'Review requested',
                  closes: [issueSeven()],
                  elsewhere: null,
                ),
              ],
            ),
          )
          ..add(
            wire.PullRequestEvent(
              kind: wire.PullRequestEventKind.changed,
              row: pullRow(
                11,
                title: 'Moor the ferries',
                author: 'mira',
                lane: wire.PullRequestLane.collaborators,
                move: 'Review requested',
                closes: [issueSeven()],
                elsewhere: [issueSeven(repository: 'tide-dev/tide')],
              ),
            ),
          );
        final told = [await pulls.next, await pulls.next];

        expect(
          [for (final each in told) closesOf(each).single],
          ['#7', '#7 tide-dev/tide#7'],
        );
      },
    );

    test(
      'when its snapshot of #11 and #12 comes, '
      'and #12 changes after it, '
      'and #11 goes and its reading ends, '
      'then the app has #12 alone, with its new tag and lane, read.',
      () async {
        api.pullRequestStreams[harbor]!.last
          ..add(
            wire.PullRequestEvent(
              kind: wire.PullRequestEventKind.snapshot,
              rows: [
                pullRow(
                  11,
                  title: 'Moor the ferries',
                  author: 'mira',
                  lane: wire.PullRequestLane.collaborators,
                  move: 'Waiting on mira',
                ),
                pullRow(
                  12,
                  title: 'Light the pier',
                  author: 'tove',
                  lane: wire.PullRequestLane.community,
                  move: 'No reviewer',
                ),
              ],
            ),
          )
          ..add(
            wire.PullRequestEvent(
              kind: wire.PullRequestEventKind.changed,
              row: pullRow(
                12,
                title: 'Light the pier',
                author: 'tove',
                lane: wire.PullRequestLane.collaborators,
                move: 'Review requested',
              ),
            ),
          )
          ..add(
            wire.PullRequestEvent(
              kind: wire.PullRequestEventKind.removed,
              number: 11,
            ),
          )
          ..add(wire.PullRequestEvent(kind: wire.PullRequestEventKind.read));
        await pumpEventQueue();

        final last = pulls.said.last;
        expect(tagsOf(last), [
          (12, 'Review requested', PullRequestLane.collaborators),
        ]);
        expect(last.read, isTrue);
      },
    );

    test(
      'when the snapshot of harbor-dev/harbor comes with #11, its reading ends, '
      'and then harbor-owner/harbor\'s comes with none, '
      'then the app has each telling\'s repository, the last not read yet (S673).',
      () async {
        final stream = api.pullRequestStreams[harbor]!.last;
        stream
          ..add(
            wire.PullRequestEvent(
              kind: wire.PullRequestEventKind.snapshot,
              repository: 'harbor-dev/harbor',
              rows: [
                pullRow(
                  11,
                  title: 'Moor the ferries',
                  author: 'mira',
                  lane: wire.PullRequestLane.collaborators,
                  move: 'Review requested',
                ),
              ],
            ),
          )
          ..add(wire.PullRequestEvent(kind: wire.PullRequestEventKind.read))
          ..add(
            wire.PullRequestEvent(
              kind: wire.PullRequestEventKind.snapshot,
              repository: 'harbor-owner/harbor',
              rows: const [],
            ),
          );
        final told = [await pulls.next, await pulls.next, await pulls.next];

        expect(
          [
            for (final each in told)
              (each.repository, each.rows.length, each.read),
          ],
          [
            ('harbor-dev/harbor', 1, false),
            ('harbor-dev/harbor', 1, true),
            ('harbor-owner/harbor', 0, false),
          ],
        );
      },
    );

    test(
      'when the snapshot of a copy read on December 3, with no row, says GitHub is out of reach, '
      'then the app has it read, out of reach since then.',
      () async {
        api.pullRequestStreams[harbor]!.last.add(
          wire.PullRequestEvent(
            kind: wire.PullRequestEventKind.snapshot,
            rows: [],
            readAt: DateTime.utc(2026, 12, 3, 7),
            reached: false,
          ),
        );
        final told = await pulls.next;

        expect(
          (read: told.read, since: told.outOfReachSince),
          (read: true, since: DateTime.utc(2026, 12, 3, 7)),
        );
      },
    );

    test(
      'when its snapshot of #11 comes, a read of GitHub ends out of its reach, and the next one reaches it on December 4, '
      'then the app has #11 out of reach since December 3, then reached.',
      () async {
        api.pullRequestStreams[harbor]!.last
          ..add(
            wire.PullRequestEvent(
              kind: wire.PullRequestEventKind.snapshot,
              rows: [
                pullRow(
                  11,
                  title: 'Moor the ferries',
                  author: 'mira',
                  lane: wire.PullRequestLane.collaborators,
                  move: 'Review requested',
                ),
              ],
              readAt: DateTime.utc(2026, 12, 3, 7),
              reached: true,
            ),
          )
          ..add(
            wire.PullRequestEvent(
              kind: wire.PullRequestEventKind.reach,
              readAt: DateTime.utc(2026, 12, 3, 7),
              reached: false,
            ),
          )
          ..add(
            wire.PullRequestEvent(
              kind: wire.PullRequestEventKind.reach,
              readAt: DateTime.utc(2026, 12, 4, 7),
              reached: true,
            ),
          );
        await pumpEventQueue();

        expect(
          [
            for (final each in pulls.said)
              (each.rows.length, each.outOfReachSince, each.readAt),
          ],
          [
            (1, null, DateTime.utc(2026, 12, 3, 7)),
            (1, DateTime.utc(2026, 12, 3, 7), DateTime.utc(2026, 12, 3, 7)),
            (1, null, DateTime.utc(2026, 12, 4, 7)),
          ],
        );
      },
    );

    test(
      'when the snapshot of a copy never read comes with no row, and its first read of GitHub ends out of its reach, '
      'then the app has it as never read, with no time it stands since.',
      () async {
        api.pullRequestStreams[harbor]!.last
          ..add(
            wire.PullRequestEvent(
              kind: wire.PullRequestEventKind.snapshot,
              rows: [],
            ),
          )
          ..add(
            wire.PullRequestEvent(
              kind: wire.PullRequestEventKind.reach,
              reached: false,
            ),
          );
        await pumpEventQueue();

        expect(
          [
            for (final each in pulls.said)
              (neverRead: each.neverRead, since: each.outOfReachSince),
          ],
          [(neverRead: false, since: null), (neverRead: true, since: null)],
        );
      },
    );

    test(
      'when a server from before S672 sends its snapshot and that its reading ended, neither with a reach, '
      'then the app has them reached, read once the reading ended.',
      () async {
        api.pullRequestStreams[harbor]!.last
          ..add(
            wire.PullRequestEvent(
              kind: wire.PullRequestEventKind.snapshot,
              rows: [],
            ),
          )
          ..add(wire.PullRequestEvent(kind: wire.PullRequestEventKind.read));
        await pumpEventQueue();

        expect(
          [
            for (final each in pulls.said)
              (read: each.read, reached: each.reached),
          ],
          [(read: false, reached: true), (read: true, reached: true)],
        );
      },
    );

    test('when a row of a lane the app doesn\'t know comes, '
        'then the app passes it by.', () async {
      api.pullRequestStreams[harbor]!.last
        ..add(
          wire.PullRequestEvent(
            kind: wire.PullRequestEventKind.snapshot,
            rows: [
              pullRow(
                12,
                title: 'Light the pier',
                author: 'tove',
                lane: wire.PullRequestLane.unknown,
                move: 'No reviewer',
              ),
            ],
          ),
        )
        ..add(wire.PullRequestEvent(kind: wire.PullRequestEventKind.read));
      await pumpEventQueue();

      expect(pulls.said.map(tagsOf), [<(int, String, PullRequestLane)>[], []]);
    });

    test(
      'when its snapshot comes with #11 that you ignored, #12 that you did not, and #13 from a server before Ignore, '
      'then the app has each as the server tells it, #13 with no word of it (S876).',
      () async {
        api.pullRequestStreams[harbor]!.last.add(
          wire.PullRequestEvent(
            kind: wire.PullRequestEventKind.snapshot,
            rows: [
              pullRow(
                11,
                title: 'Moor the ferries',
                author: 'mira',
                lane: wire.PullRequestLane.collaborators,
                move: 'Waiting on mira',
                ignored: true,
              ),
              pullRow(
                12,
                title: 'Light the pier',
                author: 'tove',
                lane: wire.PullRequestLane.community,
                move: 'No reviewer',
                ignored: false,
              ),
              pullRow(
                13,
                title: 'Dredge the channel',
                author: 'tove',
                lane: wire.PullRequestLane.community,
                move: 'No reviewer',
              ),
            ],
          ),
        );
        final read = await pulls.next;

        expect(
          [for (final pull in read.rows) (pull.number, pull.ignored)],
          [(11, true), (12, false), (13, null)],
        );
      },
    );

    test(
      'when its snapshot comes with #11, #11 changes, and the snapshot comes again, as after a drop, '
      'then the app has the two snapshots, and not the change, as all of them listed again.',
      () async {
        wire.PullRequestRow ferries(String move) => pullRow(
          11,
          title: 'Moor the ferries',
          author: 'mira',
          lane: wire.PullRequestLane.collaborators,
          move: move,
        );
        api.pullRequestStreams[harbor]!.last
          ..add(
            wire.PullRequestEvent(
              kind: wire.PullRequestEventKind.snapshot,
              rows: [ferries('Waiting on mira')],
            ),
          )
          ..add(
            wire.PullRequestEvent(
              kind: wire.PullRequestEventKind.changed,
              row: ferries('Approved'),
            ),
          )
          ..add(
            wire.PullRequestEvent(
              kind: wire.PullRequestEventKind.snapshot,
              rows: [ferries('Approved')],
            ),
          );
        await pumpEventQueue();

        expect(
          [for (final told in pulls.said) told.relisted],
          [true, false, true],
        );
      },
    );

    test('when you ignore #12, '
        'then the server is asked to put it aside in harbor (S876).', () async {
      await backendOver(
        api,
      ).ignorePullRequest(const ProjectId(harbor), 12, ignored: true);

      expect(api.calls.last, ['ignorePullRequest', harbor, 12, true]);
    });

    test('when you pin #12, '
        'then the server is asked to pin it in harbor.', () async {
      await backendOver(
        api,
      ).pinPullRequest(const ProjectId(harbor), 12, pinned: true);

      expect(api.calls.last, ['pinPullRequest', harbor, 12, true]);
    });
  });

  test("Given the server watching harbor's open PRs, "
      'when it refuses the watch, as with no gh login, '
      'then the watch fails with its words.', () async {
    final api = FakeApi();
    final failed = backendOver(api)
        .watchPullRequests(const ProjectId(harbor))
        .first
        .then<Object?>((_) => null, onError: (Object error) => error);
    await pumpEventQueue();

    api.pullRequestStreams[harbor]!.last.addError(
      wire.AgentException(
        kind: wire.AgentErrorKind.invalid,
        message: 'the server reads no GitHub: a project\'s PRs need gh',
      ),
    );
    final error = await failed.timeout(const Duration(seconds: 5));

    expect(switch (error) {
      Refused(:final reason) => reason,
      _ => error,
    }, "The server reads no GitHub: a project's PRs need gh.");
  });

  group("Given the server watching harbor's Collaborators list,", () {
    late FakeApi api;
    late Heard<List<Collaborator>> list;

    setUp(() async {
      api = FakeApi();
      list = Heard(
        backendOver(api).watchCollaborators(const ProjectId(harbor)),
      );
      await pumpEventQueue();
    });

    test(
      'when the list comes with mira from GitHub, marked as you, '
      'and dependabot added, '
      'and tove of a place the app doesn\'t know, '
      'then the app has mira and dependabot, in its order, tove passed by.',
      () async {
        api.collaboratorStreams[harbor]!.last.add(
          wire.CollaboratorsEvent(
            kind: wire.CollaboratorsEventKind.list,
            collaborators: [
              wire.Collaborator(
                login: 'mira',
                avatarUrl: 'https://avatars.example/mira',
                you: true,
                place: wire.CollaboratorPlace.fromGitHub,
              ),
              wire.Collaborator(
                login: 'dependabot[bot]',
                avatarUrl: 'https://github.com/dependabot.png',
                you: false,
                place: wire.CollaboratorPlace.added,
              ),
              wire.Collaborator(
                login: 'tove',
                avatarUrl: 'https://avatars.example/tove',
                you: false,
                place: wire.CollaboratorPlace.unknown,
              ),
            ],
          ),
        );
        final read = await list.next;

        expect(read, [
          const Collaborator(
            login: 'mira',
            avatarUrl: 'https://avatars.example/mira',
            you: true,
            place: CollaboratorPlace.fromGitHub,
          ),
          const Collaborator(
            login: 'dependabot[bot]',
            avatarUrl: 'https://github.com/dependabot.png',
            place: CollaboratorPlace.added,
          ),
        ]);
      },
    );

    test('when you add tove, '
        'then the server is asked to add tove to harbor\'s list.', () async {
      await backendOver(api).addCollaborator(const ProjectId(harbor), 'tove');

      expect(api.calls.last, ['addCollaborator', harbor, 'tove']);
    });

    test('when you take mira off, '
        'then the server is asked to take mira off harbor\'s list.', () async {
      await backendOver(
        api,
      ).removeCollaborator(const ProjectId(harbor), 'mira');

      expect(api.calls.last, ['removeCollaborator', harbor, 'mira']);
    });
  });
}
