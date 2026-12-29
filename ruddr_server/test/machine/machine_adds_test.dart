import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/installers.dart';
import 'package:ruddr_server/src/machine/machine_adds.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/stand_in_installs.dart';

/// Ruddr adds hc and the agent you pick with its maker's own installer
/// (S580; startup.md, The first minutes), as you, in your login shell, one
/// at a time, and what it added is found at once, wherever its installer
/// put it, with no restart: `missing` loses it, and every part that runs
/// the agent's own command finds it. Each installer here is a stand-in of
/// the test's, on a machine of its own whose login shell finds nothing of
/// this one's ([InstallWorld]).
void main() {
  /// A stand-in program of an agent's, which says it ran (mechanics only).
  const program = r'''
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >> "$HOME/ran"\n' > "$to"
chmod +x "$to"
''';

  /// Waits for [adds]' add under way to end, found or failed (mechanics
  /// only).
  Future<void> addEnds(MachineAdds adds) => until(
    () => adds.adding == null || adds.adding?.failed != null,
    what: 'the add to end',
  );

  group(
    'Given a machine with no Claude, whose list names a stand-in of Claude\'s installer, which puts claude in ~/.local/bin as its maker\'s does,',
    () {
      late InstallWorld world;
      late MachineAdds adds;
      late Map<AgentKind, String> commands;
      late List<String> told;

      setUpAll(() async {
        world = await InstallWorld.make();
        final list = await world.list({
          'claude': world.installer(
            'claude.sh',
            'to="\$HOME/.local/bin/claude"\nmkdir -p "\${to%/*}"\n$program',
          ),
        });
        adds = world.adds(await world.machine(), list: list);
        // A part given the agents' commands as the server starts.
        commands = adds.byAgent((program, command) => command);
        told = [];
        adds.onAdded = (tool, path) async => told.add('${tool.name} $path');
      });

      group('when Claude is added,', () {
        setUpAll(() async {
          await adds.add('claude');
          await addEnds(adds);
        });

        test('then nothing is being added once it\'s in.', () {
          expect(adds.adding, isNull);
        });

        test('then missing names claude no more.', () {
          expect(
            adds.missing.map((gap) => gap.what),
            isNot(contains('claude')),
          );
        });

        test(
          'then the part given the agents\' commands at the start runs the claude its installer put in ~/.local/bin.',
          () {
            expect(
              commands[AgentKind.claude],
              '${world.home}/.local/bin/claude',
            );
          },
        );

        test('then what follows an add was told of claude, there.', () {
          expect(told, ['claude ${world.home}/.local/bin/claude']);
        });
      });
    },
  );

  group(
    'Given a machine with no Grok, whose list names a stand-in of Grok\'s installer, which puts grok in ~/.grok/bin and puts that on PATH in ~/.profile,',
    () {
      late InstallWorld world;
      late MachineAdds adds;
      late Map<AgentKind, String> commands;

      setUpAll(() async {
        world = await InstallWorld.make();
        final list = await world.list({
          'grok': world.installer(
            'grok.sh',
            'to="\$HOME/.grok/bin/grok"\nmkdir -p "\${to%/*}"\n$program'
                'printf \'PATH="\$HOME/.grok/bin:\$PATH"\\n\' >> "\$HOME/.profile"\n',
          ),
        });
        adds = world.adds(await world.machine(), list: list);
        commands = adds.byAgent((program, command) => command);
      });

      group('when Grok is added,', () {
        setUpAll(() async {
          await adds.add('grok');
          await addEnds(adds);
        });

        test('then missing names grok no more.', () {
          expect(adds.missing.map((gap) => gap.what), isNot(contains('grok')));
        });

        test(
          'then the part given the agents\' commands at the start runs the grok in ~/.grok/bin, found on your login shell\'s PATH as it reads now.',
          () {
            expect(commands[AgentKind.grok], '${world.home}/.grok/bin/grok');
          },
        );
      });
    },
  );

  group(
    'Given a machine with no Codex and no Antigravity, whose list names stand-ins of their installers, which put codex and agy in ~/.local/bin as their makers\' do,',
    () {
      late InstallWorld world;
      late MachineAdds adds;
      late Map<AgentKind, String> commands;

      setUpAll(() async {
        world = await InstallWorld.make();
        String puts(String name) =>
            'to="\$HOME/.local/bin/$name"\nmkdir -p "\${to%/*}"\n$program';
        final list = await world.list({
          'codex': world.installer('codex.sh', puts('codex')),
          'agy': world.installer('agy.sh', puts('agy')),
        });
        adds = world.adds(await world.machine(), list: list);
        commands = adds.byAgent((program, command) => command);
      });

      group('when Codex is added, then Antigravity,', () {
        setUpAll(() async {
          await adds.add('codex');
          await addEnds(adds);
          await adds.add('agy');
          await addEnds(adds);
        });

        test('then missing names neither codex nor agy.', () {
          expect(
            adds.missing.map((gap) => gap.what),
            isNot(anyOf(contains('codex'), contains('agy'))),
          );
        });

        test(
          'then the part given the agents\' commands at the start runs both, from ~/.local/bin.',
          () {
            expect(
              [commands[AgentKind.codex], commands[AgentKind.antigravity]],
              [
                '${world.home}/.local/bin/codex',
                '${world.home}/.local/bin/agy',
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given a machine with no hc, whose installers\' list names hc\'s as its maker\'s line does, a download piped into sh, its downloader a stand-in that fails as curl does with no network,',
    () {
      late InstallWorld world;
      late MachineAdds adds;
      late String downloader;
      late List<String> told;

      setUpAll(() async {
        world = await InstallWorld.make();
        downloader = world.installer(
          'download',
          'echo "curl: (6) Could not resolve host: releases.herdr.dev" >&2\n'
              'exit 6\n',
        );
        adds = world.adds(
          await world.machine(),
          list: await world.list({'hc': '"$downloader" | sh'}),
        );
        told = [];
        adds.onAdded = (tool, path) async => told.add('${tool.name} $path');
      });

      group('when the server starts adding hc by itself,', () {
        setUpAll(() async {
          await adds.addHc();
          await addEnds(adds);
        });

        test(
          'then what is being added says hc\'s installer failed, and what to do.',
          () {
            expect(
              [adds.adding?.what, adds.adding?.failed],
              [
                'hc',
                'Its installer failed. Install it in a terminal, and Ruddr finds it.',
              ],
            );
          },
        );

        test('then missing still names hc.', () {
          expect(adds.missing.map((gap) => gap.what), contains('hc'));
        });

        group(
          'and its download works once the network is back, and hc is added again,',
          () {
            setUpAll(() async {
              final installer = world.installer(
                'hc.sh',
                'to="\$HOME/.local/bin/hc"\n'
                    'mkdir -p "\${to%/*}"\n$program',
              );
              world.installer('download', 'cat "$installer"\n');
              await adds.add('hc');
              await addEnds(adds);
            });

            test('then missing names hc no more.', () {
              expect(
                adds.missing.map((gap) => gap.what),
                isNot(contains('hc')),
              );
            });

            test(
              'then what follows an add, which starts hc\'s core, was told of the hc its installer put in ~/.local/bin.',
              () {
                expect(told, ['hc ${world.home}/.local/bin/hc']);
              },
            );
          },
        );
      });
    },
  );

  group(
    'Given a machine with no Claude and no Codex, whose stand-in of Claude\'s installer waits until the test lets it go,',
    () {
      late InstallWorld world;
      late MachineAdds adds;
      late String hold;
      late Object? again;
      late Object? other;
      late MachineAdding? under;

      setUpAll(() async {
        world = await InstallWorld.make();
        hold = '${world.root}/hold';
        await Process.run('mkfifo', [hold]);
        final list = await world.list({
          'claude': world.installer('claude.sh', 'read line < "$hold"\n'),
          'codex': world.installer('codex.sh', 'exit 0\n'),
        });
        adds = world.adds(await world.machine(), list: list);
      });

      group(
        'when Claude is added, and while its installer runs, Claude is added again, then Codex,',
        () {
          setUpAll(() async {
            await adds.add('claude');
            under = adds.adding;
            again = await adds
                .add('claude')
                .then<Object?>(
                  (_) => null,
                  onError: (Object error) => error,
                );
            other = await adds
                .add('codex')
                .then<Object?>(
                  (_) => null,
                  onError: (Object error) => error,
                );
            // Written only: its open waits for the installer's read, so the
            // line can't go before it.
            await File(hold).writeAsString('go\n', mode: FileMode.writeOnly);
            await addEnds(adds);
          });

          test('then Claude\'s add was under way.', () {
            expect([under?.what, under?.failed], ['claude', null]);
          });

          test('then Claude again is refused, saying it\'s being added.', () {
            expect(
              (again as AgentException?)?.toJson(),
              AgentException(
                kind: AgentErrorKind.invalid,
                message: 'claude is being added already',
              ).toJson(),
            );
          });

          test(
            'then Codex is refused, saying claude is being added, one at a time.',
            () {
              expect(
                (other as AgentException?)?.toJson(),
                AgentException(
                  kind: AgentErrorKind.invalid,
                  message: 'claude is being added: one goes in at a time',
                ).toJson(),
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a machine with no Claude, whose stand-in of Claude\'s installer starts a program that runs until it\'s stopped, and waits for it,',
    () {
      late InstallWorld world;
      late String list;
      late MachineAdds adds;

      setUpAll(() async {
        world = await InstallWorld.make();
        list = await world.list({
          'claude': world.installer(
            'claude.sh',
            'sleep 300 &\necho \$! > "\$HOME/child"\nwait\n',
          ),
        });
        // Closed in its when, as the server stops.
        adds = MachineAdds(
          machine: await world.machine(),
          installers: Installers(list),
          environment: world.environment,
          root: world.system,
        );
        addTearDown(adds.close);
      });

      group(
        'when Claude is added, and the server stops as its installer runs, and starts again,',
        () {
          late int child;
          late MachineAdds again;

          setUpAll(() async {
            await adds.add('claude');
            final pid = File('${world.home}/child');
            await until(
              () => pid.existsSync() && pid.readAsStringSync().endsWith('\n'),
              what: 'the installer\'s program',
            );
            child = int.parse(pid.readAsStringSync().trim());
            await adds.close();
            again = world.adds(await world.machine(), list: list);
          });

          test('then the server started again is adding nothing.', () {
            expect(again.adding, isNull);
          });

          test('then it still names claude missing.', () {
            expect(again.missing.map((gap) => gap.what), contains('claude'));
          });

          test(
            'then the program the installer started was stopped with it.',
            () {
              expect(Directory('/proc/$child').existsSync(), isFalse);
            },
          );
        },
      );
    },
  );

  group(
    'Given a machine with no Claude, whose stand-in of Claude\'s installer fails at once, saying "curl: (6) Could not resolve host: claude.ai", as curl does with no network,',
    () {
      late MachineAdds adds;
      final told = <MachineAdding?>[];

      setUpAll(() async {
        final world = await InstallWorld.make();
        adds = world.adds(
          await world.machine(),
          list: await world.list({
            'claude': world.installer(
              'claude.sh',
              'echo "curl: (6) Could not resolve host: claude.ai" >&2\n'
                  'exit 6\n',
            ),
          }),
        );
        adds.onChange = () => told.add(adds.adding);
      });

      group('when Claude is added, and once it failed, added again,', () {
        setUpAll(() async {
          await adds.add('claude');
          await addEnds(adds);
          await adds.add('claude');
          await addEnds(adds);
        });

        test(
          'then the machine was told its first try under way, then failed, then its second under way, then failed, in the same words.',
          () {
            expect(
              [
                for (final adding in told)
                  (adding?.what, adding?.attempt, adding?.failed),
              ],
              [
                ('claude', 1, null),
                (
                  'claude',
                  1,
                  'Its installer failed. Install it in a terminal, and Ruddr finds it.',
                ),
                ('claude', 2, null),
                (
                  'claude',
                  2,
                  'Its installer failed. Install it in a terminal, and Ruddr finds it.',
                ),
              ],
            );
          },
        );

        test(
          'then its two failures read apart, as the app reads them, though in the same words.',
          () {
            expect(
              jsonEncode(told[3]?.toJson()),
              isNot(jsonEncode(told[1]?.toJson())),
            );
          },
        );
      });
    },
  );

  group(
    'Given a machine with Claude, no git and no Codex, whose list names an installer for Claude alone, for Linux,',
    () {
      late InstallWorld world;
      late MachineAdds adds;

      setUpAll(() async {
        world = await InstallWorld.make();
        await File('${world.home}/.local/bin/claude').create(recursive: true);
        await Process.run('chmod', ['+x', '${world.home}/.local/bin/claude']);
        adds = world.adds(
          await world.machine(),
          list: await world.list({'claude': 'exit 0'}),
        );
      });

      test(
        'when git is added, then it\'s refused, saying Ruddr adds hc and the agents\' own programs alone.',
        () async {
          final refused = adds.add('git');

          await expectLater(
            refused,
            throwsA(
              isA<AgentException>()
                  .having((error) => error.kind, 'kind', AgentErrorKind.invalid)
                  .having(
                    (error) => error.message,
                    'message',
                    'Ruddr adds hc and the agents\' own programs alone, and '
                        'git is neither',
                  ),
            ),
          );
        },
      );

      test(
        'when Claude is added, then it\'s refused, saying it\'s here already.',
        () async {
          final refused = adds.add('claude');

          await expectLater(
            refused,
            throwsA(
              isA<AgentException>().having(
                (error) => error.message,
                'message',
                'claude is here already',
              ),
            ),
          );
        },
      );

      test(
        'when Codex is added, then it\'s refused, saying its maker gives no installer Ruddr runs on Linux.',
        () async {
          final refused = adds.add('codex');

          await expectLater(
            refused,
            throwsA(
              isA<AgentException>().having(
                (error) => error.message,
                'message',
                'Codex\'s maker gives no installer Ruddr runs on Linux: '
                    'install it in a terminal of yours',
              ),
            ),
          );
        },
      );
    },
  );
}
