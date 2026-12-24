import 'dart:io';

import 'package:ruddr_server/src/github/github_client.dart';
import 'package:test/test.dart';

import 'support/fake_github.dart';

/// GitHub's client reads conditionally (S60; SPEC §26): the last ETag as
/// If-None-Match, the notifications' Last-Modified as If-Modified-Since too,
/// every page through its Link, and X-Poll-Interval kept. Against a fake
/// GitHub with made-up content.
void main() {
  const notifications = '/notifications?all=true&per_page=50';
  const pull7 = '/repos/acme/rocket-sled/pulls/7';

  late FakeGitHub fake;
  late FakeGh gh;
  late List<String> log;
  late DateTime clock;
  late GitHubClient client;

  setUp(() async {
    fake = await FakeGitHub.start(token: 'gho_fake-1', login: 'octo-owner');
    gh = await FakeGh.make(token: 'gho_fake-1');
    log = [];
    clock = DateTime.utc(2026, 11, 10, 21);
    client = clientOf(fake, gh, now: () => clock, log: log);
  });

  /// The paths GitHub was called at, with whether each sent an ETag.
  List<(String, bool)> calls(Iterable<GitHubRequest> requests) => [
    for (final request in requests)
      (request.path, request.headers.containsKey('if-none-match')),
  ];

  /// The ids of [items], threads in GitHub's shape.
  List<String> ids(List<Object?> items) => [
    for (final item in items) (item as Map)['id'] as String,
  ];

  group('Given the open PR acme/rocket-sled#7 on GitHub,', () {
    setUp(() {
      fake.put(pull7, {
        'number': 7,
        'state': 'open',
      }, modified: DateTime.utc(2026, 11, 10, 20));
    });

    group('when it is read twice, unchanged between,', () {
      late GitHubRead first;
      late GitHubRead second;

      setUp(() async {
        first = await client.read(pull7);
        second = await client.read(pull7);
      });

      test('then the second read is unchanged, with the first\'s body.', () {
        expect(second.changed, isFalse);
        expect(second.json, first.json);
      });

      test('then the second sends the ETag, and the first none.', () {
        expect(calls(fake.requests), [(pull7, false), (pull7, true)]);
      });

      test(
        'then the rate limit counts one call, as GitHub answered 304.',
        () {
          expect(fake.limit - fake.remaining, 1);
        },
      );

      test('then neither sends If-Modified-Since.', () {
        expect(
          [
            for (final request in fake.requests)
              request.headers['if-modified-since'],
          ],
          [null, null],
        );
      });
    });

    group('when it is read, closed on GitHub, and read again,', () {
      late GitHubRead second;

      setUp(() async {
        await client.read(pull7);
        fake.put(pull7, {
          'number': 7,
          'state': 'closed',
        }, modified: DateTime.utc(2026, 11, 10, 21));
        second = await client.read(pull7);
      });

      test('then the second read is changed, and closed.', () {
        expect(second.changed, isTrue);
        expect((second.json as Map)['state'], 'closed');
      });
    });

    test(
      'when a PR that isn\'t there, #8, is read, '
      'then the read fails as refused, with GitHub\'s 404 and message.',
      () async {
        final failure = await failureOf(
          client.read('/repos/acme/rocket-sled/pulls/8'),
        );

        expect(
          (failure.failure, failure.status, failure.message),
          (
            GitHubFailure.refused,
            404,
            'GitHub answered 404: Not Found',
          ),
        );
      },
    );

    test(
      'when it, #8, which isn\'t there, and 120 threads, 50 a page, are read in one count of calls, '
      'then it counts 5 calls, 1 of them failed, GitHub not out of reach.',
      () async {
        fake.threads.addAll([
          for (var n = 1001; n <= 1120; n++)
            fake.thread(
              id: '$n',
              updatedAt: DateTime.utc(2026, 11, 10, 20),
              unread: true,
            ),
        ]);
        final calls = GitHubCalls();

        await client.read(pull7, calls: calls);
        await failureOf(
          client.read('/repos/acme/rocket-sled/pulls/8', calls: calls),
        );
        await client.readPages(notifications, calls: calls);

        expect((calls.made, calls.failed, calls.lost), (5, 1, false));
      },
    );

    test(
      'when it\'s read with none of the rate limit left, '
      'then the count of its calls says GitHub was out of reach.',
      () async {
        fake.remaining = 0;
        final calls = GitHubCalls();

        await failureOf(client.read(pull7, calls: calls));

        expect((calls.made, calls.failed, calls.lost), (1, 1, true));
      },
    );

    test('when a read names another host than the API\'s, '
        'then it fails before any call.', () async {
      await expectLater(
        client.read('https://example.invalid$pull7'),
        throwsArgumentError,
      );

      expect(fake.requests, isEmpty);
    });
  });

  group('Given 120 notification threads on GitHub, 1001 the latest '
      'to 1120 the oldest, all unread, and an X-Poll-Interval of 60 s,', () {
    setUp(() {
      fake
        ..pollInterval = const Duration(seconds: 60)
        ..threads.addAll([
          for (var n = 1001; n <= 1120; n++)
            fake.thread(
              id: '$n',
              updatedAt: DateTime.utc(
                2026,
                11,
                10,
                20,
              ).subtract(Duration(minutes: n - 1001)),
              unread: true,
            ),
        ]);
    });

    group('when the notifications are read,', () {
      late GitHubPages pages;

      setUp(() async {
        pages = await client.readPages(notifications);
      });

      test('then the read holds all 120, the latest first.', () {
        expect(ids(pages.items), [for (var n = 1001; n <= 1120; n++) '$n']);
      });

      test('then pages 1, 2 and 3 are called, through their Links.', () {
        expect(calls(fake.requests), [
          (notifications, false),
          ('$notifications&page=2', false),
          ('$notifications&page=3', false),
        ]);
      });

      test('then the read is changed.', () {
        expect(pages.changed, isTrue);
      });

      test('then its poll interval is GitHub\'s, 60 s.', () {
        expect(pages.pollInterval, const Duration(seconds: 60));
      });
    });

    group('when they are read twice, a minute apart, unchanged between,', () {
      late GitHubPages second;

      setUp(() async {
        await client.readPages(notifications);
        clock = clock.add(const Duration(minutes: 1));
        second = await client.readPages(notifications);
      });

      test('then the second read is unchanged, with the same 120.', () {
        expect(second.changed, isFalse);
        expect(ids(second.items), [for (var n = 1001; n <= 1120; n++) '$n']);
      });

      test(
        'then each page is called again with its ETag, '
        'through the Links GitHub gave before.',
        () {
          expect(calls(fake.requests.skip(3)), [
            (notifications, true),
            ('$notifications&page=2', true),
            ('$notifications&page=3', true),
          ]);
        },
      );

      test(
        'then the rate limit counts the first read\'s three calls only.',
        () {
          expect(fake.limit - fake.remaining, 3);
        },
      );

      test(
        'then page 1 sends its Last-Modified as If-Modified-Since too.',
        () {
          expect(
            fake.requestsOf(notifications).last.headers['if-modified-since'],
            HttpDate.format(fake.notificationsModified),
          );
        },
      );
    });

    group('when they are read, thread 1110 on page 3 is read on github.com, '
        'and they are read again a minute later,', () {
      late GitHubPages second;

      setUp(() async {
        await client.readPages(notifications);
        fake.threads.singleWhere((thread) => thread['id'] == '1110')['unread'] =
            false;
        clock = clock.add(const Duration(minutes: 1));
        second = await client.readPages(notifications);
      });

      test('then the second read is changed, with thread 1110 read.', () {
        expect(second.changed, isTrue);
        expect(
          [
            for (final item in second.items)
              if ((item as Map)['unread'] == false) item['id'],
          ],
          ['1110'],
        );
      });

      test(
        'then the rate limit counts four calls, '
        'as pages 1 and 2 answered 304.',
        () {
          expect(fake.limit - fake.remaining, 4);
        },
      );
    });

    group('when they are read, and again 59 s later,', () {
      late GitHubPages second;

      setUp(() async {
        await client.readPages(notifications);
        clock = clock.add(const Duration(seconds: 59));
        second = await client.readPages(notifications);
      });

      test('then the second read is unchanged, with the same 120.', () {
        expect(second.changed, isFalse);
        expect(ids(second.items), [for (var n = 1001; n <= 1120; n++) '$n']);
      });

      test('then GitHub isn\'t called again.', () {
        expect(fake.requests, hasLength(3));
      });
    });
  });

  group('Given 101 notification threads on GitHub, 1001 the latest '
      'to 1101 the oldest, all read,', () {
    setUp(() {
      fake.threads.addAll([
        for (var n = 1001; n <= 1101; n++)
          fake.thread(
            id: '$n',
            updatedAt: DateTime.utc(
              2026,
              11,
              10,
              20,
            ).subtract(Duration(minutes: n - 1001)),
            unread: false,
          ),
      ]);
    });

    group('when they are read, 1101 is done on GitHub, '
        'and they are read again a minute later,', () {
      late GitHubPages second;

      setUp(() async {
        await client.readPages(notifications);
        fake.threads.removeWhere((thread) => thread['id'] == '1101');
        clock = clock.add(const Duration(minutes: 1));
        second = await client.readPages(notifications);
      });

      test('then the second read is changed, with the 100 left.', () {
        expect(second.changed, isTrue);
        expect(ids(second.items), [for (var n = 1001; n <= 1100; n++) '$n']);
      });

      test(
        'then page 3 is still called, through page 2\'s Link from before.',
        () {
          expect(calls(fake.requests.skip(3)), [
            (notifications, true),
            ('$notifications&page=2', true),
            ('$notifications&page=3', true),
          ]);
        },
      );
    });
  });

  group('Given comments 1 to 4 on acme/rocket-sled#7, '
      'read 2 a page, so page 2 is full and the last,', () {
    const comments = '/repos/acme/rocket-sled/issues/7/comments';
    const pages = '$comments?per_page=2';

    setUp(() async {
      fake.putList(comments, [
        for (var n = 1; n <= 4; n++) {'id': n, 'body': 'Sled check $n'},
      ], modified: DateTime.utc(2026, 11, 10, 20));
      await client.readPages(pages);
    });

    group('when comment 5 is added on GitHub, and they are read again,', () {
      late GitHubPages second;

      setUp(() async {
        fake.putList(comments, [
          for (var n = 1; n <= 5; n++) {'id': n, 'body': 'Sled check $n'},
        ], modified: DateTime.utc(2026, 11, 10, 21));
        second = await client.readPages(pages);
      });

      test(
        'then the read holds all five, through the Link of page 2\'s 304.',
        () {
          expect(
            [for (final item in second.items) (item as Map)['id']],
            [
              1,
              2,
              3,
              4,
              5,
            ],
          );
        },
      );

      test('then the read is changed.', () {
        expect(second.changed, isTrue);
      });
    });

    group('when comment 1 is edited on GitHub, the read of page 2 fails '
        'with a 503, and they are read again,', () {
      late GitHubPages third;

      setUp(() async {
        fake
          ..putList(comments, [
            {'id': 1, 'body': 'Sled check 1, edited'},
            for (var n = 2; n <= 4; n++) {'id': n, 'body': 'Sled check $n'},
          ], modified: DateTime.utc(2026, 11, 10, 21))
          ..answerNext(
            503,
            path: '$pages&page=2',
            body: {'message': 'Service Unavailable'},
          );
        await failureOf(client.readPages(pages));
        third = await client.readPages(pages);
      });

      test('then the read after it is changed, with the edit.', () {
        expect(third.changed, isTrue);
        expect(
          (third.items.first as Map)['body'],
          'Sled check 1, edited',
        );
      });
    });
  });

  group('Given the notifications read at 21:00 '
      'with an X-Poll-Interval of 120 s,', () {
    setUp(() async {
      fake.pollInterval = const Duration(seconds: 120);
      clock = DateTime.utc(2026, 11, 10, 21);
      await client.read(notifications);
    });

    test('when they are read again at 21:01:59, '
        'then GitHub isn\'t called again.', () async {
      clock = DateTime.utc(2026, 11, 10, 21, 1, 59);

      await client.read(notifications);

      expect(fake.requests, hasLength(1));
    });

    test('when they are read again at 21:02, '
        'then GitHub is called again, with the ETag.', () async {
      clock = DateTime.utc(2026, 11, 10, 21, 2);

      await client.read(notifications);

      expect(calls(fake.requests), [
        (notifications, false),
        (notifications, true),
      ]);
    });
  });

  group('Given a client keeping two URLs\' answers, '
      'and the PRs #7, #8 and #9 read in turn,', () {
    late GitHubClient keeping;

    setUp(() async {
      keeping = clientOf(fake, gh, now: () => clock, log: log, keptReads: 2);
      for (final number in [7, 8, 9]) {
        fake.put(
          '/repos/acme/rocket-sled/pulls/$number',
          {
            'number': number,
          },
          modified: DateTime.utc(2026, 11, 10, 20),
        );
        await keeping.read('/repos/acme/rocket-sled/pulls/$number');
      }
    });

    test('when #7 is read again, then it goes with no ETag.', () async {
      await keeping.read(pull7);

      expect(calls([fake.requests.last]), [(pull7, false)]);
    });

    test('when #8 is read again, then it goes with its ETag.', () async {
      await keeping.read('/repos/acme/rocket-sled/pulls/8');

      expect(calls([fake.requests.last]), [
        ('/repos/acme/rocket-sled/pulls/8', true),
      ]);
    });
  });

  group('Given a client keeping two URLs\' answers, '
      'and the comments of acme/rocket-sled#7 read as a list,', () {
    const comments = '/repos/acme/rocket-sled/issues/7/comments';
    const pull8 = '/repos/acme/rocket-sled/pulls/8';
    const pull9 = '/repos/acme/rocket-sled/pulls/9';
    late GitHubClient keeping;

    setUp(() async {
      keeping = clientOf(fake, gh, now: () => clock, log: log, keptReads: 2);
      final modified = DateTime.utc(2026, 11, 10, 20);
      fake
        ..putList(comments, [
          {'id': 1, 'body': 'Sled check 1'},
        ], modified: modified)
        ..put(pull8, {'number': 8}, modified: modified)
        ..put(pull9, {'number': 9}, modified: modified);
      await keeping.readPages(comments);
    });

    test('when the PRs #8 and #9 are read, and the comments again, '
        'unchanged, then the list is unchanged, '
        'though its answer was dropped.', () async {
      await keeping.read(pull8);
      await keeping.read(pull9);

      final again = await keeping.readPages(comments);

      expect(again.changed, isFalse);
    });

    test('when they are read by their URL, and the PR #8, '
        'and as a list again, '
        'then the list, answered 304, is unchanged.', () async {
      await keeping.read(comments);
      await keeping.read(pull8);

      final again = await keeping.readPages(comments);

      expect(calls([fake.requests.last]), [(comments, true)]);
      expect(again.changed, isFalse);
    });
  });

  group('Given GitHub stopped,', () {
    setUp(() async {
      await fake.close();
    });

    group('when the notifications are read twice,', () {
      late List<GitHubException> failures;

      setUp(() async {
        failures = [
          await failureOf(client.read(notifications)),
          await failureOf(client.read(notifications)),
        ];
      });

      test('then each fails as unreachable.', () {
        expect(
          [for (final failure in failures) failure.failure],
          [GitHubFailure.unreachable, GitHubFailure.unreachable],
        );
      });

      test('then the log says so once.', () {
        expect(log, [startsWith('could not reach GitHub: ')]);
      });
    });
  });
}
