import 'package:ruddr_server/src/github/github_client.dart';
import 'package:test/test.dart';

import 'support/fake_github.dart';

/// GitHub's client calls as your gh login (S60; SPEC §15, §26): gh's token,
/// asked at the first call and again after a 401, the login `GET /user`
/// names, and the one gh names itself (S642). Against a fake GitHub and a
/// fake gh.
void main() {
  const notifications = '/notifications?all=true&per_page=50';
  final clock = DateTime.utc(2026, 11, 10, 21);

  group('Given gh logged in with "gho_fake-1", '
      'which GitHub takes as "octo-owner",', () {
    late FakeGitHub fake;
    late FakeGh gh;
    late List<String> log;
    late GitHubClient client;

    setUp(() async {
      fake = await FakeGitHub.start(token: 'gho_fake-1', login: 'octo-owner');
      gh = await FakeGh.make(token: 'gho_fake-1');
      log = [];
      client = clientOf(fake, gh, now: () => clock, log: log);
    });

    group('when the login is read twice,', () {
      late (String, String) logins;

      setUp(() async {
        logins = (await client.login(), await client.login());
      });

      test('then it is "octo-owner" both times.', () {
        expect(logins, ('octo-owner', 'octo-owner'));
      });

      test('then gh is asked for the token once.', () {
        expect(gh.asked, 1);
      });

      test(
        'then GitHub is called once, at /user, with the token, '
        'ruddr\'s User-Agent and API version 2022-11-28.',
        () {
          expect(
            [
              for (final request in fake.requests)
                (
                  request.method,
                  request.path,
                  request.headers['authorization'],
                  request.headers['user-agent'],
                  request.headers['x-github-api-version'],
                  request.headers['accept'],
                ),
            ],
            [
              (
                'GET',
                '/user',
                'Bearer gho_fake-1',
                'ruddr',
                '2022-11-28',
                'application/vnd.github+json',
              ),
            ],
          );
        },
      );

      test('then nothing is logged.', () {
        expect(log, isEmpty);
      });
    });

    group('and the login read, '
        'when gh\'s token becomes "gho_fake-2", '
        'which GitHub takes instead, as "octo-other", '
        'and the notifications and the login are read in turn,', () {
      late String login;

      setUp(() async {
        await client.login();
        await gh.setToken('gho_fake-2');
        fake
          ..token = 'gho_fake-2'
          ..login = 'octo-other';
        await client.read(notifications);
        login = await client.login();
      });

      test('then the login is "octo-other".', () {
        expect(login, 'octo-other');
      });

      test(
        'then the notifications went with "gho_fake-1", '
        'and again with "gho_fake-2".',
        () {
          expect(
            [
              for (final request in fake.requestsOf(notifications))
                request.headers['authorization'],
            ],
            ['Bearer gho_fake-1', 'Bearer gho_fake-2'],
          );
        },
      );

      test('then gh is asked for the token twice.', () {
        expect(gh.asked, 2);
      });

      test('then nothing is logged.', () {
        expect(log, isEmpty);
      });
    });
  });

  group(
    'Given gh logged in as octo-owner, whose token the client asked for,',
    () {
      late FakeGitHub fake;
      late FakeGh gh;
      late GitHubClient client;

      setUp(() async {
        fake = await FakeGitHub.start(token: 'gho_fake-1', login: 'octo-owner');
        gh = await FakeGh.make(token: 'gho_fake-1', login: 'octo-owner');
        client = clientOf(fake, gh, now: () => clock, log: []);
        await client.loginHere();
        await client.read(notifications);
        fake.requests.clear();
      });

      test(
        'when the login here is read, '
        'then it is octo-owner, as gh names it, and GitHub isn\'t called.',
        () async {
          final login = await client.loginHere();

          expect(login, 'octo-owner');
          expect(fake.requests, isEmpty);
        },
      );

      test(
        'when gh switches to octo-other, the login here is read, and a star put, '
        'then the star goes with octo-other\'s token alone.',
        () async {
          await gh.setToken('gho_fake-2');
          await gh.setLogin('octo-other');
          fake.token = 'gho_fake-2';
          await client.loginHere();
          await client.put('/user/starred/acme/rocket-sled');

          expect(
            [
              for (final request in fake.requests)
                request.headers['authorization'],
            ],
            ['Bearer gho_fake-2'],
          );
        },
      );
    },
  );

  group('Given gh logged in with "gho_fake-1", '
      'which GitHub refuses, taking "gho_fake-9" only,', () {
    late FakeGitHub fake;
    late FakeGh gh;
    late List<String> log;
    late GitHubClient client;

    setUp(() async {
      fake = await FakeGitHub.start(token: 'gho_fake-9', login: 'octo-owner');
      gh = await FakeGh.make(token: 'gho_fake-1');
      log = [];
      client = clientOf(fake, gh, now: () => clock, log: log);
    });

    group('when the notifications are read twice,', () {
      late List<GitHubException> failures;

      setUp(() async {
        failures = [
          await failureOf(client.read(notifications)),
          await failureOf(client.read(notifications)),
        ];
      });

      test('then each fails as unauthorized, with GitHub\'s 401.', () {
        expect(
          [for (final failure in failures) (failure.failure, failure.status)],
          [
            (GitHubFailure.unauthorized, 401),
            (GitHubFailure.unauthorized, 401),
          ],
        );
      });

      test('then the log says once to log in again.', () {
        expect(log, [
          'GitHub refused gh\'s login (401 Bad credentials): '
              'run `gh auth login`',
        ]);
      });

      test(
        'then gh is asked at the first read and again after each 401, '
        'three times.',
        () {
          expect(gh.asked, 3);
        },
      );

      test(
        'then GitHub is called once a read, '
        'as gh gave the same token again.',
        () {
          expect(fake.requests, hasLength(2));
        },
      );
    });
  });

  group('Given gh with no login,', () {
    late FakeGitHub fake;
    late FakeGh gh;
    late List<String> log;
    late GitHubClient client;

    setUp(() async {
      fake = await FakeGitHub.start(token: 'gho_fake-1', login: 'octo-owner');
      gh = await FakeGh.make(token: null);
      log = [];
      client = clientOf(fake, gh, now: () => clock, log: log);
    });

    group('when the notifications are read,', () {
      late GitHubException failure;

      setUp(() async {
        failure = await failureOf(client.read(notifications));
      });

      test('then the read fails as no login.', () {
        expect(failure.failure, GitHubFailure.noLogin);
      });

      test('then GitHub is never called.', () {
        expect(fake.requests, isEmpty);
      });

      test('then the log says gh has no login, in gh\'s words.', () {
        expect(log, [
          'gh has no login for github.com '
              '(no oauth token found for github.com): run `gh auth login`',
        ]);
      });
    });

    test('when the login here is read, then there is none.', () async {
      final login = await client.loginHere();

      expect(login, isNull);
    });

    group('when gh logs in with "gho_fake-1" between two reads '
        'of the notifications,', () {
      late GitHubRead second;

      setUp(() async {
        await failureOf(client.read(notifications));
        await gh.setToken('gho_fake-1');
        second = await client.read(notifications);
      });

      test('then the second read answers, with no restart.', () {
        expect(second.json, isEmpty);
      });

      test(
        'then the log says gh has no login, and later that GitHub answers again.',
        () {
          expect(log, [
            'gh has no login for github.com '
                '(no oauth token found for github.com): run `gh auth login`',
            'GitHub answers again',
          ]);
        },
      );
    });
  });

  group('Given no gh where the client looks for it,', () {
    late FakeGitHub fake;
    late List<String> log;
    late GitHubClient client;

    setUp(() async {
      fake = await FakeGitHub.start(token: 'gho_fake-1', login: 'octo-owner');
      log = [];
      client = GitHubClient(
        api: fake.api,
        gh: '/nonexistent/ruddr-test/gh',
        now: () => clock,
        log: log.add,
      );
      addTearDown(client.close);
    });

    group('when the notifications are read,', () {
      late GitHubException failure;

      setUp(() async {
        failure = await failureOf(client.read(notifications));
      });

      test('then the read fails as no login.', () {
        expect(failure.failure, GitHubFailure.noLogin);
      });

      test('then the log says gh couldn\'t run.', () {
        expect(log, [startsWith('could not run gh: ')]);
      });
    });

    test('when the login here is read, then there is none.', () async {
      final login = await client.loginHere();

      expect(login, isNull);
    });
  });
}
