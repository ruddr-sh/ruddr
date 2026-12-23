import 'package:yaml/yaml.dart';

/// What a review sets apart as generated code (S160), as the first design's
/// adapters do: the patterns of the adapters a repository's files switch
/// on, those every repository's files take, and those its `.review.yaml`
/// adds; the files its `.gitattributes` marks `linguist-generated`, as
/// GitHub sets them apart (S556; github.md, *PR lanes and a project's
/// PRs*); and, apart from them, a file whose first lines carry the header
/// its generator writes ([headed]). A generated file stands apart in the
/// review, folded and not counted, and its language's server is never
/// asked about it. A PR's row in its project's PRs view counts its review
/// load by the same rules (S556).
final class GeneratedCode {
  GeneratedCode._(List<String> globs, [this._attributed = const {}])
    : _patterns = [for (final glob in globs) globToRegExp(glob)];

  /// The rules of a repository holding [paths], each from its top, and
  /// [review], its `.review.yaml`, when it has one. Its `generated` lists
  /// patterns to add, and its `adapters` turn one on or off by name,
  /// whatever its files say:
  ///
  /// ```yaml
  /// generated:
  ///   - lib/src/api/**
  /// adapters:
  ///   protobuf: false
  /// ```
  ///
  /// A `.review.yaml` that isn't YAML, or an entry of it that isn't one of
  /// these, is passed by. [attributed] are the paths its `.gitattributes`
  /// marks `linguist-generated`, as `git check-attr` reads them.
  factory GeneratedCode.of(
    Iterable<String> paths, {
    String? review,
    Set<String> attributed = const {},
  }) {
    final told = _reviewOf(review);
    bool on(String name, RegExp detect) =>
        told.adapters[name] ?? paths.any(detect.hasMatch);
    return GeneratedCode._([
      ..._always,
      for (final MapEntry(key: name, value: adapter) in _adapters.entries)
        if (on(name, adapter.detect)) ...adapter.generated,
      ...told.generated,
    ], attributed);
  }

  /// The rules of a repository not read yet: what every one sets apart.
  static final always = GeneratedCode._(_always);

  final List<RegExp> _patterns;

  /// The paths its repository's `.gitattributes` marks generated.
  final Set<String> _attributed;

  /// Whether the file at [path], from its repository's top, is generated
  /// by its patterns, or marked so by its `.gitattributes`.
  bool holds(String path) =>
      _attributed.contains(path) ||
      _patterns.any((pattern) => pattern.hasMatch(path));

  /// Whether [text]'s first [headerLines] lines carry a generator's header
  /// ([headerPattern]).
  static bool headed(String text) {
    var from = 0;
    for (var line = 0; line < headerLines && from <= text.length; line++) {
      final end = text.indexOf('\n', from);
      final at = end < 0 ? text.length : end;
      if (_header.hasMatch(text.substring(from, at))) return true;
      if (end < 0) break;
      from = end + 1;
    }
    return false;
  }

  /// How many of a file's first lines its generator's header is looked
  /// for in.
  static const headerLines = 5;

  /// The headers generators write, as an extended regular expression,
  /// which git's grep reads too: Serverpod's, build_runner's, Go's
  /// convention and the `@generated` many others write.
  static const headerPattern =
      'AUTOMATICALLY GENERATED CODE'
      '|GENERATED CODE - DO NOT MODIFY BY HAND'
      '|Code generated .* DO NOT EDIT'
      '|@generated';

  static final _header = RegExp(headerPattern);

  /// What every repository sets apart: pub get's `pubspec.lock`, and, as
  /// the review did before its adapters, a `generated` folder's files, a
  /// `*.g.dart` and a `*.freezed.dart`.
  static const _always = [
    '**/pubspec.lock',
    '**/generated/**',
    '**/*.g.dart',
    '**/*.freezed.dart',
  ];

  /// the first design's adapters, by name: each on when a repository holds a
  /// file [detect] matches, and the patterns it sets apart then. Serverpod's
  /// with a model, build_runner's with a part it generated, protobuf's with a
  /// `.proto`.
  static final _adapters = {
    'serverpod': (
      detect: RegExp(r'\.spy(\.ya?ml)?$'),
      generated: const ['**/generated/**', '**/migrations/**'],
    ),
    'build_runner': (
      detect: RegExp(r'\.(g|freezed)\.dart$'),
      generated: const [
        '**/*.g.dart',
        '**/*.freezed.dart',
        '**/*.gr.dart',
        '**/*.config.dart',
        '**/*.mocks.dart',
      ],
    ),
    'protobuf': (
      detect: RegExp(r'\.proto$'),
      generated: const [
        '**/*.pb.dart',
        '**/*.pbenum.dart',
        '**/*.pbjson.dart',
        '**/*.pbserver.dart',
        '**/*.pbgrpc.dart',
      ],
    ),
  };

  /// What [text], a `.review.yaml`, says: the patterns it adds, and the
  /// adapters it turns on or off; nothing for none, or for one that isn't
  /// YAML.
  static ({List<String> generated, Map<String, bool> adapters}) _reviewOf(
    String? text,
  ) {
    const none = (generated: <String>[], adapters: <String, bool>{});
    if (text == null) return none;
    final Object? read;
    try {
      read = loadYaml(text);
    } on YamlException {
      return none;
    }
    if (read is! Map) return none;
    final generated = read['generated'];
    final adapters = read['adapters'];
    return (
      generated: [
        if (generated is List)
          for (final glob in generated)
            if (glob is String && glob.isNotEmpty) glob,
      ],
      adapters: {
        if (adapters is Map)
          for (final MapEntry(:key, :value) in adapters.entries)
            if (key is String && value is bool) key: value,
      },
    );
  }
}

/// [glob] as a regular expression of a whole path, as the review's first design
/// reads one: `**/` any folders or none, `**` anything, `*` anything within a
/// folder's name, the rest as written.
RegExp globToRegExp(String glob) {
  final pattern = StringBuffer('^');
  var at = 0;
  while (at < glob.length) {
    if (glob.startsWith('**/', at)) {
      pattern.write('(?:.*/)?');
      at += 3;
    } else if (glob.startsWith('**', at)) {
      pattern.write('.*');
      at += 2;
    } else if (glob[at] == '*') {
      pattern.write('[^/]*');
      at++;
    } else {
      pattern.write(RegExp.escape(glob[at]));
      at++;
    }
  }
  pattern.write(r'$');
  return RegExp(pattern.toString());
}
