import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/issues.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'server_backend_test.dart'
    show backendOver, heard, searchRow, snapshotOf;

// A project's open issues on the wire (S579; A400's Issues view over the
// server's `issues.watchOpen`, `lookedAt`, `find`, `giveTo`,
// `startCoordinator` and `takeBack`): its snapshot's rows, each as its row
// draws it, with each tab's look; then a row that changes, one that goes,
// one of a group the app doesn't know, a look another device moves, and
// each reach of GitHub; Find's answer; Start and its Undo, taken or refused
// in the server's words; and a chat's head naming the issues Start gave it.

/// harbor's id on the server.
const harbor = 3;

/// Search's id on the server, as `searchRow` lists it.
const search = 2;

/// Another chat of harbor's.
const retryFix = 9;

/// Open issue [number], [title], in [group], as the server sends it, by
/// mira on 1 December, with no word since: the rest a row's that none of
/// these cases reads.
wire.IssueRow issueRow(
  int number, {
  required String title,
  required wire.IssueGroup group,
}) => wire.IssueRow(
  number: number,
  title: title,
  author: 'mira',
  avatarUrl: 'https://avatars.example/mira',
  byYou: false,
  yours: false,
  group: group,
  labels: [],
  openedAt: DateTime.utc(2026, 12, 1, 12),
  at: DateTime.utc(2026, 12, 1, 12),
  othersAt: DateTime.utc(2026, 12, 1, 12),
  pulls: [],
);

/// [issues]' rows, each its number and title.
List<(int, String)> titlesOf(ProjectIssues issues) => [
  for (final issue in issues.rows) (issue.number, issue.title),
];

void main() {
  group("Given the server watching harbor's open issues,", () {
    late FakeApi api;
    late Heard<ProjectIssues> issues;

    setUp(() async {
      api = FakeApi();
      issues = Heard(backendOver(api).watchIssues(const ProjectId(harbor)));
      await pumpEventQueue();
    });

    test(
      'when its snapshot comes with no row, of sam/harbor, '
      'then the app has them as those of sam/harbor, which the project may not read yet (A493).',
      () async {
        api.openIssuesStreams[harbor]!.last.add(
          wire.IssuesEvent(
            kind: wire.IssuesEventKind.snapshot,
            repository: 'sam/harbor',
            rows: [],
            looks: wire.IssueLooks(),
          ),
        );
        final read = await issues.next;

        expect(read.repository, 'sam/harbor');
      },
    );

    test(
      "when its snapshot comes with mira's #6021, tove's word last on it, "
      'and your look at Yours and at Community, '
      "then the app has it as its row draws it, with those looks, every field the server's, not read yet.",
      () async {
        api.openIssuesStreams[harbor]!.last.add(
          wire.IssuesEvent(
            kind: wire.IssuesEventKind.snapshot,
            rows: [
              wire.IssueRow(
                number: 6021,
                title: 'Ferries drift at low tide',
                author: 'mira',
                avatarUrl: 'https://avatars.example/mira',
                byYou: false,
                yours: true,
                group: wire.IssueGroup.community,
                labels: ['bug', 'pier'],
                openedAt: DateTime.utc(2026, 12, 1, 12),
                lastWord: wire.IssueWord(
                  login: 'tove',
                  avatarUrl: 'https://avatars.example/tove',
                  at: DateTime.utc(2026, 12, 2, 8),
                  byYou: false,
                ),
                at: DateTime.utc(2026, 12, 2, 8),
                othersAt: DateTime.utc(2026, 12, 2, 8),
                chatId: search,
                pulls: [11, 14],
              ),
            ],
            looks: wire.IssueLooks(
              yours: DateTime.utc(2026, 12, 2, 9),
              community: DateTime.utc(2026, 12, 1, 9),
            ),
            readAt: DateTime.utc(2026, 12, 3, 7),
          ),
        );
        final read = await issues.next;

        expect(
          read,
          ProjectIssues(
            [
              ProjectIssue(
                number: 6021,
                title: 'Ferries drift at low tide',
                author: 'mira',
                avatarUrl: 'https://avatars.example/mira',
                yours: true,
                group: PullRequestLane.community,
                labels: const ['bug', 'pier'],
                openedAt: DateTime.utc(2026, 12, 1, 12),
                lastWord: IssueWord(
                  login: 'tove',
                  avatarUrl: 'https://avatars.example/tove',
                  at: DateTime.utc(2026, 12, 2, 8),
                ),
                othersAt: DateTime.utc(2026, 12, 2, 8),
                chat: const ChatId(search),
                pulls: const [11, 14],
              ),
            ],
            looks: IssueLooks(
              yours: DateTime.utc(2026, 12, 2, 9),
              community: DateTime.utc(2026, 12, 1, 9),
            ),
            read: false,
            readAt: DateTime.utc(2026, 12, 3, 7),
          ),
        );
      },
    );

    test(
      'when its snapshot comes with #6021 started in Search, which you archived, and Retry fix on it by its pull request, '
      'then the app has Retry fix alone on it, and no chat it was started in (S1020).',
      () async {
        api.openIssuesStreams[harbor]!.last.add(
          wire.IssuesEvent(
            kind: wire.IssuesEventKind.snapshot,
            rows: [
              issueRow(
                6021,
                title: 'Ferries drift at low tide',
                group: wire.IssueGroup.community,
              ).copyWith(
                chatId: search,
                pulls: [14],
                agents: [
                  wire.IssueAgent(
                    chatId: retryFix,
                    how: wire.IssueAgentHow.wrote,
                    pull: 14,
                  ),
                ],
              ),
            ],
          ),
        );

        final row = (await issues.next).rows.single;

        expect(row.agents, const [ChatId(retryFix)]);
        expect(row.chat, null);
      },
    );

    test(
      'when its snapshot comes with #6021 started in Search, Retry fix on it too, '
      'then the app has both on it, the newest first, and Search as the one it was started in (S1020).',
      () async {
        api.openIssuesStreams[harbor]!.last.add(
          wire.IssuesEvent(
            kind: wire.IssuesEventKind.snapshot,
            rows: [
              issueRow(
                6021,
                title: 'Ferries drift at low tide',
                group: wire.IssueGroup.community,
              ).copyWith(
                chatId: search,
                agents: [
                  wire.IssueAgent(
                    chatId: retryFix,
                    how: wire.IssueAgentHow.reviews,
                    pull: 14,
                  ),
                  wire.IssueAgent(
                    chatId: search,
                    how: wire.IssueAgentHow.started,
                  ),
                ],
              ),
            ],
          ),
        );

        final row = (await issues.next).rows.single;

        expect(row.agents, const [ChatId(retryFix), ChatId(search)]);
        expect(row.chat, const ChatId(search));
      },
    );

    test('when its snapshot of #6021 and #6044 comes, '
        'and #6044 changes after it, '
        'and #6021 goes and a read of GitHub ends, '
        'then the app has #6044 alone, with its new title, read.', () async {
      api.openIssuesStreams[harbor]!.last
        ..add(
          wire.IssuesEvent(
            kind: wire.IssuesEventKind.snapshot,
            rows: [
              issueRow(
                6021,
                title: 'Ferries drift at low tide',
                group: wire.IssueGroup.community,
              ),
              issueRow(
                6044,
                title: 'Pier lights flicker',
                group: wire.IssueGroup.collaborators,
              ),
            ],
          ),
        )
        ..add(
          wire.IssuesEvent(
            kind: wire.IssuesEventKind.changed,
            row: issueRow(
              6044,
              title: 'Pier lights flicker after dusk',
              group: wire.IssueGroup.collaborators,
            ),
          ),
        )
        ..add(
          wire.IssuesEvent(kind: wire.IssuesEventKind.removed, number: 6021),
        )
        ..add(
          wire.IssuesEvent(
            kind: wire.IssuesEventKind.reach,
            readAt: DateTime.utc(2026, 12, 3, 7),
            reached: true,
          ),
        );
      await pumpEventQueue();

      final last = issues.said.last;
      expect(titlesOf(last), [(6044, 'Pier lights flicker after dusk')]);
      expect(last.read, isTrue);
    });

    test("when a row of a group the app doesn't know comes, "
        'then the app passes it by.', () async {
      api.openIssuesStreams[harbor]!.last
        ..add(
          wire.IssuesEvent(
            kind: wire.IssuesEventKind.snapshot,
            rows: [
              issueRow(
                6044,
                title: 'Pier lights flicker',
                group: wire.IssueGroup.unknown,
              ),
            ],
          ),
        )
        ..add(
          wire.IssuesEvent(
            kind: wire.IssuesEventKind.reach,
            readAt: DateTime.utc(2026, 12, 3, 7),
            reached: true,
          ),
        );
      await pumpEventQueue();

      expect(issues.said.map(titlesOf), [<(int, String)>[], []]);
    });

    test("when another device moves Community's look after its snapshot, "
        'then the app has the look moved, and #6021 as it stood.', () async {
      api.openIssuesStreams[harbor]!.last
        ..add(
          wire.IssuesEvent(
            kind: wire.IssuesEventKind.snapshot,
            rows: [
              issueRow(
                6021,
                title: 'Ferries drift at low tide',
                group: wire.IssueGroup.community,
              ),
            ],
            looks: wire.IssueLooks(community: DateTime.utc(2026, 12, 1, 9)),
          ),
        )
        ..add(
          wire.IssuesEvent(
            kind: wire.IssuesEventKind.looked,
            looks: wire.IssueLooks(community: DateTime.utc(2026, 12, 3, 9)),
          ),
        );
      await pumpEventQueue();

      final last = issues.said.last;
      expect(last.looks, IssueLooks(community: DateTime.utc(2026, 12, 3, 9)));
      expect(titlesOf(last), [(6021, 'Ferries drift at low tide')]);
    });

    test(
      'when the snapshot of a copy read on December 3, with no row, says GitHub is out of reach, '
      'then the app has it read, out of reach since then.',
      () async {
        api.openIssuesStreams[harbor]!.last.add(
          wire.IssuesEvent(
            kind: wire.IssuesEventKind.snapshot,
            rows: [],
            readAt: DateTime.utc(2026, 12, 3, 7),
            reached: false,
          ),
        );
        final told = await issues.next;

        expect(
          (read: told.read, since: told.outOfReachSince),
          (read: true, since: DateTime.utc(2026, 12, 3, 7)),
        );
      },
    );

    test(
      'when a read of GitHub ends reached after its snapshot, '
      "and a later one ends out of GitHub's reach, "
      'then the app has it read, out of reach, its copy as the first read left it.',
      () async {
        api.openIssuesStreams[harbor]!.last
          ..add(
            wire.IssuesEvent(
              kind: wire.IssuesEventKind.snapshot,
              rows: [],
              readAt: DateTime.utc(2026, 12, 2, 7),
            ),
          )
          ..add(
            wire.IssuesEvent(
              kind: wire.IssuesEventKind.reach,
              readAt: DateTime.utc(2026, 12, 3, 7),
              reached: true,
            ),
          )
          ..add(
            wire.IssuesEvent(
              kind: wire.IssuesEventKind.reach,
              readAt: DateTime.utc(2026, 12, 3, 7),
              reached: false,
            ),
          );
        await pumpEventQueue();

        final last = issues.said.last;
        expect(
          (read: last.read, reached: last.reached, readAt: last.readAt),
          (read: true, reached: false, readAt: DateTime.utc(2026, 12, 3, 7)),
        );
      },
    );
  });

  test("Given the server watching harbor's open issues, "
      'when it refuses the watch, as for a project with no repository on GitHub, '
      'then the watch fails with its words.', () async {
    final api = FakeApi();
    final failed = backendOver(api)
        .watchIssues(const ProjectId(harbor))
        .first
        .then<Object?>((_) => null, onError: (Object error) => error);
    await pumpEventQueue();

    api.openIssuesStreams[harbor]!.last.addError(
      wire.AgentException(
        kind: wire.AgentErrorKind.invalid,
        message: 'harbor has no repository on GitHub',
      ),
    );
    final error = await failed.timeout(const Duration(seconds: 5));

    expect(switch (error) {
      Refused(:final reason) => reason,
      _ => error,
    }, 'Harbor has no repository on GitHub.');
  });

  group('Given harbor on the server,', () {
    late FakeApi api;
    late ServerBackend backend;

    setUp(() {
      api = FakeApi();
      backend = backendOver(api);
    });

    test(
      'when you leave Community, shown up to 09:00 on 3 December, '
      "then the server is asked to move harbor's Community look to then.",
      () async {
        await backend.lookedAtIssues(
          const ProjectId(harbor),
          IssueTab.community,
          DateTime.utc(2026, 12, 3, 9),
        );

        expect(api.calls.last, [
          'lookedAtIssues',
          harbor,
          wire.IssueTab.community,
          DateTime.utc(2026, 12, 3, 9),
        ]);
      },
    );

    test(
      "when you Start #6021 in Search with Work on #6021's ask, "
      'then the server is asked to give #6021 in harbor to Search with those words.',
      () async {
        await backend.giveIssue(
          const ProjectId(harbor),
          6021,
          const ChatId(search),
          'Work on #6021: read it and its comments first.',
        );

        expect(api.calls.last, [
          'giveIssue',
          harbor,
          6021,
          search,
          'Work on #6021: read it and its comments first.',
        ]);
      },
    );

    test(
      'when you Start #6021 on New coordinator, Claude in coordinator on opus at high, '
      "then the server is asked to launch it for #6021 in harbor, your ask its task, with no folder of the app's.",
      () async {
        await backend.startIssueCoordinator(
          const ProjectId(harbor),
          6021,
          kind: AgentKind.claude,
          ask: 'Work on #6021: read it and its comments first.',
          seed: 'aa61',
          role: 'coordinator',
          model: 'opus',
          effort: 'high',
        );

        expect(api.calls.last, [
          'startIssueCoordinator',
          harbor,
          6021,
          wire.AgentKind.claude,
          '',
          'Work on #6021: read it and its comments first.',
          'aa61',
          'coordinator',
          'opus',
          'high',
        ]);
      },
    );

    test('when you Undo the Start of #6021, '
        'then the server is asked to take #6021 back in harbor.', () async {
      await backend.takeIssueBack(const ProjectId(harbor), 6021);

      expect(api.calls.last, ['takeIssueBack', harbor, 6021]);
    });
  });

  test("Given the server refusing #6021's Start, as Retry fix holds it, "
      'when you Start #6021 in Search, '
      "then the Start fails in the server's words.", () async {
    final api = FakeApi()
      ..issueRefusal = wire.AgentException(
        kind: wire.AgentErrorKind.invalid,
        message: '#6021 is with Retry fix',
      );

    await expectLater(
      backendOver(api).giveIssue(
        const ProjectId(harbor),
        6021,
        const ChatId(search),
        'Work on #6021.',
      ),
      throwsA(
        isA<Refused>().having(
          (refused) => refused.reason,
          'reason',
          '#6021 is with Retry fix.',
        ),
      ),
    );
  });

  group(
    "Given Find's answer in harbor's Yours: #6021 by what its row shows, Retry fix's name in it, #6044 by nielsen-k, who answered it, #6047 by PR #14, #6048 by Search, which works on it, and #6050 by a place the app doesn't know, "
    'and #5516 in another tab,',
    () {
      late FakeApi api;

      setUp(() {
        api = FakeApi()
          ..issuesFoundAll[(harbor, wire.IssueTab.yours)] = wire.IssuesFound(
            found: [
              wire.IssueFound(
                number: 6021,
                where: wire.IssueFoundIn.shown,
                chatId: retryFix,
              ),
              wire.IssueFound(
                number: 6044,
                where: wire.IssueFoundIn.answered,
                comment: 7002,
                login: 'nielsen-k',
              ),
              wire.IssueFound(
                number: 6047,
                where: wire.IssueFoundIn.pull,
                pull: 14,
              ),
              wire.IssueFound(
                number: 6048,
                where: wire.IssueFoundIn.chat,
                chatId: search,
              ),
              wire.IssueFound(number: 6050, where: wire.IssueFoundIn.unknown),
            ],
            elsewhere: [5516],
          );
      });

      test(
        'when you Find ferries in Yours, '
        'then the app has each where the server told, #6050 passed by, and #5516 elsewhere (S1020).',
        () async {
          final found = await backendOver(
            api,
          ).findIssues(const ProjectId(harbor), IssueTab.yours, 'ferries');

          expect(
            found,
            const IssuesFound(
              [
                IssueFound(6021, IssueFoundIn.shown, chat: ChatId(retryFix)),
                IssueFound(
                  6044,
                  IssueFoundIn.answered,
                  comment: 7002,
                  login: 'nielsen-k',
                ),
                IssueFound(6047, IssueFoundIn.pull, pull: 14),
                IssueFound(6048, IssueFoundIn.chat, chat: ChatId(search)),
              ],
              elsewhere: {5516},
            ),
          );
        },
      );
    },
  );

  group(
    "Given a server from before S1020, and its Find's answer in harbor's Yours: #6021 by its title, #6044 by its comment 7002, "
    "and #6050 by a place the app doesn't know,",
    () {
      late FakeApi api;

      setUp(() {
        api = FakeApi()
          ..lacks.add('issues.findAll')
          ..issuesFound[(harbor, wire.IssueTab.yours)] = [
            wire.IssueFound(number: 6021, where: wire.IssueFoundIn.title),
            wire.IssueFound(
              number: 6044,
              where: wire.IssueFoundIn.comment,
              comment: 7002,
            ),
            wire.IssueFound(number: 6050, where: wire.IssueFoundIn.unknown),
          ];
      });

      group('when you Find ferries in Yours,', () {
        late IssuesFound found;

        setUp(() async {
          found = await backendOver(
            api,
          ).findIssues(const ProjectId(harbor), IssueTab.yours, 'ferries');
        });

        test('then the server is asked for ferries in Yours.', () {
          expect(api.calls.last, [
            'findIssues',
            harbor,
            wire.IssueTab.yours,
            'ferries',
          ]);
        });

        test('then the app has #6021 by its title and #6044 by its comment, '
            'and passes #6050 by.', () {
          expect(
            found,
            const IssuesFound([
              IssueFound(6021, IssueFoundIn.title),
              IssueFound(6044, IssueFoundIn.comment, comment: 7002),
            ]),
          );
        });
      });
    },
  );

  test(
    "Given the server listing Search, which Start gave harbor's #6021 and later #6044, "
    'when its snapshot comes, '
    'then Search names #6021 and #6044, the oldest first.',
    () async {
      final api = FakeApi();
      final lists = heard(backendOver(api).watchChats());
      await pumpEventQueue();

      await api.list(
        snapshotOf([
          searchRow().copyWith(issues: [6021, 6044]),
        ]),
      );

      expect(lists.last.single.issues, [6021, 6044]);
    },
  );
}
