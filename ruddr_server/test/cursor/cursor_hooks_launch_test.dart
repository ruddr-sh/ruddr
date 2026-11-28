import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

/// A scratch Cursor config folder, removed after the test or group that
/// made it, its `hooks.json` holding [hooks] when given (mechanics only).
Future<String> cursorConfig({String? hooks}) async {
  final folder = await Directory.systemTemp.createTemp('cursor.');
  addTearDown(() => folder.delete(recursive: true));
  if (hooks != null) {
    await File('${folder.path}/hooks.json').writeAsString(hooks);
  }
  return folder.path;
}

/// The names of the files in [folder], sorted.
List<String> filesIn(String folder) => [
  for (final entity in Directory(folder).listSync())
    entity.uri.pathSegments.last,
]..sort();

/// Ruddr adds Cursor's prompt's and stop's entries to your own
/// `hooks.json` before each Cursor agent launches (L242; other-agents/p11
/// A), with no OK asked: without them Cursor runs neither of its plugin's
/// hooks. It keeps every other entry, and a file that isn't Cursor's hooks
/// object is left as it is, the launch going on.
void main() {
  withServerpod(
    'Cursor\'s event entries at launch',
    (sessionBuilder, _) {
      group(
        'Given a Cursor config folder whose hooks.json holds Orca\'s stop and tool entries,',
        () {
          late String config;
          late ChatWorld world;

          setUpAll(() async {
            config = await cursorConfig(
              hooks:
                  '{"version": 1, "hooks": {'
                  '"stop": [{"command": "/opt/orca/stop.sh", "timeout": 5}], '
                  '"preToolUse": [{"command": "/opt/orca/tool.sh"}]}}',
            );
            world = await ChatWorld.start(
              sessionBuilder,
              homes: {AgentKind.cursor: config},
            );
          });

          group('when a Cursor chat launches,', () {
            late Object? hooks;

            setUpAll(() async {
              await world.launch(kind: AgentKind.cursor);
              hooks = jsonDecode(
                await File('$config/hooks.json').readAsString(),
              );
            });

            test(
              'then hooks.json names Ruddr\'s prompt\'s entry, and its stop\'s after Orca\'s, Orca\'s tool entry kept.',
              () {
                expect(hooks, {
                  'version': 1,
                  'hooks': {
                    'stop': [
                      {'command': '/opt/orca/stop.sh', 'timeout': 5},
                      {'command': "cat >/dev/null; echo '{}'"},
                    ],
                    'preToolUse': [
                      {'command': '/opt/orca/tool.sh'},
                    ],
                    'beforeSubmitPrompt': [
                      {'command': "cat >/dev/null; echo '{\"continue\":true}'"},
                    ],
                  },
                });
              },
            );
          });
        },
      );

      group(
        'Given a Cursor config folder whose hooks.json held Orca\'s stop entry, and a first Cursor chat\'s launch added Ruddr\'s entries,',
        () {
          late String config;
          late ChatWorld world;
          late String first;
          late List<String> firstFiles;

          setUpAll(() async {
            config = await cursorConfig(
              hooks:
                  '{"version": 1, "hooks": {'
                  '"stop": [{"command": "/opt/orca/stop.sh"}]}}',
            );
            world = await ChatWorld.start(
              sessionBuilder,
              homes: {AgentKind.cursor: config},
            );
            await world.launch(kind: AgentKind.cursor);
            first = await File('$config/hooks.json').readAsString();
            firstFiles = filesIn(config);
          });

          group('when a second Cursor chat launches,', () {
            late String second;
            late List<String> secondFiles;

            setUpAll(() async {
              await world.launch(kind: AgentKind.cursor);
              second = await File('$config/hooks.json').readAsString();
              secondFiles = filesIn(config);
            });

            test('then hooks.json reads as the first launch left it.', () {
              expect(second, first);
            });

            test(
              'then the folder holds the files the first launch left, hooks.json and its one backup.',
              () {
                expect(secondFiles, [
                  'hooks.json',
                  matches(RegExp(r'^hooks\.json\.bak-\d+$')),
                ]);
                expect(secondFiles, firstFiles);
              },
            );
          });
        },
      );

      group(
        'Given a Cursor config folder whose hooks.json holds its "hooks" as a list, not Cursor\'s hooks object,',
        () {
          const notCursors = '{"version": 1, "hooks": []}';
          late String config;
          late ChatWorld world;
          late List<String> logged;

          setUpAll(() async {
            config = await cursorConfig(hooks: notCursors);
            logged = [];
            world = await ChatWorld.start(
              sessionBuilder,
              homes: {AgentKind.cursor: config},
              log: logged.add,
            );
          });

          group('when a Cursor chat launches,', () {
            late AgentView agent;
            late String hooks;
            late List<String> files;

            setUpAll(() async {
              agent = await world.launch(kind: AgentKind.cursor);
              hooks = await File('$config/hooks.json').readAsString();
              files = filesIn(config);
            });

            test('then its agent runs.', () {
              expect(world.agents.agents[agent.id]?.kind, AgentKind.cursor);
            });

            test(
              'then hooks.json is left as it was, with no backup beside it.',
              () {
                expect(
                  [hooks, files],
                  [
                    notCursors,
                    ['hooks.json'],
                  ],
                );
              },
            );

            test('then the server logs the file\'s path, and why.', () {
              expect(
                logged,
                contains(
                  'cursor: left $config/hooks.json as it is, with no '
                  'prompt\'s or stop\'s entries: "hooks" in hooks.json is not '
                  'an object',
                ),
              );
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
