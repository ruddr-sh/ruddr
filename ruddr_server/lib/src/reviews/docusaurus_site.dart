import 'package:yaml/yaml.dart';

import '../front_matter.dart';

// How a site of Docusaurus's gives its pages their addresses (S946; review.md, *A
// Markdown file reads as its page*): what its settings say of its folders of
// pages, and each page's address, which a link in one is written from and to.

/// What a site's settings, its `docusaurus.config.*`, say of its addresses.
final class SiteSettings {
  const SiteSettings._(this.docs, this.trailingSlash);

  /// Each folder of pages, by its path from the site's, and what its addresses
  /// start with.
  final Map<String, String> docs;

  /// Whether each address ends in `/`; null for a folder's alone.
  final bool? trailingSlash;

  /// Those [text] writes as plain strings, a folder's `path` and `routeBasePath`
  /// in one object; and Docusaurus's own for what an object leaves out, or for a
  /// site with no object of its docs' own: `docs`, at `docs`. One written any
  /// other way isn't read.
  factory SiteSettings.of(String text) {
    final tokens = [
      for (final match in _token.allMatches(text))
        if (match[0]! case final token
            when !token.startsWith('//') && !token.startsWith('/*'))
          token,
    ];
    String? at(int index) =>
        index < 0 || index >= tokens.length ? null : tokens[index];
    final docs = <String, String>{};
    bool? trailingSlash;
    var saysOwn = false;
    // The brackets open so far: each one's name, and the values written in it.
    final open = <({String? name, Map<String, String?> values})>[];
    for (final (index, token) in tokens.indexed) {
      switch (token) {
        case '{' || '[' || '(':
          open.add((
            name: at(index - 1) == ':' || at(index - 1) == ','
                ? _named(at(index - 2))
                : null,
            values: {},
          ));
        case '}' || ']' || ')':
          if (open.isEmpty) continue;
          final (:name, :values) = open.removeLast();
          if (token != '}') continue;
          trailingSlash ??= switch (values['trailingSlash']) {
            'true' => true,
            'false' => false,
            _ => null,
          };
          if (values['docs'] == 'false') saysOwn = true;
          if (!values.containsKey('path') &&
              !values.containsKey('routeBasePath')) {
            continue;
          }
          if (_isOwn(name, values)) saysOwn = true;
          if (_docsIn(name, values) case (:final path, :final route)?) {
            docs[path] = route;
          }
        case _
            when open.isNotEmpty &&
                at(index + 1) == ':' &&
                (at(index - 1) == '{' || at(index - 1) == ','):
          final isWhole = at(index + 3) == ',' || at(index + 3) == '}';
          open.last.values[_named(token)] = isWhole ? at(index + 2) : null;
      }
    }
    if (!saysOwn) docs.putIfAbsent('docs', () => 'docs');
    return SiteSettings._(docs, trailingSlash);
  }

  /// A comment, a string, a word, or any other sign alone.
  static final _token = RegExp(
    r'//[^\n]*'
    r'|/\*[\s\S]*?\*/'
    r"|'(?:[^'\\\n]|\\.)*'"
    r'|"(?:[^"\\\n]|\\.)*"'
    r'|`(?:[^`\\]|\\[\s\S])*`'
    r'|[\w$]+'
    r'|[^\s\w]',
  );

  /// The folder of pages an object called [name] says by its [values]: both, or
  /// one of them where the object is the pages' own, as `docs`, or what follows
  /// their plugin's name.
  static ({String path, String route})? _docsIn(
    String? name,
    Map<String, String?> values,
  ) {
    String? read(String key) => values.containsKey(key)
        ? _string(values[key])
        : name == 'docs' || _isPlugin(name)
        ? 'docs'
        : null;
    return switch ((read('path'), read('routeBasePath'))) {
      (final path?, final route?) => (path: path, route: route),
      _ => null,
    };
  }

  /// Whether an object called [name] is of the site's own docs, rather than of
  /// more of them, which its plugin's have an `id` for.
  static bool _isOwn(String? name, Map<String, String?> values) =>
      name == 'docs' ||
      _isPlugin(name) &&
          (!values.containsKey('id') || _string(values['id']) == 'default');

  static bool _isPlugin(String? name) =>
      name?.endsWith('content-docs') ?? false;

  /// [token] as the name of what follows it.
  static String _named(String? token) => _string(token) ?? token ?? '';

  /// The text of [token], a plain string; null for any other.
  static String? _string(String? token) {
    if (token == null || token.length < 2 || token.contains(r'\')) return null;
    if (!token.startsWith("'") && !token.startsWith('"')) return null;
    return token.substring(1, token.length - 1);
  }
}

/// The addresses of a site's pages, and the page at each.
final class SitePages {
  SitePages(this._settings);

  final SiteSettings _settings;

  final _addresses = <String, String>{};

  /// The pages at each address, its last `/` left out.
  final _pages = <String, List<String>>{};

  /// What a page ends in.
  static const endings = ['.md', '.mdx'];

  /// The ending of the page at [path]; null for a file that's no page.
  static String? endingOf(String path) =>
      endings.where(path.endsWith).firstOrNull;

  /// Adds the page at [path], of which [local] is its names from its folder of
  /// pages, which stands at [route], and [slug] the address it gives itself.
  void add(
    String path,
    List<String> local, {
    required String route,
    String? slug,
  }) {
    // What another page takes in, which has no address of its own.
    if (local.any((name) => name.startsWith('_'))) return;
    final folders = local.sublist(0, local.length - 1);
    final name = local.last.substring(
      0,
      local.last.length - endingOf(local.last)!.length,
    );
    final folder =
        '/$route/${[for (final each in folders) '${nameOf(each)}/'].join()}';
    final address = _browsed(
      '/',
      switch (slug) {
        final own? when own.startsWith('/') => '/$route$own',
        final own? => '$folder$own',
        null when _isFolders(name, folders.lastOrNull) => folder,
        null => '$folder${nameOf(name)}',
      },
    );
    _addresses[path] = switch (_settings.trailingSlash) {
      true when !address.endsWith('/') => '$address/',
      false when address != '/' => _unended(address),
      _ => address,
    };
    (_pages[_unended(address)] ??= []).add(path);
  }

  /// The pages at [link], as it's written in the page at [from]; none where that
  /// one has no address to start from.
  List<String> at(String link, {required String from}) {
    final base = link.startsWith('/') ? '/' : _addresses[from];
    return base == null
        ? const []
        : _pages[_unended(_browsed(base, link))] ?? const [];
  }

  /// Whether the page called [name] is its [folder]'s own, both as their files
  /// are called, numbers and all, as Docusaurus compares them.
  static bool _isFolders(String name, String? folder) =>
      switch (name.toLowerCase()) {
        'index' || 'readme' => true,
        final own => own == folder?.toLowerCase(),
      };

  /// [link] from [address], as a browser takes it: never up past its top.
  static String _browsed(String address, String link) {
    final whole = link.startsWith('/')
        ? link
        : '${address.substring(0, address.lastIndexOf('/') + 1)}$link';
    final names = <String>[];
    final parts = whole.split('/');
    for (final part in parts) {
      switch (part) {
        case '' || '.':
          break;
        case '..':
          if (names.isNotEmpty) names.removeLast();
        default:
          names.add(part);
      }
    }
    if (names.isEmpty) return '/';
    final isFolder = const {'', '.', '..'}.contains(parts.last);
    return '/${names.join('/')}${isFolder ? '/' : ''}';
  }

  static String _unended(String address) => address.endsWith('/')
      ? address.substring(0, address.length - 1)
      : address;

  /// [name], a file's or a folder's, without the number that orders it. What a
  /// date or a version starts with isn't one: `02-models` is `models`, and
  /// `2026-11-08-tides` stays.
  static String nameOf(String name) =>
      _dated.hasMatch(name) ? name : _numbered.firstMatch(name)?[1] ?? name;

  static final _numbered = RegExp(r'^\d+\s*[-_.]+\s*([^-_.\s].*)$');
  static final _dated = RegExp(r'^\d+[-_.]\d+');
}

/// The `slug` that [text], a page's or its first lines, names in its front matter:
/// the address the page gives itself; null for none.
String? slugIn(String text) {
  final front = frontMatterOf(text);
  if (front == null) return null;
  try {
    if (loadYaml(front.lines.join('\n')) case {'slug': final Object slug}) {
      return '$slug'.isEmpty ? null : '$slug';
    }
  } on YamlException {
    // Settings the site can't read either.
  }
  return null;
}
