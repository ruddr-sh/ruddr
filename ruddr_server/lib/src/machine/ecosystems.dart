import '../generated/protocol.dart';

/// What each ecosystem runs and leaves on the disk (S163; machine.md, An
/// agent's parts, A worktree's parts), as data in one place: the runners'
/// table, which finds what a process is by its command line, and the
/// folders' table, which finds what a folder git ignores is by its name. A
/// new language is new rows, so nothing is one language's alone.
abstract final class Ecosystems {
  /// The runners, the first that matches a process naming it: each
  /// ecosystem's tests, builds and language servers, then the tools the
  /// agents run. A process none matches is one of the rest.
  static const runners = <Runner>[
    // Dart and Flutter.
    Runner.tests('flutter test', ['flutter'], words: ['test']),
    Runner.builds('flutter build', ['flutter'], words: ['build']),
    Runner.tests('dart test', ['dart'], words: ['test']),
    Runner.builds('dart compile', ['dart'], words: ['compile']),
    Runner.builds('build_runner', ['dart'], words: ['run', 'build_runner']),
    Runner.languageServers(
      'Dart analysis server',
      ['dart'],
      words: ['language-server'],
    ),
    Runner.languageServers('Dart analysis server', ['analysis_server']),
    // Python.
    Runner.tests('pytest', ['pytest', 'py.test']),
    Runner.tests('unittest', ['unittest']),
    Runner.tests('tox', ['tox', 'nox']),
    Runner.languageServers('pyright', [
      'pyright-langserver',
      'basedpyright-langserver',
    ]),
    Runner.languageServers('pylsp', ['pylsp']),
    // JavaScript and TypeScript.
    Runner.tests('jest', ['jest']),
    Runner.tests('vitest', ['vitest']),
    Runner.tests('mocha', ['mocha', '_mocha']),
    Runner.tests('playwright test', ['playwright'], words: ['test']),
    Runner.tests('npm test', ['npm', 'pnpm', 'yarn', 'bun'], words: ['test']),
    Runner.builds('npm run build', ['npm', 'pnpm'], words: ['run', 'build']),
    Runner.builds('yarn build', ['yarn', 'bun'], words: ['build']),
    Runner.builds('tsc', ['tsc']),
    Runner.builds('webpack', ['webpack']),
    Runner.builds('vite build', ['vite'], words: ['build']),
    Runner.builds('esbuild', ['esbuild']),
    Runner.languageServers('tsserver', ['tsserver']),
    Runner.languageServers('typescript-language-server', [
      'typescript-language-server',
    ]),
    // Go.
    Runner.tests('go test', ['go'], words: ['test']),
    Runner.builds('go build', ['go'], words: ['build']),
    Runner.languageServers('gopls', ['gopls']),
    // Rust.
    Runner.tests('cargo test', ['cargo'], words: ['test']),
    Runner.tests('cargo nextest', ['cargo'], words: ['nextest']),
    Runner.builds('cargo build', ['cargo'], words: ['build']),
    Runner.builds('cargo check', ['cargo'], words: ['check']),
    Runner.languageServers('rust-analyzer', ['rust-analyzer']),
    // The JVM's: Gradle's and Maven's tests, then their builds.
    Runner.tests('gradle test', ['gradle'], tasks: true),
    Runner.builds('gradle', ['gradle']),
    Runner.tests('mvn test', ['mvn'], words: ['test']),
    Runner.tests('mvn verify', ['mvn'], words: ['verify']),
    Runner.builds('mvn', ['mvn']),
    Runner.languageServers('jdtls', ['jdtls']),
    // C and C++, Swift, .NET and Ruby.
    Runner.builds('make', ['make', 'gmake']),
    Runner.builds('cmake', ['cmake']),
    Runner.builds('ninja', ['ninja']),
    Runner.tests('ctest', ['ctest']),
    Runner.languageServers('clangd', ['clangd']),
    Runner.tests('swift test', ['swift'], words: ['test']),
    Runner.builds('swift build', ['swift'], words: ['build']),
    Runner.languageServers('sourcekit-lsp', ['sourcekit-lsp']),
    Runner.tests('dotnet test', ['dotnet'], words: ['test']),
    Runner.builds('dotnet build', ['dotnet'], words: ['build']),
    Runner.tests('rspec', ['rspec']),
    Runner.languageServers('ruby-lsp', ['ruby-lsp']),
    // The tools the agents run, each by its own name.
    Runner.tools(['git', 'gh']),
    Runner.tools(['dart', 'flutter', 'pub']),
    Runner.tools(['node', 'npm', 'npx', 'pnpm', 'yarn', 'bun', 'deno']),
    Runner.tools(['python', 'pip', 'pip3', 'uv', 'poetry']),
    Runner.tools(['cargo', 'rustc', 'go', 'java', 'ruby']),
    Runner.tools(['bash', 'sh', 'dash', 'zsh', 'fish']),
  ];

  /// The folders a worktree's builds and tools leave, by name, as git
  /// ignores them; any other git ignores is one of the rest. A name ending
  /// in `*` is any name it starts.
  static const folders = <DiskPartKind, List<String>>{
    DiskPartKind.buildOutputs: [
      'build',
      'target',
      'dist',
      'out',
      'obj',
      'coverage',
      '.next',
      '.nuxt',
      '.svelte-kit',
      '.output',
      '_build',
      '.build',
      'DerivedData',
      'cmake-build-*',
    ],
    DiskPartKind.toolCaches: [
      '.dart_tool',
      '.pub-cache',
      'node_modules',
      '.venv',
      'venv',
      '__pycache__',
      '.pytest_cache',
      '.mypy_cache',
      '.ruff_cache',
      '.tox',
      '.nox',
      '.gradle',
      '.cxx',
      '.cache',
      '.turbo',
      '.parcel-cache',
      '.terraform',
      '.bundle',
      'Pods',
      'vendor',
      'deps',
      '.stack-work',
      'elm-stuff',
    ],
  };

  /// What [command] runs, as the first of [runners] that names it finds;
  /// else, for an interpreter running a script none names, the tool the
  /// interpreter is, as `python` of `python3 tidy.py`; null for none.
  static Run? runOf(List<String> command) {
    final (:program, :words) = programOf(command);
    if (program == null) return null;
    for (final runner in runners) {
      if (runner.runs(program, words)) {
        return (kind: runner.kind, command: runner.command ?? program);
      }
    }
    final binary = programOf(command.take(1).toList()).program;
    if (binary == null || binary == program) return null;
    for (final runner in runners) {
      if (runner.kind == MachinePartKind.tools &&
          runner.runs(binary, const [])) {
        return (kind: MachinePartKind.tools, command: binary);
      }
    }
    return null;
  }

  /// What a folder named [name] that git ignores is: a build's output or a
  /// tool's cache, as [folders] names it; null for any other.
  static DiskPartKind? folderKindOf(String name) {
    for (final MapEntry(key: kind, value: names) in folders.entries) {
      for (final each in names) {
        if (each.endsWith('*')
            ? name.startsWith(each.substring(0, each.length - 1))
            : name == each) {
          return kind;
        }
      }
    }
    return null;
  }

  /// The program [command] runs and its words after it, options left
  /// out, with the value after each that takes one ([_programValued]), as
  /// Maven's `-f pom.xml`, and a toolchain cargo's `+nightly` names. An
  /// interpreter's program is the script it runs, as `jest` of
  /// `node node_modules/.bin/jest`, the module of `python -m pytest`, or
  /// the main class of a JVM's, as Gradle's wrapper; `env` and its
  /// variables before it are left out. A program is named as its file is,
  /// its folder and its extension left out, as `flutter_tools.snapshot`
  /// runs `flutter`. A command of one word holding spaces, as one that set
  /// its own, is read as its words.
  static ({String? program, List<String> words}) programOf(
    List<String> command,
  ) {
    var line = command.length == 1 && command.single.contains(' ')
        ? command.single.split(RegExp(r'\s+'))
        : command;
    if (line.isEmpty) return (program: null, words: const []);
    var program = _named(line.first);
    var at = 1;
    // `env` and the variables it sets.
    if (program == 'env') {
      while (at < line.length &&
          (line[at].startsWith('-') || line[at].contains('='))) {
        at++;
      }
      if (at >= line.length) return (program: program, words: const []);
      program = _named(line[at]);
      at++;
    }
    final interpreter = _interpreters[program];
    if (interpreter != null) {
      while (at < line.length) {
        final word = line[at];
        if (interpreter == 'python' && word == '-m' && at + 1 < line.length) {
          program = line[at + 1];
          at += 2;
          break;
        }
        if (interpreter == 'java' && word == '-jar' && at + 1 < line.length) {
          program = _named(line[at + 1]);
          at += 2;
          break;
        }
        if (word.startsWith('-')) {
          at += (_valued[interpreter] ?? const {}).contains(word) ? 2 : 1;
          continue;
        }
        // A word of its own, as dart's `test`, is its program's; a path or
        // a JVM's main class is the program.
        final script =
            interpreter == 'java' ||
            word.contains('/') ||
            _scripts.any(word.endsWith);
        if (script) {
          program = interpreter == 'java'
              ? (_mainClasses[word] ?? word)
              : _named(word);
          at++;
        }
        break;
      }
    }
    final named = _aliases[program] ?? program;
    final valued = _programValued[named] ?? const <String>{};
    final words = <String>[];
    for (var next = at; next < line.length; next++) {
      final word = line[next];
      if (word.startsWith('-')) {
        if (valued.contains(word)) next++;
        continue;
      }
      if (named == 'cargo' && word.startsWith('+')) continue;
      words.add(word);
    }
    return (program: named, words: words);
  }

  /// The options of the runners' programs that take their value as the
  /// word after them, by program: so that value isn't read as a task or a
  /// goal, as `module/pom.xml` of `mvn -f module/pom.xml test`.
  static const _programValued = <String, Set<String>>{
    'mvn': {
      '-f',
      '--file',
      '-s',
      '--settings',
      '-gs',
      '--global-settings',
      '-t',
      '--toolchains',
      '-pl',
      '--projects',
      '-rf',
      '--resume-from',
      '-P',
      '--activate-profiles',
      '-T',
      '--threads',
      '-b',
      '--builder',
      '-l',
      '--log-file',
      '-D',
      '--define',
    },
    'gradle': {
      '-p',
      '--project-dir',
      '-b',
      '--build-file',
      '-c',
      '--settings-file',
      '-g',
      '--gradle-user-home',
      '-I',
      '--init-script',
      '-x',
      '--exclude-task',
      '-D',
      '--system-prop',
      '-P',
      '--project-prop',
      '--console',
      '--max-workers',
      '--include-build',
    },
    'cargo': {
      '-p',
      '--package',
      '--manifest-path',
      '--target',
      '-j',
      '--jobs',
      '-F',
      '--features',
      '--profile',
      '--bin',
      '--test',
      '--example',
      '--bench',
      '--color',
      '--config',
      '-Z',
      '-C',
      '--target-dir',
    },
    'go': {'-C', '-run', '-p', '-tags', '-o', '-count', '-timeout'},
    'flutter': {'-d', '--device-id', '--local-engine', '--flavor'},
    'npm': {'--prefix', '-w', '--workspace', '-C'},
    'pnpm': {'--filter', '-F', '-C', '--dir'},
    'yarn': {'--cwd'},
    'dotnet': {'--project', '-c', '--configuration', '-f', '--framework'},
    'swift': {'--package-path', '-c', '--configuration'},
  };

  /// [path]'s file, its folder and its extension left out, a Python's
  /// version too.
  static String _named(String path) {
    var name = path.substring(path.lastIndexOf('/') + 1);
    for (final extension in _extensions) {
      if (name.endsWith(extension) && name.length > extension.length) {
        name = name.substring(0, name.length - extension.length);
        break;
      }
    }
    return RegExp(r'^python[0-9.]*$').hasMatch(name) ? 'python' : name;
  }

  /// The interpreters whose program is the script they run, by name: what
  /// kind of options they take.
  static const _interpreters = <String, String>{
    'node': 'node',
    'nodejs': 'node',
    'bun': 'node',
    'deno': 'node',
    'python': 'python',
    'pypy': 'python',
    'dart': 'dart',
    'dartvm': 'dart',
    'dartaotruntime': 'dart',
    'java': 'java',
    'ruby': 'ruby',
    'perl': 'ruby',
    'bash': 'shell',
    'sh': 'shell',
    'dash': 'shell',
    'zsh': 'shell',
  };

  /// The options each kind of interpreter takes a value after: code to
  /// run, as a shell's `-c`, leaves the interpreter its own program.
  static const _valued = <String, Set<String>>{
    'java': {'-cp', '-classpath', '--class-path', '-p', '--module-path'},
    'node': {'-r', '--require', '-e', '--eval', '-p', '--print'},
    'python': {'-c', '-W', '-X'},
    'dart': {'--packages'},
    'ruby': {'-e', '-r', '-I'},
    'shell': {'-c', '-o', '-O'},
  };

  /// The endings of a word that is a script, not a word of its own.
  static const _scripts = [
    '.js',
    '.mjs',
    '.cjs',
    '.ts',
    '.py',
    '.dart',
    '.snapshot',
    '.dill',
    '.sh',
    '.rb',
  ];

  /// The extensions a program's file name drops.
  static const _extensions = [
    '.dart.snapshot',
    '.snapshot',
    '.dart',
    '.dill',
    '.js',
    '.mjs',
    '.cjs',
    '.ts',
    '.py',
    '.jar',
    '.exe',
    '.sh',
    '.rb',
  ];

  /// The JVM's main classes, by the program they are.
  static const _mainClasses = {
    'org.gradle.wrapper.GradleWrapperMain': 'gradle',
    'org.gradle.launcher.GradleMain': 'gradle',
    'org.gradle.launcher.daemon.bootstrap.GradleDaemon': 'gradle',
    'org.codehaus.plexus.classworlds.launcher.Launcher': 'mvn',
  };

  /// Programs known by another name: Dart's own runtimes and its tool's
  /// snapshots, Flutter's tool, Gradle's and Maven's wrappers.
  static const _aliases = {
    'dartvm': 'dart',
    'dartaotruntime': 'dart',
    'dartdev': 'dart',
    'dartdev_aot': 'dart',
    'analysis_server_aot': 'analysis_server',
    'flutter_tools': 'flutter',
    'gradlew': 'gradle',
    'gradle-wrapper': 'gradle',
    'mvnw': 'mvn',
  };
}

/// What a process runs, as the runners' table finds it (S163): its kind,
/// and its command as the table names it.
typedef Run = ({MachinePartKind kind, String command});

/// One row of [Ecosystems.runners] (S163): a process whose program is one
/// of [programs], its first words [words] when given, or for Gradle's
/// [tasks], one of its tasks a test's, is of [kind], named [command], else
/// by its program's name.
final class Runner {
  const Runner.tests(
    String this.command,
    this.programs, {
    this.words = const [],
    this.tasks = false,
  }) : kind = MachinePartKind.tests;
  const Runner.builds(
    String this.command,
    this.programs, {
    this.words = const [],
  }) : kind = MachinePartKind.builds,
       tasks = false;
  const Runner.languageServers(
    String this.command,
    this.programs, {
    this.words = const [],
  }) : kind = MachinePartKind.languageServers,
       tasks = false;
  const Runner.tools(this.programs)
    : kind = MachinePartKind.tools,
      command = null,
      words = const [],
      tasks = false;

  final MachinePartKind kind;
  final String? command;
  final List<String> programs;
  final List<String> words;
  final bool tasks;

  /// Whether a process running [program] with [after] as its words is
  /// this row's.
  bool runs(String program, List<String> after) {
    if (!programs.contains(program)) return false;
    if (tasks) {
      return after.any((task) {
        final name = task.substring(task.lastIndexOf(':') + 1);
        return name == 'check' || name.toLowerCase().startsWith('test');
      });
    }
    if (words.length > after.length) return false;
    for (var at = 0; at < words.length; at++) {
      if (after[at] != words[at]) return false;
    }
    return true;
  }
}
