import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/github/github_client.dart';
import 'package:ruddr_server/src/github/pull_questions.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart';
import '../reviews/support/staged_reads.dart';
import '../support/github_stand_in.dart';
import '../team/support/team_support.dart' show gitRepository;
import 'support/fake_github.dart' show FakeGh, failureOf;

/// GitHub's stand-in on this machine, which a test's server reads in
/// GitHub's place once `RUDDR_GITHUB` names it as the server starts (S618):
/// a PR's review reads the PR from it, and its code from the bare
/// repository its answer names; an address elsewhere is refused, as gh's
/// token goes with every call.
void main() {
  withServerpod('GitHub\'s stand-in', (sessionBuilder, _) {
    group(
      'Given the PR acme/harbor#4, "Moor the boats", whose one commit changes line 2 of lib/moor.dart, on GitHub\'s stand-in, its code in the stand-in\'s bare repository, and the server started with RUDDR_GITHUB naming the stand-in and with the stand-in\'s gh,',
      () {
        late DecisionWorld world;

        setUpAll(() async {
          final standIn = await GitHubStandIn.start();
          addTearDown(standIn.close);
          final repository = await gitRepository(name: 'harbor');
          final main = await commitChanges(
            repository,
            'chore: Lay the harbor out',
            branch: 'main',
            at: '2026-12-23T08:00:00Z',
            files: {'lib/moor.dart': numberedLines(3)},
          );
          final moor = await commitChanges(
            repository,
            'feat: Moor the boats',
            branch: 'boats',
            at: '2026-12-23T09:00:00Z',
            files: {
              'lib/moor.dart': numberedLines(3, replaced: {2: 'moored 2'}),
            },
          );
          final bare = await standIn.bareOf('acme/harbor');
          await pushTo(repository, bare, main, 'refs/heads/main');
          await pushTo(repository, bare, moor, 'refs/pull/4/head');
          await standIn.put('/repos/acme/harbor/pulls/4', {
            'number': 4,
            'title': 'Moor the boats',
            'head': {
              'sha': moor,
              'ref': 'boats',
              'repo': {'clone_url': bare},
            },
            'base': {
              'sha': main,
              'ref': 'main',
              'repo': {'clone_url': bare},
            },
          });
          await standIn.put('/repos/acme/harbor/pulls/4/commits', []);
          final github = GitHubClient.started(
            standIn.environment,
            gh: standIn.gh,
            log: (_) {},
          )!;
          addTearDown(github.close);
          world = await DecisionWorld.start(sessionBuilder, github: github);
        });

        group(
          'when a coordinator\'s chat opens its review with `ruddr review open`, and the app reads it,',
          () {
            late ReviewView view;

            setUpAll(() async {
              final first = await world.coordinatorOf('desk');
              await world.reviews.openFor(
                first.token,
                'https://github.com/acme/harbor/pull/4',
              );
              final page = (await world.pageRowsOf(first)).single;
              view = await readWhole(
                world.reviews,
                page.id!,
                (await world.reviewViewing(page.id!)).first.view!,
              );
            });

            test(
              'then its change of lib/moor.dart is read from the bare repository, at both ends.',
              () {
                expect(
                  [
                    for (final file in view.files)
                      for (final change in file.changes)
                        for (final line in change.lines)
                          (
                            file.path,
                            line.kind,
                            line.oldLine,
                            line.newLine,
                            line.text,
                          ),
                  ],
                  [
                    ('lib/moor.dart', ReviewLineKind.context, 1, 1, 'line 1'),
                    (
                      'lib/moor.dart',
                      ReviewLineKind.removed,
                      2,
                      null,
                      'line 2',
                    ),
                    (
                      'lib/moor.dart',
                      ReviewLineKind.added,
                      null,
                      2,
                      'moored 2',
                    ),
                    ('lib/moor.dart', ReviewLineKind.context, 3, 3, 'line 3'),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);

  group(
    'Given GitHub\'s stand-in, holding the PR acme/harbor#4, and a server started with RUDDR_GITHUB naming it but with a gh whose token is another\'s, as the host\'s,',
    () {
      late GitHubClient github;

      setUp(() async {
        final standIn = await GitHubStandIn.start();
        addTearDown(standIn.close);
        await standIn.put('/repos/acme/harbor/pulls/4', {'number': 4});
        final gh = await FakeGh.make(token: 'gho_hosts_own');
        github = GitHubClient.started(
          standIn.environment,
          gh: gh.path,
          log: (_) {},
        )!;
        addTearDown(github.close);
      });

      test(
        'when the server reads the PR, '
        'then the read fails in words that say it asked another gh.',
        () async {
          final failure = await failureOf(
            github.read('/repos/acme/harbor/pulls/4'),
          );

          expect(
            (failure.failure, failure.message),
            (
              GitHubFailure.unauthorized,
              'GitHub refused gh\'s login (401 Bad credentials: not the '
                  'GitHub stand-in\'s token, so the server asked another gh '
                  'than the stand-in\'s): run `gh auth login`',
            ),
          );
        },
      );
    },
  );

  test(
    'Given GitHub\'s stand-in, whose open PRs of acme/harbor are #4, moved at 09:00 on 20 December, '
    'when the server asks GraphQL which PRs stand there, '
    'then the answer is #4, as REST\'s list has it (S842).',
    () async {
      final standIn = await GitHubStandIn.start();
      addTearDown(standIn.close);
      await standIn.put('/repos/acme/harbor/pulls', [
        {
          'number': 4,
          'state': 'open',
          'updated_at': '2026-12-20T09:00:00Z',
          'head': {'sha': 'a4'},
          'base': {
            'ref': 'main',
            'repo': {'clone_url': 'https://github.com/acme/harbor.git'},
          },
        },
      ]);
      final github = GitHubClient.started(
        standIn.environment,
        gh: standIn.gh,
        log: (_) {},
      )!;
      addTearDown(github.close);

      final answer = await github.graphql(
        standingPullsQuery,
        variables: {'owner': 'acme', 'name': 'harbor', 'after': null},
      );

      final standing = standingIn(answer)!.pulls;
      expect(
        [for (final MapEntry(:key, :value) in standing.entries) (key, value)],
        [
          (4, (updatedAt: '2026-12-20T09:00:00Z', head: 'a4')),
        ],
      );
    },
  );

  group(
    'Given RUDDR_GITHUB naming https://api.example.com, an address that isn\'t this machine\'s, '
    'when the server starts,',
    () {
      late List<String> log;
      late GitHubClient? github;

      setUpAll(() {
        log = [];
        github = GitHubClient.started(
          {'RUDDR_GITHUB': 'https://api.example.com'},
          gh: 'gh',
          log: log.add,
        );
      });

      test('then it reads no GitHub.', () {
        expect(github, isNull);
      });

      test('then its log says why.', () {
        expect(log, [
          'RUDDR_GITHUB names "https://api.example.com", not a stand-in on '
              'this machine (http://127.0.0.1:<port> or '
              'http://localhost:<port>): the server reads no GitHub',
        ]);
      });
    },
  );

  test(
    'Given RUDDR_GITHUB naming http://localhost:41234, '
    'when the server starts, '
    'then it reads GitHub\'s API there.',
    () {
      final github = GitHubClient.started(
        {'RUDDR_GITHUB': 'http://localhost:41234'},
        gh: 'gh',
        log: (_) {},
      )!;
      addTearDown(github.close);

      expect(github.api, Uri.parse('http://localhost:41234'));
    },
  );

  test(
    'Given no RUDDR_GITHUB, '
    'when the server starts, '
    'then it reads GitHub\'s own API.',
    () {
      final github = GitHubClient.started(
        const {},
        gh: 'gh',
        log: (_) {},
      )!;
      addTearDown(github.close);

      expect(github.api, Uri.https('api.github.com'));
    },
  );

  test(
    'Given GitHub\'s stand-in answering /user with the login octo-stand, and a proxy on this machine that the environment names in http_proxy and HTTP_PROXY, with no no_proxy, '
    'when a process started with RUDDR_GITHUB naming the stand-in reads your login with the stand-in\'s gh, '
    'then the stand-in answers it directly, and the proxy is asked nothing, as it would read gh\'s token over plain HTTP.',
    () async {
      final standIn = await GitHubStandIn.start();
      addTearDown(standIn.close);
      await standIn.put('/user', {'login': 'octo-stand'});
      final proxy = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => proxy.close(force: true));
      final proxied = <String>[];
      proxy.listen((request) {
        proxied.add('${request.uri}');
        request.response
          ..statusCode = HttpStatus.badGateway
          ..close();
      });
      final through = 'http://127.0.0.1:${proxy.port}';

      final read = await Process.start(
        Platform.resolvedExecutable,
        [
          '--packages=${Directory.current.path}/.dart_tool/package_config.json',
          'test/github/support/stand_in_login.dart',
          standIn.gh,
        ],
        environment: {
          ...standIn.environment,
          'http_proxy': through,
          'HTTP_PROXY': through,
        },
        includeParentEnvironment: false,
      );
      addTearDown(() async {
        read.kill();
        await read.exitCode;
      });
      // What it says alone, never its end: the spawner it asks gh through stays
      // up for the next run, and keeps it open (S867).
      final login = await read.stdout.transform(utf8.decoder).first;

      expect(
        (
          login: login,
          asked: standIn.asked.join(', '),
          proxied: proxied.join(', '),
        ),
        (login: 'octo-stand', asked: '/user', proxied: ''),
      );
    },
  );
}
