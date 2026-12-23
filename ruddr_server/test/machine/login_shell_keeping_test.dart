import 'package:ruddr_server/src/machine/login_shell.dart';
import 'package:test/test.dart';

import '../agents/support/login_homes.dart';

/// A login's variables set again after your profile (S572; the
/// coordinator's answer 2): a run on a subscription that is a login of its
/// own, as Codex's in its home, goes through your login shell, whose
/// profile may export the same variable, as the owner's exports
/// `CODEX_HOME="$HOME/.codex"`; the shell sets it again from its copy once
/// the profile ran, so the program runs on that login, never Main's, and
/// ends before the program starts when the copy is empty. bash, zsh and
/// fish each in their own form, each run where this machine has it and
/// skipped where it hasn't; every home a scratch one.
void main() {
  final bash = installedShell('bash');
  final zsh = installedShell('zsh');
  final fish = installedShell('fish');

  /// A run through [home]'s shell of its agent, keeping CODEX_HOME as
  /// [kept] (mechanics only): what the agent saw.
  Future<Launched> keeps(LoginHome home, String kept) => home.run(
    [
      ...LoginShell.of(home.shell).keeping(['CODEX_HOME']),
      home.agent,
      'login',
    ],
    LoginShell.keptEnvironment({'CODEX_HOME': kept}),
  );

  /// What [seen] names in CODEX_HOME and in its copy.
  Map<String, String?> homeOf(Launched seen) => {
    for (final name in ['CODEX_HOME', '${LoginShell.keptPrefix}CODEX_HOME'])
      name: seen.variables[name],
  };

  group(
    'Given bash as your login shell, its profile in a scratch home exporting CODEX_HOME as /srv/main/.codex,',
    () {
      late LoginHome home;

      setUpAll(() async {
        home = await LoginHome.create(
          bash!,
          onPath: const [],
          exports: {'CODEX_HOME': '/srv/main/.codex'},
          variables: ['CODEX_HOME', '${LoginShell.keptPrefix}CODEX_HOME'],
        );
      });

      test(
        'when a program runs through it keeping CODEX_HOME as /srv/second, '
        'then the program sees /srv/second, and no copy of it.',
        () async {
          final seen = await keeps(home, '/srv/second');

          expect(homeOf(seen), {
            'CODEX_HOME': '/srv/second',
            '${LoginShell.keptPrefix}CODEX_HOME': '',
          });
        },
      );

      test(
        'when a program runs through it keeping CODEX_HOME, its copy empty, '
        'then the program never runs, though the profile did.',
        () async {
          final seen = await keeps(home, '');

          expect([seen.args, seen.profile], [isEmpty, isNotEmpty]);
        },
      );
    },
    skip: bash == null ? 'bash isn\'t installed here' : false,
  );

  group(
    'Given zsh as your login shell, its profile in a scratch home exporting CODEX_HOME as /srv/main/.codex,',
    () {
      late LoginHome home;

      setUpAll(() async {
        home = await LoginHome.create(
          zsh!,
          onPath: const [],
          exports: {'CODEX_HOME': '/srv/main/.codex'},
          variables: ['CODEX_HOME', '${LoginShell.keptPrefix}CODEX_HOME'],
        );
      });

      test(
        'when a program runs through it keeping CODEX_HOME as /srv/second, '
        'then the program sees /srv/second, and no copy of it.',
        () async {
          final seen = await keeps(home, '/srv/second');

          expect(homeOf(seen), {
            'CODEX_HOME': '/srv/second',
            '${LoginShell.keptPrefix}CODEX_HOME': '',
          });
        },
      );

      test(
        'when a program runs through it keeping CODEX_HOME, its copy empty, '
        'then the program never runs, though the profile did.',
        () async {
          final seen = await keeps(home, '');

          expect([seen.args, seen.profile], [isEmpty, isNotEmpty]);
        },
      );
    },
    skip: zsh == null ? 'zsh isn\'t installed here' : false,
  );

  group(
    'Given fish as your login shell, its profile in a scratch home exporting CODEX_HOME as /srv/main/.codex,',
    () {
      late LoginHome home;

      setUpAll(() async {
        home = await LoginHome.create(
          fish!,
          onPath: const [],
          exports: {'CODEX_HOME': '/srv/main/.codex'},
          variables: ['CODEX_HOME', '${LoginShell.keptPrefix}CODEX_HOME'],
        );
      });

      test(
        'when a program runs through it keeping CODEX_HOME as /srv/second, '
        'then the program sees /srv/second, and no copy of it.',
        () async {
          final seen = await keeps(home, '/srv/second');

          expect(homeOf(seen), {
            'CODEX_HOME': '/srv/second',
            '${LoginShell.keptPrefix}CODEX_HOME': '',
          });
        },
      );

      test(
        'when a program runs through it keeping CODEX_HOME, its copy empty, '
        'then the program never runs, though the profile did.',
        () async {
          final seen = await keeps(home, '');

          expect([seen.args, seen.profile], [isEmpty, isNotEmpty]);
        },
      );
    },
    skip: fish == null ? 'fish isn\'t installed here' : false,
  );
}
