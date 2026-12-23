import 'dart:async';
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
/// subscriptions.md, One machine for every agent, and Grok's
/// subscriptions): `grok login --device-auth` runs in a terminal the app
/// shows you (grok-subs/p1 A), with `GROK_AUTH_PATH` naming a new login
/// file in a folder of its own, and the subscription is kept with that
/// file once `grok whoami` reads it in, named by the account it reads, as
/// nothing is asked (S411; grok-subs/p2 A). Until then nothing is kept, and
/// a sign-in left unfinished, or one of an account kept already, leaves
/// no file behind: its whole folder goes, its locks and its sign-in page
/// with it (grok/c3).
void main() {
  /// [path]'s mode, as `ls` shows its permissions.
  String modeOf(String path) =>
      FileStat.statSync(path).modeString().substring(0, 9);

  withServerpod('Signing in to Grok from Ruddr', (builder, endpoints) {
    group(
      'Given the server\'s sign-ins, and whoami reading a new login in as second@example.org,',
      () {
        late SignInWorld world;

        setUp(() async {
          world = await SignInWorld.make();
          await world.serverStarts(
            await keptSubscriptions(builder, logins: world.folders),
            readsAs: 'second@example.org',
          );
          RuddrServices.signIns = world.signIns;
          addTearDown(() => RuddrServices.signIns = null);
        });

        test(
          'when a sign-in of Grok\'s opens in a view of 45 × 30, a phone\'s, and hc tells its size, '
          'then its view is never told it\'s narrow, as no reader of the agents\' watches it.',
          () async {
            world.hcTellsSize(45, 30);
            final view = (await world.opens(cols: 45, rows: 30)).view;
            await until(
              () => view.sizes.contains((45, 30)),
              what: 'the terminal at the view\'s size',
            );

            expect(
              {
                for (final event in view.events)
                  if (event.kind == TerminalEventKind.size) event.narrow,
              },
              {false},
            );
          },
        );

        group(
          'when the app signs one of Grok\'s in through its endpoint, its login writes its file, and its program ends,',
          () {
            late TerminalWatch view;
            late Object? ended;

            setUp(() async {
              final opened = await world.opens(
                through: (view) => endpoints.machine.signInSubscription(
                  asOwner(builder),
                  AgentKind.grok,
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

            test(
              'then it\'s kept, named second@example.org by its account (grok-subs/p2 A).',
              () {
                expect(
                  [
                    for (final row in world.subscriptions.of(AgentKind.grok))
                      row.name,
                  ],
                  ['second@example.org'],
                );
              },
            );
          },
        );

        test(
          'when an app signs one of Grok\'s in through S351\'s call, naming it Second, its login writes its file, and its program ends, '
          'then it\'s kept, named second@example.org by its account, as the call of the last release\'s server still signs in (grok-subs/p2 A).',
          () async {
            final opened = await world.opens(
              through: (view) => endpoints.machine.signIn(
                asOwner(builder),
                AgentKind.grok,
                'Second',
                view,
              ),
            );
            await world.loginWrites(opened.address);
            world.programEnds(opened.address);
            await opened.view.ended;

            expect(
              [
                for (final row in world.subscriptions.of(AgentKind.grok))
                  row.name,
              ],
              ['second@example.org'],
            );
          },
        );
      },
    );

    group(
      'Given a sign-in of Grok\'s open in a view, and whoami reading its login in as second@example.org,',
      () {
        late SignInWorld world;
        late TerminalWatch view;
        late String address;

        setUp(() async {
          world = await SignInWorld.make();
          await world.serverStarts(
            await keptSubscriptions(builder, logins: world.folders),
            readsAs: 'second@example.org',
          );
          final opened = await world.opens();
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
              'then second@example.org is kept, its login file the one its terminal named (grok-subs/p2 A).',
              () {
                expect(
                  [
                    for (final row in world.subscriptions.of(AgentKind.grok))
                      (row.name, row.loginFile),
                  ],
                  [('second@example.org', login)],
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
              'then whoami read the file its terminal named, then Main\'s, to tell its account from those kept, and none other.',
              () {
                expect(world.whoamiAsked, [login, null]);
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
          'when its login writes its file, and its view closes while its program still runs, as Cancel does,',
          () {
            setUp(() async {
              await world.loginWrites(address);
              await view.close();
              await until(
                () =>
                    !world.terminals.records.containsKey(address) &&
                    world.grokFolders.isEmpty,
                what: 'its terminal removed, and its folder after it',
              );
              await world.signIns.close();
            });

            test(
              'then nothing is kept, and no folder of Grok\'s stays, its login unread (grok-subs/p1 A).',
              () {
                expect(
                  [
                    world.subscriptions.of(AgentKind.grok),
                    world.grokFolders,
                    world.whoamiAsked,
                  ],
                  [isEmpty, isEmpty, isEmpty],
                );
              },
            );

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
          'when another sign-in of Grok\'s opens, then it is refused, and hc runs no terminal for it.',
          () async {
            final second = TerminalWatch.sized(
              (view) => world.signIns.signIn(AgentKind.grok, view),
            )..size(120, 40);
            addTearDown(second.close);

            final refused = await second.ended as AgentException?;

            expect(
              [
                refused?.kind,
                refused?.message,
                world.ran.length,
              ],
              [AgentErrorKind.invalid, 'Grok is signing in already', 1],
            );
          },
        );
      },
    );

    group(
      'Given a sign-in of Grok\'s open in a view, and whoami reading its login in as second@example.org once it\'s let answer,',
      () {
        late SignInWorld world;
        late TerminalWatch view;
        late String address;
        late Completer<void> answers;

        setUp(() async {
          answers = Completer();
          world = await SignInWorld.make();
          await world.serverStarts(
            await keptSubscriptions(builder, logins: world.folders),
            readsAs: 'second@example.org',
            readsAfter: answers.future,
          );
          // Its sign-ins close after this, a held whoami let go.
          addTearDown(() {
            if (!answers.isCompleted) answers.complete();
          });
          final opened = await world.opens();
          view = opened.view;
          address = opened.address;
        });

        test(
          'when its login writes its file, its program ends, its view closes while whoami reads its login, as Cancel does then, and whoami answers as it closes, '
          'then nothing is kept, and no folder of Grok\'s stays (grok-subs/p1 A).',
          () async {
            final login = world.loginOf(address);
            await world.loginWrites(address);
            world.programEnds(address);
            await until(
              () => world.whoamiAsked.contains(login),
              what: 'whoami reading its login',
            );
            final closes = view.close();
            answers.complete();
            await closes;
            await world.signIns.close();

            expect(
              [world.subscriptions.of(AgentKind.grok), world.grokFolders],
              [isEmpty, isEmpty],
            );
          },
        );
      },
    );

    group('Given whoami reading a new login in as second@example.org,', () {
      late SignInWorld world;

      setUp(() async {
        world = await SignInWorld.make();
        await world.serverStarts(
          await keptSubscriptions(builder, logins: world.folders),
          readsAs: 'second@example.org',
        );
      });

      test(
        'when a sign-in of Grok\'s opens in a view, '
        'then hc runs `grok login --device-auth` through your login shell in its folder, naming its login file there, set again after your profile (S572), labelled as a sign-in\'s and no chat\'s (grok-subs/p1 A).',
        () async {
          final (view: _, :address) = await world.opens();
          final run = world.runOf(address);
          final folder = File(world.loginOf(address)).parent.path;

          expect(
            [run['argv'], run['cwd'], run['env'], run['labels']],
            [
              [
                ...LoginShell.bash.keeping(['GROK_AUTH_PATH']),
                'grok',
                'login',
                '--device-auth',
              ],
              folder,
              LoginShell.keptEnvironment({
                'GROK_AUTH_PATH': '$folder/auth.json',
              }),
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
      'Given a sign-in of Grok\'s open in a view, and whoami reading its login out,',
      () {
        late SignInWorld world;
        late TerminalWatch view;
        late String address;

        setUp(() async {
          world = await SignInWorld.make();
          await world.serverStarts(
            await keptSubscriptions(builder, logins: world.folders),
            readsAs: null,
          );
          final opened = await world.opens();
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
                  [AgentErrorKind.invalid, 'Grok\'s sign-in didn\'t finish'],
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

    group(
      'Given Grok\'s Main signed in as sam@example.org, and a sign-in of Grok\'s open in a view, whoami reading its login in as SAM@example.org,',
      () {
        late SignInWorld world;
        late TerminalWatch view;
        late String address;

        setUp(() async {
          world = await SignInWorld.make();
          await world.serverStarts(
            await keptSubscriptions(builder, logins: world.folders),
            readsAs: 'SAM@example.org',
            mainReadsAs: 'sam@example.org',
          );
          final opened = await world.opens();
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
              'then the stream ends refused, naming the account kept already (S411).',
              () {
                expect(
                  [
                    (ended! as AgentException).kind,
                    (ended! as AgentException).message,
                  ],
                  [AgentErrorKind.invalid, 'SAM@example.org is added already'],
                );
              },
            );

            test('then nothing is kept.', () {
              expect(world.subscriptions.of(AgentKind.grok), isEmpty);
            });

            test('then no folder of Grok\'s stays.', () {
              expect(world.grokFolders, isEmpty);
            });
          },
        );
      },
    );

    group(
      'Given Grok\'s Second kept, its login reading in as sam@example.org, and a sign-in of Grok\'s open in a view, whoami reading its login in as sam@example.org,',
      () {
        late SignInWorld world;
        late TerminalWatch view;
        late String address;

        setUp(() async {
          world = await SignInWorld.make();
          final subscriptions = await keptSubscriptions(
            builder,
            logins: world.folders,
          );
          final second = '${world.folder}/second/auth.json';
          await subscriptions.addLogin(AgentKind.grok, 'Second', second);
          await world.serverStarts(
            subscriptions,
            readsAs: 'sam@example.org',
            mainReadsAs: 'main@example.org',
            filesReadAs: {second: 'sam@example.org'},
          );
          final opened = await world.opens();
          view = opened.view;
          address = opened.address;
        });

        group('when its login writes its file, and its program ends,', () {
          late Object? ended;

          setUp(() async {
            await world.loginWrites(address);
            world.programEnds(address);
            ended = await view.ended;
          });

          test(
            'then the stream ends refused, naming the account kept already (S411).',
            () {
              expect(
                (ended! as AgentException).message,
                'sam@example.org is added already',
              );
            },
          );

          test('then Second alone is kept.', () {
            expect(
              [
                for (final row in world.subscriptions.of(AgentKind.grok))
                  row.name,
              ],
              ['Second'],
            );
          });
        });
      },
    );

    group(
      'Given Grok\'s second@example.org signed in from Ruddr, its locks and its sign-in page beside its file,',
      () {
        late SignInWorld world;

        setUp(() async {
          world = await SignInWorld.make();
          await world.serverStarts(
            await keptSubscriptions(builder, logins: world.folders),
            readsAs: 'second@example.org',
          );
          final (:view, :address) = await world.opens();
          await world.loginWrites(address);
          world.programEnds(address);
          await view.ended;
        });

        test(
          'when it\'s removed, then its folder goes whole.',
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
