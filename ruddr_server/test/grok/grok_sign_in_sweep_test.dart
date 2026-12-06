import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/sign_in_world.dart';
import '../machine/support/subscriptions.dart';

/// What a sign-in of Grok's a stopped server left (S351): as the server
/// starts again, once it read the subscriptions, each folder of Grok's that
/// none of them holds goes, never one by a link; and a terminal a sign-in
/// recorded is stopped and removed, the one at its address that hc made
/// when its record says, never another by its name or its command. With
/// none kept, only a folder whose sign-in is recorded goes, the first
/// sign-in's. A read that failed removes nothing.
void main() {
  /// The `grok login` a sign-in runs, through the login shell.
  const grokLogin = ['/bin/bash', '-lic', r'exec "$0" "$@"', 'grok', 'login'];

  /// When hc made the sign-in's terminal: 08:00.
  final eight = DateTime.utc(2026, 12, 6, 8).millisecondsSinceEpoch;

  /// Writes a login, its locks and its sign-in page in [folder], made up,
  /// as `grok login` leaves them (grok/c3).
  Future<void> loginIn(String folder) async {
    await File('$folder/auth.json').writeAsString('{"made":"up"}');
    await File('$folder/auth.json.lock').writeAsString('{"pid":4242}');
    await File('$folder/sign-in-page.json').writeAsString('{"page":"up"}');
  }

  withServerpod('A sign-in a stop left', (builder, _) {
    group(
      'Given a sign-in\'s folder a server before left, its login written in it, and subscriptions that can\'t be read,',
      () {
        late SignInWorld world;
        late String left;
        late Subscriptions away;

        setUp(() async {
          world = await SignInWorld.make();
          left = await world.folders.make(AgentKind.grok);
          await loginIn(left);
          away = Subscriptions(
            withSession: <T>(Future<T> Function(Session session) action) =>
                throw StateError('the database is away'),
            logins: world.folders,
          );
          try {
            await away.start();
          } on StateError catch (error) {
            // The read failed, as the server's start sees it.
            if (error.message != 'the database is away') rethrow;
          }
        });

        test(
          'when the server starts, then the folder stays, its login in it, its subscriptions unread.',
          () async {
            await world.serverStarts(away, readsIn: true);

            expect(
              [
                away.read,
                world.grokFolders,
                File('$left/auth.json').existsSync(),
              ],
              [
                false,
                [left],
                true,
              ],
            );
          },
        );
      },
    );

    group(
      'Given no subscription kept, the first sign-in\'s folder a server before left, its login written in it, recording t41, made at 08:00, '
      'and hc holding t41, made at 08:00, running `grok login`, labelled as that sign-in\'s,',
      () {
        late SignInWorld world;
        late String left;

        setUp(() async {
          world = await SignInWorld.make();
          left = await world.folders.make(AgentKind.grok);
          await loginIn(left);
          world.leftRunning(
            't41',
            argv: grokLogin,
            labels: {
              'app': 'ruddr',
              LaunchRecipe.signInLabel: left.split('/').last,
            },
            createdMs: eight,
          );
          await world.folders.record(
            left,
            HcTerminal.fromJson(world.terminals.records['t41']!),
          );
        });

        group('when the server starts,', () {
          setUp(() async {
            await world.serverStarts(
              await keptSubscriptions(builder, logins: world.folders),
              readsIn: true,
            );
            await until(
              () => !world.grokFolders.contains(left),
              what: 'the folder gone',
            );
          });

          test('then t41 is stopped and removed.', () {
            expect(
              world.callsOf('t41'),
              containsAllInOrder(['terminal.kill', 'terminal.rm']),
            );
          });

          test('then no folder of Grok\'s stays, nor its login.', () {
            expect(
              [world.grokFolders, File('$left/auth.json').existsSync()],
              [isEmpty, false],
            );
          });
        });
      },
    );

    group(
      'Given no subscription kept, and a folder of Grok\'s a server before left with no sign-in recorded in it, its login written in it,',
      () {
        late SignInWorld world;
        late String left;

        setUp(() async {
          world = await SignInWorld.make();
          left = await world.folders.make(AgentKind.grok);
          await loginIn(left);
        });

        test(
          'when the server starts, then the folder stays, its login in it.',
          () async {
            await world.serverStarts(
              await keptSubscriptions(builder, logins: world.folders),
              readsIn: true,
            );

            expect(
              [world.grokFolders, File('$left/auth.json').existsSync()],
              [
                [left],
                true,
              ],
            );
          },
        );
      },
    );

    group(
      'Given Grok\'s Second kept in a folder of its own, a sign-in\'s folder a server before left with no record of its terminal, '
      'and a link named as a sign-in\'s folder, leading to a folder outside that holds a login,',
      () {
        late SignInWorld world;
        late String second;
        late String left;
        late String link;
        late String outside;

        setUp(() async {
          world = await SignInWorld.make();
          second = await world.folders.make(AgentKind.grok);
          await loginIn(second);
          await (await keptSubscriptions(
            builder,
            logins: world.folders,
          )).addLogin(AgentKind.grok, 'Second', '$second/auth.json');
          left = await world.folders.make(AgentKind.grok);
          await loginIn(left);
          outside = '${world.folder}/outside';
          await Directory(outside).create();
          await loginIn(outside);
          link = '${world.folders.of(AgentKind.grok)}/00000000000000aa';
          await Link(link).create(outside);
        });

        group('when the server starts,', () {
          setUp(() async {
            await world.serverStarts(
              await keptAgain(builder, logins: world.folders),
              readsIn: true,
            );
          });

          test(
            'then the folder no subscription holds is gone, and Second\'s and the link stay.',
            () {
              expect(world.grokFolders, [link, second]..sort());
            },
          );

          test('then Second\'s login is still in its folder.', () {
            expect(File('$second/auth.json').existsSync(), isTrue);
          });

          test(
            'then the folder the link leads to still holds its login, its locks and its sign-in page.',
            () {
              expect(
                [
                  for (final entry in Directory(outside).listSync())
                    entry.path.split('/').last,
                ]..sort(),
                ['auth.json', 'auth.json.lock', 'sign-in-page.json'],
              );
            },
          );
        });
      },
    );

    group(
      'Given Grok\'s Second kept, and a sign-in\'s folder a server before left recording t41, made at 08:00, '
      'and hc holding t41, made at 08:00, running `grok login`, labelled as that sign-in\'s, '
      'and t42, a `grok login` you run in a terminal of your own, '
      'and t43, a `grok login` labelled as that sign-in\'s that no record names,',
      () {
        late SignInWorld world;
        late String left;

        setUp(() async {
          world = await SignInWorld.make();
          final second = await world.folders.make(AgentKind.grok);
          await (await keptSubscriptions(
            builder,
            logins: world.folders,
          )).addLogin(AgentKind.grok, 'Second', '$second/auth.json');
          left = await world.folders.make(AgentKind.grok);
          world.leftRunning(
            't41',
            argv: grokLogin,
            labels: {
              'app': 'ruddr',
              LaunchRecipe.signInLabel: left.split('/').last,
            },
            createdMs: eight,
          );
          await world.folders.record(
            left,
            HcTerminal.fromJson(world.terminals.records['t41']!),
          );
          world.leftRunning(
            't42',
            argv: ['grok', 'login'],
            labels: {'app': 'ruddr'},
            createdMs: eight,
          );
          world.leftRunning(
            't43',
            argv: grokLogin,
            labels: {
              'app': 'ruddr',
              LaunchRecipe.signInLabel: left.split('/').last,
            },
            createdMs: eight,
          );
        });

        group('when the server starts,', () {
          setUp(() async {
            await world.serverStarts(
              await keptAgain(builder, logins: world.folders),
              readsIn: true,
            );
            await until(
              () => !world.grokFolders.contains(left),
              what: 'the folder gone',
            );
          });

          test('then t41 is stopped and removed.', () {
            expect(
              world.callsOf('t41'),
              containsAllInOrder(['terminal.kill', 'terminal.rm']),
            );
          });

          test('then t42 is left running: hc was asked nothing of it.', () {
            expect(
              [world.callsOf('t42'), world.terminals.records['t42']?['state']],
              [isEmpty, 'live'],
            );
          });

          test('then t43 is left running: hc was asked nothing of it.', () {
            expect(
              [world.callsOf('t43'), world.terminals.records['t43']?['state']],
              [isEmpty, 'live'],
            );
          });

          test('then the folder no subscription holds is gone.', () {
            expect(world.grokFolders, isNot(contains(left)));
          });
        });
      },
    );

    group(
      'Given Grok\'s Second kept, a sign-in\'s folder a server before left recording t41, made at 08:00, '
      'and hc holding another t41, made at 09:00, running `grok login`,',
      () {
        late SignInWorld world;
        late String left;

        setUp(() async {
          world = await SignInWorld.make();
          final second = await world.folders.make(AgentKind.grok);
          await (await keptSubscriptions(
            builder,
            logins: world.folders,
          )).addLogin(AgentKind.grok, 'Second', '$second/auth.json');
          left = await world.folders.make(AgentKind.grok);
          world.leftRunning(
            't41',
            argv: grokLogin,
            labels: {'app': 'ruddr'},
            createdMs: eight,
          );
          await world.folders.record(
            left,
            HcTerminal.fromJson(world.terminals.records['t41']!),
          );
          world.leftRunning(
            't41',
            argv: grokLogin,
            labels: {'app': 'ruddr'},
            createdMs: eight + const Duration(hours: 1).inMilliseconds,
          );
        });

        group('when the server starts,', () {
          setUp(() async {
            await world.serverStarts(
              await keptAgain(builder, logins: world.folders),
              readsIn: true,
            );
            await until(
              () => !world.grokFolders.contains(left),
              what: 'the folder gone',
            );
          });

          test('then t41 is left running: hc was asked nothing of it.', () {
            expect(
              [world.callsOf('t41'), world.terminals.records['t41']?['state']],
              [isEmpty, 'live'],
            );
          });

          test('then the folder no subscription holds is gone.', () {
            expect(world.grokFolders, isNot(contains(left)));
          });
        });
      },
    );
  });
}
