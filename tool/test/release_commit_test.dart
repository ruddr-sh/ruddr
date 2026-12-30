import 'dart:io';

import 'package:test/test.dart';

import 'support/stand_in_github.dart';

/// The commits a release is built from (S586; tool/ci/release_commit.sh):
/// `main`'s alone, the release's own, once every check passed on that very
/// commit.
void main() {
  group("Given main's commit that cuts 1.1.0, every check passed on it,", () {
    late StandInGitHub github;
    late String checkout;

    setUp(() async {
      github = await StandInGitHub.make();
      github.listRun(
        '40',
        workflow: 'ci.yml',
        commit: _commit,
        event: 'workflow_dispatch',
        status: 'success',
      );
      checkout = await _checkout(
        changelog: '# Changelog\n\n## 1.1.0\n\n## 1.0.0-9\n',
      );
    });

    test('when 1.1.0 is started on it, '
        'then it goes on.', () async {
      final result = await _started(
        github,
        ref: 'refs/heads/main',
        rehearsal: false,
        version: '1.1.0',
        checkout: checkout,
      );

      expect(
        [result.exitCode, result.stdout],
        [0, 'Every check passed on $_commit, in run 40\n'],
      );
    });

    test('when 1.2.0 is started on it, '
        'then it ends there, naming both versions.', () async {
      final result = await _started(
        github,
        ref: 'refs/heads/main',
        rehearsal: false,
        version: '1.2.0',
        checkout: checkout,
      );

      expect(
        [result.exitCode, result.stderr],
        [1, _anotherVersion(top: '1.1.0', asked: '1.2.0')],
      );
    });
  });

  group(
    "Given main's commit of the install 1.1.1-1, over the release 1.1.0, every check passed on it,",
    () {
      late StandInGitHub github;
      late String checkout;

      setUp(() async {
        github = await StandInGitHub.make();
        github.listRun(
          '40',
          workflow: 'ci.yml',
          commit: _commit,
          event: 'workflow_dispatch',
          status: 'success',
        );
        checkout = await _checkout(
          changelog: '# Changelog\n\n## 1.1.1-1\n\n## 1.1.0\n',
        );
      });

      test('when 1.1.0 is started on it, '
          'then it ends there, naming both versions.', () async {
        final result = await _started(
          github,
          ref: 'refs/heads/main',
          rehearsal: false,
          version: '1.1.0',
          checkout: checkout,
        );

        expect(
          [result.exitCode, result.stderr],
          [1, _anotherVersion(top: '1.1.1-1', asked: '1.1.0')],
        );
      });

      test('when a run of no release is started on it, '
          'then it goes on.', () async {
        final result = await _started(
          github,
          ref: 'refs/heads/main',
          rehearsal: false,
          version: '',
          checkout: checkout,
        );

        expect(
          [result.exitCode, result.stdout],
          [0, 'Every check passed on $_commit, in run 40\n'],
        );
      });
    },
  );

  test('Given a commit of main on which a run of every check passed, '
      'when a release is started on it, '
      'then it goes on.', () async {
    final github = await StandInGitHub.make();
    github.listRun(
      '40',
      workflow: 'ci.yml',
      commit: _commit,
      event: 'workflow_dispatch',
      status: 'success',
    );

    final result = await _started(
      github,
      ref: 'refs/heads/main',
      rehearsal: false,
    );

    expect(
      [result.exitCode, result.stdout],
      [0, 'Every check passed on $_commit, in run 40\n'],
    );
  });

  test("Given a commit of main on which only a pull request's checks passed, "
      'when a release is started on it, '
      'then it ends there, with the command that runs every check.', () async {
    final github = await StandInGitHub.make();
    github.listRun(
      '40',
      workflow: 'ci.yml',
      commit: _commit,
      event: 'pull_request',
      status: 'success',
    );

    final result = await _started(
      github,
      ref: 'refs/heads/main',
      rehearsal: false,
    );

    expect([result.exitCode, result.stderr], [1, _noRun]);
  });

  test('Given a commit of main on which the run of every check failed, '
      'when a release is started on it, '
      'then it ends there, with the command that runs every check.', () async {
    final github = await StandInGitHub.make();
    github.listRun(
      '40',
      workflow: 'ci.yml',
      commit: _commit,
      event: 'workflow_dispatch',
      status: 'failure',
    );

    final result = await _started(
      github,
      ref: 'refs/heads/main',
      rehearsal: false,
    );

    expect([result.exitCode, result.stderr], [1, _noRun]);
  });

  test('Given a commit of main on which a PC of ours says every check passed, '
      'when a release is started on it, '
      'then it goes on.', () async {
    final github = await StandInGitHub.make();
    github.tellStatus(
      _commit,
      context: 'every-check',
      state: 'success',
      description: '12,410 tests',
    );

    final result = await _started(
      github,
      ref: 'refs/heads/main',
      rehearsal: false,
    );

    expect(
      [result.exitCode, result.stdout],
      [0, 'Every check passed on $_commit, on a PC of ours: 12,410 tests\n'],
    );
  });

  test('Given a commit of main on which a PC of ours says a check failed, '
      'when a release is started on it, '
      'then it ends there, with what the PC says.', () async {
    final github = await StandInGitHub.make();
    github.tellStatus(
      _commit,
      context: 'every-check',
      state: 'failure',
      description: '1 of 12,410 tests failed',
    );

    final result = await _started(
      github,
      ref: 'refs/heads/main',
      rehearsal: false,
    );

    expect(
      [result.exitCode, result.stderr],
      [1, _notPassed('failure: 1 of 12,410 tests failed')],
    );
  });

  test('Given a commit of main on which a PC of ours still runs every check, '
      'when a release is started on it, '
      'then it ends there, with what the PC says.', () async {
    final github = await StandInGitHub.make();
    github.tellStatus(
      _commit,
      context: 'every-check',
      state: 'pending',
      description: '3,120 tests so far',
    );

    final result = await _started(
      github,
      ref: 'refs/heads/main',
      rehearsal: false,
    );

    expect(
      [result.exitCode, result.stderr],
      [1, _notPassed('pending: 3,120 tests so far')],
    );
  });

  test('Given a commit of main on which a run of every check passed, '
      'and a PC of ours says a check failed, '
      'when a release is started on it, '
      'then it ends there, with what the PC says.', () async {
    final github = await StandInGitHub.make();
    github.listRun(
      '40',
      workflow: 'ci.yml',
      commit: _commit,
      event: 'workflow_dispatch',
      status: 'success',
    );
    github.tellStatus(
      _commit,
      context: 'every-check',
      state: 'failure',
      description: '1 of 12,410 tests failed',
    );

    final result = await _started(
      github,
      ref: 'refs/heads/main',
      rehearsal: false,
    );

    expect(
      [result.exitCode, result.stderr],
      [1, _notPassed('failure: 1 of 12,410 tests failed')],
    );
  });

  test('Given a commit of main on which a run of every check passed, '
      "and GitHub, which can't give what else it was told of it, "
      'when a release is started on it, '
      'then it ends there, as that may be a failure.', () async {
    final github = await StandInGitHub.make();
    github.listRun(
      '40',
      workflow: 'ci.yml',
      commit: _commit,
      event: 'workflow_dispatch',
      status: 'success',
    );
    github.refuseStatus(_commit);

    final result = await _started(
      github,
      ref: 'refs/heads/main',
      rehearsal: false,
    );

    expect(
      [result.exitCode, result.stderr],
      [
        1,
        'gh: Resource not accessible by integration (HTTP 403)\n'
            "release_commit.sh: GitHub didn't say what it was told of the "
            'checks on $_commit, so nothing says they passed. Start this '
            'again once it does.\n',
      ],
    );
  });

  test(
    'Given a commit of main that a PC of ours told only what its land checked, '
    'when a release is started on it, '
    'then it ends there, with the command that runs every check.',
    () async {
      final github = await StandInGitHub.make();
      github.tellStatus(
        _commit,
        context: 'checks',
        state: 'success',
        description: '310 tests',
      );

      final result = await _started(
        github,
        ref: 'refs/heads/main',
        rehearsal: false,
      );

      expect([result.exitCode, result.stderr], [1, _noRun]);
    },
  );

  test('Given a commit of main on which no run of every check passed, '
      "when a night's rehearsal starts on it, "
      'then it goes on.', () async {
    final github = await StandInGitHub.make();

    final result = await _started(
      github,
      ref: 'refs/heads/main',
      rehearsal: true,
    );

    expect(
      [result.exitCode, result.stdout],
      [0, "A night's rehearsal, on $_commit\n"],
    );
  });

  test('Given a branch on whose commit a run of every check passed, '
      'when a release is started on it, '
      "then it ends there, as it isn't main.", () async {
    final github = await StandInGitHub.make();
    github.listRun(
      '40',
      workflow: 'ci.yml',
      commit: _commit,
      event: 'workflow_dispatch',
      status: 'success',
    );

    final result = await _started(
      github,
      ref: 'refs/heads/atlas',
      rehearsal: false,
    );

    expect(
      [result.exitCode, result.stderr],
      [
        1,
        'release_commit.sh: a release is built from main, not from '
            'refs/heads/atlas\n',
      ],
    );
  });
}

const _commit = '1a2b3c4d5e6f7a8b9c0d1e2f3a4b5c6d7e8f9a0b';

const _noRun =
    'release_commit.sh: no run of every check has passed on $_commit. Start '
    'one, and this one again once it passes:\n'
    '  gh workflow run ci.yml --ref main\n';

/// What it says on [_commit], of which the PC that runs every check says
/// [told].
String _notPassed(String told) =>
    "release_commit.sh: every check hasn't passed on $_commit, as the PC that "
    'runs them says: $told\n';

/// What it says on [_commit], whose changelog has [top] on top, of a run
/// [asked] for another.
String _anotherVersion({required String top, required String asked}) =>
    'release_commit.sh: $_commit is $top, not $asked, so no draft could be '
    'made of what it builds. A release is built from the commit that cuts it, '
    'before another version lands on main.\n';

/// Makes a checkout holding [changelog], with the script and what it runs by.
Future<String> _checkout({required String changelog}) async {
  final root = await Directory.systemTemp.createTemp('release-commit-');
  addTearDown(() => root.delete(recursive: true));
  for (final path in [
    'tool/ci/release_commit.sh',
    'ruddr_flutter/tool/release_steps.sh',
  ]) {
    await File('${root.path}/$path').parent.create(recursive: true);
    // With its mode, as the workflow runs it by its path.
    await File('../$path').copy('${root.path}/$path');
  }
  await File('${root.path}/CHANGELOG.md').writeAsString(changelog);
  return root.path;
}

/// Runs the script as release.yml's run does, started on [_commit] of [ref],
/// as a night's [rehearsal] or a release's, for [version] or, with none, for
/// no release; in [checkout], or this one.
Future<ProcessResult> _started(
  StandInGitHub github, {
  required String ref,
  required bool rehearsal,
  String version = '',
  String checkout = '..',
}) => Process.run(
  '$checkout/tool/ci/release_commit.sh',
  const [],
  environment: {
    'PATH': '${github.folder}:/usr/bin:/bin',
    'GH_REPO': 'ruddr-sh/ruddr',
    'REHEARSAL': '$rehearsal',
    'RUDDR_RELEASE': version,
    'GITHUB_REF': ref,
    'GITHUB_SHA': _commit,
  },
  includeParentEnvironment: false,
);
