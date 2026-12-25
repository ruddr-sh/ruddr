import 'dart:convert';

import 'package:ruddr_server/src/github/github_client.dart';
import 'package:test/test.dart';

import 'support/fake_github.dart';

/// GitHub's client writes as your gh login (S150; github.md, What Post
/// sends): a POST goes once, its body as JSON, and only a 401, for which
/// GitHub wrote nothing, sends it again, once, with gh's new token; and so
/// a star's PUT, with no body (S642). Against a fake GitHub and a fake gh.
void main() {
  const issues = '/repos/acme/rocket-sled/issues';
  final clock = DateTime.utc(2026, 11, 20, 9);

  group('Given gh logged in with "gho_fake-1", which GitHub takes,', () {
    late FakeGitHub fake;
    late GitHubClient client;

    setUpAll(() async {
      fake = await FakeGitHub.start(token: 'gho_fake-1', login: 'octo-owner');
      final gh = await FakeGh.make(token: 'gho_fake-1');
      client = clientOf(fake, gh, now: () => clock, log: []);
    });

    group('when a new issue "CI is flaky" is posted,', () {
      late Object? answer;

      setUpAll(() async {
        answer = await client.post(issues, {
          'title': 'CI is flaky',
          'body': 'Seen on Monday',
        }, words: asWritten);
      });

      test(
        'then GitHub gets one POST with the token, its body as JSON.',
        () {
          expect(
            [
              for (final request in fake.requests)
                [
                  request.method,
                  request.path,
                  request.headers['authorization'],
                  request.headers['content-type'],
                  jsonDecode(request.body),
                ],
            ],
            [
              [
                'POST',
                issues,
                'Bearer gho_fake-1',
                startsWith('application/json'),
                {'title': 'CI is flaky', 'body': 'Seen on Monday'},
              ],
            ],
          );
        },
      );

      test('then it answers GitHub\'s issue as JSON.', () {
        expect(answer, {
          'number': 1,
          'html_url': 'https://github.com/acme/rocket-sled/issues/1',
          'title': 'CI is flaky',
          'body': 'Seen on Monday',
          'state': 'open',
        });
      });
    });
  });

  group('Given GitHub holding no star of octo-owner\'s,', () {
    late FakeGitHub fake;
    late GitHubClient client;

    setUpAll(() async {
      fake = await FakeGitHub.start(token: 'gho_fake-1', login: 'octo-owner');
      final gh = await FakeGh.make(token: 'gho_fake-1');
      client = clientOf(fake, gh, now: () => clock, log: []);
    });

    group('when a star of acme/rocket-sled is put,', () {
      setUpAll(() async {
        await client.put('/user/starred/acme/rocket-sled');
      });

      test('then GitHub gets one PUT with the token, with no body.', () {
        expect(
          [
            for (final request in fake.requests)
              (
                request.method,
                request.path,
                request.headers['authorization'],
                request.body,
              ),
          ],
          [
            (
              'PUT',
              '/user/starred/acme/rocket-sled',
              'Bearer gho_fake-1',
              '',
            ),
          ],
        );
      });

      test('then GitHub holds the star.', () {
        expect(fake.stars, {'acme/rocket-sled'});
      });
    });
  });

  group(
    'Given gh\'s token moved to "gho_fake-2", which GitHub takes instead, since the client asked for it,',
    () {
      late FakeGitHub fake;
      late GitHubClient client;

      setUpAll(() async {
        fake = await FakeGitHub.start(token: 'gho_fake-1', login: 'octo-owner');
        final gh = await FakeGh.make(token: 'gho_fake-1');
        client = clientOf(fake, gh, now: () => clock, log: []);
        await client.login();
        await gh.setToken('gho_fake-2');
        fake.token = 'gho_fake-2';
      });

      group('when a new issue is posted,', () {
        setUpAll(() async {
          await client.post(issues, {
            'title': 'CI is flaky',
            'body': '',
          }, words: asWritten);
        });

        test(
          'then it goes again once, with the new token, after the 401.',
          () {
            expect(
              [
                for (final request in fake.requests)
                  if (request.method == 'POST')
                    request.headers['authorization'],
              ],
              ['Bearer gho_fake-1', 'Bearer gho_fake-2'],
            );
          },
        );

        test('then GitHub keeps one issue.', () {
          expect(fake.issues, hasLength(1));
        });
      });
    },
  );

  group('Given GitHub answering the next issue with 502,', () {
    late FakeGitHub fake;
    late GitHubClient client;

    setUpAll(() async {
      fake = await FakeGitHub.start(token: 'gho_fake-1', login: 'octo-owner');
      final gh = await FakeGh.make(token: 'gho_fake-1');
      client = clientOf(fake, gh, now: () => clock, log: []);
      fake.answerNext(
        502,
        path: issues,
        body: {'message': 'Server Error'},
      );
    });

    group('when a new issue is posted,', () {
      late GitHubException failure;

      setUpAll(() async {
        failure = await failureOf(
          client.post(issues, {
            'title': 'CI is flaky',
            'body': '',
          }, words: asWritten),
        );
      });

      test('then it fails as refused, with GitHub\'s status and reason.', () {
        expect(
          (failure.failure, failure.status, failure.message),
          (
            GitHubFailure.refused,
            502,
            'GitHub answered 502: Server Error',
          ),
        );
      });

      test('then it was sent once, never again.', () {
        expect(fake.requests, hasLength(1));
      });
    });
  });
}
