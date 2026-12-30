import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/model/page.dart' show PageId;
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/unposted.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'server_backend_test.dart' show backendOver;

// What you haven't posted on GitHub, on the wire (A398 over S709's
// `unposted` endpoint): a project's rows as the server tells them, then one
// that changes, comes or goes, and a kind the app doesn't know yet; Delete
// and its Undo; and an issue's box kept as your reply.

/// harbor's id on the server.
const harbor = 3;

/// Your reply to harbor's issue #[number], [words] written at nine.
wire.UnpostedRow replyRow(int number, String words) => wire.UnpostedRow(
  key: 'reply/3/$number',
  kind: wire.UnpostedKind.reply,
  projectId: harbor,
  repository: 'harbor-dev/harbor',
  number: number,
  title: 'Moorings drift',
  author: 'mira',
  avatarUrl: '',
  byYou: false,
  state: wire.UnpostedState.open,
  posts: true,
  comments: 0,
  replies: 0,
  summary: false,
  begun: false,
  words: words,
  writtenAt: DateTime.utc(2026, 12, 3, 9),
  inBox: false,
);

/// Each row's number and its words.
List<(int, String)> saidBy(List<Unposted> rows) => [
  for (final row in rows) (row.number, row.words),
];

void main() {
  group("Given the server watching what you haven't posted in harbor,", () {
    late FakeApi api;
    late Heard<List<Unposted>> told;

    setUp(() async {
      api = FakeApi();
      told = Heard(backendOver(api).watchUnposted(const ProjectId(harbor)));
      await pumpEventQueue();
    });

    test(
      "when its snapshot comes with your review of #11, which merged, all of it drafted by chat 4's agent, "
      "then the app has the row with every field the server's.",
      () async {
        api.unpostedStreams[harbor]!.last.add(
          wire.UnpostedEvent(
            kind: wire.UnpostedEventKind.snapshot,
            rows: [
              wire.UnpostedRow(
                key: 'review/3/11',
                kind: wire.UnpostedKind.review,
                projectId: harbor,
                repository: 'harbor-dev/harbor',
                number: 11,
                title: 'Moor the ferry',
                author: 'mira',
                avatarUrl: 'https://avatars.example/mira',
                byYou: false,
                state: wire.UnpostedState.merged,
                posts: false,
                pageId: 41,
                comments: 2,
                replies: 1,
                summary: true,
                begun: true,
                begunComments: 3,
                words: 'Moor it at the pier.',
                writtenAt: DateTime.utc(2026, 12, 3, 9),
                byChatId: 4,
                by: 'Docs pass',
                inBox: false,
                comment: true,
              ),
            ],
          ),
        );
        final rows = await told.next;

        expect(rows, [
          Unposted(
            key: 'review/3/11',
            kind: UnpostedKind.review,
            repository: 'harbor-dev/harbor',
            number: 11,
            title: 'Moor the ferry',
            author: 'mira',
            avatarUrl: 'https://avatars.example/mira',
            state: UnpostedState.merged,
            posts: false,
            page: const PageId(41),
            comments: 2,
            replies: 1,
            summary: true,
            begun: true,
            begunComments: 3,
            words: 'Moor it at the pier.',
            writtenAt: DateTime.utc(2026, 12, 3, 9),
            byChat: const ChatId(4),
            by: 'Docs pass',
            comment: true,
          ),
        ]);
      },
    );

    test(
      "when its snapshot comes with your reply to an issue of yours, still in its box, whose state nothing has read, "
      "then the app has the row as an open issue's, in its box.",
      () async {
        api.unpostedStreams[harbor]!.last.add(
          wire.UnpostedEvent(
            kind: wire.UnpostedEventKind.snapshot,
            rows: [
              replyRow(7, 'Fixed by #11.').copyWith(
                byYou: true,
                state: wire.UnpostedState.unknown,
                inBox: true,
              ),
            ],
          ),
        );
        final row = (await told.next).single;

        expect(
          (row.kind, row.state, row.byYou, row.inBox),
          (UnpostedKind.reply, UnpostedState.open, true, true),
        );
      },
    );

    test(
      'when its snapshot comes with your reply to #7 and a row of a kind the app does not know, '
      'then the app has your reply alone.',
      () async {
        api.unpostedStreams[harbor]!.last.add(
          wire.UnpostedEvent(
            kind: wire.UnpostedEventKind.snapshot,
            rows: [
              replyRow(7, 'Fixed by #11.'),
              replyRow(8, 'Later.').copyWith(kind: wire.UnpostedKind.unknown),
            ],
          ),
        );

        expect(saidBy(await told.next), [(7, 'Fixed by #11.')]);
      },
    );
  });

  group(
    "Given the server watching what you haven't posted in harbor, your replies to #7 and #8 told,",
    () {
      late FakeApi api;
      late Heard<List<Unposted>> told;

      setUp(() async {
        api = FakeApi();
        told = Heard(backendOver(api).watchUnposted(const ProjectId(harbor)));
        await pumpEventQueue();
        api.unpostedStreams[harbor]!.last.add(
          wire.UnpostedEvent(
            kind: wire.UnpostedEventKind.snapshot,
            rows: [replyRow(7, 'Fixed by #11.'), replyRow(8, 'Which pier?')],
          ),
        );
        await told.next;
      });

      test('when #7 is written again on another device, '
          'then the app has its new words, and #8 as it was.', () async {
        api.unpostedStreams[harbor]!.last.add(
          wire.UnpostedEvent(
            kind: wire.UnpostedEventKind.changed,
            row: replyRow(7, 'Fixed by #12.'),
          ),
        );

        expect(saidBy(await told.next), [
          (7, 'Fixed by #12.'),
          (8, 'Which pier?'),
        ]);
      });

      test('when you reply to #9 on another device, '
          'then the app has it with the two.', () async {
        api.unpostedStreams[harbor]!.last.add(
          wire.UnpostedEvent(
            kind: wire.UnpostedEventKind.changed,
            row: replyRow(9, 'Thank you.'),
          ),
        );

        expect(saidBy(await told.next), [
          (7, 'Fixed by #11.'),
          (8, 'Which pier?'),
          (9, 'Thank you.'),
        ]);
      });

      test('when #7 is posted, '
          'then the app has #8 alone.', () async {
        api.unpostedStreams[harbor]!.last.add(
          wire.UnpostedEvent(
            kind: wire.UnpostedEventKind.removed,
            key: 'reply/3/7',
          ),
        );

        expect(saidBy(await told.next), [(8, 'Which pier?')]);
      });
    },
  );

  test(
    "Given your reply to #7 waiting in harbor, "
    'when you delete it, then press Undo, '
    'then the server drops its row, and brings back what it dropped.',
    () async {
      final api = FakeApi();
      final backend = backendOver(api);

      final dropped = await backend.dropUnposted('reply/3/7');
      await backend.restoreUnposted(dropped);

      expect(api.calls, [
        ['dropUnposted', 'reply/3/7'],
        ['restoreUnposted', 'dropped reply/3/7'],
      ]);
    },
  );

  test('Given your reply to #7, posted a moment ago on another device, '
      'when you delete it, '
      "then it's refused in the server's words.", () async {
    final api = FakeApi()
      ..unpostedRefusal = wire.AgentException(
        kind: wire.AgentErrorKind.notFound,
        message: 'nothing waits there any more',
      );

    final refused = await backendOver(api)
        .dropUnposted('reply/3/7')
        .then<Object?>((_) => null, onError: (Object e) => e);

    expect(
      refused,
      isA<Refused>().having(
        (refused) => refused.reason,
        'reason',
        'Nothing waits there any more.',
      ),
    );
  });

  test("Given your reply left in #7's box in harbor, "
      'when Post reply… keeps it, '
      "then the server keeps that issue's box.", () async {
    final api = FakeApi();

    await backendOver(api).keepIssueBox(const ProjectId(harbor), 7);

    expect(api.calls, [
      ['replyFromBox', harbor, 7],
    ]);
  });
}
