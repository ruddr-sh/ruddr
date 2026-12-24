import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/machine/login_shell.dart';
import 'package:ruddr_server/src/machine/sign_ins.dart';
import 'package:test/test.dart';

import '../agents/support/login_homes.dart';
import '../support/executables.dart';

/// An agent's own sign-in runs its login through your login shell (S580;
/// SignIns.signInOwn), its own folder's `bin` first on PATH and `BROWSER`
/// set again once your profile ran, so the `xdg-open` there and that
/// `BROWSER`, Ruddr's browser, take the page in place of yours; and its
/// program is reached where the machine found it, though your profile
/// leaves that folder off PATH. bash, zsh and fish each in its own form,
/// each run where this machine has it, and skipped where it hasn't; every
/// home is a scratch one.
void main() {
  final bash = installedShell('bash');
  final zsh = installedShell('zsh');
  final fish = installedShell('fish');

  /// What an agent saw as a sign-in ran it through [shell], its profile
  /// in a scratch home putting a folder holding an `xdg-open` of its own
  /// at PATH's front and exporting [browser] as BROWSER, the sign-in's bin
  /// holding another, its browser [signInBrowser]: that bin's path, and
  /// what it saw (mechanics only).
  Future<(String, Launched)> signsInThrough(
    String shell, {
    required String browser,
    required String signInBrowser,
  }) async {
    final home = await LoginHome.create(
      shell,
      onPath: ['xdg-open'],
      exports: {'BROWSER': browser},
      variables: ['BROWSER'],
    );
    final bin = '${home.root}/sign-in/bin';
    writeExecutable('$bin/xdg-open', '#!/bin/sh\n');
    final launched = await home.run(
      [
        ...LoginShell.of(shell).withFirst(
          SignIns.binVariable,
          setting: {'BROWSER': SignIns.browserVariable},
        ),
        home.agent,
      ],
      {
        SignIns.binVariable: bin,
        SignIns.browserVariable: signInBrowser,
        'BROWSER': signInBrowser,
      },
    );
    return (bin, launched);
  }

  test(
    'Given bash as your login shell, its profile putting a folder holding an xdg-open of its own at PATH\'s front and exporting BROWSER=firefox, '
    'when an agent\'s own sign-in runs its login through it, its browser /srv/ruddr/hooks/sign-in-page.sh, '
    'then xdg-open and BROWSER are the sign-in\'s, its folder first on PATH, before the profile\'s.',
    () async {
      final (bin, launched) = await signsInThrough(
        bash!,
        browser: 'firefox',
        signInBrowser: '/srv/ruddr/hooks/sign-in-page.sh',
      );

      expect(
        (
          launched.found['xdg-open'],
          launched.variables['BROWSER'],
          launched.path.split(':').first,
        ),
        ('$bin/xdg-open', '/srv/ruddr/hooks/sign-in-page.sh', bin),
      );
    },
    skip: bash == null ? 'no bash here' : false,
  );

  test(
    'Given zsh as your login shell, its profile putting a folder holding an xdg-open of its own at PATH\'s front and exporting BROWSER=firefox, '
    'when an agent\'s own sign-in runs its login through it, its browser /srv/ruddr/hooks/sign-in-page.sh, '
    'then xdg-open and BROWSER are the sign-in\'s, its folder first on PATH, before the profile\'s.',
    () async {
      final (bin, launched) = await signsInThrough(
        zsh!,
        browser: 'firefox',
        signInBrowser: '/srv/ruddr/hooks/sign-in-page.sh',
      );

      expect(
        (
          launched.found['xdg-open'],
          launched.variables['BROWSER'],
          launched.path.split(':').first,
        ),
        ('$bin/xdg-open', '/srv/ruddr/hooks/sign-in-page.sh', bin),
      );
    },
    skip: zsh == null ? 'no zsh here' : false,
  );

  test(
    'Given fish as your login shell, its profile putting a folder holding an xdg-open of its own at PATH\'s front and exporting BROWSER=firefox, '
    'when an agent\'s own sign-in runs its login through it, its browser /srv/ruddr/hooks/sign-in-page.sh, '
    'then xdg-open and BROWSER are the sign-in\'s, its folder first on PATH, before the profile\'s.',
    () async {
      final (bin, launched) = await signsInThrough(
        fish!,
        browser: 'firefox',
        signInBrowser: '/srv/ruddr/hooks/sign-in-page.sh',
      );

      expect(
        (
          launched.found['xdg-open'],
          launched.variables['BROWSER'],
          launched.path.split(':').first,
        ),
        ('$bin/xdg-open', '/srv/ruddr/hooks/sign-in-page.sh', bin),
      );
    },
    skip: fish == null ? 'no fish here' : false,
  );

  test(
    'Given bash as your login shell, its profile leaving the folder claude was installed in off PATH, '
    'when an agent\'s own sign-in runs claude\'s login through it, given claude\'s full path as the machine found it, '
    'then claude runs from there, its folder at PATH\'s end.',
    () async {
      final home = await LoginHome.create(
        bash!,
        onPath: const [],
        agentOnPath: false,
      );
      final bin = '${home.root}/sign-in/bin';
      writeExecutable('$bin/xdg-open', '#!/bin/sh\n');

      final launched = await home.run(
        [
          ...LoginShell.of(bash).withFirst(
            SignIns.binVariable,
            setting: {'BROWSER': SignIns.browserVariable},
            reached: {'claude': LaunchPaths.programVariable},
          ),
          'claude',
          'auth',
          'login',
        ],
        {
          SignIns.binVariable: bin,
          SignIns.browserVariable: '/srv/ruddr/hooks/sign-in-page.sh',
          LaunchPaths.programVariable: home.agent,
        },
      );

      expect(
        [launched.args, launched.path.split(':').last],
        [
          ['auth', 'login'],
          '${home.root}/installed',
        ],
      );
    },
    skip: bash == null ? 'no bash here' : false,
  );
}
