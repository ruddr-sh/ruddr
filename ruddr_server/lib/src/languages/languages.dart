import 'dart:convert';
import 'dart:io';

import 'package:yaml/yaml.dart';

import 'fault_line.dart' show Fault;

/// How a review's base takes a file its language reads that git keeps
/// none of ([Language.untracked]): the file's [text], read at [from] in
/// the head's folder [head], as it's written at the same place in the
/// base's folder [base], what it names in [head] named in [base], the rest
/// as it was.
typedef Untracked =
    String Function(
      String text, {
      required String from,
      required String head,
      required String base,
    });

/// How a language's configuration is written in a head folder Ruddr makes
/// of its own (S162), as a PR's review worktree is, where no `pub get` or
/// alike ever ran: at each package root, the folder holding [root], that
/// lacks [writes] there, the language's own executable (its
/// [Language.command]'s first word) runs once with [arguments], offline, and
/// with [againArguments], which may download, as you press Try again on one
/// that failed (L725).
/// Whatever it changes besides what git ignores is put back after it, so
/// the head stays as it was prepared, whatever the command writes.
final class Configuring {
  const Configuring({
    required this.root,
    required this.writes,
    required this.arguments,
    this.againArguments,
    this.isMember,
    this.faults = const [],
    this.againFaults = const [],
  });

  /// The file a package's root holds, as Dart's `pubspec.yaml`.
  final String root;

  /// What a run at a package's root writes there, by its path from it, as
  /// Dart's `.dart_tool/package_config.json`: a root holding it runs
  /// nothing.
  final String writes;

  final List<String> arguments;

  /// What Try again runs in place of [arguments], your press the yes to what
  /// it downloads; null for a language that runs the same.
  final List<String>? againArguments;

  /// Whether a [root] that holds the text given is a member of the package
  /// over it, whose run configures it too, as a Dart workspace's: nothing runs
  /// at a member's own. Null for a language with none.
  final bool Function(String text)? isMember;

  /// How the lines of its errors that conclude what's wrong read, and what's
  /// told of each ([faultLineOf]), of a run of [arguments], and of one of
  /// [againArguments]. A tool that none of them fits is told by its first
  /// line.
  final List<Fault> faults;
  final List<Fault> againFaults;
}

/// A language a review's code may be in (S116; SPEC §27, D15): its id, as
/// LSP names it to its server, its files' extensions, and its server: the
/// command that starts it, spoken to over its stdin and stdout, the
/// variables it starts with, the options its `initialize` carries, and
/// the settings it's told once it started.
/// What one server needs of its own stays in its entry, so the client is
/// the same for every one (S149).
final class Language {
  const Language({
    required this.id,
    required this.extensions,
    required this.command,
    this.documentIds = const {},
    this.environment = const {},
    this.initializationOptions = const {},
    this.settings = const {},
    this.untracked = const {},
    this.configuration = const [],
    this.configuring,
    this.rootOf,
    this.reportsAnalysis = false,
  });

  /// Its id, as the settings file's `languages` names it, and as LSP names
  /// its files to its server, but those [documentIds] names.
  final String id;

  /// Its files' endings, as `.dart`.
  final List<String> extensions;

  /// The id LSP names a file by, by its ending, where it isn't [id], as
  /// TypeScript's server reads a `.tsx` file as `typescriptreact`.
  final Map<String, String> documentIds;

  final List<String> command;

  /// The variables its server starts with, over the server's own (S149):
  /// the PATH it was found on, so a server that's a script, as Node's
  /// are, finds what runs it as your login shell finds it.
  final Map<String, String> environment;

  final Map<String, Object?> initializationOptions;

  /// What its server is told of its settings once it's initialized, by
  /// `workspace/didChangeConfiguration`, as an editor tells it its own
  /// (S217); a server told none, as most are, runs on its defaults.
  final Map<String, Object?> settings;

  /// What its server reads in a file's folder, or one above it, that git
  /// keeps none of, as Dart's `.dart_tool/package_config.json`, by its
  /// path there, with how a review's base takes it: the base, read from
  /// git, takes the head's folder's, so the base's imports resolve as the
  /// head's do.
  final Map<String, Untracked> untracked;

  /// What its server analyzes a package again by when it changes, each a
  /// file's name in a file's folder or one above it, as Dart's
  /// `pubspec.lock` and `.dart_tool/package_config.json` (S161): a file's
  /// tokens kept from before are read again once one of them moved.
  final List<String> configuration;

  /// How its configuration is written in a head folder Ruddr makes of its
  /// own that lacks it (S162); none for a language that needs none.
  final Configuring? configuring;

  /// The folder its server is started at for the file at [path], asked of
  /// in [folder], a worktree's top, where that isn't [folder] itself, as
  /// Serverpod's is its server package's ([Languages.serverpodRootOf]);
  /// none for a language whose server serves the folder asked of.
  final String Function(String folder, String path)? rootOf;

  /// Whether its server reports its analysis of each document it's given
  /// by `$/progress`, as Dart's does (L464), so a document opened is asked
  /// of once that analysis ended, however late it begins
  /// (`LspClient.settled`); for one that doesn't say, its first report is
  /// waited for a moment only.
  final bool reportsAnalysis;

  /// The folder its server is started at for the file at [path], asked of
  /// in [folder]: [rootOf]'s, else [folder].
  String rootIn(String folder, String path) =>
      rootOf?.call(folder, path) ?? folder;

  /// The id LSP names the file at [path] by: its ending's in
  /// [documentIds], else [id].
  String documentIdOf(String path) {
    for (final MapEntry(key: extension, value: id) in documentIds.entries) {
      if (path.endsWith(extension)) return id;
    }
    return id;
  }

  /// This language with its files' [extensions], its server's [command],
  /// its [environment] or its [configuration] instead, each when given.
  Language copyWith({
    List<String>? extensions,
    List<String>? command,
    Map<String, String>? environment,
    List<String>? configuration,
  }) => Language(
    id: id,
    extensions: extensions ?? this.extensions,
    command: command ?? this.command,
    documentIds: documentIds,
    environment: environment ?? this.environment,
    initializationOptions: initializationOptions,
    settings: settings,
    untracked: untracked,
    configuration: configuration ?? this.configuration,
    configuring: configuring,
    rootOf: rootOf,
    reportsAnalysis: reportsAnalysis,
  );
}

/// The languages a review's code is read in (S116; SPEC §27, D15): a
/// file's by its extension, each with its server's command, so another
/// language is one entry more. A file of none gets no tokens, symbols,
/// definitions or hovers, and its review goes on without them.
final class Languages {
  const Languages(this.all, {this.unserved = const []});

  final List<Language> all;

  /// Languages a file may be in whose servers aren't here, beside
  /// [usual]'s (S198), as a machine finds them ([unservedAt]): one its
  /// settings file names with a program that isn't one here (ThisMachine).
  final List<Language> unserved;

  /// None: no file of a review has a language.
  static const none = Languages([]);

  /// Dart, by its SDK's own server, as `dart` on the server's PATH runs
  /// it: it analyzes only the packages of the files a review opens, not
  /// every one under the review's folder, and sends none of the outlines
  /// and labels an editor draws. A package's imports resolve by the
  /// package config `pub get` wrote, which a folder Ruddr made gets from
  /// `dart pub get --offline` (S162).
  static const dart = Language(
    id: 'dart',
    extensions: ['.dart'],
    command: ['dart', 'language-server', '--protocol=lsp'],
    initializationOptions: {
      'onlyAnalyzeProjectsWithOpenFiles': true,
      'suggestFromUnimportedLibraries': false,
      'closingLabels': false,
      'outline': false,
      'flutterOutline': false,
    },
    untracked: {'.dart_tool/package_config.json': movedPackageConfig},
    configuration: ['pubspec.lock', '.dart_tool/package_config.json'],
    // Each document it's given is analyzed under its `ANALYZING` token,
    // begun once its `window/workDoneProgress/create` is answered: a
    // moment after, or later on a busy machine (L464).
    reportsAnalysis: true,
    configuring: Configuring(
      root: 'pubspec.yaml',
      writes: '.dart_tool/package_config.json',
      arguments: ['pub', 'get', '--offline'],
      againArguments: ['pub', 'get'],
      isMember: inWorkspace,
      faults: [..._pubAsksNewer, ..._pubMissing, ..._pubFaults],
      againFaults: [..._pubAsksNewer, ..._pubFaults],
    ),
  );

  /// The Dart or the Flutter that a package asks for, where the one Ruddr
  /// prepares it with, which pub names some lines before, isn't one of those
  /// (L768): no download brings another.
  static const List<Fault> _pubAsksNewer = [
    (
      line:
          r'^The current Dart SDK version is (\S+)\.$(?:\n.*)*?\n'
          r'(?:\(\d+\) +)?(?:So, |And )?[Bb]ecause (.+) requires SDK version '
          '$_versions, version solving failed\\.\$',
      told: r'$2 asks for Dart $3, and Ruddr uses $1',
    ),
    (
      line:
          r'^The current Flutter SDK version is (\S+)\.$(?:\n.*)*?\n'
          r'(?:\(\d+\) +)?(?:So, |And )?[Bb]ecause (.+) requires Flutter SDK version '
          '$_versions, version solving failed\\.\$',
      told: r'$2 asks for Flutter $3, and Ruddr uses $1',
    ),
  ];

  /// The versions a pubspec.yaml asks for, as `^3.13.3` or `>=3.13.0 <4.0.0`.
  static const _versions = r'([\^<>=]*\d\S*(?: [<>]=?\S+)?)';

  /// What `dart pub get --offline` lacks that a download may bring, as
  /// `Because server_test depends on serverpod 4.2.0 which doesn't match any
  /// versions, version solving failed.`, told as what this PC hasn't.
  static const List<Fault> _pubMissing = [
    (
      line:
          r"^(?:\(\d+\) +)?(?:So, |And )?[Bb]ecause (.+) which doesn't match any versions, version solving failed\.$",
      told: r"$1, which doesn't match any versions on this PC",
    ),
    (
      line:
          r"^(?:\(\d+\) +)?(?:So, |And )?[Bb]ecause (.+) which doesn't exist \(could not find package \S+ in cache\), version solving failed\.$",
      told: r"$1, which isn't on this PC",
    ),
    // One that needs another Dart or Flutter, told otherwise than
    // [_pubAsksNewer] reads, needs no download.
    (
      line:
          r'^(?:\(\d+\) +)?(?:So, |And )?[Bb]ecause (.+ requires .*SDK.*), version solving failed\.$',
      told: r'$1',
    ),
    (
      line:
          r'^(?:\(\d+\) +)?(?:So, |And )?[Bb]ecause (.+), version solving failed\.$',
      told: r'$1, by the versions on this PC',
    ),
  ];

  /// How `dart pub get` concludes why no versions fit, and that a site didn't
  /// answer it, or git's.
  static const List<Fault> _pubFaults = [
    (
      line:
          r'^(?:\(\d+\) +)?(?:So, |And )?[Bb]ecause (.+), version solving failed\.$',
      told: r'$1',
    ),
    (
      line: r'^Got socket error trying to find package (\S+) at (\S+?)\.?$',
      told: r"$1 isn't on this PC, and $2 can't be reached",
    ),
    (
      line: r"^fatal: unable to access '(\S+?)/?': (.+)$",
      told: r"$1 can't be reached: $2",
    ),
  ];

  /// Whether the pubspec.yaml that holds [text] is a workspace's member, whose
  /// `resolution` names it.
  static bool inWorkspace(String text) {
    try {
      return switch (loadYaml(text)) {
        {'resolution': 'workspace'} => true,
        _ => false,
      };
    } on YamlException {
      return false;
    }
  }

  /// A Dart package config ([text], read at [from]) as a review's base
  /// takes it: each package's root resolved where [from] says, as a
  /// relative one is from the config's folder, then a root in the head's
  /// folder [head] named at the same place in the base's [base], so the
  /// repository's own packages are the base's, and every other root, as a
  /// path dependency's beside the repository or the pub cache's, named
  /// whole, where it is. A config that isn't one is taken as it is.
  static String movedPackageConfig(
    String text, {
    required String from,
    required String head,
    required String base,
  }) {
    final Object? config;
    try {
      config = jsonDecode(text);
    } on FormatException {
      return text;
    }
    if (config case {'packages': final List<Object?> packages}) {
      final at = Uri.file(from);
      return const JsonEncoder.withIndent('  ').convert({
        ...config,
        'packages': [
          for (final package in packages)
            if (package case {'rootUri': final String root})
              {...package, 'rootUri': _rootIn(at.resolve(root), head, base)}
            else
              package,
        ],
      });
    }
    return text;
  }

  /// [root] whole, a folder in [head] named at its place in [base].
  static String _rootIn(Uri root, String head, String base) {
    if (!root.isScheme('file')) return root.toString();
    var path = root.toFilePath();
    if (path.length > 1 && path.endsWith('/')) {
      path = path.substring(0, path.length - 1);
    }
    if (path == head || path.startsWith('$head/')) {
      path = '$base${path.substring(head.length)}';
    }
    return Uri.directory(path).toString();
  }

  /// Serverpod's model files, by its CLI's own server (L395; review.md,
  /// *Any language server*), as its VS Code extension runs it, quiet, so
  /// that nothing it prints before a command comes between its answers:
  /// it gives definitions, references and diagnostics. It sends no
  /// analytics, and runs as under CI, its own switch that keeps it from
  /// opening a browser on its first and twentieth runs. It loads the server package
  /// at its root, or one folder down, so it's started at the package that
  /// holds the file ([serverpodRootOf]). Its files end in YAML's `.yaml`
  /// too, and go to it, the longest ending's language ([Languages.of]).
  static const serverpod = Language(
    id: 'serverpod',
    extensions: ['.spy.yaml', '.spy.yml', '.spy'],
    command: ['serverpod', '-q', '--no-analytics', 'language-server'],
    environment: {'CI': 'true'},
    rootOf: serverpodRootOf,
  );

  /// The server package that holds the file at [path] in [folder]: the
  /// nearest folder above it, below [folder], whose `pubspec.yaml` is
  /// Serverpod's own or depends on it, as Serverpod's CLI tells a server
  /// package; else [folder].
  static String serverpodRootOf(String folder, String path) {
    for (
      var slash = path.lastIndexOf('/');
      slash > 0;
      slash = path.lastIndexOf('/', slash - 1)
    ) {
      final package = '$folder/${path.substring(0, slash)}';
      if (_isServerpodPackage(package)) return package;
    }
    return folder;
  }

  /// Whether [folder]'s `pubspec.yaml` is Serverpod's own or depends on it.
  static bool _isServerpodPackage(String folder) {
    final Object? pubspec;
    try {
      pubspec = loadYaml(File('$folder/pubspec.yaml').readAsStringSync());
    } on FileSystemException {
      return false;
    } on YamlException {
      return false;
    }
    return switch (pubspec) {
      {'name': 'serverpod'} => true,
      {'dependencies': final Map<Object?, Object?> dependencies} =>
        dependencies.containsKey('serverpod'),
      _ => false,
    };
  }

  /// YAML, by Red Hat's server (S149).
  static const yaml = Language(
    id: 'yaml',
    extensions: ['.yaml', '.yml'],
    command: ['yaml-language-server', '--stdio'],
  );

  /// JSON, by VS Code's server, as `vscode-langservers-extracted` installs
  /// it. A file's symbols stop at 5,000, as VS Code's `json.maxItemsComputed`
  /// stops them (S217): its server gives one for every property, and a long
  /// file's run to tens of thousands. Told any settings, the server checks a
  /// file only while they say so, so they say so, as it did told none.
  static const json = Language(
    id: 'json',
    extensions: ['.json', '.jsonc'],
    command: ['vscode-json-language-server', '--stdio'],
    documentIds: {'.jsonc': 'jsonc'},
    settings: {
      'json': {
        'resultLimit': 5000,
        'validate': {'enable': true},
      },
    },
  );

  /// TypeScript and JavaScript, by one server, which reads each by its id.
  static const typescript = Language(
    id: 'typescript',
    extensions: ['.ts', '.tsx', '.mts', '.cts', '.js', '.jsx', '.mjs', '.cjs'],
    command: ['typescript-language-server', '--stdio'],
    documentIds: {
      '.tsx': 'typescriptreact',
      '.js': 'javascript',
      '.mjs': 'javascript',
      '.cjs': 'javascript',
      '.jsx': 'javascriptreact',
    },
    configuration: ['package-lock.json', 'tsconfig.json'],
  );

  /// Python, by Pyright's server.
  static const python = Language(
    id: 'python',
    extensions: ['.py', '.pyi'],
    command: ['pyright-langserver', '--stdio'],
    configuration: ['pyproject.toml', 'pyrightconfig.json'],
  );

  /// Go, by its own server, as `go install` puts it in `~/go/bin`.
  static const go = Language(
    id: 'go',
    extensions: ['.go'],
    command: ['gopls'],
    configuration: ['go.mod', 'go.sum'],
  );

  /// Rust, by rust-analyzer, as rustup puts it in `~/.cargo/bin`.
  static const rust = Language(
    id: 'rust',
    extensions: ['.rs'],
    command: ['rust-analyzer'],
    configuration: ['Cargo.lock'],
  );

  /// C, C++ and Objective-C, by clangd, which reads each by its id.
  static const cpp = Language(
    id: 'cpp',
    extensions: [
      '.c',
      '.h',
      '.cc',
      '.cpp',
      '.cxx',
      '.hh',
      '.hpp',
      '.hxx',
      '.m',
      '.mm',
    ],
    command: ['clangd'],
    documentIds: {'.c': 'c', '.m': 'objective-c', '.mm': 'objective-cpp'},
    configuration: ['compile_commands.json'],
  );

  /// Swift, by its toolchain's server, as Xcode's puts it in `/usr/bin`.
  static const swift = Language(
    id: 'swift',
    extensions: ['.swift'],
    command: ['sourcekit-lsp'],
  );

  /// Shell scripts, by the Bash server.
  static const shell = Language(
    id: 'shellscript',
    extensions: ['.sh', '.bash'],
    command: ['bash-language-server', 'start'],
  );

  /// The servers a machine is looked over for (S149; review/p2 A), each by
  /// its command's program, Dart's first: those found are the server's
  /// languages, with the settings file's (ThisMachine).
  static const usual = Languages([
    dart,
    serverpod,
    yaml,
    json,
    typescript,
    python,
    go,
    rust,
    cpp,
    swift,
    shell,
  ]);

  /// Whether the file at [path] is in a language Ruddr reads whose server
  /// these lack (S198): one of [usual] or of [unserved], by its extension,
  /// as a machine's leave out a server it doesn't find (ThisMachine). Its
  /// code lacks every part, where a file of no language has none.
  bool unservedAt(String path) =>
      of(path) == null &&
      (usual.of(path) != null || Languages(unserved).of(path) != null);

  /// The language of the file at [path], by the longest ending of its name
  /// a language names, `.spy.yaml` before `.yaml`, the first's in [all] at
  /// a tie. Null for none, or for one of [usual] or [unserved] whose server
  /// these lack: a model file where Serverpod's server isn't here is no
  /// YAML file to YAML's (L395).
  Language? of(String path) {
    final name = path.substring(path.lastIndexOf('/') + 1);
    final served = {for (final language in all) language.id};
    Language? found;
    var longest = 0;
    for (final language in [
      ...all,
      for (final language in [...usual.all, ...unserved])
        if (!served.contains(language.id)) language,
    ]) {
      for (final extension in language.extensions) {
        if (extension.length > longest &&
            name.length > extension.length &&
            name.endsWith(extension)) {
          found = language;
          longest = extension.length;
        }
      }
    }
    return served.contains(found?.id) ? found : null;
  }
}
