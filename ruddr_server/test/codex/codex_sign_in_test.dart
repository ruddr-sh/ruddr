import 'dart:io';

import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/login_folders.dart';
import 'package:ruddr_server/src/machine/login_shell.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:test/test.dart';

import '../agents/support/terminal_watch.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/sign_in_world.dart';
import '../machine/support/subscriptions.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/codex_homes.dart';
import 'support/profiled_machine.dart';

/// Codex's subscriptions signed in and removed from Ruddr (S572;
/// subscriptions.md, *Codex's subscriptions*): `codex login --device-auth`
/// runs in a home of the new subscription's own, and `codex logout` in
/// its home as it's removed, each through your login shell, which sets
/// that home again once your profile ran: a profile that exports
/// `CODEX_HOME`, as the owner's does, signs no other login in or out, and
/// Main's `auth.json` stays as it was (S572's ask, the coordinator's
/// answer 2). It's kept named by its account; one cancelled, or of an
/// account kept already, leaves no folder.
void main() {
  /// A stand-in Codex: its login writes a made-up `auth.json` where
  /// `CODEX_HOME` names, its logout removes it, and each notes its verb and
  /// `CODEX_HOME` in `$HOME/codex-notes`.
  const standIn = r'''#!/bin/sh
printf '%s %s\n' "$1" "$CODEX_HOME" >> "$HOME/codex-notes"
case "$1" in
  login) printf '{"made":"up"}' > "$CODEX_HOME/auth.json" ;;
  logout) rm -f "$CODEX_HOME/auth.json" ;;
esac
''';

  withServerpod('Codex\'s sign-ins and sign-outs', (builder, _) {
    group(
      'Given a profile that exports CODEX_HOME="\$HOME/.codex", Main\'s login there reading "main, made up", a stand-in Codex whose login writes auth.json where CODEX_HOME names and whose logout removes it, and Codex\'s account read reading a new login in as second@example.org,',
      () {
        late ProfiledMachine machine;
        late SignInWorld world;
        late Map<String, String> mainBefore;

        setUp(() async {
          machine = await ProfiledMachine.make(
            profile: 'export CODEX_HOME="\$HOME/.codex"',
            mainLogin: 'main, made up',
            codex: standIn,
          );
          await Directory('${machine.mainHome}/sessions').create();
          await File(
            '${machine.mainHome}/config.toml',
          ).writeAsString('model = "gpt-6-luna"\n');
          mainBefore = await snapshotOf(machine.mainHome);
          world = await SignInWorld.make();
          final accounts = ProviderAccounts(
            logouts: {
              AgentKind.codex: [...machine.shell.exec, 'codex', 'logout'],
            },
            homes: {AgentKind.codex: machine.mainHome},
            shell: machine.shell,
          );
          addTearDown(accounts.close);
          await world.serverStarts(
            await keptSubscriptions(
              builder,
              logins: world.folders,
              signOut: accounts.signOut,
            ),
            readsAs: 'second@example.org',
            paths: LaunchPaths(shell: machine.shell),
            homes: {AgentKind.codex: machine.mainHome},
          );
        });

        /// Opens a sign-in of Codex's, runs its terminal as hc runs it, and
        /// ends its program (mechanics only): its run's environment.
        Future<Map<String, String>> signsIn() async {
          final (:view, :address) = await world.opens(
            through: (view) => world.signIns.signIn(AgentKind.codex, view),
          );
          final run = world.runOf(address);
          await machine.runs(run);
          world.programEnds(address);
          await view.ended;
          return (run['env']! as Map).cast<String, String>();
        }

        group('when Codex signs a new subscription in,', () {
          late Map<String, String> env;
          late String folder;

          setUp(() async {
            env = await signsIn();
            folder = env['CODEX_HOME']!;
          });

          test(
            'then its login ran in the new subscription\'s home alone.',
            () {
              expect(machine.notes, ['login $folder']);
            },
          );

          test('then Main\'s login reads "main, made up" still.', () {
            expect(machine.mainLogin, 'main, made up');
          });

          test(
            'then second@example.org is kept, named by its account, its login the auth.json of its own home.',
            () {
              expect(
                [
                  for (final row in world.subscriptions.of(AgentKind.codex))
                    (row.name, row.loginFile),
                ],
                [('second@example.org', '$folder/auth.json')],
              );
            },
          );

          test('then its home is one of Codex\'s login folders.', () {
            expect(
              world.folders.holding(AgentKind.codex, '$folder/auth.json'),
              folder,
            );
          });
        });

        group('when Codex signs a new subscription in, and it\'s removed,', () {
          late String folder;

          setUp(() async {
            folder = (await signsIn())['CODEX_HOME']!;
            await world.subscriptions.remove(
              world.subscriptions.of(AgentKind.codex).single.id!,
            );
          });

          test(
            'then its sign-out ran in its own home alone, after its login.',
            () {
              expect(machine.notes, ['login $folder', 'logout $folder']);
            },
          );

          test('then Main\'s login reads "main, made up" still.', () {
            expect(machine.mainLogin, 'main, made up');
          });

          test('then its home is gone.', () {
            expect(Directory(folder).existsSync(), isFalse);
          });

          test(
            'then Main\'s home is as it was before all of it, to each entry\'s words.',
            () async {
              expect(await snapshotOf(machine.mainHome), mainBefore);
            },
          );
        });
      },
    );

    group(
      'Given Codex\'s account read reading a new login in as second@example.org, and Codex\'s Main home holding config.toml,',
      () {
        late SignInWorld world;
        late String main;

        setUp(() async {
          world = await SignInWorld.make();
          main = '${world.folder}/main-home';
          await Directory(main).create();
          await File('$main/config.toml').writeAsString('model = "o"\n');
          await world.serverStarts(
            await keptSubscriptions(builder, logins: world.folders),
            readsAs: 'second@example.org',
            homes: {AgentKind.codex: main},
          );
        });

        test(
          'when a sign-in of Codex\'s opens in a view, '
          'then hc runs `codex login --device-auth` through your login shell in its home, which it names in CODEX_HOME, set again after the profile, its databases Main\'s, labelled as a sign-in\'s and no chat\'s.',
          () async {
            final (view: _, :address) = await world.opens(
              through: (view) => world.signIns.signIn(AgentKind.codex, view),
            );
            final run = world.runOf(address);
            final folder = run['cwd']! as String;

            expect(
              [run['argv'], run['env'], run['labels']],
              [
                [
                  ...LoginShell.bash.keeping([
                    'CODEX_HOME',
                    'CODEX_SQLITE_HOME',
                  ]),
                  'codex',
                  'login',
                  '--device-auth',
                ],
                LoginShell.keptEnvironment({
                  'CODEX_HOME': folder,
                  'CODEX_SQLITE_HOME': main,
                }),
                {
                  'app': 'ruddr',
                  LaunchRecipe.signInLabel: folder.split('/').last,
                },
              ],
            );
          },
        );

        test(
          'when a sign-in of Codex\'s opens in a view, '
          'then its home links Main\'s config.toml, and its sessions, made in Main\'s home, before its login runs (S572\'s round 2).',
          () async {
            final (view: _, :address) = await world.opens(
              through: (view) => world.signIns.signIn(AgentKind.codex, view),
            );
            final folder = world.runOf(address)['cwd']! as String;

            expect(linksIn(folder), {
              'config.toml': '$main/config.toml',
              'sessions': '$main/sessions',
            });
          },
        );

        test(
          'when a sign-in of Codex\'s opens and its view closes while its program runs, as Cancel does, '
          'then no folder of Codex\'s stays, and nothing is kept.',
          () async {
            final (:view, address: _) = await world.opens(
              through: (view) => world.signIns.signIn(AgentKind.codex, view),
            );

            await view.close();
            await until(
              () =>
                  !Directory(world.folders.of(AgentKind.codex)).existsSync() ||
                  Directory(
                    world.folders.of(AgentKind.codex),
                  ).listSync().isEmpty,
              what: 'its folder gone',
            );

            expect(world.subscriptions.of(AgentKind.codex), isEmpty);
          },
        );
      },
    );

    group(
      'Given Codex\'s account read reading Main\'s login in as second@example.org, and a new one in as second@example.org too,',
      () {
        late SignInWorld world;
        late TerminalWatch view;
        late String address;

        setUp(() async {
          world = await SignInWorld.make();
          await world.serverStarts(
            await keptSubscriptions(builder, logins: world.folders),
            readsAs: 'second@example.org',
            mainReadsAs: 'second@example.org',
          );
          final opened = await world.opens(
            through: (view) => world.signIns.signIn(AgentKind.codex, view),
          );
          view = opened.view;
          address = opened.address;
          final home =
              (world.runOf(address)['env']! as Map)['CODEX_HOME'] as String;
          await File('$home/auth.json').writeAsString('{"made":"up"}');
        });

        test(
          'when its program ends, '
          'then nothing is kept, no folder of Codex\'s stays, and the sign-in says it\'s added already.',
          () async {
            world.programEnds(address);
            final ended = await view.ended;

            expect(
              [
                world.subscriptions.of(AgentKind.codex),
                Directory(world.folders.of(AgentKind.codex)).listSync(),
                '$ended',
              ],
              [
                isEmpty,
                isEmpty,
                contains('second@example.org is added already'),
              ],
            );
          },
        );
      },
    );

    group(
      'Given Codex\'s Second kept, its home among Codex\'s login folders gone, as a restore that left those folders out brings its row back with none, and a Codex whose sign-out fails with no home, as Codex\'s does,',
      () {
        late Subscriptions subscriptions;
        late String home;
        late List<String> log;

        setUp(() async {
          final folder = (await scratchFolder()).path;
          final main = '$folder/main';
          await Directory('$main/sessions').create(recursive: true);
          final logins = LoginFolders('$folder/logins');
          home = await logins.make(AgentKind.codex);
          log = [];
          // Codex 0.180's own words for a home that isn't there
          // (codex-rs utils/home-dir/src/lib.rs).
          final accounts = ProviderAccounts(
            logouts: {
              AgentKind.codex: [
                'sh',
                '-c',
                r'[ -d "$CODEX_HOME" ] || { printf "CODEX_HOME points to \"%s\", but that path does not exist" "$CODEX_HOME" >&2; exit 1; }',
              ],
            },
            homes: {AgentKind.codex: main},
            log: log.add,
          );
          addTearDown(accounts.close);
          subscriptions = await keptSubscriptions(
            builder,
            logins: logins,
            signOut: accounts.signOut,
            log: log,
          );
          await subscriptions.addLogin(
            AgentKind.codex,
            'Second',
            '$home/auth.json',
          );
          await logins.drop(home);
          log.clear();
        });

        group('when it\'s removed,', () {
          setUp(() async {
            await subscriptions.remove(
              subscriptions.of(AgentKind.codex).single.id!,
            );
          });

          test(
            'then no subscription of Codex\'s is kept (S572\'s round 2).',
            () {
              expect(subscriptions.of(AgentKind.codex), isEmpty);
            },
          );

          test(
            'then the log says it\'s removed, that its home is gone, and that Codex couldn\'t sign it out (S572\'s round 2, S802).',
            () {
              const gone = 'but that path does not exist';

              expect(log, [
                'subscription Second removed',
                '$home is gone: none of Main\'s home is linked in it',
                'Codex\'s account: CODEX_HOME points to "$home", $gone',
                'Second couldn\'t be signed out: '
                    'CODEX_HOME points to "$home", $gone',
              ]);
            },
          );
        });
      },
    );

    group(
      'Given a profile that exports CODEX_HOME="\$HOME/.codex", Main\'s login there reading "main, made up", a stand-in Codex whose login writes auth.json where CODEX_HOME names, Codex\'s account read reading a new login in as second@example.org, '
      'and Codex here, as its maker\'s installer adds it, its own login reading out (S580),',
      () {
        late ProfiledMachine machine;
        late SignInWorld world;

        setUp(() async {
          machine = await ProfiledMachine.make(
            profile: 'export CODEX_HOME="\$HOME/.codex"',
            mainLogin: 'main, made up',
            codex: standIn,
          );
          world = await SignInWorld.make();
          await world.serverStarts(
            await keptSubscriptions(builder, logins: world.folders),
            readsAs: 'second@example.org',
            paths: LaunchPaths(shell: machine.shell),
            homes: {AgentKind.codex: machine.mainHome},
            here: {AgentKind.codex},
          );
          await world.signIns.readOwn();
        });

        group(
          'when Codex signs second@example.org in as a subscription of its own, and then its own sign-in starts and its login runs,',
          () {
            late String second;

            setUp(() async {
              final (:view, :address) = await world.opens(
                through: (view) => world.signIns.signIn(AgentKind.codex, view),
              );
              final run = world.runOf(address);
              second = (run['env']! as Map)['CODEX_HOME'] as String;
              await machine.runs(run);
              world.programEnds(address);
              await view.ended;
              final answer = world.signIns.signInOwn(AgentKind.codex);
              await until(() => world.ran.length == 2, what: 'its own login');
              final own = world.ran.last;
              await machine.runs(world.runOf(own));
              await world.loginOpens(
                own,
                'https://auth.openai.com/oauth/authorize?made=up',
                door: 'BROWSER',
              );
              await answer;
            });

            test(
              'then the subscription\'s login ran in a home of its own, and Codex\'s own login in Main\'s.',
              () {
                expect(machine.notes, [
                  'login $second',
                  'login ${machine.mainHome}',
                ]);
              },
            );

            test(
              'then Main\'s login is the one Codex\'s own sign-in wrote.',
              () {
                expect(machine.mainLogin, '{"made":"up"}');
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
