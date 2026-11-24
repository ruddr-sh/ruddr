import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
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
}
