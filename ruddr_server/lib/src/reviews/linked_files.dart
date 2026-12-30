import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'blob_text.dart';
import 'docusaurus_site.dart';
import 'review_git.dart';

// Where an address written in a Markdown file leads in its repository, as it was
// at a commit (S946; review.md, *A Markdown file reads as its page*), or in its
// folder as it stands now, as Files reads it (A731): the one reading of it, for
// its pictures and for its links. What's on the web, or out of the repository,
// leads nowhere.

/// Where an address leads: a file's path, from its repository's top, and the
/// heading of it that it names.
typedef LinkedFile = ({String path, String? heading});

/// What [LinkedFiles] reads of its files, beside their list.
abstract interface class LinkReads {
  /// [blob]'s bytes, and how many they are: their count alone past [most].
  Future<BlobBytes?> bytes(String blob, {required int most});

  /// The texts of [blobs], by their ids.
  Future<Map<String, BlobText>> texts(List<String> blobs);

  /// Which of [paths] have a line that [pattern] matches among their first
  /// [within].
  Future<Set<String>> headed(
    List<String> paths, {
    required String pattern,
    required int within,
  });
}

/// A commit's, by [git], in [folder].
final class GitCommitReads implements LinkReads {
  GitCommitReads(this.git, this.folder, this.commit);

  final ReviewGit git;
  final String folder;
  final String commit;

  @override
  Future<BlobBytes?> bytes(String blob, {required int most}) =>
      git.blobBytes(folder, blob, most: most);

  @override
  Future<Map<String, BlobText>> texts(List<String> blobs) =>
      git.blobTexts(folder, blobs);

  @override
  Future<Set<String>> headed(
    List<String> paths, {
    required String pattern,
    required int within,
  }) => git.headedAt(folder, commit, paths, pattern: pattern, within: within);
}

/// A folder's as it stands now, each of its files the blob its path names.
final class FolderReads implements LinkReads {
  FolderReads(this.git, this.folder, {required this.holds});

  final ReviewGit git;
  final String folder;

  /// Whether it holds a file at a path, one its list hasn't among them.
  final Future<bool> Function(String path) holds;

  Future<bool> isLink(String path) => FileSystemEntity.isLink('$folder/$path');

  /// Of a link alone, as git keeps one: the path it leads to.
  @override
  Future<BlobBytes?> bytes(String blob, {required int most}) async {
    try {
      final to = utf8.encode(await Link('$folder/$blob').target());
      return (size: to.length, bytes: to.length > most ? null : to);
    } on FileSystemException {
      return null;
    }
  }

  @override
  Future<Map<String, BlobText>> texts(List<String> blobs) async => {
    for (final path in blobs) path: ?await _textAt(path),
  };

  /// Null for one gone since it was listed.
  Future<BlobText?> _textAt(String path) async {
    try {
      return await BlobText.on(File('$folder/$path'));
    } on FileSystemException {
      return null;
    }
  }

  @override
  Future<Set<String>> headed(
    List<String> paths, {
    required String pattern,
    required int within,
  }) => git.headedAt(folder, null, paths, pattern: pattern, within: within);
}

/// Where the addresses in the Markdown of some files lead, and the paths a
/// program wrote as it ran among them.
final class LinkedFiles {
  /// In a commit's [files].
  LinkedFiles(CommitFiles files, this._reads)
    : blobs = files.blobs,
      _isLink = files.links.contains,
      _holds = files.blobs.containsKey;

  /// In a folder as it stands now, whose files are at [paths].
  LinkedFiles.standing(Iterable<String> paths, FolderReads reads)
    : blobs = {for (final path in paths) path: path},
      _reads = reads,
      _isLink = reads.isLink,
      _holds = reads.holds;

  /// The blob of each file listed, by its path from the repository's top.
  final Map<String, String> blobs;
  final LinkReads _reads;

  /// Whether there's a link at a path, whose blob is the path it leads to; and
  /// whether there's a file.
  final FutureOr<bool> Function(String path) _isLink;
  final FutureOr<bool> Function(String path) _holds;

  /// The pages of each site a link was followed in, by its folder.
  final _sites = <String, Future<SitePages>>{};

  /// The file a link to [address] leads to, as it's written in the file at
  /// [from]; null for none, or where two would do.
  ///
  /// It's read from that file's folder, and one that starts with `/` from the
  /// repository's top. In a site of Docusaurus's, one that names no `.md` is first
  /// a page's address, as a browser takes it from the page it's in
  /// ([SitePages.at]); then what [pictureOf] finds; then a page by its file's
  /// path, as the site names one ([_pageAt]).
  Future<LinkedFile?> linkOf(String address, {required String from}) async {
    final written = _read(address);
    if (written == null) return null;
    final (:path, :heading) = written;
    LinkedFile? found(String? path) =>
        path == null ? null : (path: path, heading: heading);
    // A heading of the file itself.
    if (path.isEmpty) return found(heading == null ? null : from);
    final site = _siteOf(from);
    if (site != null && SitePages.endingOf(path) == null) {
      switch ((await _pagesOf(site)).at(path, from: from)) {
        case []:
          break;
        case [final page]:
          return found(await _fileAt(page.split('/')));
        default:
          return null;
      }
    }
    return found(
      await _named(path, from, site) ??
          (site == null
              ? null
              : await _fileAt(_pageAt(_wanted(path, from), site.folder))),
    );
  }

  /// The file of the picture at [address], as it's written in the file at [from]:
  /// as a link's, but by its path alone. One that starts with `/` is first of the
  /// `static` folder of the site it's in.
  Future<String?> pictureOf(String address, {required String from}) async {
    final path = _read(address)?.path ?? '';
    return path.isEmpty ? null : _named(path, from, _siteOf(from));
  }

  /// The file that [written] names, a path a program wrote as it ran in a
  /// folder of [repository], by its name, as a check's log has them (S970):
  /// null for none, and where two would do.
  ///
  /// - One from the disk's top is the repository's below the folder GitHub's
  ///   runner checks it out in, which has its name twice, as
  ///   `/home/runner/work/tides/tides/lib/a.dart`.
  /// - `package:tides/a.dart` is `lib/a.dart` of the package whose pubspec has
  ///   that name.
  /// - Any other is from the folder the program ran in, which nothing says: the
  ///   one file whose path ends so.
  Future<String?> writtenBy(
    String written, {
    required String repository,
  }) async {
    final path = written.replaceAll(r'\', '/');
    final checkout = '/$repository/$repository/';
    final below = path.lastIndexOf(checkout);
    if (below >= 0) {
      return _joinedHere(path.substring(below + checkout.length));
    }
    if (_package.firstMatch(path) case final package?) {
      return _inPackage(package[1]!, 'lib/${package[2]}');
    }
    if (path.startsWith('/') || path.contains(':')) return null;
    final wanted = _joined(const [], path);
    if (wanted == null || wanted.isEmpty) return null;
    return _onlyOf(_endingIn(wanted.join('/')));
  }

  /// `package:<name>/<path>`, as Dart writes a library's file.
  static final _package = RegExp(r'^package:([A-Za-z0-9_]+)/(.+)$');

  String? _joinedHere(String path) {
    final wanted = _joined(const [], path)?.join('/');
    return blobs.containsKey(wanted) ? wanted : null;
  }

  static String? _onlyOf(List<String> paths) =>
      paths.length == 1 ? paths.single : null;

  /// The files whose path is [end], or ends in it, from a folder's name on.
  List<String> _endingIn(String end) => [
    for (final path in _byName[end.split('/').last] ?? const <String>[])
      if (path == end || path.endsWith('/$end')) path,
  ];

  /// The files listed, by their names.
  late final Map<String, List<String>> _byName = () {
    final byName = <String, List<String>>{};
    for (final path in blobs.keys) {
      (byName[path.split('/').last] ??= []).add(path);
    }
    return byName;
  }();

  /// The file at [path] of the package [name], by its pubspec's name.
  Future<String?> _inPackage(String name, String path) async {
    final pubspecs = {
      for (final file in _endingIn(path))
        if ('${file.substring(0, file.length - path.length)}pubspec.yaml'
            case final pubspec when blobs.containsKey(pubspec))
          pubspec: file,
    };
    if (pubspecs.isEmpty) return null;
    final named = await _reads.headed(
      [...pubspecs.keys],
      pattern: '^name:[[:space:]]*["\']?$name["\']?[[:space:]]*(#.*)?\$',
      within: _longestFrontMatter,
    );
    return _onlyOf([for (final pubspec in named) pubspecs[pubspec]!]);
  }

  /// What [address] says: a path, and the heading after its `#`; null for one on
  /// the web.
  static ({String path, String? heading})? _read(String address) {
    if (_onTheWeb.hasMatch(address)) return null;
    final mark = address.indexOf('#');
    final heading = mark < 0 ? '' : _decoded(address.substring(mark + 1));
    return (
      path: _decoded(
        (mark < 0 ? address : address.substring(0, mark)).split('?').first,
      ),
      heading: heading.isEmpty ? null : heading,
    );
  }

  /// One with a scheme, as `https:`, `mailto:` or `data:`, or with a host alone,
  /// as `//tide.example`.
  static final _onTheWeb = RegExp(
    r'^\s*(?:[a-z][a-z0-9+.-]*:|//)',
    caseSensitive: false,
  );

  static String _decoded(String written) {
    try {
      return Uri.decodeComponent(written);
    } on ArgumentError {
      // A `%` that stands for itself.
      return written;
    } on FormatException {
      return written;
    }
  }

  /// The file at [path], as the file at [from], in [site], names it.
  Future<String?> _named(String path, String from, _Site? site) async {
    if (site != null && path.startsWith('/')) {
      final own = [...site.folder, 'static'];
      final file = await _fileAt(_joined(own, path, within: own.length));
      if (file != null) return file;
    }
    return _fileAt(_wanted(path, from));
  }

  static List<String>? _wanted(String path, String from) =>
      _joined(path.startsWith('/') ? const [] : _folderOf(from), path);

  static List<String> _folderOf(String path) => path.split('/')..removeLast();

  /// [path] from [folder], its `.` and `..` followed; null for one that goes up
  /// past the first [within] of its folders, the repository's top by default.
  static List<String>? _joined(
    List<String> folder,
    String path, {
    int within = 0,
  }) {
    final joined = [...folder];
    for (final part in path.split('/')) {
      switch (part) {
        case '' || '.':
          break;
        case '..':
          if (joined.length <= within) return null;
          joined.removeLast();
        default:
          joined.add(part);
      }
    }
    return joined;
  }

  /// The file at [wanted], each link of git's on its way followed as the system
  /// does: name by name, a `..` going up from where the names before it led. Null
  /// for none, for a folder, and for one a link leads out of the repository.
  Future<String?> _fileAt(List<String>? wanted) async {
    if (wanted == null) return null;
    final at = <String>[];
    var ahead = wanted;
    var followed = 0;
    while (ahead.isNotEmpty) {
      final name = ahead.first;
      ahead = ahead.sublist(1);
      if (name.isEmpty || name == '.') continue;
      if (name == '..') {
        if (at.isEmpty) return null;
        at.removeLast();
        continue;
      }
      at.add(name);
      final path = at.join('/');
      if (!await _isLink(path)) continue;
      // One a folder holds and its list hasn't is still its path's.
      final to = await _targetOf(blobs[path] ?? path);
      if (to == null || to.startsWith('/') || ++followed > _mostLinks) {
        return null;
      }
      at.removeLast();
      ahead = [...to.split('/'), ...ahead];
    }
    final path = at.join('/');
    return await _holds(path) ? path : null;
  }

  /// As many as Linux follows, so that two that lead to each other end.
  static const _mostLinks = 40;

  /// The path a link of git's leads to, its [blob]'s text; null for one longer
  /// than a path may be.
  Future<String?> _targetOf(String blob) async =>
      switch ((await _reads.bytes(blob, most: _longestPath))?.bytes) {
        final bytes? => utf8.decode(bytes, allowMalformed: true),
        null => null,
      };

  /// As Linux has it.
  static const _longestPath = 4096;

  /// The site of Docusaurus's the file at [from] is in: the nearest folder above
  /// it that holds one's settings; null for none.
  _Site? _siteOf(String from) {
    final folder = _folderOf(from);
    while (true) {
      final prefix = folder.isEmpty ? '' : '${folder.join('/')}/';
      for (final ending in const ['ts', 'js', 'mts', 'mjs', 'cts', 'cjs']) {
        if (blobs['${prefix}docusaurus.config.$ending'] case final settings?) {
          return (folder: folder, settings: settings);
        }
      }
      if (folder.isEmpty) return null;
      folder.removeLast();
    }
  }

  /// The pages of [site], read once, at the first link followed in it.
  Future<SitePages> _pagesOf(_Site site) async {
    final key = site.folder.join('/');
    final reading = _sites[key] ??= _readPages(site);
    try {
      return await reading;
    } on Object {
      if (identical(_sites[key], reading)) unawaited(_sites.remove(key));
      rethrow;
    }
  }

  Future<SitePages> _readPages(_Site site) async {
    Future<String> topOf(Map<String, BlobText> texts, String blob) async =>
        await texts[blob]?.top() ?? '';

    final settings = SiteSettings.of(
      await topOf(await _reads.texts([site.settings]), site.settings),
    );
    // Its folders of pages, one inside another before it.
    final folders = [
      for (final MapEntry(key: path, value: route) in settings.docs.entries)
        if (_joined(site.folder, path) case final names?)
          (prefix: names.map((name) => '$name/').join(), route: route),
    ]..sort((a, b) => b.prefix.length.compareTo(a.prefix.length));
    final pages = {
      for (final path in blobs.keys)
        if (SitePages.endingOf(path) != null)
          path: ?folders
              .where((folder) => path.startsWith(folder.prefix))
              .firstOrNull,
    };
    final slugged = await _reads.headed(
      [...pages.keys],
      // However its key is written: what the front matter says is read of each.
      pattern: 'slug["\']?[[:space:]]*:',
      within: _longestFrontMatter,
    );
    final texts = await _reads.texts([
      for (final path in slugged) blobs[path]!,
    ]);
    final read = SitePages(settings);
    for (final MapEntry(key: path, value: folder) in pages.entries) {
      read.add(
        path,
        path.substring(folder.prefix.length).split('/'),
        route: folder.route,
        slug: slugged.contains(path)
            ? slugIn(await topOf(texts, blobs[path]!))
            : null,
      );
    }
    return read;
  }

  /// In lines.
  static const _longestFrontMatter = 200;

  /// The page of the site in [folder] whose file is at [wanted], as the site names
  /// one: with no ending, a folder by its `index` or its `README`, and a name
  /// without the number that orders it. Null for none, and for two.
  List<String>? _pageAt(List<String>? wanted, List<String> folder) {
    if (wanted == null) return null;
    final prefix = folder.map((name) => '$name/').join();
    List<String>? found;
    for (final path in blobs.keys) {
      if (!path.startsWith(prefix)) continue;
      final ending = SitePages.endingOf(path);
      if (ending == null) continue;
      final names = path.split('/');
      if (!_isNamed(names, ending, wanted)) continue;
      if (found != null) return null;
      found = names;
    }
    return found;
  }

  /// Whether [wanted] names the page at [path], which ends in [ending].
  static bool _isNamed(List<String> path, String ending, List<String> wanted) {
    final folders = path.length - 1;
    for (var at = 0; at < folders; at++) {
      if (at >= wanted.length || !_isNameOf(path[at], wanted[at])) return false;
    }
    final name = path.last.substring(0, path.last.length - ending.length);
    return wanted.length == folders
        ? _folderPage.hasMatch(name)
        : wanted.length == path.length &&
              (_isNameOf(name, wanted.last) ||
                  _isNameOf(path.last, wanted.last));
  }

  static final _folderPage = RegExp(
    r'^(?:index|readme)$',
    caseSensitive: false,
  );

  static bool _isNameOf(String name, String wanted) =>
      name == wanted || SitePages.nameOf(name) == wanted;
}

/// A site's folder, and the blob of its settings.
typedef _Site = ({List<String> folder, String settings});
