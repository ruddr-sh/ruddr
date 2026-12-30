import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/github/github_client.dart';
import 'package:test/test.dart';

import 'support/fake_github.dart';

/// A file GitHub keeps beside its API, as a job's log (S970): it answers with
/// where the file is, on another machine, by an address that opens it to
/// whoever has it. Against a fake GitHub with made-up content.
void main() {
  const path = '/repos/acme/rocket-sled/actions/jobs/7/logs';
  const file =
      '${FakeGitHub.logFiles}repos/acme/rocket-sled/actions/jobs/7/logs'
      '?sig=made-up-signature';

  late FakeGitHub fake;
  late FakeGh gh;
  late List<String> log;
  late GitHubClient client;

  setUp(() async {
    fake = await FakeGitHub.start(token: 'gho_fake-1', login: 'octo-owner');
    gh = await FakeGh.make(token: 'gho_fake-1');
    log = [];
    client = clientOf(
      fake,
      gh,
      now: () => DateTime.utc(2026, 11, 10, 21),
      log: log,
    );
  });

  /// The text of the log, opened and read whole.
  Future<String> read() async => utf8.decodeStream(await client.open(path));

  group('Given job 7\'s log on GitHub, "The sled ran.",', () {
    setUp(() {
      fake.putLog(path, 'The sled ran.\n');
    });

    test(
      'when it\'s read, '
      'then it comes whole, for one call of the hour.',
      () async {
        final text = await read();

        expect((text, fake.limit - fake.remaining), ('The sled ran.\n', 1));
      },
    );

    test(
      'when it\'s read, '
      'then the address of its file gets no token.',
      () async {
        await read();

        expect(
          [
            for (final request in fake.filesReadOf(path))
              request.headers.containsKey('authorization'),
          ],
          [false],
        );
      },
    );

    test(
      'when it\'s read once gh has a new token, and GitHub takes no other, '
      'then it comes whole.',
      () async {
        await client.login();
        fake.token = 'gho_fake-2';
        await gh.setToken('gho_fake-2');

        expect(await read(), 'The sled ran.\n');
      },
    );

    group('when it\'s read, and its file can\'t be reached,', () {
      late GitHubException failure;

      setUp(() async {
        fake.loseNextAnswer(file, taken: false);
        failure = await failureOf(read());
      });

      test('then it fails as out of reach.', () {
        expect(failure.failure, GitHubFailure.unreachable);
      });

      test(
        'then neither the failure nor the log has the file\'s address.',
        () {
          expect(
            [failure.message, ...log].join('\n'),
            isNot(contains('made-up-signature')),
          );
        },
      );
    });
  });

  test(
    'Given job 7\'s log, which GitHub names a broken address for, '
    'when it\'s read, '
    'then it\'s refused, and neither that nor the log has the address.',
    () async {
      fake.answerNext(
        HttpStatus.found,
        path: path,
        headers: {'location': 'https://[storage/7?sig=made-up-signature'},
      );

      final failure = await failureOf(read());

      expect(
        (
          failure.failure,
          [failure, ...log].join('\n').contains('made-up-signature'),
        ),
        (GitHubFailure.refused, false),
      );
    },
  );

  test(
    'Given job 7\'s log, which GitHub deleted, '
    'when it\'s read, '
    'then it\'s refused with GitHub\'s 410.',
    () async {
      fake.deleteLog(path);

      final failure = await failureOf(read());

      expect(
        (failure.failure, failure.status),
        (GitHubFailure.refused, HttpStatus.gone),
      );
    },
  );
}
