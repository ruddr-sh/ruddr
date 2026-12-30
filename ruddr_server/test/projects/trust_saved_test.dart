import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart' show AgentKind;
import 'package:ruddr_server/src/projects/agent_keeps.dart';
import 'package:ruddr_server/src/projects/repositories.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../team/support/team_support.dart' show gitRepository;
import '../transcripts/support/fixtures.dart' show scratchFolder;

/// Where a folder's trust goes in each agent's own files (S604;
/// other-agents.md), as Claude 2.1.356's and Codex 0.179's own Yes saves it
/// (docs/probes): a repository's main checkout for any of its worktrees, so
/// none of them asks again, and what stands there is left as it is.
void main() {
  late String home;
  late AgentKeeps keeps;
  late List<String> logged;

  setUp(() async {
    home = (await scratchFolder()).path;
    await Directory('$home/.codex').create();
    logged = [];
    keeps = AgentKeeps.of(
      const {},
      home,
      repositories: Repositories(environment: scratchGit),
      log: logged.add,
    );
  });

  File claude() => File('$home/.claude.json');
  File codex() => File('$home/.codex/config.toml');

  /// The folders Claude's config trusts.
  Set<String> claudeTrusts() {
    if (!claude().existsSync()) return const {};
    final config = jsonDecode(claude().readAsStringSync()) as Map;
    return {
      for (final MapEntry(:key, :value) in (config['projects'] as Map).entries)
        if ((value as Map)['hasTrustDialogAccepted'] == true) key as String,
    };
  }

  /// Trusts [folder] as a Claude chat, then a Codex one, starting there do.
  Future<void> trust(String folder) async {
    await keeps.trust(folder, AgentKind.claude);
    await keeps.trust(folder, AgentKind.codex);
  }

  /// Codex's table trusting [folder], as its own Yes writes it.
  String codexTable(String folder) =>
      '\n[projects."$folder"]\ntrust_level = "trusted"\n';

  Future<void> git(String folder, List<String> args) async {
    final ran = await Process.run('git', [
      '-C',
      folder,
      ...args,
    ], environment: scratchGit);
    if (ran.exitCode != 0) throw StateError('${ran.stderr}');
  }

  group('Given the repository atlas, its worktrees beside it and inside it, '
      "and Codex's config with your model and a comment,", () {
    late String atlas;

    setUp(() async {
      atlas = await gitRepository(name: 'atlas');
      await git(atlas, ['worktree', 'add', '-q', '../atlas-map', '-b', 'map']);
      await git(atlas, ['worktree', 'add', '-q', '.wt/tide', '-b', 'tide']);
      await codex().writeAsString('# Mine\nmodel = "gpt-6"\n');
    });

    group('when the worktree beside it is trusted,', () {
      setUp(() => trust('$atlas-map'));

      test('then Claude trusts atlas itself.', () {
        expect(claudeTrusts(), {atlas});
      });

      test(
        'then Codex trusts atlas itself, the rest of its config as it was.',
        () {
          expect(
            codex().readAsStringSync(),
            '# Mine\nmodel = "gpt-6"\n${codexTable(atlas)}',
          );
        },
      );
    });

    group('when the worktree inside it is trusted,', () {
      setUp(() => trust('$atlas/.wt/tide'));

      test('then Claude trusts atlas itself.', () {
        expect(claudeTrusts(), {atlas});
      });

      test(
        'then Codex trusts atlas itself, the rest of its config as it was.',
        () {
          expect(
            codex().readAsStringSync(),
            '# Mine\nmodel = "gpt-6"\n${codexTable(atlas)}',
          );
        },
      );
    });

    test(
      'when it is trusted through a link to it, '
      'then Claude trusts atlas by its own path, which it goes by.',
      () async {
        await Link('$home/shortcut').create(atlas);
        await trust('$home/shortcut');

        expect(claudeTrusts(), {atlas});
      },
    );

    group('when both its worktrees are trusted at once,', () {
      setUp(
        () => Future.wait([
          trust('$atlas-map'),
          trust('$atlas/.wt/tide'),
        ]),
      );

      test('then Codex has one table, of atlas.', () {
        expect(
          codex().readAsStringSync(),
          '# Mine\nmodel = "gpt-6"\n${codexTable(atlas)}',
        );
      });
    });
  });

  group('Given two repositories, atlas and harbor,', () {
    late String atlas;
    late String harbor;

    setUp(() async {
      atlas = await gitRepository(name: 'atlas');
      harbor = await gitRepository(name: 'harbor');
    });

    group('when both are trusted at once,', () {
      setUp(() => Future.wait([trust(atlas), trust(harbor)]));

      test('then Claude trusts both.', () {
        expect(claudeTrusts(), {atlas, harbor});
      });

      test('then Codex trusts both.', () {
        expect(
          codex().readAsStringSync(),
          allOf(contains(codexTable(atlas)), contains(codexTable(harbor))),
        );
      });
    });
  });

  group('Given a worktree of atlas that you trust in both agents, '
      'and nothing of atlas itself, '
      'and both configs last written in 2020,', () {
    final written = DateTime(2020);
    late String worktree;

    setUp(() async {
      final atlas = await gitRepository(name: 'atlas');
      await git(atlas, ['worktree', 'add', '-q', '../atlas-map', '-b', 'map']);
      worktree = '$atlas-map';
      await claude().writeAsString(
        '{"projects":{"$worktree":{"hasTrustDialogAccepted":true},'
        '"$atlas":{"hasTrustDialogAccepted":false}}}',
      );
      await codex().writeAsString(codexTable(worktree));
      await claude().setLastModified(written);
      await codex().setLastModified(written);
    });

    group('when it is trusted again,', () {
      setUp(() => trust(worktree));

      test("then Claude's config isn't written.", () {
        expect(claude().lastModifiedSync(), written);
      });

      test("then Codex's config isn't written.", () {
        expect(codex().lastModifiedSync(), written);
      });
    });
  });

  group('Given atlas, which Claude noted before you answered, '
      'and which you refused in Codex,', () {
    late String atlas;
    late String refused;

    setUp(() async {
      atlas = await gitRepository(name: 'atlas');
      await git(atlas, ['worktree', 'add', '-q', '../atlas-map', '-b', 'map']);
      refused = '[projects."$atlas"]\ntrust_level = "untrusted" # no\n';
      await claude().writeAsString(
        '{"projects":{"$atlas":'
        '{"hasTrustDialogAccepted":false,"allowedTools":["Read"]}}}',
      );
      await codex().writeAsString(refused);
    });

    group('when a worktree of it is trusted,', () {
      setUp(() => trust('$atlas-map'));

      test("then Claude trusts atlas, its entry's other keys kept.", () {
        expect(jsonDecode(claude().readAsStringSync()), {
          'projects': {
            atlas: {
              'hasTrustDialogAccepted': true,
              'allowedTools': ['Read'],
            },
          },
        });
      });

      test('then it stays refused in Codex, byte for byte.', () {
        expect(codex().readAsStringSync(), refused);
      });
    });
  });

  group('Given atlas, which you trust in Codex, '
      'and a worktree of it, which you refused there,', () {
    late String worktree;
    late String before;

    setUp(() async {
      final atlas = await gitRepository(name: 'atlas');
      await git(atlas, ['worktree', 'add', '-q', '../atlas-map', '-b', 'map']);
      worktree = '$atlas-map';
      before =
          '[projects."$atlas"]\ntrust_level = "trusted"\n'
          '[projects."$worktree"]\ntrust_level = "untrusted"\n';
      await codex().writeAsString(before);
    });

    test('when it is trusted, '
        "then Codex's config is as it was.", () async {
      await trust(worktree);

      expect(codex().readAsStringSync(), before);
    });
  });

  group('Given a folder in no repository,', () {
    late String folder;

    setUp(() async {
      final parent = await Directory('/dev/shm').createTemp('plain.');
      addTearDown(() => parent.delete(recursive: true));
      folder = '${parent.path}/tide';
      await Directory(folder).create();
    });

    group('when it is trusted,', () {
      setUp(() => trust(folder));

      test('then Claude trusts it itself.', () {
        expect(claudeTrusts(), {folder});
      });

      test('then Codex trusts it itself.', () {
        expect(codex().readAsStringSync(), codexTable(folder));
      });
    });
  });

  group('Given your home, in no repository, with the folder tide in it,', () {
    setUp(() async {
      await Directory('$home/tide').create();
    });

    group('when the home itself is trusted,', () {
      setUp(() => trust(home));

      test('then Claude trusts no folder, so it still asks in tide.', () {
        expect(claudeTrusts(), isEmpty);
      });

      test(
        'then Codex trusts the home alone, which reaches no folder in it.',
        () {
          expect(codex().readAsStringSync(), codexTable(home));
        },
      );
    });
  });

  group('Given your home, which Claude trusts already,', () {
    late String config;

    setUp(() async {
      config = '{"projects": {"$home": {"hasTrustDialogAccepted": true}}}';
      await File('$home/.claude.json').writeAsString(config);
    });

    test(
      'when the home is trusted, '
      "then Claude's config stays as it was.",
      () async {
        await trust(home);

        expect(File('$home/.claude.json').readAsStringSync(), config);
      },
    );
  });

  group('Given your home, itself a repository for your dotfiles,', () {
    setUp(() async {
      await git(home, ['init', '-q']);
      await Directory('$home/code/tide').create(recursive: true);
    });

    group('when the home itself is trusted,', () {
      setUp(() => trust(home));

      test('then Claude trusts no folder.', () {
        expect(claudeTrusts(), isEmpty);
      });

      test('then Codex trusts the home alone.', () {
        expect(codex().readAsStringSync(), codexTable(home));
      });
    });

    group('when a folder in it is trusted,', () {
      setUp(() => trust('$home/code/tide'));

      test('then Claude trusts that folder alone, never your home.', () {
        expect(claudeTrusts(), {'$home/code/tide'});
      });

      test('then Codex trusts that folder alone, never your home.', () {
        expect(codex().readAsStringSync(), codexTable('$home/code/tide'));
      });
    });
  });

  group("Given Codex's config with harbor trusted in projects on one line, "
      'and a comment after it,', () {
    late String atlas;

    setUp(() async {
      atlas = await gitRepository(name: 'atlas');
      await codex().writeAsString(
        'projects = { "/srv/harbor" = { trust_level = "trusted" } } # mine\n'
        'model = "gpt-6"\n',
      );
    });

    test('when atlas is trusted, '
        'then it joins harbor on that line, the rest as it was.', () async {
      await trust(atlas);

      expect(
        codex().readAsStringSync(),
        'projects = { "/srv/harbor" = { trust_level = "trusted" }, '
        '"$atlas" = { trust_level = "trusted" } } # mine\n'
        'model = "gpt-6"\n',
      );
    });
  });

  group("Given Codex's config with projects on one line, and none in it,", () {
    late String atlas;

    setUp(() async {
      atlas = await gitRepository(name: 'atlas');
      await codex().writeAsString('projects = {}\n');
    });

    test('when atlas is trusted, '
        'then it is the one there.', () async {
      await trust(atlas);

      expect(
        codex().readAsStringSync(),
        'projects = {"$atlas" = { trust_level = "trusted" }}\n',
      );
    });
  });

  group("Given Codex's config with harbor trusted in projects on one line, "
      'and that key in quotes,', () {
    late String atlas;

    setUp(() async {
      atlas = await gitRepository(name: 'atlas');
      await codex().writeAsString(
        '"projects" = { "/srv/harbor" = { trust_level = "trusted" } }\n',
      );
    });

    test('when atlas is trusted, '
        'then it joins harbor on that line.', () async {
      await trust(atlas);

      expect(
        codex().readAsStringSync(),
        '"projects" = { "/srv/harbor" = { trust_level = "trusted" }, '
        '"$atlas" = { trust_level = "trusted" } }\n',
      );
    });
  });

  group("Given Codex's config with atlas's table, which says no trust, "
      'and your instructions showing that same table as an example,', () {
    late String atlas;
    late String example;

    setUp(() async {
      atlas = await gitRepository(name: 'atlas');
      example =
          'developer_instructions = """\n'
          '[projects."$atlas"]\n'
          '"""\n';
      await codex().writeAsString(
        '$example\n[projects."$atlas"] # mine\n\n[tui]\ntheme = "ansi"\n',
      );
    });

    test('when atlas is trusted, '
        'then its own table says so, the rest as it was.', () async {
      await trust(atlas);

      expect(
        codex().readAsStringSync(),
        '$example\n[projects."$atlas"] # mine\ntrust_level = "trusted"\n'
        '\n[tui]\ntheme = "ansi"\n',
      );
    });
  });

  group(
    "Given a worktree of atlas whose own table in Codex's config says no trust, "
    'and atlas refused there,',
    () {
      late String worktree;
      late String before;

      setUp(() async {
        final atlas = await gitRepository(name: 'atlas');
        await git(atlas, [
          'worktree',
          'add',
          '-q',
          '../atlas-map',
          '-b',
          'map',
        ]);
        worktree = '$atlas-map';
        before =
            '[projects."$worktree"]\n'
            '[projects."$atlas"]\ntrust_level = "untrusted"\n';
        await codex().writeAsString(before);
      });

      test('when it is trusted, '
          'then atlas stays refused, byte for byte.', () async {
        await trust(worktree);

        expect(codex().readAsStringSync(), before);
      });
    },
  );

  group("Given a Codex config that isn't TOML,", () {
    const broken = 'model = \n';
    late String atlas;

    setUp(() async {
      atlas = await gitRepository(name: 'atlas');
      await codex().writeAsString(broken);
    });

    group('when atlas is trusted,', () {
      setUp(() => trust(atlas));

      test('then it is as you left it.', () {
        expect(codex().readAsStringSync(), broken);
      });

      test('then Claude trusts atlas all the same.', () {
        expect(claudeTrusts(), {atlas});
      });

      test('then why Codex will ask is logged.', () {
        expect(
          logged,
          contains(startsWith('could not trust $atlas for codex')),
        );
      });
    });
  });
}
