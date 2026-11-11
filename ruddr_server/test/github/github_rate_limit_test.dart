import 'package:ruddr_server/src/github/github_client.dart';
import 'package:test/test.dart';

import 'support/fake_github.dart';

/// GitHub's client backs off on the rate limit (S60): no call until its
/// reset once none are left, or a secondary limit's Retry-After, else a
/// minute doubling while it repeats, with the log saying so. Against a fake
/// GitHub.
void main() {
  const notifications = '/notifications?all=true&per_page=50';
  const pull7 = '/repos/acme/rocket-sled/pulls/7';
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
          'GitHub\'s rate limit is used up (0 of 5000 left): '
              'no calls until 2026-11-10T21:30:00.000Z',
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
          'GitHub\'s rate limit is used up (0 of 5000 left): '
              'no calls until 2026-11-10T21:30:00.000Z',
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
            'GitHub\'s rate limit is used up (0 of 5000 left): '
                'no calls until 2026-11-10T21:30:00.000Z',
            'GitHub answers again',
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
          'GitHub\'s rate limit (403, 0 of 5000 left): '
              'no calls until 2026-11-10T22:00:00.000Z',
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
