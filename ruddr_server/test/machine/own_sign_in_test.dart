import 'dart:async';

import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/login_shell.dart';
import 'package:ruddr_server/src/machine/sign_ins.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart' show FakeHcError;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/sign_in_world.dart';
import 'support/subscriptions.dart';

/// Each agent's own login, the one it keeps for itself, signed in from
/// Ruddr (S580; startup.md, The first minutes: "you sign in with your own
/// plan"): its program's own login runs in a terminal no view shows, its
/// browser Ruddr's, `BROWSER`, `xdg-open` and `open` first on its PATH,
/// which keeps the address its login would open, for the app to open in
/// yours; Grok's, which opens none, prints it after its words. The sign-in
/// waits until the agent's login reads in, and Cancel ends it, leaving no
/// file. `signedOut` names each agent here whose login reads out. Each
/// agent here is a fake hc's terminal, its login read as the test says,
/// and the browser that keeps the address is the hooks' own script, run
/// as the agent's login runs it.
void main() {
  /// What Grok's login shows as it starts, its first way picked (S580's
  /// probe).
  const grokMenu =
      'Choose a sign-in method\n'
      '▶ Sign in with Grok Build\n'
      '  Sign in with Grok\n'
      'Select ↑/↓ | Continue Enter | Cancel Esc\n';

  withServerpod('An agent\'s own sign-in', (builder, endpoints) {
    group(
      'Given the server\'s sign-ins on hc, with Claude here, found at /home/you/.local/bin/claude, its own login reading out,',
      () {
        late SignInWorld world;

        setUpAll(() async {
          world = await SignInWorld.make();
          await world.serverStarts(
            await keptSubscriptions(builder, logins: world.folders),
            readsAs: null,
            here: {AgentKind.claude},
            paths: LaunchPaths(
              agents: (kind) => {
                AgentKind.claude: '/home/you/.local/bin/claude',
              }[kind],
            ),
          );
          await world.signIns.readOwn();
        });

        group(
          'when Claude\'s own sign-in starts, and its login opens its page through BROWSER,',
          () {
            late String address;
            late String? page;
            late AgentKind? signing;

            setUpAll(() async {
              final answer = world.signIns.signInOwn(AgentKind.claude);
              await until(() => world.ran.isNotEmpty, what: 'its terminal');
              address = world.ran.single;
              await world.loginOpens(
                address,
                'https://claude.com/cai/oauth/authorize?made=up',
                door: 'BROWSER',
              );
              page = await answer;
              signing = world.signIns.signingIn;
            });

            test(
              'then it answers with the address Claude\'s login opened.',
              () {
                expect(page, 'https://claude.com/cai/oauth/authorize?made=up');
              },
            );

            test('then it says Claude\'s sign-in waits.', () {
              expect(signing, AgentKind.claude);
            });

            test(
              'then its login runs claude auth login through your login shell, its own folder\'s bin first on its PATH, BROWSER the hooks\' own browser, set again once your profile ran, and claude reached where it was found.',
              () {
                final run = world.runOf(address);
                final env = (run['env']! as Map).cast<String, String>();
                expect(
                  [
                    run['argv'],
                    env[SignIns.binVariable]?.startsWith(world.own.root),
                    env['BROWSER'],
                    env[SignIns.browserVariable],
                    env[LaunchPaths.programVariable],
                  ],
                  [
                    [
                      ...LoginShell.bash.withFirst(
                        SignIns.binVariable,
                        setting: {'BROWSER': SignIns.browserVariable},
                        reached: {'claude': LaunchPaths.programVariable},
                      ),
                      'claude',
                      'auth',
                      'login',
                    ],
                    isTrue,
                    endsWith('/hooks/sign-in-page.sh'),
                    endsWith('/hooks/sign-in-page.sh'),
                    '/home/you/.local/bin/claude',
                  ],
                );
              },
            );

            group('and its login reads in,', () {
              setUpAll(() async {
                world.ownIn[AgentKind.claude] = true;
                await until(
                  () => world.signIns.signingIn == null,
                  what: 'its sign-in\'s end',
                );
              });

              test('then signedOut names Claude no more.', () {
                expect(world.signIns.signedOut, isEmpty);
              });

              test('then its terminal was stopped and removed.', () {
                expect(
                  world.callsOf(address),
                  containsAllInOrder(['terminal.kill', 'terminal.rm']),
                );
              });

              test('then no file of its sign-in is left.', () {
                expect(world.ownFiles, isEmpty);
              });
            });
          },
        );
      },
    );

    group(
      'Given the server\'s sign-ins on hc, with Claude here, its own login reading out,',
      () {
        late SignInWorld world;

        setUpAll(() async {
          world = await SignInWorld.make();
          await world.serverStarts(
            await keptSubscriptions(builder, logins: world.folders),
            readsAs: null,
            here: {AgentKind.claude},
          );
          await world.signIns.readOwn();
        });

        group(
          'when Claude\'s own sign-in starts, its login opens its page, and you cancel it as it waits,',
          () {
            late String address;

            setUpAll(() async {
              final answer = world.signIns.signInOwn(AgentKind.claude);
              await until(() => world.ran.isNotEmpty, what: 'its terminal');
              address = world.ran.single;
              await world.loginOpens(
                address,
                'https://claude.com/cai/oauth/authorize?made=up',
                door: 'BROWSER',
              );
              await answer;
              await world.signIns.cancelOwn();
            });

            test('then no sign-in waits.', () {
              expect(world.signIns.signingIn, isNull);
            });

            test('then its terminal was stopped and removed.', () {
              expect(
                world.callsOf(address),
                containsAllInOrder(['terminal.kill', 'terminal.rm']),
              );
            });

            test('then no file of its sign-in is left.', () {
              expect(world.ownFiles, isEmpty);
            });

            test('then signedOut still names Claude.', () {
              expect(world.signIns.signedOut, [AgentKind.claude]);
            });
          },
        );
      },
    );

    group(
      'Given the server\'s sign-ins on hc, with Antigravity here, its own login reading out,',
      () {
        late SignInWorld world;

        setUpAll(() async {
          world = await SignInWorld.make();
          await world.serverStarts(
            await keptSubscriptions(builder, logins: world.folders),
            readsAs: null,
            here: {AgentKind.antigravity},
          );
          await world.signIns.readOwn();
        });

        group(
          'when Antigravity\'s own sign-in starts, and its login opens its page through xdg-open,',
          () {
            late String address;
            late String? page;

            setUpAll(() async {
              final answer = world.signIns.signInOwn(AgentKind.antigravity);
              await until(() => world.ran.isNotEmpty, what: 'its terminal');
              address = world.ran.single;
              await world.loginOpens(
                address,
                'https://accounts.google.com/o/oauth2/auth?made=up',
                door: 'xdg-open',
              );
              page = await answer;
            });

            test(
              'then it answers with the address Antigravity\'s login opened.',
              () {
                expect(
                  page,
                  'https://accounts.google.com/o/oauth2/auth?made=up',
                );
              },
            );

            test(
              'then its login runs agy login, with a display named for it alone, so it signs in in a browser.',
              () {
                final run = world.runOf(address);
                expect(
                  [
                    (run['argv']! as List).skip(3).toList(),
                    (run['env']! as Map)['DISPLAY'],
                  ],
                  [
                    ['agy', 'login'],
                    ':0',
                  ],
                );
              },
            );

            group('and its login reads in,', () {
              setUpAll(() async {
                world.ownIn[AgentKind.antigravity] = true;
                await until(
                  () => world.signIns.signingIn == null,
                  what: 'its sign-in\'s end',
                );
              });

              test('then signedOut names Antigravity no more.', () {
                expect(world.signIns.signedOut, isEmpty);
              });

              test('then its terminal was stopped and removed.', () {
                expect(
                  world.callsOf(address),
                  containsAllInOrder(['terminal.kill', 'terminal.rm']),
                );
              });

              test('then no file of its sign-in is left.', () {
                expect(world.ownFiles, isEmpty);
              });
            });
          },
        );
      },
    );

    group(
      'Given the server\'s sign-ins on hc, on Linux, with Codex here, its own login reading out,',
      () {
        late SignInWorld world;

        setUpAll(() async {
          world = await SignInWorld.make();
          await world.serverStarts(
            await keptSubscriptions(builder, logins: world.folders),
            readsAs: null,
            here: {AgentKind.codex},
          );
          await world.signIns.readOwn();
        });

        group(
          'when Codex\'s own sign-in starts, and its login opens its page through BROWSER,',
          () {
            late String address;
            late String? page;

            setUpAll(() async {
              final answer = world.signIns.signInOwn(AgentKind.codex);
              await until(() => world.ran.isNotEmpty, what: 'its terminal');
              address = world.ran.single;
              await world.loginOpens(
                address,
                'https://auth.openai.com/oauth/authorize?made=up',
                door: 'BROWSER',
              );
              page = await answer;
            });

            test(
              'then it answers with the address Codex\'s login opened.',
              () {
                expect(page, 'https://auth.openai.com/oauth/authorize?made=up');
              },
            );

            test('then its login runs codex login.', () {
              expect(
                (world.runOf(address)['argv']! as List).skip(3).toList(),
                ['codex', 'login'],
              );
            });

            group('and its login reads in,', () {
              setUpAll(() async {
                world.ownIn[AgentKind.codex] = true;
                await until(
                  () => world.signIns.signingIn == null,
                  what: 'its sign-in\'s end',
                );
              });

              test('then signedOut names Codex no more.', () {
                expect(world.signIns.signedOut, isEmpty);
              });

              test('then its terminal was stopped and removed.', () {
                expect(
                  world.callsOf(address),
                  containsAllInOrder(['terminal.kill', 'terminal.rm']),
                );
              });

              test('then no file of its sign-in is left.', () {
                expect(world.ownFiles, isEmpty);
              });
            });
          },
        );
      },
    );

    group(
      'Given the server\'s sign-ins on hc, on a Mac, with Codex here, its own login reading out,',
      () {
        late SignInWorld world;

        setUpAll(() async {
          world = await SignInWorld.make();
          await world.serverStarts(
            await keptSubscriptions(builder, logins: world.folders),
            readsAs: null,
            here: {AgentKind.codex},
            onMac: true,
          );
          await world.signIns.readOwn();
        });

        group('when Codex\'s own sign-in starts,', () {
          late String? page;

          setUpAll(() async {
            page = await world.signIns.signInOwn(AgentKind.codex);
          });

          test(
            'then it answers with no address, as Codex opens its page itself there.',
            () {
              expect(page, isNull);
            },
          );

          test('then it says Codex\'s sign-in waits.', () {
            expect(world.signIns.signingIn, AgentKind.codex);
          });
        });
      },
    );

    group(
      'Given the server\'s sign-ins on hc, on a Mac, with Codex\'s own sign-in waiting since 23:58,',
      () {
        late SignInWorld world;
        late DateTime now;

        setUp(() async {
          now = DateTime.utc(2026, 11, 20, 23, 58);
          world = await SignInWorld.make();
          await world.serverStarts(
            await keptSubscriptions(builder, logins: world.folders),
            readsAs: null,
            here: {AgentKind.codex},
            onMac: true,
            now: () => now,
          );
          await world.signIns.readOwn();
          await world.signIns.signInOwn(AgentKind.codex);
        });

        test(
          'when the computer wakes at 08:02 from a sleep that took its fifteen minutes, '
          'then no sign-in waits any more (S866).',
          () async {
            now = DateTime.utc(2026, 11, 21, 8, 2);
            await until(
              () => world.signIns.signingIn != AgentKind.codex,
              what: 'its sign-in over',
            );

            expect(world.signIns.signingIn, isNull);
          },
        );
      },
    );

    group(
      'Given the server\'s sign-ins on hc, with Grok here, its own login reading out, and its login showing its menu with Sign in with Grok Build picked,',
      () {
        late SignInWorld world;

        setUpAll(() async {
          world = await SignInWorld.make();
          await world.serverStarts(
            await keptSubscriptions(builder, logins: world.folders),
            readsAs: null,
            here: {AgentKind.grok},
          );
          await world.signIns.readOwn();
          world.terminals.onRun = (address) {
            world.ran.add(address);
            world.terminals.screens[address] = grokMenu;
          };
        });

        test(
          'when the logins are read, then signInWays names Grok\'s two, its Cursor account, then its Grok account.',
          () {
            expect(
              [
                for (final way in world.signIns.signInWays!)
                  (way.agent, way.id, way.name),
              ],
              [
                (AgentKind.grok, 'cursor', 'Cursor account'),
                (AgentKind.grok, 'grok', 'Grok account'),
              ],
            );
          },
        );

        group(
          'when Grok\'s own sign-in starts for its Grok account, its menu\'s pick going down a line as the arrow is pressed, and its login printing its page after its words once Enter is,',
          () {
            late String address;
            late String? page;

            setUpAll(() async {
              world.terminals.onKeys = (terminal, keys) {
                world.terminals.screens[terminal] = switch (keys) {
                  ['down'] =>
                    grokMenu
                        .replaceFirst(
                          '▶ Sign in with Grok Build',
                          '  Sign in with Grok Build',
                        )
                        .replaceFirst(
                          '  Sign in with Grok\n',
                          '▶ Sign in with Grok\n',
                        ),
                  ['enter'] =>
                    '✓ Sign in with Grok\n'
                        'Open this URL in a browser to sign in:\n'
                        '  https://cursor.com/api/auth/login?made=up\n'
                        'This sign-in goes through Cursor, so some pages may say Cursor.\n'
                        'Waiting for the sign-in to finish...\n',
                  _ => world.terminals.screens[terminal]!,
                };
              };
              page = await world.signIns.signInOwn(
                AgentKind.grok,
                way: 'grok',
              );
              address = world.ran.single;
            });

            test(
              'then it answers with the address its login printed after "Open this URL in a browser to sign in:".',
              () {
                expect(page, 'https://cursor.com/api/auth/login?made=up');
              },
            );

            test(
              'then it pressed the arrow down once, then Enter, once the picked line read "Sign in with Grok".',
              () {
                expect(world.terminals.pressed, [
                  '$address down',
                  '$address enter',
                ]);
              },
            );

            group('and its login reads in,', () {
              setUpAll(() async {
                world.ownIn[AgentKind.grok] = true;
                await until(
                  () => world.signIns.signingIn == null,
                  what: 'its sign-in\'s end',
                );
              });

              test('then signedOut names Grok no more.', () {
                expect(world.signIns.signedOut, isEmpty);
              });

              test('then its terminal was stopped and removed.', () {
                expect(
                  world.callsOf(address),
                  containsAllInOrder(['terminal.kill', 'terminal.rm']),
                );
              });

              test('then no file of its sign-in is left.', () {
                expect(world.ownFiles, isEmpty);
              });
            });
          },
        );
      },
    );

    group(
      'Given the server\'s sign-ins on hc, with Grok here, its own login reading out, and its login showing its menu with Sign in with Grok Build picked,',
      () {
        late SignInWorld world;

        setUpAll(() async {
          world = await SignInWorld.make();
          await world.serverStarts(
            await keptSubscriptions(builder, logins: world.folders),
            readsAs: null,
            here: {AgentKind.grok},
          );
          await world.signIns.readOwn();
          world.terminals.onRun = (address) {
            world.ran.add(address);
            world.terminals.screens[address] = grokMenu;
          };
          world.terminals.onKeys = (terminal, keys) {
            if (keys case ['enter']) {
              world.terminals.screens[terminal] =
                  '✓ Sign in with Grok Build\n'
                  'Open this URL in a browser to sign in:\n'
                  '  https://cursor.com/api/auth/login?made=up\n'
                  'Waiting for the sign-in to finish...\n';
            }
          };
        });

        group(
          'when Grok\'s own sign-in starts for its Cursor account, its login printing its page after its words once Enter is,',
          () {
            late String address;
            late String? page;

            setUpAll(() async {
              page = await world.signIns.signInOwn(
                AgentKind.grok,
                way: 'cursor',
              );
              address = world.ran.single;
            });

            test(
              'then it answers with the address its login printed after "Open this URL in a browser to sign in:".',
              () {
                expect(page, 'https://cursor.com/api/auth/login?made=up');
              },
            );

            test(
              'then it pressed Enter alone, the picked line reading "Sign in with Grok Build".',
              () {
                expect(world.terminals.pressed, ['$address enter']);
              },
            );

            group('and you cancel it as it waits,', () {
              setUpAll(() async {
                await world.signIns.cancelOwn();
              });

              test('then no sign-in waits.', () {
                expect(world.signIns.signingIn, isNull);
              });

              test('then its terminal was stopped and removed.', () {
                expect(
                  world.callsOf(address),
                  containsAllInOrder(['terminal.kill', 'terminal.rm']),
                );
              });

              test('then no file of its sign-in is left.', () {
                expect(world.ownFiles, isEmpty);
              });

              test('then signedOut still names Grok.', () {
                expect(world.signIns.signedOut, [AgentKind.grok]);
              });
            });
          },
        );
      },
    );

    group(
      'Given the server\'s sign-ins on hc, with Grok here, its own login reading out, and its login showing a menu whose picked lines read neither of its ways,',
      () {
        late SignInWorld world;

        setUpAll(() async {
          world = await SignInWorld.make();
          await world.serverStarts(
            await keptSubscriptions(builder, logins: world.folders),
            readsAs: null,
            here: {AgentKind.grok},
          );
          await world.signIns.readOwn();
          world.terminals.onRun = (address) {
            world.ran.add(address);
            world.terminals.screens[address] = grokMenu.replaceAll(
              'Sign in with Grok',
              'Log in with Grok',
            );
          };
          world.terminals.onKeys = (terminal, keys) {
            if (keys case ['down']) {
              world.terminals.screens[terminal] =
                  '  Log in with Grok Build\n▶ Log in with Grok\n';
            }
          };
        });

        group('when Grok\'s own sign-in starts for its Grok account,', () {
          late Object? refused;
          late String address;

          setUpAll(() async {
            refused = await world.signIns
                .signInOwn(AgentKind.grok, way: 'grok')
                .then<Object?>((_) => null, onError: (Object error) => error);
            address = world.ran.single;
          });

          test(
            'then it\'s refused, saying to run grok login in a terminal.',
            () {
              expect(
                (refused as AgentException?)?.toJson(),
                AgentException(
                  kind: AgentErrorKind.unavailable,
                  message: 'Grok\'s sign-in showed a menu Ruddr doesn\'t know',
                  says:
                      'Grok\'s sign-in didn\'t open. Run `grok login` in a '
                      'terminal.',
                ).toJson(),
              );
            },
          );

          test('then Enter was never pressed.', () {
            expect(world.terminals.pressed, ['$address down']);
          });

          test('then no sign-in waits, and no file of it is left.', () {
            expect(
              [world.signIns.signingIn, world.ownFiles],
              [isNull, isEmpty],
            );
          });
        });

        test(
          'when Grok\'s own sign-in starts naming no way, then it\'s refused, naming its two.',
          () async {
            final refused = world.signIns.signInOwn(AgentKind.grok);

            await expectLater(
              refused,
              throwsA(
                isA<AgentException>()
                    .having(
                      (error) => error.kind,
                      'kind',
                      AgentErrorKind.invalid,
                    )
                    .having(
                      (error) => error.message,
                      'message',
                      'Grok signs in with `cursor`, a Cursor account, or '
                          '`grok`, a Grok account: name one',
                    ),
              ),
            );
          },
        );
      },
    );

    group(
      'Given the server\'s sign-ins on hc, with Codex here, its own login reading in, and Claude not here, its own login reading out,',
      () {
        late SignInWorld world;

        setUpAll(() async {
          world = await SignInWorld.make();
          world.ownIn[AgentKind.codex] = true;
          await world.serverStarts(
            await keptSubscriptions(builder, logins: world.folders),
            readsAs: null,
            here: {AgentKind.codex},
          );
        });

        group('when the logins are read,', () {
          setUpAll(() async {
            await world.signIns.readOwn();
          });

          test('then signedOut names neither Codex nor Claude.', () {
            expect(world.signIns.signedOut, isEmpty);
          });
        });

        group('when the logins are read, and Codex\'s own sign-in starts,', () {
          late Object? refused;

          setUpAll(() async {
            await world.signIns.readOwn();
            refused = await world.signIns
                .signInOwn(AgentKind.codex)
                .then<Object?>((_) => null, onError: (Object error) => error);
          });

          test('then it\'s refused, saying Codex is signed in already.', () {
            expect(
              (refused as AgentException?)?.toJson(),
              AgentException(
                kind: AgentErrorKind.invalid,
                message: 'Codex is signed in already',
              ).toJson(),
            );
          });

          test('then hc ran no terminal for it.', () {
            expect(world.ran, isEmpty);
          });
        });
      },
    );

    group(
      'Given the server\'s sign-ins on hc, with Claude here, its own login in, its read failing, and the logins not read in read again every 20 ms,',
      () {
        late SignInWorld world;

        setUpAll(() async {
          world = await SignInWorld.make();
          world.ownIn[AgentKind.claude] = true;
          world.ownFails.add(AgentKind.claude);
          await world.serverStarts(
            await keptSubscriptions(builder, logins: world.folders),
            readsAs: null,
            here: {AgentKind.claude},
            outEvery: const Duration(milliseconds: 20),
          );
        });

        group('when the logins are read,', () {
          late List<AgentKind>? out;

          setUpAll(() async {
            await world.signIns.readOwn();
            out = world.signIns.signedOut;
          });

          test(
            'then signedOut names Claude, as no read said its login is in.',
            () {
              expect(out, [AgentKind.claude]);
            },
          );

          group('and its read works again,', () {
            setUpAll(() async {
              world.ownFails.clear();
              await until(
                () => world.signIns.signedOut?.isEmpty ?? false,
                what: 'Claude\'s login read again',
              );
            });

            test('then signedOut names Claude no more.', () {
              expect(world.signIns.signedOut, isEmpty);
            });
          });
        });
      },
    );

    group(
      'Given the server\'s sign-ins on hc, with Claude here, its own login out, the logins read once as its read failed,',
      () {
        late SignInWorld world;

        setUpAll(() async {
          world = await SignInWorld.make();
          world.ownFails.add(AgentKind.claude);
          await world.serverStarts(
            await keptSubscriptions(builder, logins: world.folders),
            readsAs: null,
            here: {AgentKind.claude},
          );
          await world.signIns.readOwn();
        });

        group(
          'when its read works again, and Claude\'s own sign-in starts,',
          () {
            late List<String> ran;

            setUpAll(() async {
              world.ownFails.clear();
              var answered = false;
              final answer = world.signIns
                  .signInOwn(AgentKind.claude)
                  .then<void>((_) {}, onError: (Object _) {})
                  .whenComplete(() => answered = true);
              await until(
                () => answered || world.ran.isNotEmpty,
                what: 'its login, or its refusal',
              );
              ran = [...world.ran];
              await world.signIns.cancelOwn();
              await answer;
            });

            test('then hc ran its login, as no read said Claude is in.', () {
              expect(ran, hasLength(1));
            });
          },
        );
      },
    );

    group(
      'Given the server\'s sign-ins on hc, with Claude here, its own login reading out, and hc holding its answer to the run of the sign-in\'s terminal,',
      () {
        late SignInWorld world;
        late Completer<void> running;
        late Completer<void> held;

        setUpAll(() async {
          world = await SignInWorld.make();
          await world.serverStarts(
            await keptSubscriptions(builder, logins: world.folders),
            readsAs: null,
            here: {AgentKind.claude},
          );
          await world.signIns.readOwn();
          running = Completer<void>();
          held = Completer<void>();
          final answers = world.core.onCall;
          world.core.onCall = (method, params) async {
            final answer = answers(method, params);
            if (method == 'terminal.run') {
              running.complete();
              await untilDone(held.future, 'the test letting hc answer');
            }
            return answer;
          };
        });

        group(
          'when Claude\'s own sign-in starts, you cancel it before hc answers, and hc answers then,',
          () {
            late Object? answered;
            late String address;

            setUpAll(() async {
              final answer = world.signIns
                  .signInOwn(AgentKind.claude)
                  .then<Object?>(
                    (page) => page,
                    onError: (Object error) => error,
                  );
              await untilDone(running.future, 'hc asked to run its terminal');
              await world.signIns.cancelOwn();
              held.complete();
              answered = await answer;
              address = world.ran.single;
            });

            test('then its sign-in is refused, as cancelled.', () {
              expect(
                (answered as AgentException?)?.toJson(),
                AgentException(
                  kind: AgentErrorKind.stopped,
                  message: 'Claude\'s sign-in was cancelled',
                ).toJson(),
              );
            });

            test('then no sign-in waits.', () {
              expect(world.signIns.signingIn, isNull);
            });

            test('then the terminal hc ran was stopped and removed.', () {
              expect(
                world.callsOf(address),
                containsAllInOrder(['terminal.kill', 'terminal.rm']),
              );
            });

            test('then no file of its sign-in is left.', () {
              expect(world.ownFiles, isEmpty);
            });
          },
        );
      },
    );

    group(
      'Given the server\'s sign-ins on hc, with Claude here, its own login reading out, and hc holding its answer to the first run of a sign-in\'s terminal,',
      () {
        late SignInWorld world;
        late Completer<void> running;
        late Completer<void> held;

        setUpAll(() async {
          world = await SignInWorld.make();
          await world.serverStarts(
            await keptSubscriptions(builder, logins: world.folders),
            readsAs: null,
            here: {AgentKind.claude},
          );
          await world.signIns.readOwn();
          running = Completer<void>();
          held = Completer<void>();
          final answers = world.core.onCall;
          world.core.onCall = (method, params) async {
            final answer = answers(method, params);
            if (method == 'terminal.run' && !running.isCompleted) {
              running.complete();
              await untilDone(held.future, 'the test letting hc answer');
            }
            return answer;
          };
        });

        group(
          'when Claude\'s own sign-in starts, you cancel it before hc answers, and start it again, '
          'and hc answers the first once the second has asked to run its terminal, or waits for the first\'s end,',
          () {
            late List<(String, Object?)> calls;
            late String first;

            setUpAll(() async {
              final starting = world.signIns
                  .signInOwn(AgentKind.claude)
                  .then<void>((_) {}, onError: (Object _) {});
              await untilDone(running.future, 'hc asked to run its terminal');
              await world.signIns.cancelOwn();
              final again = world.signIns
                  .signInOwn(AgentKind.claude)
                  .then<void>((_) {}, onError: (Object _) {});
              // One under way at once shows as signing in: it waits for
              // nothing.
              await until(
                () => world.ran.length == 2 || world.signIns.signingIn == null,
                what: 'the second sign-in under way, or waiting',
              );
              held.complete();
              await starting;
              await until(
                () => world.ran.length == 2,
                what: 'the second sign-in\'s terminal run',
              );
              first = world.ran.first;
              calls = [
                for (final (method, params) in world.core.calls)
                  (method, params['terminal']),
              ];
              await world.signIns.cancelOwn();
              await again;
            });

            test(
              'then hc stops the first one\'s terminal before it runs the second\'s.',
              () {
                final runs = [
                  for (final (at, (method, _)) in calls.indexed)
                    if (method == 'terminal.run') at,
                ];

                expect(
                  calls.indexOf(('terminal.kill', first)),
                  allOf(isNonNegative, lessThan(runs[1])),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the server\'s sign-ins on hc, with Claude here, its own login reading out, hc holding its answer to the run of a sign-in\'s terminal, and failing to stop it,',
      () {
        late SignInWorld world;
        late Completer<void> running;
        late Completer<void> held;

        setUpAll(() async {
          world = await SignInWorld.make();
          await world.serverStarts(
            await keptSubscriptions(builder, logins: world.folders),
            readsAs: null,
            here: {AgentKind.claude},
          );
          await world.signIns.readOwn();
          running = Completer<void>();
          held = Completer<void>();
          final answers = world.core.onCall;
          world.core.onCall = (method, params) async {
            if (method == 'terminal.kill') {
              throw FakeHcError('internal', 'its terminal won\'t stop');
            }
            final answer = answers(method, params);
            if (method == 'terminal.run') {
              running.complete();
              await untilDone(held.future, 'the test letting hc answer');
            }
            return answer;
          };
        });

        group(
          'when Claude\'s own sign-in starts, the server stops before hc answers, and hc answers then,',
          () {
            late ({String address, int createdMs})? recorded;
            late String address;

            setUpAll(() async {
              final starting = world.signIns
                  .signInOwn(AgentKind.claude)
                  .then<void>((_) {}, onError: (Object _) {});
              await untilDone(running.future, 'hc asked to run its terminal');
              final closing = world.signIns.close();
              held.complete();
              await closing;
              await starting;
              address = world.ran.single;
              final left = await world.own.left(AgentKind.claude, const {});
              recorded = await world.own.recorded(left.single);
            });

            test(
              'then its folder keeps the record of the terminal hc ran, for the next start\'s sweep.',
              () {
                expect(recorded?.address, address);
              },
            );
          },
        );
      },
    );
  });
}
