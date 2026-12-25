import 'dart:io';

import '../files_at_once.dart';
import '../generated/protocol.dart';
import '../projects/repositories.dart';
import '../projects/ruddr_folder.dart';
import '../transcripts/chat_work.dart';

/// A path words write, and the lines they give after it: the first, from 1,
/// and the last of a range; null for none.
typedef WrittenPath = ({String path, int? first, int? last});

/// The lines after a path, as agents write them (docs/probes, A527):
/// `:42`, `:42:7` with a column, `:42-50`; and a link's `#L42`, `#L42-L50`.
final _lines = RegExp(
  r'(?::(\d+)(?:[-–](\d+)|:\d+)?|#L(\d+)(?:C\d+)?(?:-L?(\d+)(?:C\d+)?)?)$',
);

/// The paths [words], a code mark's or a link's address, may write, in the
/// order to try them, `~` read as [home]: as written; then, with a `%` in
/// it, as a link's address writes a space (`%20`). An address of
/// `file://` writes its path. None for words no path is, as a web address
/// or several lines.
List<WrittenPath> pathsWrittenIn(String words, {String? home}) {
  var path = words.trim();
  if (path.startsWith('file://')) {
    path = path.substring('file://'.length);
    if (!path.startsWith('/')) return const [];
  }
  final lines = _lines.firstMatch(path);
  if (lines != null) path = path.substring(0, lines.start);
  if (path.isEmpty ||
      path.endsWith('/') ||
      path.length > _longest ||
      path.contains('://') ||
      path.contains(RegExp(r'[\x00-\x1f]'))) {
    return const [];
  }
  int? line(int short, int long) => switch (lines) {
    final match? => int.tryParse(match[short] ?? match[long] ?? ''),
    null => null,
  };
  final first = line(1, 3);
  final last = line(2, 4);
  final given = first != null && first > 0;
  return [
    for (final each in {path, ?_decoded(path)})
      (
        path: Repositories.withHome(
          each.startsWith('./') ? each.substring(2) : each,
          home,
        ),
        first: given ? first : null,
        last: given && last != null && last > first ? last : null,
      ),
  ];
}

/// The longest path Linux takes.
const _longest = 4096;

/// [path] with what its `%`s write; null for one that writes none.
String? _decoded(String path) {
  if (!path.contains('%')) return null;
  try {
    return Uri.decodeComponent(path);
  } on ArgumentError {
    return null;
  }
}

/// A folder of files as Files reads it: a project's worktree, or its folder
/// in no repository, by its full path.
typedef NamedFolder = ({int projectId, String worktree});

/// Which of a chat's words name files, and where each is (S741; design page
/// 126): the one place that says it, for every text the app draws for a
/// chat. It says what stands as it's asked, and keeps nothing: a file gone
/// since is words again, and one made since is a file. No folder is watched
/// for it, and a worktree's files are listed for a name alone, never for a
/// path.
///
/// A name matches whole, in this order:
///
/// 1. **A full path,** `~/` your home's, taken where its links lead: into
///    another of your projects, it's that project's file.
/// 2. **A path from a worktree's top:** the one its chat's calls last
///    touched that path in, else the one the chat worked in; then from the
///    folder it worked in there, as an agent started below its top writes.
/// 3. **The end of a path,** as a package's folder or a bare name gives:
///    the file the chat's calls touched last; else each of the worktree's
///    with that end, at most [mostFiles]. A bare name that's also at the
///    top, or in the folder the chat worked in, is that one before the
///    others, when none was touched.
///
/// "Last" is by the time the text was written, as "worked in" is. A file
/// touched last that's gone names nothing, even where another has its name.
///
/// A worktree since removed is read in its project's own folder where a chat
/// started in it, whose row has its project. Of any other folder that's gone,
/// nothing says that it was one, so a path in it names nothing: a name that
/// stays words costs a reader nothing, and one that opens another file does.
///
/// What git ignores is refused, as Files refuses it, but for what's in
/// `.ruddr/`.
final class NamedFiles {
  NamedFiles({
    required this.folderAround,
    required this.projectFolder,
    required this.startedIn,
    required this.filesOf,
    required this.ignoredOf,
    this.home,
  });

  /// The worktree Files reads the files in [folder] in, or its project's
  /// folder in no repository; null for one of no project's.
  final Future<NamedFolder?> Function(String folder) folderAround;

  /// Project `projectId`'s own folder.
  final Future<String?> Function(int projectId) projectFolder;

  /// The project of the chats that started in `folder` itself; null for
  /// none, or for chats of several.
  final int? Function(String folder) startedIn;

  /// The files Files lists in a worktree now, each by its path from its top.
  final Future<List<String>> Function(String worktree) filesOf;

  /// Which of the paths of a worktree Files refuses.
  final Future<Set<String>> Function(String worktree, List<String> paths)
  ignoredOf;

  /// Your home, which a leading `~` names.
  final String? home;

  /// The words looked for at once, at most: the most asked at once are some
  /// thousands, which would keep the server's other reads of files waiting.
  final _bound = filesBound();

  /// The most files a name says when several have it.
  static const mostFiles = 5;

  /// The most texts asked of at once, and the most words of each: more than
  /// a screen shows, and few enough that no page can ask the disk for
  /// thousands.
  static const mostTexts = 40;
  static const mostWords = 200;

  /// The files the words of [texts] name, texts of [chat], a chat of
  /// project [projectId], as [work], read from its record, tells what it
  /// was at: read only for a name that isn't a full path standing.
  ///
  /// Throws [AgentException] `invalid` for more than [mostTexts], or one of
  /// more than [mostWords].
  Future<List<NamedFile>> named(
    Chat chat,
    int projectId,
    List<NamedText> texts,
    Future<ChatWork> Function() work,
  ) async {
    if (texts.length > mostTexts ||
        texts.any((text) => text.words.length > mostWords)) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message:
            'asked which words name files in too much at once: at most '
            '$mostTexts texts, and $mostWords words of each. Ask in parts',
      );
    }
    final asked = [
      for (final (index, text) in texts.indexed)
        for (final words in text.words.toSet())
          if (pathsWrittenIn(words, home: home) case final paths
              when paths.isNotEmpty)
            (text: index, words: words, at: text.at, paths: paths),
    ];
    if (asked.isEmpty) return const [];
    final reading = _Reading(this, chat, projectId, work);
    final found = await Future.wait([
      for (final each in asked)
        _bound.withResource(() => reading.firstOf(each.paths, each.at)),
    ]);
    final refused = await reading.refusedOf([
      for (final each in found) ...?each?.files,
    ]);
    return [
      for (final (index, each) in asked.indexed)
        if (found[index] case (:final files, :final written))
          if ([
                for (final file in files)
                  if (!refused.contains(file)) file,
              ]
              case final files when files.isNotEmpty)
            NamedFile(
              text: each.text,
              words: each.words,
              files: [
                for (final (:projectId, :worktree, :path) in files)
                  NamedPlace(
                    projectId: projectId,
                    worktree: worktree,
                    path: path,
                  ),
              ],
              firstLine: written.first,
              lastLine: written.last,
            ),
    ];
  }

  /// The top of the working tree [folder] is in, itself or one around it,
  /// by the `.git` it holds; null for a folder in none. No git runs.
  static Future<String?> topAround(String folder) async {
    for (var at = folder; ; at = Directory(at).parent.path) {
      if (await FileSystemEntity.type('$at/.git') !=
          FileSystemEntityType.notFound) {
        return at;
      }
      if (at == Directory(at).parent.path) return null;
    }
  }

  /// Whether [path], a file's from a worktree's top, is one Ruddr itself
  /// keeps there, in its `.ruddr/`.
  static bool isRuddrs(String path) => path.startsWith('${RuddrFolder.name}/');
}

/// Where a file is: its project, its worktree and its path from there.
typedef _Place = ({int projectId, String worktree, String path});

/// One answer's reading: what several of its words ask is read once.
final class _Reading {
  _Reading(this.of, this.chat, this.projectId, this._readWork);

  final NamedFiles of;
  final Chat chat;
  final int projectId;
  final Future<ChatWork> Function() _readWork;
  late final _work = _readWork();

  final _places = <String, Future<_Place?>>{};
  final _folders = <String, Future<NamedFolder?>>{};
  final _files = <String, Future<Map<String, List<String>>>>{};
  final _bases = <String, Future<({String top, String folder})?>>{};

  /// The files the first of [paths] that names any names, in a text written
  /// [at]; null for none.
  Future<({List<_Place> files, WrittenPath written})?> firstOf(
    List<WrittenPath> paths,
    DateTime at,
  ) async {
    for (final written in paths) {
      final files = await _filesOf(written.path, at);
      if (files.isNotEmpty) return (files: files, written: written);
    }
    return null;
  }

  Future<List<_Place>> _filesOf(String path, DateTime at) async {
    if (path.startsWith('/')) {
      return [?await _placeOf(path) ?? await _ofRemoved(path)];
    }
    final work = await _work;
    final bare = !path.contains('/');
    final touched = work.touchedBy(at, path);
    if (!bare) {
      for (final file in touched) {
        final top = file.substring(0, file.length - path.length - 1);
        if (await _isTop(top)) {
          if (await _touchedAt(file) case (:final place)) return [?place];
        }
      }
    }
    final base = await _baseAt(at);
    Future<_Place?> fromBase() async => base == null
        ? null
        : bare
        ? await _placeOf('${base.folder}/$path') ??
              await _placeOf('${base.top}/$path')
        : await _placeOf('${base.top}/$path') ??
              await _placeOf('${base.folder}/$path');
    if (!bare) {
      if (await fromBase() case final place?) return [place];
    }
    for (final file in touched) {
      if (await _touchedAt(file) case (:final place)) return [?place];
    }
    if (bare) {
      if (await fromBase() case final place?) return [place];
    }
    if (base == null) return const [];
    final ends =
        [
          for (final file in await _listedAs(path.split('/').last, base.top))
            if (file.endsWith('/$path')) file,
        ]..sort((a, b) {
          final length = a.length.compareTo(b.length);
          return length != 0 ? length : a.compareTo(b);
        });
    final places = <_Place>{};
    for (final file in ends) {
      if (await _placeOf('${base.top}/$file') case final place?) {
        places.add(place);
      }
      if (places.length == NamedFiles.mostFiles) break;
    }
    return [...places];
  }

  /// Those of [files] Files refuses, asked of git once a worktree.
  Future<Set<_Place>> refusedOf(Iterable<_Place> files) async {
    final asked = <String, Map<String, _Place>>{};
    final refused = <_Place>{};
    for (final file in files) {
      // What git keeps for itself, which it says it doesn't ignore.
      if (file.path == '.git' || file.path.startsWith('.git/')) {
        refused.add(file);
      } else if (!NamedFiles.isRuddrs(file.path)) {
        (asked[file.worktree] ??= {})[file.path] = file;
      }
    }
    await Future.wait([
      for (final MapEntry(key: worktree, value: files) in asked.entries)
        of.ignoredOf(worktree, [...files.keys]).then((paths) {
          for (final path in paths) {
            refused.add(files[path]!);
          }
        }),
    ]);
    return refused;
  }

  /// Where [file], which the chat's calls touched, is now, none for one gone
  /// since; null for one that says nothing of what a name means here: one of
  /// no project of yours, as in a scratch folder, and one in a folder gone
  /// since that the tree around it ignored, a worktree or a scratch folder of
  /// its own, never a part of that tree.
  Future<({_Place? place})?> _touchedAt(String file) async {
    if (await _placeOf(file) ?? await _ofRemoved(file) case final place?) {
      return (place: place);
    }
    final folder = Directory(file).parent.path;
    final gone = await _goneOf(folder);
    if (gone != null && await _ignoredAround(gone, file)) return null;
    final standing = gone == null ? folder : Directory(gone).parent.path;
    return await _around(standing) == null ? null : (place: null);
  }

  /// Where the file at [full] is, its links followed; null for no file, or
  /// one of no project of yours.
  Future<_Place?> _placeOf(String full) => _places[full] ??= () async {
    final String real;
    try {
      real = await File(full).resolveSymbolicLinks();
    } on FileSystemException {
      return null;
    }
    if (!await FileSystemEntity.isFile(real)) return null;
    final folder = await _around(Directory(real).parent.path);
    if (folder == null) return null;
    final root = await Repositories.realPath(folder.worktree);
    if (!real.startsWith('$root/')) return null;
    return (
      projectId: folder.projectId,
      worktree: folder.worktree,
      path: real.substring(root.length + 1),
    );
  }();

  /// Where the file at [full], in a worktree since removed, is in its
  /// project's own folder, at the same path; null for one that isn't there,
  /// or that no worktree known held.
  Future<_Place?> _ofRemoved(String full) async {
    final gone = await _goneOf(Directory(full).parent.path);
    if (gone == null) return null;
    final own = await _ownOf(gone, full);
    return own == null ? null : _placeOf('$own${full.substring(gone.length)}');
  }

  /// The own folder of the project whose worktree stood at [gone], where
  /// [path] was, as the chats that started there say, whose rows have their
  /// project: git forgets a worktree as it's removed. Null where none did,
  /// or the tree around [gone] doesn't ignore it, as a folder of that tree's
  /// own.
  Future<String?> _ownOf(String gone, String path) async {
    final project = of.startedIn(gone);
    if (project == null) return null;
    final inTree =
        await NamedFiles.topAround(Directory(gone).parent.path) != null;
    if (inTree && !await _ignoredAround(gone, path)) return null;
    return of.projectFolder(project);
  }

  /// Whether the tree around [gone], a folder since removed, ignores [path]
  /// in it; false where it's in none.
  Future<bool> _ignoredAround(String gone, String path) async {
    final top = await NamedFiles.topAround(Directory(gone).parent.path);
    if (top == null) return false;
    final ignored = await of.ignoredOf(top, [path.substring(top.length + 1)]);
    return ignored.isNotEmpty;
  }

  /// The outermost of [folder] and those around it that's gone; null while
  /// [folder] stands.
  Future<String?> _goneOf(String folder) async {
    String? gone;
    for (var at = folder; !await Directory(at).exists();) {
      gone = at;
      at = Directory(at).parent.path;
    }
    return gone;
  }

  /// Where a text of the chat written [at] writes its paths from: the top of
  /// the worktree it worked in, and its folder there; its chat's own, then
  /// its project's, where that's in no project of yours. Null for none, as
  /// where that folder is gone and nothing says whose it was: another
  /// project's worktree could have stood there.
  Future<({String top, String folder})?> _baseAt(DateTime at) async {
    final own = await of.projectFolder(projectId);
    for (final folder in {?(await _work).folderAt(at), chat.cwd, ?own}) {
      final base = await (_bases[folder] ??= _baseIn(folder));
      if (base != null) return base;
      // Its chat's own is its project's, wherever it stood.
      if (folder != chat.cwd && await _goneOf(folder) != null) return null;
    }
    return null;
  }

  Future<({String top, String folder})?> _baseIn(String folder) async {
    var at = folder;
    if (await _goneOf(folder) case final gone?) {
      // Its project's own folder, for a worktree a chat started in; else the
      // tree it was in.
      final top =
          await _ownOf(gone, folder) ??
          await NamedFiles.topAround(Directory(gone).parent.path);
      if (top == null) return null;
      at = '$top${folder.substring(gone.length)}';
      if (!await Directory(at).exists()) at = top;
    }
    final around = await _around(await Repositories.realPath(at));
    return around == null ? null : (top: around.worktree, folder: at);
  }

  Future<NamedFolder?> _around(String folder) => _folders[folder] ??= () async {
    final top = await NamedFiles.topAround(folder);
    return top == null || top == folder
        ? of.folderAround(folder)
        : _around(top);
  }();

  /// The files listed in [worktree] whose own name is [name]: its list is
  /// sorted by name once, as an answer can ask thousands of it.
  Future<List<String>> _listedAs(String name, String worktree) async {
    final byName = await (_files[worktree] ??= () async {
      final byName = <String, List<String>>{};
      for (final file in await of.filesOf(worktree)) {
        (byName[file.substring(file.lastIndexOf('/') + 1)] ??= []).add(file);
      }
      return byName;
    }());
    return byName[name] ?? const [];
  }

  static Future<bool> _isTop(String folder) async =>
      await FileSystemEntity.type('$folder/.git') !=
      FileSystemEntityType.notFound;
}
