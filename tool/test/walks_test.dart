import 'dart:io';

import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

/// The page's tool, compiled once for every run.
late String tool;

/// The page of one run of the walks (S762), made in a scratch repository of
/// reports as the walks write them: what was walked, whether it holds, and each
/// step in one table, a line a step, a column a system.
void main() {
  setUpAll(() async {
    final build = await Directory.systemTemp.createTemp('walks-tool-');
    addTearDown(() => build.delete(recursive: true));
    tool = '${build.path}/walks.dill';
    final compiled = await Process.run(Platform.resolvedExecutable, [
      'compile',
      'kernel',
      'walks.dart',
      '-o',
      tool,
    ]);
    if (compiled.exitCode != 0) throw StateError('${compiled.stderr}');
  });

  test('Given a walk of the same name on Windows and on Linux, '
      'when each took one step alike and one of its own, '
      'then the step they share has one line.', () async {
    final scene = await Scene.at(changes: const []);
    await scene.lists([('Windows', 'day'), ('Linux', 'day')]);
    await scene.report('Windows', 'day', '''
# A day with Ruddr, on Microsoft Windows NT 10.0.26100.0
- **note** Its build: 1f2e3d4.
- **held** Install WSL alone brings Ruddr in.
- **held** A message reaches the agent, and its answer comes.
- **over**
''');
    await scene.report('Linux', 'day', '''
- **held** The command puts Ruddr in, and says so. (2 s)
- **held** A message reaches the agent, and its answer comes. (11 s)
- **over**
''');

    final page = await scene.page();

    expect(page.table, [
      '| Step | Windows | Linux |',
      '|---|---|---|',
      '| **day** | | |',
      '| Install WSL alone brings Ruddr in. | held |  |',
      '| The command puts Ruddr in, and says so. |  | held |',
      '| A message reaches the agent, and its answer comes. | held | held |',
    ]);
  });

  test('Given two walks of one system, '
      'when both took a step alike, '
      'then the step has a line under each.', () async {
    final scene = await Scene.at(changes: const []);
    await scene.lists([('Windows', 'keys'), ('Windows', 'server')]);
    await scene.report('Windows', 'keys', '''
- **failed** A message reaches the agent. [keys-6.png]
- **over**
''');
    await scene.report('Windows', 'server', '''
- **held** A message reaches the agent.
- **over**
''');

    final page = await scene.page();

    expect(page.table.skip(2), [
      '| **keys** | |',
      '| A message reaches the agent. | **failed:** keys-6.png |',
      '| **server** | |',
      '| A message reaches the agent. | held |',
    ]);
  });

  group('Given one walk, of the keys on Windows,', () {
    late Scene scene;

    setUp(() async {
      scene = await Scene.at(changes: const []);
      await scene.lists([('Windows', 'keys')]);
    });

    test('when every step of it held, '
        'then the page says that it holds, and so does its end.', () async {
      await scene.report('Windows', 'keys', '''
- **held** Ruddr opens.
- **over**
''');

      final page = await scene.page();

      expect(page.lines, contains('**It holds.**'));
      expect(page.exitCode, 0);
    });

    group('when a step of it failed,', () {
      late Page page;

      setUp(() async {
        await scene.report('Windows', 'keys', '''
- **held** Ruddr opens.
- **failed** What you type goes in, back by Alt+Tab. [keys-9.png; it holds 'ab']
- **over**
''');
        page = await scene.page();
      });

      test('then its place names its picture, and why.', () {
        expect(
          page.table.last,
          '| What you type goes in, back by Alt+Tab. '
          "| **failed:** keys-9.png; it holds 'ab' |",
        );
      });

      test("then the page says that it doesn't hold, "
          'and so does its end.', () {
        expect(page.lines, contains("**It doesn't hold:** 1 step failed."));
        expect(page.exitCode, 1);
      });
    });

    test("when a step of it couldn't be read, "
        'then its place says so with its picture, '
        'and the page that it holds.', () async {
      await scene.report('Windows', 'keys', '''
- **can't read** Its window works by then. [4-asks-first.png] (30 s)
- **over**
''');

      final page = await scene.page();

      expect(
        page.table.last,
        "| Its window works by then. | **can't read:** 4-asks-first.png |",
      );
      expect(page.lines, contains('**It holds.**'));
    });

    test("when a step of it wasn't shown, "
        'then its place says why.', () async {
      await scene.report('Windows', 'keys', '''
- **not shown** It comes back once this PC wakes. [a runner can't sleep]
- **over**
''');

      final page = await scene.page();

      expect(
        page.table.last,
        "| It comes back once this PC wakes. | **not shown:** a runner can't sleep |",
      );
    });

    test('when it took a step twice, and the first time failed, '
        'then the step failed.', () async {
      await scene.report('Windows', 'keys', '''
- **failed** Ruddr opens. [one-x11.png]
- **held** Ruddr opens.
- **over**
''');

      final page = await scene.page();

      expect(page.table.last, '| Ruddr opens. | **failed:** one-x11.png |');
    });

    test('when it was cut short, with every step so far held, '
        "then the page names it, and doesn't hold.", () async {
      await scene.report('Windows', 'keys', '- **held** Ruddr opens.\n');

      final page = await scene.page();

      expect(page.lines, contains('- **Windows:** 1 held; cut short: keys.'));
      expect(page.exitCode, 1);
    });

    test('when it left no report, '
        "then the page names it, and doesn't hold.", () async {
      final page = await scene.page();

      expect(
        page.lines,
        contains('- **Windows:** nothing was walked; no report from keys.'),
      );
      expect(page.exitCode, 1);
    });
  });

  test(
    'Given two walks taken on a PC of ours, listed with what they are of, '
    'when the page is made of that list, '
    'then it says what they are of first, and where each is word for word.',
    () async {
      final scene = await Scene.at(changes: const []);
      await scene.report('Debian 13', 'removal', '''
- **held** --remove takes the app out
- **over**
''');
      await scene.report('Debian 13', 'update', '''
- **held** the app updates its server
- **not shown** install.sh --back puts the version before back [it has none]
- **over**
''');

      final page = await scene.pageOf('''
# The release walked is of 1a2b3c4d5e.
# No ARM PC was tried.
Debian 13, removal
Debian 13, update
''');

      expect(page.lines, [
        'The release walked is of 1a2b3c4d5e. No ARM PC was tried.',
        '',
        '**It holds.**',
        '',
        '- **Debian 13:** 1 not shown, 2 held.',
        '',
        'What was typed and read in a walk is word for word in its folder here, '
            'as `Debian 13, removal/screen.txt`.',
        '',
        '| Step | Debian 13 |',
        '|---|---|',
        '| **removal** | |',
        '| --remove takes the app out | held |',
        '| **update** | |',
        '| the app updates its server | held |',
        '| install.sh --back puts the version before back | **not shown:** it '
            'has none |',
      ]);
    },
  );

  test("Given this repository's own list of the walks, "
      'when none of them left a report, '
      'then the page names every walk of each system Ruddr runs on, '
      "and doesn't hold.", () async {
    final scene = await Scene.at(changes: const []);
    await scene.takesList(File('../.github/workflows/walks.yml'));

    final page = await scene.page();

    const linux =
        'first, messages, drops, window, one, closed, looks, reader, '
        'keyring, server, gone';
    expect(page.lines.where((line) => line.startsWith('- **')), [
      '- **Windows 2025:** nothing was walked; no report from messages, '
          'drops, window, taskbar, keys, kept, one, closed, looks, screens, '
          'server, gone.',
      '- **Windows 2022:** nothing was walked; no report from messages, '
          'window, closed, server, gone.',
      '- **Ubuntu 24.04:** nothing was walked; no report from $linux.',
      '- **Ubuntu 26.04:** nothing was walked; no report from $linux.',
      '- **Fedora 45:** nothing was walked; no report from $linux.',
      '- **macOS 26:** nothing was walked; no report from first, own, '
          'messages, drops, window, closed, fullscreen, server.',
    ]);
    expect(page.exitCode, 1);
  });

  test("Given this repository's own list of the walks, "
      'when one of them is taken again alone, by hand, through Look, '
      'then Look offers the machine that each is walked on.', () {
    final walks = loadYaml(
      File('../.github/workflows/walks.yml').readAsStringSync(),
    );
    final look = loadYaml(
      File('../.github/workflows/look.yml').readAsStringSync(),
    );

    final offered = look['on']['workflow_dispatch']['inputs']['os']['options'];

    expect(offered, containsAll(machinesOf(walks)));
  });

  test('Given a commit that differs from `main` in a walk alone, '
      'when the page is made, '
      'then it says `main` as it is, first of all.', () async {
    final scene = await Scene.at(
      changes: const ['ruddr_flutter/windows/day_look.ps1'],
    );
    await scene.lists([('Windows', 'day')]);

    final page = await scene.page();

    expect(page.lines.first, '**`main` as it is**, at ${await scene.head()}.');
  });

  test('Given a commit that changes the app beside a walk, '
      'when the page is made, '
      "then it says first that it isn't `main`, "
      "and names the app's file alone.", () async {
    final scene = await Scene.at(
      changes: const [
        'ruddr_flutter/lib/src/shell/window_bar.dart',
        'ruddr_flutter/linux/day_look.py',
      ],
    );
    await scene.lists([('Windows', 'day')]);

    final page = await scene.page();

    expect(
      page.lines.first,
      startsWith('**Not `main` as it is.** ${await scene.head()} '),
    );
    expect(page.lines.where((line) => line.startsWith('- `')), [
      '- `ruddr_flutter/lib/src/shell/window_bar.dart`',
    ]);
  });

  test(
    'Given a commit of `main` that two came after with no change to the app, '
    'when the page is made, '
    "then it says `main` as it is, and how many it's without.",
    () async {
      final scene = await Scene.at(changes: const []);
      await scene.lists([('Windows', 'day')]);
      await scene.mainMovesOn(changing: const [null, null]);

      final page = await scene.page();

      expect(
        page.lines.first,
        '**`main` as it is**, at ${await scene.head()}, '
        'without its 2 newest commits.',
      );
    },
  );

  test('Given a commit that changes a walk alone, '
      "and one that `main` has since, which changes the app, "
      'when the page is made, '
      "then it says first that it isn't `main`, "
      "and names the app's file.", () async {
    final scene = await Scene.at(
      changes: const ['ruddr_flutter/linux/day_look.py'],
    );
    await scene.lists([('Windows', 'day')]);
    await scene.mainMovesOn(
      changing: const ['ruddr_flutter/lib/src/shell/window_bar.dart'],
    );

    final page = await scene.page();

    expect(
      page.lines.first,
      '**Not `main` as it is.** ${await scene.head()}, without its newest '
      'commit, differs from it in one file:',
    );
    expect(page.lines.where((line) => line.startsWith('- `')), [
      '- `ruddr_flutter/lib/src/shell/window_bar.dart`',
    ]);
  });
}

/// The machine of each walk that [walks], a workflow, lists.
Set<String> machinesOf(dynamic walks) => {
  for (final job in (walks['jobs'] as YamlMap).values)
    if (job case {'strategy': {'matrix': {'include': final YamlList listed}}})
      for (final each in listed) each['os'] as String,
};

/// The page as the tool left it, and how it ended.
final class Page {
  Page(this.lines, this.exitCode);

  final List<String> lines;
  final int exitCode;

  List<String> get table => [
    for (final line in lines)
      if (line.startsWith('|')) line,
  ];
}

/// A scratch repository at the commit that was walked, with what the walks
/// left beside it (mechanics only).
final class Scene {
  Scene._(this.repo);

  /// One whose `main` has a commit, and HEAD one over it that changes the
  /// files [changes] names, or none.
  static Future<Scene> at({required List<String> changes}) async {
    final folder = await Directory.systemTemp.createTemp('walks-repo-');
    addTearDown(() => folder.delete(recursive: true));
    final scene = Scene._(folder);
    await scene._git(['init', '--quiet', '--initial-branch=main']);
    await scene._git(['commit', '--quiet', '--allow-empty', '-m', 'main']);
    await scene._git(['checkout', '--quiet', '-b', 'look']);
    for (final path in changes) {
      final file = File('${folder.path}/$path');
      await file.create(recursive: true);
      await file.writeAsString('changed');
    }
    if (changes.isNotEmpty) {
      await scene._git(['add', '.']);
      await scene._git(['commit', '--quiet', '-m', 'look']);
    }
    return scene;
  }

  final Directory repo;

  File get _list => File('${repo.path}/.github/workflows/walks.yml');

  /// Has the workflow list [walks], each its system and its name.
  Future<void> lists(List<(String, String)> walks) async {
    await _list.create(recursive: true);
    await _list.writeAsString(
      [
        'jobs:',
        '  package:',
        '    uses: ./.github/workflows/look.yml',
        '  walks:',
        '    strategy:',
        '      matrix:',
        '        include:',
        for (final (system, walk) in walks)
          '          - { system: $system, os: a-runner, walk: $walk }',
      ].join('\n'),
    );
  }

  /// Has it be [list].
  Future<void> takesList(File list) async {
    await _list.create(recursive: true);
    await list.copy(_list.path);
  }

  /// Leaves [text] as the report of [system]'s walk [walk].
  Future<void> report(String system, String walk, String text) async {
    final file = File('${repo.path}/left/$system, $walk/report.md');
    await file.create(recursive: true);
    await file.writeAsString(text);
  }

  /// Gives `main` a commit more for each of [changing], the file it changes,
  /// null for none.
  Future<void> mainMovesOn({required List<String?> changing}) async {
    await _git(['checkout', '--quiet', 'main']);
    for (final path in changing) {
      if (path != null) {
        final file = File('${repo.path}/$path');
        await file.create(recursive: true);
        await file.writeAsString('changed');
        await _git(['add', path]);
      }
      await _git(['commit', '--quiet', '--allow-empty', '-m', 'more']);
    }
    await _git(['checkout', '--quiet', 'look']);
  }

  /// Makes the page of what the walks left.
  Future<Page> page() => _pageBy(['--main', 'main']);

  /// Makes the page of what the walks of [list] left, on a PC of ours.
  Future<Page> pageOf(String list) async {
    await File('${repo.path}/walks.txt').writeAsString(list);
    return _pageBy(['--listed', 'walks.txt']);
  }

  Future<Page> _pageBy(List<String> listed) async {
    final ran = await Process.run(Platform.resolvedExecutable, [
      tool,
      'page',
      ...listed,
      'left',
      'page.md',
    ], workingDirectory: repo.path);
    final page = File('${repo.path}/page.md');
    if (!page.existsSync()) throw StateError('no page: ${ran.stderr}');
    return Page(await page.readAsLines(), ran.exitCode);
  }

  Future<String> head() => _git(['rev-parse', '--short=9', 'HEAD']);

  Future<String> _git(List<String> arguments) async {
    final ran = await Process.run(
      'git',
      arguments,
      workingDirectory: repo.path,
      environment: const {
        'GIT_CONFIG_GLOBAL': '/dev/null',
        'GIT_CONFIG_NOSYSTEM': '1',
        'GIT_AUTHOR_NAME': 'Ruddr test',
        'GIT_AUTHOR_EMAIL': 'test@example.invalid',
        'GIT_COMMITTER_NAME': 'Ruddr test',
        'GIT_COMMITTER_EMAIL': 'test@example.invalid',
      },
    );
    if (ran.exitCode != 0) {
      throw StateError('git ${arguments.join(' ')}: ${ran.stderr}');
    }
    return '${ran.stdout}'.trim();
  }
}
