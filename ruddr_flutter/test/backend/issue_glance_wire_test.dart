import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/server_api.dart' show ClientApi;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart' show DraftPlace;
import 'package:ruddr_flutter/src/model/chat.dart' show ChatDraft, ChatId;
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import '../support/local_servers.dart';
import 'server_backend_test.dart' show backendOver;

// An issue's glance on the wire (S569; A397's glance over the server's
// `issues` endpoint): the glance as the server reads it, every field as
// the glance draws it; your reply kept, deleted and brought back; your
// place in it (S591); Post's sheet, and Post, taken or refused in the
// server's words.

/// harbor's id on the server.
const harbor = 3;

/// #7 as the server tells it, [readAt] and [reached] as it says them.
wire.IssueGlance _moorings({
  required DateTime? readAt,
  required bool? reached,
}) => wire.IssueGlance(
  number: 7,
  title: 'Moorings drift',
  open: true,
  labels: [],
  url: 'https://github.com/harbor-dev/harbor/issues/7',
  post: wire.IssueComment(
    id: 7001,
    login: 'mira',
    avatarUrl: 'https://avatars.example/mira',
    association: 'MEMBER',
    at: DateTime.utc(2026, 12, 1, 12),
    body: 'The ferries drift at low tide.',
  ),
  comments: [],
  login: 'kai',
  readAt: readAt,
  reached: reached,
);

/// What a call that gives nothing is answered with, as the server writes it.
final class _Nothing {
  const _Nothing();

  Object? toJson() => null;
}

/// The app on a server that answers your reply's keep with [kept], over the
/// loopback, and what it's asked for, in order.
Future<({ClientApi api, List<String> asked})> _keepingReplies(
  Object kept,
) async {
  final asked = <String>[];
  final server = await fakeRuddr(
    0,
    calls: {
      for (final (call, answer) in [
        ('reply', kept),
        ('post', const _Nothing()),
      ])
        '/issues/$call': (arguments) {
          asked.add('$call: ${arguments['words']}');
          return answer;
        },
    },
  );
  final api = ClientApi.at(Uri.parse('http://127.0.0.1:${server.port}/'));
  addTearDown(api.close);
  return (api: api, asked: asked);
}

/// [refused]'s reason, when it's the app's [Refused], else [refused].
Object? reasonOf(Object? refused) => switch (refused) {
  Refused(:final reason) => reason,
  _ => refused,
};

void main() {
  group("Given the server watching #7's glance in harbor,", () {
    late FakeApi api;
    late Heard<IssueGlance> glance;

    setUp(() async {
      api = FakeApi();
      glance = Heard(backendOver(api).watchIssue(const ProjectId(harbor), 7));
      await pumpEventQueue();
    });

    test(
      "when it comes with mira's post, tove's comment, the reply chat 4's agent drafted, chat 4 working on it, your place at tove's comment, and Ask for a log left on its box's Note, "
      "then the app has it as the glance draws it, every field the server's.",
      () async {
        api.issueStreams[(harbor, 7)]!.last.add(
          wire.IssueGlance(
            number: 7,
            title: 'Moorings drift',
            open: false,
            labels: ['bug', 'pier'],
            url: 'https://github.com/harbor-dev/harbor/issues/7',
            post: wire.IssueComment(
              id: 7001,
              login: 'mira',
              avatarUrl: 'https://avatars.example/mira',
              association: 'MEMBER',
              at: DateTime.utc(2026, 12, 1, 12),
              body: 'The ferries drift at low tide.',
            ),
            comments: [
              wire.IssueComment(
                id: 7002,
                login: 'tove',
                avatarUrl: 'https://avatars.example/tove',
                association: 'NONE',
                at: DateTime.utc(2026, 12, 2, 8),
                body: 'Seen at pier 3 too.',
              ),
            ],
            reply: wire.IssueReply(
              words: 'Fixed by #11.',
              at: DateTime.utc(2026, 12, 3, 9),
              byChatId: 4,
            ),
            login: 'kai',
            chatId: 4,
            seenUpTo: 7002,
            seenAt: DateTime.utc(2026, 12, 2, 8),
            draft: wire.ChatDraft(
              text: 'Ask for a log',
              at: DateTime.utc(2026, 12, 3, 8),
              version: 4,
            ),
            draftNote: true,
          ),
        );
        final read = await glance.next;

        expect(
          read,
          IssueGlance(
            number: 7,
            title: 'Moorings drift',
            open: false,
            labels: const ['bug', 'pier'],
            url: 'https://github.com/harbor-dev/harbor/issues/7',
            post: IssueComment(
              id: 7001,
              login: 'mira',
              avatarUrl: 'https://avatars.example/mira',
              association: 'MEMBER',
              at: DateTime.utc(2026, 12, 1, 12),
              body: 'The ferries drift at low tide.',
            ),
            comments: [
              IssueComment(
                id: 7002,
                login: 'tove',
                avatarUrl: 'https://avatars.example/tove',
                at: DateTime.utc(2026, 12, 2, 8),
                body: 'Seen at pier 3 too.',
              ),
            ],
            reply: IssueReply(
              words: 'Fixed by #11.',
              at: DateTime.utc(2026, 12, 3, 9),
              byChat: const ChatId(4),
            ),
            login: 'kai',
            chat: const ChatId(4),
            seenUpTo: 7002,
            seenAt: DateTime.utc(2026, 12, 2, 8),
            draft: ChatDraft(text: 'Ask for a log', version: 4),
            draftNote: true,
          ),
        );
      },
    );
  });

  group(
    "Given #7's glance in harbor, which stood since noon as GitHub was out of reach,",
    () {
      late FakeApi api;
      late Heard<IssueGlance> glance;

      setUp(() async {
        api = FakeApi();
        glance = Heard(backendOver(api).watchIssue(const ProjectId(harbor), 7));
        await pumpEventQueue();
        api.issueStreams[(harbor, 7)]!.last.add(
          _moorings(readAt: DateTime.utc(2026, 12, 3, 12), reached: false),
        );
        await pumpEventQueue();
      });

      test(
        'when the server tells it again before it has asked GitHub, as one just started, '
        'then it stands since noon still (L756).',
        () async {
          api.issueStreams[(harbor, 7)]!.last.add(
            _moorings(readAt: DateTime.utc(2026, 12, 3, 12), reached: null),
          );
          await pumpEventQueue();

          expect(
            [for (final told in glance.said) told.outOfReachSince],
            [DateTime.utc(2026, 12, 3, 12), DateTime.utc(2026, 12, 3, 12)],
          );
        },
      );

      test('when the server reaches GitHub again, '
          'then it says no time it stands since (L756).', () async {
        api.issueStreams[(harbor, 7)]!.last.add(
          _moorings(readAt: DateTime.utc(2026, 12, 3, 14), reached: true),
        );
        await pumpEventQueue();

        expect(
          [for (final told in glance.said) told.outOfReachSince],
          [DateTime.utc(2026, 12, 3, 12), null],
        );
      });
    },
  );

  test(
    "Given #7's glance in harbor on a server from before it told how it stands to GitHub, "
    'when it comes, '
    'then it says no time it stands since (L756).',
    () async {
      final api = FakeApi();
      final glance = Heard(
        backendOver(api).watchIssue(const ProjectId(harbor), 7),
      );
      await pumpEventQueue();

      api.issueStreams[(harbor, 7)]!.last.add(
        _moorings(readAt: null, reached: null),
      );
      await pumpEventQueue();

      expect(glance.said.single.outOfReachSince, isNull);
    },
  );

  test("Given the server watching #7's glance in harbor, "
      'when it refuses the watch, as GitHub answered its first read 404, '
      'then the glance fails with its words.', () async {
    final api = FakeApi();
    final failed = backendOver(api)
        .watchIssue(const ProjectId(harbor), 7)
        .first
        .then<Object?>((_) => null, onError: (Object error) => error);
    await pumpEventQueue();

    api.issueStreams[(harbor, 7)]!.last.addError(
      wire.AgentException(
        kind: wire.AgentErrorKind.failed,
        message: "GitHub can't read #7 now: Not Found",
      ),
    );
    final refused = await failed.timeout(const Duration(seconds: 5));

    expect(reasonOf(refused), "GitHub can't read #7 now: Not Found.");
  });

  test('Given harbor on the server, '
      'when you write your reply to #7, '
      'then the server is asked to keep its words for #7 in harbor.', () async {
    final api = FakeApi();

    await backendOver(
      api,
    ).replyToIssue(const ProjectId(harbor), 7, 'Fixed by #11.');

    expect(api.calls.last, ['replyToIssue', harbor, 7, 'Fixed by #11.']);
  });

  test('Given harbor on the server, '
      'when you write a comment to join your reply to #7, '
      'then the server is asked to put it under that (A620).', () async {
    final api = FakeApi();

    await backendOver(
      api,
    ).replyToIssue(const ProjectId(harbor), 7, 'And #12.', joins: true);

    expect(api.calls.last, ['replyToIssue', harbor, 7, 'And #12.', 'joins']);
  });

  test(
    'Given harbor on the server, '
    'when you write your reply to #7 from its box, whose draft is its fourth, '
    'then the server is asked to empty that draft in the same call (A784).',
    () async {
      final api = FakeApi();

      await backendOver(api).replyToIssue(
        const ProjectId(harbor),
        7,
        'Fixed by #11.',
        box: DraftPlace.issue(
          const ProjectId(harbor),
          7,
          'harbor-dev/harbor',
        ).taking(4),
      );

      expect(api.calls.last, [
        'replyToIssue',
        harbor,
        7,
        'Fixed by #11.',
        'takes 4',
      ]);
    },
  );

  group(
    'Given a server that answers a reply with what it kept it as, "Ask Docs pass first.",',
    () {
      late ClientApi api;
      late List<String> asked;

      setUp(() async {
        reachLoopback();
        (:api, :asked) = await _keepingReplies('Ask Docs pass first.');
      });

      test('when the app keeps your reply to #7, '
          'then it has what it was kept as (A804).', () async {
        final kept = await ServerBackend(api).replyToIssue(
          const ProjectId(harbor),
          7,
          'Ask @Docs pass (chat 4) first.',
        );

        expect(kept, 'Ask Docs pass first.');
      });

      test(
        'when an app from before A804, to which that call gives nothing, keeps your reply to #7 and posts it, '
        'then the server is asked for both (A804).',
        () async {
          await api.client.callServerEndpoint<void>('issues', 'reply', {
            'projectId': harbor,
            'number': 7,
            'words': 'Ask first.',
          });
          await api.client.callServerEndpoint<void>('issues', 'post', {
            'projectId': harbor,
            'number': 7,
            'words': 'Ask first.',
          });

          expect(asked, ['reply: Ask first.', 'post: Ask first.']);
        },
      );
    },
  );

  test(
    'Given a server from before A804, which answers a reply with nothing, '
    'when the app keeps your reply to #7, '
    'then it goes, and the app knows no words it was kept as (A804).',
    () async {
      reachLoopback();
      final (:api, :asked) = await _keepingReplies(const _Nothing());

      final kept = await ServerBackend(
        api,
      ).replyToIssue(const ProjectId(harbor), 7, 'Ask first.');

      expect(
        (kept: kept, asked: asked.join(' / ')),
        (kept: null, asked: 'reply: Ask first.'),
      );
    },
  );

  test('Given harbor on the server, '
      'when you keep a comment on pull request #11 of harbor-dev/harbor, then post it, '
      'then each call names that repository (A784).', () async {
    final api = FakeApi();
    final backend = backendOver(api);

    await backend.replyToIssue(
      const ProjectId(harbor),
      11,
      'Yes, both do.',
      repository: 'harbor-dev/harbor',
    );
    await backend.postIssueReply(
      const ProjectId(harbor),
      11,
      words: 'Yes, both do.',
      repository: 'harbor-dev/harbor',
    );

    expect(api.calls, [
      ['replyToIssue', harbor, 11, 'Yes, both do.', 'in harbor-dev/harbor'],
      ['postIssueReply', harbor, 11, 'Yes, both do.', 'in harbor-dev/harbor'],
    ]);
  });

  test(
    'Given harbor on the server, '
    'when you delete your reply to #7, then press Undo, '
    'then the server drops it, and brings back what it dropped (A670).',
    () async {
      final api = FakeApi();
      final backend = backendOver(api);

      final dropped = await backend.dropIssueReply(const ProjectId(harbor), 7);
      await backend.restoreUnposted(dropped!);

      expect(api.calls, [
        ['dropIssueReply', harbor, 7],
        ['restoreUnposted', 'dropped $harbor#7'],
      ]);
    },
  );

  test(
    'Given harbor on a server older than the app, '
    'when you delete your reply to #7, '
    'then its discardReply takes it, with nothing to undo it by (A670).',
    () async {
      final api = FakeApi()..lacks.add('unposted.dropReply');

      final dropped = await backendOver(
        api,
      ).dropIssueReply(const ProjectId(harbor), 7);

      expect(
        (dropped: dropped, last: api.calls.last.join(' ')),
        (dropped: null, last: 'discardIssueReply $harbor 7'),
      );
    },
  );

  test('Given harbor on the server, '
      'when you read #7 up to its comment 7002, '
      'then the server is asked to keep that place.', () async {
    final api = FakeApi();

    await backendOver(api).seenIssue(const ProjectId(harbor), 7, 7002);

    expect(api.calls.last, ['seenIssue', harbor, 7, 7002]);
  });

  test(
    'Given your reply to #7 in harbor waiting for Post, '
    'when you open its sheet, '
    "then the app has the sheet the server read, every field the server's.",
    () async {
      final api = FakeApi()
        ..issuePostSheets[(harbor, 7)] = wire.IssuePostSheet(
          login: 'kai',
          repository: 'harbor-dev/harbor',
          notifies: ['mira', 'tove'],
          words: 'Fixed by #11.',
        );

      final sheet = await backendOver(
        api,
      ).issuePostSheet(const ProjectId(harbor), 7);

      expect(
        sheet,
        const IssuePostSheet(
          login: 'kai',
          repository: 'harbor-dev/harbor',
          notifies: ['mira', 'tove'],
          words: 'Fixed by #11.',
        ),
      );
    },
  );

  test(
    "Given the server watching #7's glance in harbor, your reply \"Fixed by #11.\" waiting in it, "
    "when you open Post's sheet from the glance and Post it, "
    "then the server is asked for the sheet, then to post the sheet's words to #7.",
    () async {
      final api = FakeApi()
        ..issuePostSheets[(harbor, 7)] = wire.IssuePostSheet(
          login: 'kai',
          repository: 'harbor-dev/harbor',
          notifies: ['mira'],
          words: 'Fixed by #11.',
        );
      final backend = backendOver(api);
      final glance = Heard(backend.watchIssue(const ProjectId(harbor), 7));
      await pumpEventQueue();
      api.issueStreams[(harbor, 7)]!.last.add(
        wire.IssueGlance(
          number: 7,
          title: 'Moorings drift',
          open: true,
          labels: [],
          url: 'https://github.com/harbor-dev/harbor/issues/7',
          post: wire.IssueComment(
            id: 7001,
            login: 'mira',
            avatarUrl: 'https://avatars.example/mira',
            association: 'MEMBER',
            at: DateTime.utc(2026, 12, 1, 12),
            body: 'The ferries drift at low tide.',
          ),
          comments: [],
          reply: wire.IssueReply(
            words: 'Fixed by #11.',
            at: DateTime.utc(2026, 12, 3, 9),
          ),
          login: 'kai',
        ),
      );
      final shown = await glance.next.timeout(const Duration(seconds: 5));
      final calls = api.calls.length;

      final sheet = await backend.issuePostSheet(
        const ProjectId(harbor),
        shown.number,
      );
      await backend.postIssueReply(
        const ProjectId(harbor),
        shown.number,
        words: sheet.words,
      );

      expect(api.calls.sublist(calls), [
        ['issuePostSheet', harbor, 7],
        ['postIssueReply', harbor, 7, 'Fixed by #11.'],
      ]);
    },
  );

  test("Given the server refusing #7's Post, as GitHub didn't take it, "
      'when you post your reply, '
      "then Post fails with the server's words.", () async {
    final api = FakeApi()
      ..issueRefusal = wire.AgentException(
        kind: wire.AgentErrorKind.failed,
        message:
            "GitHub didn't take your reply: Validation Failed. "
            'It stays your draft',
      );

    final refused = await backendOver(api)
        .postIssueReply(const ProjectId(harbor), 7, words: 'Fixed by #11.')
        .then<Object?>((_) => null, onError: (Object error) => error);

    expect(
      reasonOf(refused),
      "GitHub didn't take your reply: Validation Failed. It stays your draft.",
    );
  });
}
