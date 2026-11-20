import 'dart:convert';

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

/// A language a review's code may be in (S116; SPEC §27, D15): its id, as
/// LSP names it to its server, its files' extensions, and its server: the
/// command that starts it, spoken to over its stdin and stdout, and the
/// options its `initialize` carries.
final class Language {
  const Language({
    required this.id,
    required this.extensions,
    required this.command,
    this.initializationOptions = const {},
    this.untracked = const {},
  });

  final String id;

  /// Its files' endings, as `.dart`.
  final List<String> extensions;

  final List<String> command;
  final Map<String, Object?> initializationOptions;

  /// What its server reads in a file's folder, or one above it, that git
  /// keeps none of, as Dart's `.dart_tool/package_config.json`, by its
  /// path there, with how a review's base takes it: the base, read from
  /// git, takes the head's folder's, so the base's imports resolve as the
  /// head's do.
  final Map<String, Untracked> untracked;

  /// This language, its server started by [command] instead.
  Language withCommand(List<String> command) => Language(
    id: id,
    extensions: extensions,
    command: command,
    initializationOptions: initializationOptions,
    untracked: untracked,
  );
}

/// The languages a review's code is read in (S116; SPEC §27, D15): a
/// file's by its extension, each with its server's command, so another
/// language is one entry more. A file of none gets no tokens, symbols,
/// definitions or hovers, and its review goes on without them.
final class Languages {
  const Languages(this.all);

  final List<Language> all;

  /// None: no file of a review has a language.
  static const none = Languages([]);

  /// Dart, by its SDK's own server, as `dart` on the server's PATH runs
  /// it: it analyzes only the packages of the files a review opens, not
  /// every one under the review's folder, and sends none of the outlines
  /// and labels an editor draws. A package's imports resolve by the
  /// package config `pub get` wrote.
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
  );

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

  /// The server's: Dart's first.
  static const standard = Languages([dart]);

  /// The server's ([standard]) with Dart's server run by [dart], the full
  /// path the server found it at (S137): `RUDDR_DART` when it's set, as the
  /// service's unit sets it to the Dart its install built it with, else
  /// found as your login shell finds it. None for no Dart: a review's Dart
  /// file goes without its tokens, symbols, definitions and hovers.
  static Languages standardWith({required String? dart}) => dart == null
      ? none
      : Languages([
          Languages.dart.withCommand([dart, ...Languages.dart.command.skip(1)]),
        ]);

  /// The language of the file at [path], by its extension; null for none.
  Language? of(String path) {
    final name = path.substring(path.lastIndexOf('/') + 1);
    for (final language in all) {
      for (final extension in language.extensions) {
        if (name.length > extension.length && name.endsWith(extension)) {
          return language;
        }
      }
    }
    return null;
  }
}
