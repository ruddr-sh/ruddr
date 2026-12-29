import 'dart:async';

import 'package:ruddr_server/src/github/github_client.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/fake_github.dart';

/// GitHub's client backs off on the rate limit (S60): no call until its
/// reset once none are left, or a secondary limit's Retry-After, else a
/// minute doubling while it repeats, with the log saying so. REST's hour and
/// GraphQL's end apart, and one that's spent holds its own calls alone
/// (S724); a secondary limit holds both. Against a fake GitHub.
void main() {
  const notifications = '/notifications?all=true&per_page=50';
  const pull7 = '/repos/acme/rocket-sled/pulls/7';
  const issues = '/repos/acme/rocket-sled/issues';
  const secondaryMessage =
      'You have exceeded a secondary rate limit. Please wait a few minutes '
      'before you try again.';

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

  /// Whether the threads of PR #7 are resolved, asked of GraphQL.
  Future<Map<String, Object?>> threads() => client.graphql(
    'query { repository { pullRequest { reviewThreads } } }',
    variables: {'owner': 'acme', 'name': 'rocket-sled', 'number': 7},
  );

  /// The answer to [threads] for a PR with none.
  const noThreads = {
    'repository': {
      'pullRequest': {
        'reviewThreads': {
          'pageInfo': {'hasNextPage': false, 'endCursor': null},
          'nodes': <Object?>[],
        },
      },
    },
  };

  group('Given at 21:00 GitHub with 1 call left of 5000, '
      'resetting at 21:30,', () {
    setUp(() {
      clock = DateTime.utc(2026, 11, 10, 21);
      fake
        ..limit = 5000
        ..remaining = 1
        ..reset = DateTime.utc(2026, 11, 10, 21, 30);
      fake.put(pull7, {'number': 7}, modified: DateTime.utc(2026, 11, 10, 20));
    });

    group('when the notifications are read,', () {
      late GitHubRead read;

      setUp(() async {
        read = await client.read(notifications);
      });

      test('then the read answers.', () {
        expect(read.json, isEmpty);
      });

      test('then the log says calls stop until 21:30.', () {
        expect(log, [
          'GitHub\'s REST rate limit is used up (0 of 5000 left): '
              'no REST calls until 2026-11-10T21:30:00.000Z',
        ]);
      });
    });

    group('when the notifications are read, and the PR #7 at 21:10,', () {
      late GitHubException failure;

      setUp(() async {
        await client.read(notifications);
        clock = DateTime.utc(2026, 11, 10, 21, 10);
        failure = await failureOf(client.read(pull7));
      });

      test('then the PR fails as rate limited until 21:30.', () {
        expect(
          (failure.failure, failure.until),
          (
            GitHubFailure.rateLimited,
            DateTime.utc(2026, 11, 10, 21, 30),
          ),
        );
      });

      test('then GitHub gets the first call only.', () {
        expect(
          [
            for (final request in fake.requests) request.path,
          ],
          [notifications],
        );
      });
    });

    group('when the PR #8, which isn\'t there, is read, '
        'and the PR #7 at 21:10,', () {
      late GitHubException failure;

      setUp(() async {
        await failureOf(client.read('/repos/acme/rocket-sled/pulls/8'));
        clock = DateTime.utc(2026, 11, 10, 21, 10);
        failure = await failureOf(client.read(pull7));
      });

      test('then #7 fails as rate limited until 21:30, before any call.', () {
        expect(
          (failure.failure, failure.until, failure.status),
          (
            GitHubFailure.rateLimited,
            DateTime.utc(2026, 11, 10, 21, 30),
            null,
          ),
        );
      });

      test('then GitHub gets the call for #8 only.', () {
        expect(
          [for (final request in fake.requests) request.path],
          ['/repos/acme/rocket-sled/pulls/8'],
        );
      });

      test('then the log says calls stop until 21:30.', () {
        expect(log, [
          'GitHub\'s REST rate limit is used up (0 of 5000 left): '
              'no REST calls until 2026-11-10T21:30:00.000Z',
        ]);
      });
    });

    group('when the notifications are read, '
        'and the PR #7 at 21:30, as the limit resets to 5000,', () {
      late GitHubRead read;

      setUp(() async {
        await client.read(notifications);
        clock = DateTime.utc(2026, 11, 10, 21, 30);
        fake
          ..remaining = 5000
          ..reset = DateTime.utc(2026, 11, 10, 22, 30);
        read = await client.read(pull7);
      });

      test('then the PR answers.', () {
        expect(read.json, {'number': 7});
      });

      test(
        'then the log says calls stop, and later that GitHub answers again.',
        () {
          expect(log, [
            'GitHub\'s REST rate limit is used up (0 of 5000 left): '
                'no REST calls until 2026-11-10T21:30:00.000Z',
            'GitHub answers REST calls again',
          ]);
        },
      );
    });
  });

  group('Given at 21:45 GitHub with no calls left of 5000, '
      'resetting at 22:00,', () {
    setUp(() {
      clock = DateTime.utc(2026, 11, 10, 21, 45);
      fake
        ..limit = 5000
        ..remaining = 0
        ..reset = DateTime.utc(2026, 11, 10, 22);
    });

    group('when the notifications are read,', () {
      late GitHubException failure;

      setUp(() async {
        failure = await failureOf(client.read(notifications));
      });

      test('then the read fails as rate limited until 22:00.', () {
        expect(
          (failure.failure, failure.status, failure.until),
          (
            GitHubFailure.rateLimited,
            403,
            DateTime.utc(2026, 11, 10, 22),
          ),
        );
      });

      test('then the log says calls stop until 22:00.', () {
        expect(log, [
          'GitHub\'s REST rate limit (403, 0 of 5000 left): '
              'no REST calls until 2026-11-10T22:00:00.000Z',
        ]);
      });
    });
  });

  group('Given at 21:00 GitHub answering its next call '
      'with a secondary limit, 429 with Retry-After 30,', () {
    setUp(() {
      clock = DateTime.utc(2026, 11, 10, 21);
      fake.answerNext(
        429,
        headers: {'retry-after': '30'},
        body: {
          'message': secondaryMessage,
          'documentation_url':
              'https://docs.github.com/rest/overview/rate-limits-for-the-rest-api',
          'status': '429',
        },
      );
    });

    group('when the notifications are read, and again at 21:00:29,', () {
      late List<GitHubException> failures;

      setUp(() async {
        final first = await failureOf(client.read(notifications));
        clock = DateTime.utc(2026, 11, 10, 21, 0, 29);
        failures = [first, await failureOf(client.read(notifications))];
      });

      test('then both fail as rate limited until 21:00:30.', () {
        expect(
          [for (final failure in failures) (failure.failure, failure.until)],
          [
            (GitHubFailure.rateLimited, DateTime.utc(2026, 11, 10, 21, 0, 30)),
            (GitHubFailure.rateLimited, DateTime.utc(2026, 11, 10, 21, 0, 30)),
          ],
        );
      });

      test('then GitHub gets the first call only.', () {
        expect(fake.requests, hasLength(1));
      });

      test('then the log says so once.', () {
        expect(log, [
          'GitHub\'s secondary rate limit (429, no limit named): '
              'no calls until 2026-11-10T21:00:30.000Z',
        ]);
      });
    });

    group('when the notifications are read, '
        'and GraphQL is asked at 21:00:29,', () {
      late GitHubException failure;

      setUp(() async {
        await failureOf(client.read(notifications));
        clock = DateTime.utc(2026, 11, 10, 21, 0, 29);
        failure = await failureOf(threads());
      });

      test('then the question fails as rate limited until 21:00:30.', () {
        expect(
          (failure.failure, failure.until),
          (GitHubFailure.rateLimited, DateTime.utc(2026, 11, 10, 21, 0, 30)),
        );
      });

      test('then GitHub gets the first call only.', () {
        expect(
          [for (final request in fake.requests) request.path],
          [notifications],
        );
      });
    });

    group('when the notifications are read, and again at 21:00:30,', () {
      late GitHubRead second;

      setUp(() async {
        await failureOf(client.read(notifications));
        clock = DateTime.utc(2026, 11, 10, 21, 0, 30);
        second = await client.read(notifications);
      });

      test('then the second read answers.', () {
        expect(second.json, isEmpty);
      });
    });
  });

  group('Given at 21:00 GitHub answering its next two calls '
      'with a secondary limit, 403 with no Retry-After,', () {
    setUp(() {
      clock = DateTime.utc(2026, 11, 10, 21);
      for (var i = 0; i < 2; i++) {
        fake.answerNext(
          403,
          headers: {
            'x-ratelimit-limit': '5000',
            'x-ratelimit-remaining': '4990',
          },
          body: {
            'message': secondaryMessage,
            'documentation_url':
                'https://docs.github.com/rest/overview/rate-limits-for-the-rest-api',
            'status': '403',
          },
        );
      }
    });

    group('when the notifications are read, and again as the wait ends,', () {
      late List<GitHubException> failures;

      setUp(() async {
        final first = await failureOf(client.read(notifications));
        clock = first.until!;
        failures = [first, await failureOf(client.read(notifications))];
      });

      test(
        'then the first waits a minute, to 21:01, '
        'and the second two, to 21:03.',
        () {
          expect(
            [for (final failure in failures) failure.until],
            [
              DateTime.utc(2026, 11, 10, 21, 1),
              DateTime.utc(2026, 11, 10, 21, 3),
            ],
          );
        },
      );

      test('then the log says each wait.', () {
        expect(log, [
          'GitHub\'s secondary rate limit (403, 4990 of 5000 left): '
              'no calls until 2026-11-10T21:01:00.000Z',
          'GitHub\'s secondary rate limit (403, 4990 of 5000 left): '
              'no calls until 2026-11-10T21:03:00.000Z',
        ]);
      });
    });
  });

  group('Given at 21:00 GraphQL\'s hour spent, resetting at 21:30, '
      'and REST\'s not,', () {
    setUp(() {
      clock = DateTime.utc(2026, 11, 10, 21);
      fake
        ..points = 0
        ..pointsReset = DateTime.utc(2026, 11, 10, 21, 30)
        ..remaining = 5000
        ..put(pull7, {'number': 7}, modified: DateTime.utc(2026, 11, 10, 20));
    });

    group('when GraphQL is asked, an issue posted and the PR #7 read,', () {
      late GitHubException failure;
      late Object? posted;
      late GitHubRead read;

      setUp(() async {
        failure = await failureOf(threads());
        posted = await client.post(issues, {
          'title': 'CI is flaky',
          'body': 'Seen on Monday',
        }, words: asWritten);
        read = await client.read(pull7);
      });

      test('then the question fails as rate limited until 21:30.', () {
        expect(
          (failure.failure, failure.until),
          (GitHubFailure.rateLimited, DateTime.utc(2026, 11, 10, 21, 30)),
        );
      });

      test('then the issue is posted.', () {
        expect((posted! as Map)['title'], 'CI is flaky');
      });

      test('then the PR answers.', () {
        expect(read.json, {'number': 7});
      });

      test('then the log says GraphQL\'s calls stop until 21:30.', () {
        expect(log, [
          'GitHub\'s GraphQL rate limit (200, 0 of 5000 left): '
              'no GraphQL calls until 2026-11-10T21:30:00.000Z',
        ]);
      });
    });

    group('when GraphQL is asked, and again at 21:10,', () {
      late GitHubException failure;

      setUp(() async {
        await failureOf(threads());
        clock = DateTime.utc(2026, 11, 10, 21, 10);
        failure = await failureOf(threads());
      });

      test('then the second fails as rate limited until 21:30.', () {
        expect(
          (failure.failure, failure.until),
          (GitHubFailure.rateLimited, DateTime.utc(2026, 11, 10, 21, 30)),
        );
      });

      test('then GitHub gets the first question only.', () {
        expect(
          [for (final request in fake.requests) request.path],
          ['/graphql'],
        );
      });
    });

    group('when GraphQL is asked, '
        'and again at 21:30, as its hour starts again with 5000 points,', () {
      late Map<String, Object?> data;

      setUp(() async {
        await failureOf(threads());
        clock = DateTime.utc(2026, 11, 10, 21, 30);
        fake
          ..points = 5000
          ..pointsReset = DateTime.utc(2026, 11, 10, 22, 30);
        data = await threads();
      });

      test('then the second question answers.', () {
        expect(data, noThreads);
      });

      test('then the log says GraphQL\'s calls stop, '
          'and later that GitHub answers them again.', () {
        expect(log, [
          'GitHub\'s GraphQL rate limit (200, 0 of 5000 left): '
              'no GraphQL calls until 2026-11-10T21:30:00.000Z',
          'GitHub answers GraphQL calls again',
        ]);
      });
    });
  });

  test(
    'Given at 21:00 GraphQL\'s hour spent, resetting at 21:30, '
    'and its error typed "RATE_LIMIT", GitHub\'s other spelling, '
    'when GraphQL is asked, '
    'then the question fails as rate limited until 21:30, not as refused.',
    () async {
      clock = DateTime.utc(2026, 11, 10, 21);
      fake
        ..points = 0
        ..pointsReset = DateTime.utc(2026, 11, 10, 21, 30)
        ..spentType = 'RATE_LIMIT';

      final failure = await failureOf(threads());

      expect(
        (failure.failure, failure.until),
        (GitHubFailure.rateLimited, DateTime.utc(2026, 11, 10, 21, 30)),
      );
    },
  );

  group('Given at 21:00 GraphQL with 1 point left, resetting at 21:30,', () {
    setUp(() {
      clock = DateTime.utc(2026, 11, 10, 21);
      fake
        ..points = 1
        ..pointsReset = DateTime.utc(2026, 11, 10, 21, 30);
    });

    group('when GraphQL is asked twice,', () {
      late Map<String, Object?> data;
      late GitHubException failure;

      setUp(() async {
        data = await threads();
        failure = await failureOf(threads());
      });

      test('then the first answers.', () {
        expect(data, noThreads);
      });

      test(
        'then the second fails as rate limited until 21:30, with no call.',
        () {
          expect(
            (failure.failure, failure.until, fake.requests.length),
            (GitHubFailure.rateLimited, DateTime.utc(2026, 11, 10, 21, 30), 1),
          );
        },
      );
    });
  });

  group('Given at 21:00 REST\'s hour spent, resetting at 21:30, '
      'and GraphQL\'s not,', () {
    setUp(() {
      clock = DateTime.utc(2026, 11, 10, 21);
      fake
        ..remaining = 0
        ..reset = DateTime.utc(2026, 11, 10, 21, 30)
        ..points = 5000;
    });

    group('when the PR #7 is read, then GraphQL asked,', () {
      late GitHubException failure;
      late Map<String, Object?> data;

      setUp(() async {
        failure = await failureOf(client.read(pull7));
        data = await threads();
      });

      test('then the PR fails as rate limited until 21:30.', () {
        expect(
          (failure.failure, failure.until),
          (GitHubFailure.rateLimited, DateTime.utc(2026, 11, 10, 21, 30)),
        );
      });

      test('then the question answers.', () {
        expect(data, noThreads);
      });
    });
  });

  group('Given at 21:00 REST\'s hour found spent until 21:30, '
      'and GraphQL\'s until 21:45,', () {
    setUp(() async {
      clock = DateTime.utc(2026, 11, 10, 21);
      fake
        ..remaining = 0
        ..reset = DateTime.utc(2026, 11, 10, 21, 30)
        ..points = 0
        ..pointsReset = DateTime.utc(2026, 11, 10, 21, 45)
        ..put(pull7, {'number': 7}, modified: DateTime.utc(2026, 11, 10, 20));
      await failureOf(client.read(pull7));
      await failureOf(threads());
    });

    group('when REST\'s hour starts again at 21:30, '
        'and both are asked again,', () {
      late GitHubRead read;
      late GitHubException failure;

      setUp(() async {
        clock = DateTime.utc(2026, 11, 10, 21, 30);
        fake
          ..remaining = 5000
          ..reset = DateTime.utc(2026, 11, 10, 22, 30);
        read = await client.read(pull7);
        failure = await failureOf(threads());
      });

      test('then the PR answers.', () {
        expect(read.json, {'number': 7});
      });

      test('then the question fails as rate limited until 21:45.', () {
        expect(
          (failure.failure, failure.until),
          (GitHubFailure.rateLimited, DateTime.utc(2026, 11, 10, 21, 45)),
        );
      });
    });
  });

  group(
    'Given at 21:00 the PRs #7 and #8 asked for at once, '
    'and #7\'s answer, the first, leaving none of REST\'s hour until 21:38,',
    () {
      const pull8 = '/repos/acme/rocket-sled/pulls/8';
      late Completer<void> held;

      /// GitHub's next answer to [path], [left] of 5000 calls left until
      /// [reset].
      void answers(String path, {required int left, required DateTime reset}) =>
          fake.answerNext(
            200,
            path: path,
            headers: {
              'x-ratelimit-limit': '5000',
              'x-ratelimit-remaining': '$left',
              'x-ratelimit-reset': '${reset.millisecondsSinceEpoch ~/ 1000}',
            },
            body: <String, Object?>{},
          );

      late Future<GitHubRead> eight;

      setUp(() async {
        clock = DateTime.utc(2026, 11, 10, 21);
        held = Completer();
        fake
          ..holdsAnswers = held.future
          ..holdsOnly = (path) => path == pull8;
        answers(pull7, left: 0, reset: DateTime.utc(2026, 11, 10, 21, 38));
        eight = client.read(pull8);
        await until(
          () => fake.requestsOf(pull8).isNotEmpty,
          what: 'the PR #8 asked for',
        );
        await client.read(pull7);
      });

      test(
        'when #8\'s answer leaves none until 21:30, and #7 is read at 21:31, '
        'then it fails as rate limited until 21:38.',
        () async {
          answers(pull8, left: 0, reset: DateTime.utc(2026, 11, 10, 21, 30));
          held.complete();
          await eight;
          clock = DateTime.utc(2026, 11, 10, 21, 31);
          final failure = await failureOf(client.read(pull7));

          expect(
            (failure.failure, failure.until),
            (GitHubFailure.rateLimited, DateTime.utc(2026, 11, 10, 21, 38)),
          );
        },
      );

      group('when #8\'s answer leaves 4455 until 21:30, '
          'and #7 is read at 21:31,', () {
        late GitHubException failure;

        setUp(() async {
          answers(pull8, left: 4455, reset: DateTime.utc(2026, 11, 10, 21, 30));
          held.complete();
          await eight;
          clock = DateTime.utc(2026, 11, 10, 21, 31);
          failure = await failureOf(client.read(pull7));
        });

        test('then it fails as rate limited until 21:38.', () {
          expect(
            (failure.failure, failure.until),
            (GitHubFailure.rateLimited, DateTime.utc(2026, 11, 10, 21, 38)),
          );
        });

        test('then the log says once that REST\'s calls stop.', () {
          expect(log, [
            'GitHub\'s REST rate limit is used up (0 of 5000 left): '
                'no REST calls until 2026-11-10T21:38:00.000Z',
          ]);
        });
      });
    },
  );

  group('Given at 21:00 the PR #7 read, '
      'and 1000 of REST\'s 5000 calls left until 21:30,', () {
    setUp(() async {
      clock = DateTime.utc(2026, 11, 10, 21);
      fake
        ..remaining = 1001
        ..reset = DateTime.utc(2026, 11, 10, 21, 30)
        ..put(pull7, {'number': 7}, modified: DateTime.utc(2026, 11, 10, 20))
        ..put('/repos/acme/rocket-sled/pulls/8', {
          'number': 8,
        }, modified: DateTime.utc(2026, 11, 10, 20));
      await client.read(pull7);
    });

    group('when a read that spares the hour asks for #8, '
        'and then one that doesn\'t,', () {
      const pull8 = '/repos/acme/rocket-sled/pulls/8';
      late GitHubException sparing;
      late GitHubRead read;

      setUp(() async {
        sparing = await failureOf(client.read(pull8, sparing: true));
        read = await client.read(pull8);
      });

      test('then the first waits until 21:30, with no call.', () {
        expect(
          (sparing.failure, sparing.until, fake.requestsOf(pull8).length),
          (
            GitHubFailure.rateLimited,
            DateTime.utc(2026, 11, 10, 21, 30),
            1,
          ),
        );
      });

      test('then the second answers.', () {
        expect(read.json, {'number': 8});
      });
    });

    test('when a question that spares the hour is asked of GraphQL, '
        'then it answers, as its own hour has more left.', () async {
      final data = await client.graphql(
        'query { repository { pullRequest { reviewThreads } } }',
        variables: {'owner': 'acme', 'name': 'rocket-sled', 'number': 7},
        sparing: true,
      );

      expect(data, noThreads);
    });

    test('when a read that spares the hour asks for #7 again at 21:30, '
        'then it answers.', () async {
      clock = DateTime.utc(2026, 11, 10, 21, 30);
      fake
        ..remaining = 5000
        ..reset = DateTime.utc(2026, 11, 10, 22, 30);

      final read = await client.read(pull7, sparing: true);

      expect(read.json, {'number': 7});
    });
  });

  test(
    'Given at 21:00 GraphQL answering its next question with a 200, '
    'and an error in it that says a secondary limit, with Retry-After 60, '
    'when GraphQL is asked, and the PR #7 read at 21:00:59, '
    'then both fail as rate limited until 21:01.',
    () async {
      clock = DateTime.utc(2026, 11, 10, 21);
      fake.answerNext(
        200,
        path: '/graphql',
        headers: {'retry-after': '60'},
        body: {
          'errors': [
            {'message': secondaryMessage},
          ],
        },
      );

      final asked = await failureOf(threads());
      clock = DateTime.utc(2026, 11, 10, 21, 0, 59);
      final read = await failureOf(client.read(pull7));

      expect(
        [
          for (final failure in [asked, read]) (failure.failure, failure.until),
        ],
        [
          (GitHubFailure.rateLimited, DateTime.utc(2026, 11, 10, 21, 1)),
          (GitHubFailure.rateLimited, DateTime.utc(2026, 11, 10, 21, 1)),
        ],
      );
    },
  );

  group('Given GitHub refusing its next call with a 403 that is no rate '
      'limit, "Resource not accessible by integration",', () {
    setUp(() {
      fake.answerNext(
        403,
        headers: {'x-ratelimit-limit': '5000', 'x-ratelimit-remaining': '4990'},
        body: {
          'message': 'Resource not accessible by integration',
          'documentation_url': 'https://docs.github.com/rest',
          'status': '403',
        },
      );
    });

    group('when the notifications are read twice,', () {
      late GitHubException failure;

      setUp(() async {
        failure = await failureOf(client.read(notifications));
        await client.read(notifications);
      });

      test('then the first fails as refused, with GitHub\'s message.', () {
        expect(
          (failure.failure, failure.status, failure.message),
          (
            GitHubFailure.refused,
            403,
            'GitHub answered 403: Resource not accessible by integration',
          ),
        );
      });

      test('then the second reaches GitHub, held by no wait.', () {
        expect(fake.requests, hasLength(2));
      });

      test('then nothing is logged.', () {
        expect(log, isEmpty);
      });
    });
  });
}
