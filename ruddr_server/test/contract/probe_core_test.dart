import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/login_shell.dart';
import 'package:test/test.dart';

import '../../tool/live/agents.dart';
import '../../tool/live/probe_core.dart';
import '../../tool/live/session.dart';
import '../../tool/live/shape.dart';
import 'support/kit.dart';

/// What a live run's scratch launch runs (S183; tool/live/probe_core.dart):
/// the CLI the run resolved once, by its path, never one looked up again.
void main() {
  group(
    'Given a project whose node_modules/.bin holds a codex of 0.170.1, a home whose .local/bin holds one of 0.171.2, '
    'and Codex\'s CLI resolved from the project on the PATH ./node_modules/.bin:/usr/bin:/bin,',
    () {
      late Directory scratch;
      late String home;
      late String cli;
      late String ran;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('probe-cli.');
        home = '${scratch.path}/home';
        ran = '${scratch.path}/ran';
        for (final (folder, version) in [
          ('${scratch.path}/project/node_modules/.bin', '0.170.1'),
          ('$home/.local/bin', '0.171.2'),
        ]) {
          final codex = File('$folder/codex');
          await codex.create(recursive: true);
          // Its version, written where the test reads it once it runs.
          await codex.writeAsString('#!/bin/sh\necho $version > \'$ran\'\n');
          await Process.run('chmod', ['+x', codex.path]);
        }
        cli = Kit.resolve(
          'codex',
          path: './node_modules/.bin:/usr/bin:/bin',
          from: '${scratch.path}/project',
          home: home,
        )!;
      });

      tearDownAll(() => scratch.delete(recursive: true));

      group('when a scratch core launches Codex for that home,', () {
        late LaunchRecipe recipe;
        late String version;
        late List<Object?> recorded;

        setUpAll(() async {
          recipe = LaunchRecipe.forAgent(
            kind: AgentKind.codex,
            chatId: 1,
            hooksDirectory: home,
          );
          final probe = await ProbeCore.startIn(owner: home, cli: cli);
          try {
            final terminal = await probe.run(recipe);
            version = await until(() async {
              final file = File(ran);
              if (!file.existsSync()) return null;
              final text = file.readAsStringSync().trim();
              return text.isEmpty ? null : text;
            }, 'the version of the codex the launch ran');
            recorded = await probe.launchedArgv(terminal);
          } finally {
            await probe.stop();
          }
        });

        test('then the project\'s codex is what ran.', () {
          expect(version, '0.170.1');
        });

        test(
          'then its argv, as a kit records it, is the server\'s recipe\'s, the CLI by its name.',
          () {
            expect(recorded, recipe.argv);
          },
        );
      });
    },
    tags: ['hc'],
  );

  group(
    'Given a cursor-agent resolved by its absolute path, and a hooks folder whose cursor/launch.sh writes the CLI its environment names, then each argument it was given,',
    () {
      late Directory scratch;
      late String cli;
      late String hooks;
      late String ran;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('probe-script.');
        hooks = '${scratch.path}/hooks';
        ran = '${scratch.path}/ran';
        final cursor = File('${scratch.path}/bin/cursor-agent');
        await cursor.create(recursive: true);
        await cursor.writeAsString('#!/bin/sh\nexit 0\n');
        final launch = File('$hooks/cursor/launch.sh');
        await launch.create(recursive: true);
        await launch.writeAsString(
          '#!/bin/sh\nprintf \'%s\\n\' "\$RUDDR_CURSOR_CLI" "\$@" > \'$ran\'\n',
        );
        await Process.run('chmod', ['+x', cursor.path, launch.path]);
        cli = Kit.resolve(
          'cursor-agent',
          path: '${scratch.path}/bin',
          home: '${scratch.path}/home',
        )!;
      });

      tearDownAll(() => scratch.delete(recursive: true));

      group(
        'when a scratch core launches Cursor\'s recipe through it, its CLI exported, with the run\'s own --disable-auto-update,',
        () {
          late LaunchRecipe recipe;
          late List<String> given;
          late List<Object?> recorded;

          setUpAll(() async {
            recipe = LaunchRecipe.forAgent(
              kind: AgentKind.cursor,
              chatId: 1,
              hooksDirectory: hooks,
              model: 'gpt-5.6-luna',
              effort: 'low',
            );
            final probe = await ProbeCore.startIn(
              owner: '${scratch.path}/home',
              cli: cli,
              exports: {'RUDDR_CURSOR_CLI': cli},
              flags: ['--disable-auto-update'],
            );
            try {
              final terminal = await probe.run(recipe);
              given = await until(() async {
                final file = File(ran);
                if (!file.existsSync()) return null;
                final lines = file.readAsLinesSync();
                return lines.isEmpty ? null : lines;
              }, 'what its launch script was given');
              recorded = await probe.launchedArgv(terminal);
            } finally {
              await probe.stop();
            }
          });

          test(
            'then its launch script ran as it is, given that CLI, then the server\'s arguments, then the run\'s flag.',
            () {
              expect(given, [
                cli,
                ...recipe.argv.skip(LoginShell.bash.exec.length + 1),
                '--disable-auto-update',
              ]);
            },
          );

          test(
            'then its argv, as a kit records it, is the server\'s recipe\'s, with none of the run\'s flags.',
            () {
              expect(recorded, recipe.argv);
            },
          );
        },
      );
    },
    tags: ['hc'],
  );

  group(
    'Given Claude\'s kit, and a claude resolved by its absolute path,',
    () {
      late Directory scratch;
      late String cli;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('probe-launch.');
        final claude = File('${scratch.path}/bin/claude');
        await claude.create(recursive: true);
        await claude.writeAsString('#!/bin/sh\nexec cat\n');
        await Process.run('chmod', ['+x', claude.path]);
        cli = Kit.resolve(
          'claude',
          path: '${scratch.path}/bin',
          home: '${scratch.path}/home',
        )!;
      });

      tearDownAll(() => scratch.delete(recursive: true));

      group(
        'when a scratch core launches it and resumes it as a live run\'s session does, and records both,',
        () {
          late Map<String, List<int>> recorded;

          setUpAll(() async {
            const agent = LiveAgent.claude;
            final hooks = '${scratch.path}/hooks';
            const session = '00000000-0000-4000-8000-000000000000';
            final probe = await ProbeCore.startIn(
              owner: '${scratch.path}/home',
              cli: cli,
            );
            try {
              final launched = await probe.run(
                sessionRecipe(
                  agent,
                  hooks,
                  probe.work,
                  model: agent.model,
                  effort: 'low',
                ),
              );
              final resumed = await probe.run(
                sessionRecipe(
                  agent,
                  hooks,
                  probe.work,
                  model: agent.picked,
                  effort: 'medium',
                  session: session,
                ),
              );
              recorded = {
                'launch.json': utf8.encode(
                  jsonEncode(
                    await launchRecord(
                      probe,
                      launched,
                      model: agent.model,
                      effort: 'low',
                      hooks: hooks,
                    ),
                  ),
                ),
                'resume.json': utf8.encode(
                  jsonEncode(
                    await launchRecord(
                      probe,
                      resumed,
                      model: agent.picked,
                      effort: 'medium',
                      hooks: hooks,
                      session: session,
                    ),
                  ),
                ),
              };
            } finally {
              await probe.stop();
            }
          });

          test('then each compares equal to its kit\'s.', () {
            final kit = Kit.named('claude');

            expect(
              differences({
                for (final name in recorded.keys) name: kit.bytes(name),
              }, recorded).differs,
              isEmpty,
            );
          });
        },
      );
    },
    tags: ['hc'],
  );

  group(
    'Given a claude resolved by its absolute path that draws its kit\'s trust screen with its pointer on "No, exit", over "Yes, I trust this folder", '
    'and that moves its pointer by Down and Up, and rests once Enter chose,',
    () {
      late Directory scratch;
      late String cli;
      late String chosen;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('probe-trust.');
        chosen = '${scratch.path}/chosen';
        final screen = File('${scratch.path}/screen');
        await screen.writeAsString(
          (Kit.named('claude').json('screens/trust.json')['text']! as String)
              .replaceAll('\n', '\r\n'),
        );
        final claude = File('${scratch.path}/bin/claude');
        await claude.create(recursive: true);
        // Raw before it draws, so no key comes cooked. Its options are the
        // lines of the block its pointer is in, as it draws them, each
        // without its pointer and indent, and its pointer's line is where
        // it starts. Each byte is read alone, Down and Up as the terminal
        // sends them in either cursor mode; the option Enter chose is
        // written where the test reads it.
        await claude.writeAsString('''
#!/bin/sh
stty raw -echo
cat '${screen.path}'
awk -v options='${scratch.path}/options' -v start='${scratch.path}/start' '
  { sub(/\\r\$/, "") }
  /^[[:space:]]*\$/ { if (found) exit; n = 0; next }
  { line[++n] = \$0; if (index(\$0, "❯")) { found = 1; at = n } }
  END {
    for (i = 1; i <= n; i++) {
      option = line[i]
      sub(/^[[:space:]]*(❯)?[[:space:]]*/, "", option)
      print option > options
    }
    print at > start
  }' '${screen.path}'
at=\$(cat '${scratch.path}/start')
seen=
while :; do
  seen="\$seen\$(dd bs=1 count=1 2>/dev/null | od -An -tx1 | tr -d ' \\n')"
  case \$seen in
    *1b5b42|*1b4f42) at=\$((at + 1)); seen= ;;
    *1b5b41|*1b4f41) at=\$((at - 1)); seen= ;;
    *0d) break ;;
  esac
done
sed -n "\${at}p" '${scratch.path}/options' > '$chosen'
printf '\\033]7501;state=idle:app=claude\\007'
exec cat >/dev/null
''');
        await Process.run('chmod', ['+x', claude.path]);
        cli = Kit.resolve(
          'claude',
          path: '${scratch.path}/bin',
          home: '${scratch.path}/home',
        )!;
      });

      tearDownAll(() => scratch.delete(recursive: true));

      group(
        'when a scratch core launches it as a chat and the probe settles it,',
        () {
          late String answered;

          setUpAll(() async {
            final probe = await ProbeCore.startIn(
              owner: '${scratch.path}/home',
              cli: cli,
            );
            try {
              final terminal = await probe.run(
                LaunchRecipe.forAgent(
                  kind: AgentKind.claude,
                  chatId: 1,
                  hooksDirectory: '${scratch.path}/hooks',
                ),
              );
              await probe.settle(terminal);
              answered = File(chosen).readAsStringSync().trim();
            } finally {
              await probe.stop();
            }
          });

          test(
            'then the option Enter chose is "Yes, I trust this folder".',
            () {
              expect(answered, 'Yes, I trust this folder');
            },
          );
        },
      );
    },
    tags: ['hc'],
  );
}
