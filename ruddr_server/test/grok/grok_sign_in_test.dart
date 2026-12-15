import 'dart:io';

import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/login_shell.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../agents/support/terminal_watch.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/sign_in_world.dart';
import '../machine/support/subscriptions.dart';
import '../support/sessions.dart';

/// A Grok subscription added by signing in to Grok from Ruddr (S351;
/// subscriptions.md, One machine for every agent): `grok login` runs in a
/// terminal the app shows you, with `GROK_AUTH_PATH` naming a new login
/// file in a folder of its own, and the subscription is kept with that
/// file once `grok whoami` reads it in. Until then nothing is kept, and a
/// sign-in left unfinished leaves no file behind: its whole folder goes,
/// its locks and its sign-in page with it (grok/c3).
void main() {
  /// [path]'s mode, as `ls` shows its permissions.
  String modeOf(String path) =>
      FileStat.statSync(path).modeString().substring(0, 9);

  withServerpod('Signing in to Grok from Ruddr', (builder, endpoints) {
    group(
      'Given the server\'s sign-ins, and whoami reading any login in,',
      () {
        late SignInWorld world;

        setUp(() async {
          world = await SignInWorld.make();
          await world.serverStarts(
            await keptSubscriptions(builder, logins: world.folders),
            readsIn: true,
          );
          RuddrServices.signIns = world.signIns;
          addTearDown(() => RuddrServices.signIns = null);
        });

        group(
          'when the app signs Grok\'s Second in through its endpoint, its login writes its file, and its program ends,',
          () {
            late TerminalWatch view;
            late Object? ended;

            setUp(() async {
              final opened = await world.opens(
                'Second',
                through: (view) => endpoints.machine.signIn(
                  asOwner(builder),
                  AgentKind.grok,
                  'Second',
                  view,
                ),
              );
              view = opened.view;
              await world.loginWrites(opened.address);
              world.programEnds(opened.address);
              ended = await view.ended;
            });

            test(
              'then the app gets its end, and the stream ends with no error.',
              () {
                expect(
                  [view.events.last.kind, ended],
                  [TerminalEventKind.ended, null],
                );
              },
            );

            test('then Second is kept.', () {
              expect(
                [
                  for (final row in world.subscriptions.of(AgentKind.grok))
                    row.name,
                ],
                ['Second'],
              );
            });
          },
        );
      },
    );

    group(
      'Given Grok\'s sign-in of Second open in a view, and whoami reading its login in,',
      () {
        late SignInWorld world;
        late TerminalWatch view;
        late String address;

        setUp(() async {
          world = await SignInWorld.make();
          await world.serverStarts(
            await keptSubscriptions(builder, logins: world.folders),
            readsIn: true,
          );
          final opened = await world.opens('Second');
          view = opened.view;
          address = opened.address;
        });

        group(
          'when its login writes its file, its locks and its sign-in page, and its program ends,',
          () {
            late Object? ended;
            late String login;

            setUp(() async {
              login = world.loginOf(address);
              await world.loginWrites(address);
              world.programEnds(address);
              ended = await view.ended;
            });

            test(
              'then the view gets its end, and the stream ends with no error.',
              () {
                expect(
                  [view.events.last.kind, ended],
                  [TerminalEventKind.ended, null],
                );
              },
            );

            test(
              'then Second is kept, its login file the one its terminal named.',
              () {
                expect(
                  [
                    for (final row in world.subscriptions.of(AgentKind.grok))
                      (row.name, row.loginFile),
                  ],
                  [('Second', login)],
                );
              },
            );

            test(
              'then its file is auth.json, in a folder of its own among Grok\'s.',
              () {
                final file = File(login);

                expect(
                  (
                    file.uri.pathSegments.last,
                    file.parent.parent.path,
                    world.folders.holding(AgentKind.grok, login),
                  ),
                  (
                    'auth.json',
                    world.folders.of(AgentKind.grok),
                    file.parent.path,
                  ),
                );
              },
            );

            test(
              'then its folder and its file are readable by you alone.',
              () {
                expect(
                  [modeOf(File(login).parent.path), modeOf(login)],
                  ['rwx------', 'rw-------'],
                );
              },
            );

            test(
              'then whoami read the file its terminal named, and none other.',
              () {
                expect(world.whoamiAsked, [login]);
              },
            );

            test('then its terminal is removed from hc.', () {
              expect(world.terminals.records.containsKey(address), isFalse);
            });

            test(
              'then its folder holds what Grok wrote, and nothing of Ruddr\'s.',
              () {
                expect(
                  [
                    for (final entry in Directory(
                      File(login).parent.path,
                    ).listSync())
                      entry.path.split('/').last,
                  ]..sort(),
                  [
                    'auth.json',
                    'auth.json.commit.lock',
                    'auth.json.lock',
                    'sign-in-page.json',
                  ],
                );
              },
            );
          },
        );

        group(
          'when its login writes its file, and its view closes while its program still runs,',
          () {
            late String login;

            setUp(() async {
              login = world.loginOf(address);
              await world.loginWrites(address);
              await view.close();
              await until(
                () => world.subscriptions.of(AgentKind.grok).isNotEmpty,
                what: 'Second kept',
              );
            });

            test('then Second is kept, with its file.', () {
              expect(
                [
                  for (final row in world.subscriptions.of(AgentKind.grok))
                    (row.name, row.loginFile),
                ],
                [('Second', login)],
              );
            });

            test(
              'then its program is stopped first, and its terminal removed.',
              () {
                expect(
                  world.callsOf(address),
                  containsAllInOrder(['terminal.kill', 'terminal.rm']),
                );
              },
            );
          },
        );

        group(
          'when its view closes before its login wrote anything, its sign-in left unfinished,',
          () {
            setUp(() async {
              await view.close();
              await until(
                () => !world.terminals.records.containsKey(address),
                what: 'its terminal removed',
              );
              await world.signIns.close();
            });

            test('then nothing is kept.', () {
              expect(world.subscriptions.of(AgentKind.grok), isEmpty);
            });

            test('then no folder of Grok\'s stays.', () {
              expect(world.grokFolders, isEmpty);
            });

            test('then its program is stopped, and its terminal removed.', () {
              expect(
                world.callsOf(address),
                containsAllInOrder(['terminal.kill', 'terminal.rm']),
              );
            });
          },
        );

        group(
          'when hc\'s connection drops while it waits for your browser login, and hc comes back with its terminal still live,',
          () {
            setUp(() async {
              await until(() => view.sizes.isNotEmpty, what: 'its view sized');
              await world.core.down();
              await view.ended;
              await world.core.listen();
              await until(() => world.gateway.synced, what: 'hc back');
              await until(
                () =>
                    !world.terminals.records.containsKey(address) &&
                    world.grokFolders.isEmpty,
                what: 'its terminal removed, and its folder after it',
              );
            });

            test('then its program is stopped, and its terminal removed.', () {
              expect(
                world.callsOf(address),
                containsAllInOrder(['terminal.kill', 'terminal.rm']),
              );
            });

            test('then nothing is kept, and no folder of Grok\'s stays.', () {
              expect(
                [world.subscriptions.of(AgentKind.grok), world.grokFolders],
                [isEmpty, isEmpty],
              );
            });
          },
        );

        test(
          'when another sign-in of Second opens, then it is refused, and hc runs no terminal for it.',
          () async {
            final second = TerminalWatch.sized(
              (view) => world.signIns.signIn(AgentKind.grok, 'Second', view),
            )..size(120, 40);
            addTearDown(second.close);

            final refused = await second.ended as AgentException?;

            expect(
              [
                refused?.kind,
                refused?.message,
                world.ran.length,
              ],
              [AgentErrorKind.invalid, 'Second is signing in already', 1],
            );
          },
        );
      },
    );

    group('Given whoami reading any login in,', () {
      late SignInWorld world;

      setUp(() async {
        world = await SignInWorld.make();
        await world.serverStarts(
          await keptSubscriptions(builder, logins: world.folders),
          readsIn: true,
        );
      });

      test(
        'when Grok\'s sign-in of Second opens in a view, '
        'then hc runs `grok login` through your login shell in its folder, naming its login file there, labelled as a sign-in\'s and no chat\'s.',
        () async {
          final (view: _, :address) = await world.opens('Second');
          final run = world.runOf(address);
          final folder = File(world.loginOf(address)).parent.path;

          expect(
            [run['argv'], run['cwd'], run['env'], run['labels']],
            [
              [...LoginShell.bash.exec, 'grok', 'login'],
              folder,
              {'GROK_AUTH_PATH': '$folder/auth.json'},
              {
                'app': 'ruddr',
                LaunchRecipe.signInLabel: folder.split('/').last,
              },
            ],
          );
        },
      );
    });

    group(
      'Given Grok\'s sign-in of Second open in a view, and whoami reading its login out,',
      () {
        late SignInWorld world;
        late TerminalWatch view;
        late String address;

        setUp(() async {
          world = await SignInWorld.make();
          await world.serverStarts(
            await keptSubscriptions(builder, logins: world.folders),
            readsIn: false,
          );
          final opened = await world.opens('Second');
          view = opened.view;
          address = opened.address;
        });

        group(
          'when its login writes its file, its locks and its sign-in page, and its program ends,',
          () {
            late Object? ended;

            setUp(() async {
              await world.loginWrites(address);
              world.programEnds(address);
              ended = await view.ended;
            });

            test(
              'then the stream ends refused: nothing was kept.',
              () {
                expect(
                  [
                    (ended! as AgentException).kind,
                    (ended! as AgentException).message,
                  ],
                  [
                    AgentErrorKind.invalid,
                    'Grok\'s sign-in didn\'t finish: nothing was kept',
                  ],
                );
              },
            );

            test('then nothing is kept.', () {
              expect(world.subscriptions.of(AgentKind.grok), isEmpty);
            });

            test(
              'then no folder of Grok\'s stays, its locks and sign-in page gone with its file.',
              () {
                expect(world.grokFolders, isEmpty);
              },
            );
          },
        );
      },
    );

    group('Given Grok\'s Second kept,', () {
      late SignInWorld world;

      setUp(() async {
        world = await SignInWorld.make();
        final subscriptions = await keptSubscriptions(
          builder,
          logins: world.folders,
        );
        await subscriptions.addLogin(
          AgentKind.grok,
          'Second',
          '${world.folder}/second/auth.json',
        );
        await world.serverStarts(subscriptions, readsIn: true);
      });

      test(
        'when a sign-in of "second" opens, then it is refused, and hc runs no terminal.',
        () async {
          final again = TerminalWatch.sized(
            (view) => world.signIns.signIn(AgentKind.grok, 'second', view),
          )..size(120, 40);
          addTearDown(again.close);

          final refused = await again.ended as AgentException?;

          expect(
            [
              refused?.kind,
              refused?.message,
              world.ran,
              world.grokFolders,
            ],
            [
              AgentErrorKind.invalid,
              'there is a subscription named second already',
              isEmpty,
              isEmpty,
            ],
          );
        },
      );
    });

    group(
      'Given Grok\'s Second signed in from Ruddr, its locks and its sign-in page beside its file,',
      () {
        late SignInWorld world;

        setUp(() async {
          world = await SignInWorld.make();
          await world.serverStarts(
            await keptSubscriptions(builder, logins: world.folders),
            readsIn: true,
          );
          final (:view, :address) = await world.opens('Second');
          await world.loginWrites(address);
          world.programEnds(address);
          await view.ended;
        });

        test(
          'when Second is removed, then its folder goes whole.',
          () async {
            final second = world.subscriptions.of(AgentKind.grok).single;

            await world.subscriptions.remove(second.id!);

            expect(world.grokFolders, isEmpty);
          },
        );
      },
    );
  });
}
