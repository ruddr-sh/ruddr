import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/codex/codex_hooks.dart';
import 'package:ruddr_server/src/codex/codex_leaves.dart';
import 'package:test/test.dart';

import '../support/scratch_files.dart';

/// What Ruddr wrote in your Codex's own files comes back out of them as
/// Ruddr is removed, and nothing else does (L709): its hooks, their trust,
/// and its file of rules.
void main() {
  /// A Codex home of its own, holding [files].
  Future<String> codexHome([Map<String, String> files = const {}]) async {
    final home = await newScratch('codex-leaves');
    await writeFiles(home, files);
    return home;
  }

  /// Ruddr's hooks added to [home], as its installer adds them.
  Future<void> addRuddrs(String home) => installCodexHooks(
    codexHome: home,
    entries: const [codexSessionStartEntry, codexPermissionEntry],
  );

  String read(String home, String file) =>
      File('$home/$file').readAsStringSync();

  /// [command], as JSON writes it.
  String quoted(String command) => jsonEncode(command);

  group("Given a Codex whose hooks are Ruddr's alone, with Ruddr's rules,", () {
    late String home;
    late List<String> said;

    setUp(() async {
      home = await codexHome();
      await addRuddrs(home);
      await installCodexUnitRule(codexHome: home);
      said = [];
    });

    test('when Ruddr is removed, '
        'then neither file is there.', () async {
      await leaveCodexHome(home, said.add);

      expect(
        [
          File('$home/hooks.json').existsSync(),
          File('$home/rules/ruddr.rules').existsSync(),
        ],
        [false, false],
      );
    });

    test('when Ruddr is removed, '
        'then it says what it took out.', () async {
      await leaveCodexHome(home, said.add);

      expect(said, [
        "Ruddr's hooks are out of $home/hooks.json.",
        '$home/rules/ruddr.rules is removed.',
      ]);
    });

    test('when Ruddr is removed twice, '
        'then the second time says nothing.', () async {
      await leaveCodexHome(home, (_) {});

      await leaveCodexHome(home, said.add);

      expect(said, isEmpty);
    });
  });

  test("Given Ruddr's hooks beside one of yours at the same event, "
      'when Ruddr is removed, '
      'then yours alone is there.', () async {
    final home = await codexHome({
      'hooks.json':
          '{"hooks": {"SessionStart": [{"hooks": '
          '[{"type": "command", "command": "~/bin/mine.sh"}]}]}}',
    });
    await addRuddrs(home);

    await leaveCodexHome(home, (_) {});

    expect(jsonDecode(read(home, 'hooks.json')), {
      'hooks': {
        'SessionStart': [
          {
            'hooks': [
              {'type': 'command', 'command': '~/bin/mine.sh'},
            ],
          },
        ],
      },
    });
  });

  test(
    "Given a hooks file you edited since, Ruddr's hook in a group with yours, in an order and with spaces of your own, "
    'when Ruddr is removed, '
    "then all but Ruddr's hook is as you wrote it.",
    () async {
      final home = await codexHome({
        'hooks.json':
            '''
{ "note":   "keep in step with the laptop",
  "hooks": {
     "Stop":  [ {"hooks": [{"command": "~/bin/stop.sh",   "type": "command"}]} ],
     "SessionStart": [
        {"hooks": [{"timeout": 5, "command": "~/bin/mine.sh"}, {"type": "command", "command": ${quoted(codexSessionStartCommand)}}]}
     ]
  }
}
''',
      });

      await leaveCodexHome(home, (_) {});

      expect(read(home, 'hooks.json'), '''
{ "note":   "keep in step with the laptop",
  "hooks": {
     "Stop":  [ {"hooks": [{"command": "~/bin/stop.sh",   "type": "command"}]} ],
     "SessionStart": [
        {"hooks": [{"timeout": 5, "command": "~/bin/mine.sh"}]}
     ]
  }
}
''');
    },
  );

  test(
    "Given a hooks file indented with tabs, Ruddr's hook of before its rename beside yours, "
    'when Ruddr is removed, '
    'then yours reads as it did.',
    () async {
      final home = await codexHome({
        'hooks.json':
            '{\n\t"hooks": {\n\t\t"SessionStart": [\n'
            '\t\t\t{"hooks": [{"command": ${quoted(formerCodexSessionStartCommand)}}]},\n'
            '\t\t\t{"hooks": [{"command": "~/bin/mine.sh"}]}\n'
            '\t\t]\n\t}\n}\n',
      });

      await leaveCodexHome(home, (_) {});

      expect(jsonDecode(read(home, 'hooks.json')), {
        'hooks': {
          'SessionStart': [
            {
              'hooks': [
                {'command': '~/bin/mine.sh'},
              ],
            },
          ],
        },
      });
    },
  );

  test(
    "Given a hook of yours that runs Ruddr's command at another event, "
    'when Ruddr is removed, '
    'then your file is as it was.',
    () async {
      final yours =
          '{"hooks": {"Stop": [{"hooks": '
          '[{"command": ${quoted(codexSessionStartCommand)}}]}]}}';
      final home = await codexHome({'hooks.json': yours});

      await leaveCodexHome(home, (_) {});

      expect(read(home, 'hooks.json'), yours);
    },
  );

  group("Given a hooks file that isn't JSON,", () {
    late String home;
    late List<String> said;
    final broken = '{"hooks": {"SessionStart": [ // mine\n';

    setUp(() async {
      home = await codexHome({'hooks.json': broken});
      said = [];
    });

    test('when Ruddr is removed, '
        'then the file is as it was.', () async {
      await leaveCodexHome(home, said.add);

      expect(read(home, 'hooks.json'), broken);
    });

    test('when Ruddr is removed, '
        "then it says in one line that the file can't be read.", () async {
      await leaveCodexHome(home, said.add);

      expect(said, [
        "$home/hooks.json can't be read, so it stays as it is.",
      ]);
    });
  });

  test(
    "Given a hooks file that is a link to your dotfiles', holding Ruddr's hooks alone, "
    'when Ruddr is removed, '
    'then the link stays, and what it names holds none.',
    () async {
      final home = await codexHome({'dotfiles/hooks.json': '{}'});
      await Link('$home/hooks.json').create('$home/dotfiles/hooks.json');
      await installCodexHooks(
        codexHome: '$home/dotfiles',
        entries: const [codexSessionStartEntry],
      );

      await leaveCodexHome(home, (_) {});

      expect(
        [
          FileSystemEntity.isLinkSync('$home/hooks.json'),
          read(home, 'dotfiles/hooks.json'),
        ],
        [true, '{}\n'],
      );
    },
  );

  group(
    "Given Ruddr's hook standing before one of yours, both trusted in Codex's config,",
    () {
      late String home;

      setUp(() async {
        home = await codexHome();
        await writeFiles(home, {
          'hooks.json': jsonEncode({
            'hooks': {
              'SessionStart': [
                {
                  'hooks': [
                    {'type': 'command', 'command': codexSessionStartCommand},
                  ],
                },
                {
                  'hooks': [
                    {'type': 'command', 'command': '~/bin/mine.sh'},
                  ],
                },
              ],
            },
          }),
          'config.toml':
              '''
model = "gpt-6-luna" # the quick one

[hooks.state."$home/hooks.json:session_start:0:0"]
trusted_hash = "sha256:ruddrs"

[hooks.state."$home/hooks.json:session_start:1:0"]
trusted_hash = "sha256:yours"

[projects."/srv/atlas"]
trust_level = "trusted"
''',
        });
      });

      test(
        'when Ruddr is removed, '
        'then Codex trusts yours where it stands now, and the rest of its config is as it was.',
        () async {
          await leaveCodexHome(home, (_) {});

          expect(read(home, 'config.toml'), '''
model = "gpt-6-luna" # the quick one

[hooks.state."$home/hooks.json:session_start:0:0"]
trusted_hash = "sha256:yours"

[projects."/srv/atlas"]
trust_level = "trusted"
''');
        },
      );
    },
  );
}
