import 'dart:io';

import '../reads_aside.dart';

/// What a file in an agent's folders of sessions holds, by its name: the
/// session, and the path of its transcript, packed away or not; null for
/// anything else.
typedef SessionIn =
    ({String session, String path})? Function(FileSystemEntity entry);

/// A folder as a look read it: when it last changed, null for one that changed
/// so lately that it may again within the same tick of its disk's clock; the
/// transcripts right in it, by their sessions; and the folders in it.
typedef _Folder = ({
  DateTime? changed,
  Map<String, String> transcripts,
  List<String> folders,
});

/// Where an agent keeps each session's transcript, by its id, in whichever of
/// its folders (S1040): they're gone through once for every session sought in
/// them, where a start seeks some thirty that are nowhere, among thousands of
/// names.
///
/// A look reads only the folders that changed since the last, as each one's own
/// time tells, off the server's loop ([ReadAside]). A session that's in none is
/// so till one changes. What's asked while a look is under way waits for the
/// next, one for them all: a file put there meanwhile may stand where that look
/// was already. A look ends as the server stops, with [ReadsOver].
final class SessionFolders {
  SessionFolders(
    this.root, {
    required this.sessionIn,
    this.deep = true,
    this.readAside = readOnLoop,
  });

  /// The folder that holds them all.
  final String root;

  /// What each file there holds. It goes to another isolate, so it holds
  /// nothing itself.
  final SessionIn sessionIn;

  /// Whether they're in folders however deep, or right in those of [root].
  final bool deep;

  ReadAside readAside;

  /// How long ago a folder must have changed for its time to tell its next
  /// change from that one.
  static const _settles = Duration(seconds: 2);

  Map<String, _Folder> _folders = const {};
  Future<void>? _looking;
  Future<void>? _next;

  /// The paths of [session]'s transcripts there now.
  Future<List<String>> of(String session) async {
    await _look();
    return [
      for (final folder in _folders.values) ?folder.transcripts[session],
    ];
  }

  /// Done once a look that begins from now on is over.
  Future<void> _look() => _next ??= () async {
    try {
      await _looking;
    } on Object {
      // Its own askers hear of it.
    }
    _looking = _next;
    _next = null;
    final (:there, :read) = await _changed(
      readAside,
      root,
      sessionIn,
      {
        for (final MapEntry(key: path, value: folder) in _folders.entries)
          path: (changed: folder.changed, folders: folder.folders),
      },
      deep: deep,
    );
    _folders = {
      for (final path in there) path: read[path] ?? _folders[path]!,
    };
  }();

  /// Which folders are [there] under [root], and what those hold that changed
  /// since they were [known], [read] now.
  static Future<({List<String> there, Map<String, _Folder> read})> _changed(
    ReadAside readAside,
    String root,
    SessionIn sessionIn,
    Map<String, ({DateTime? changed, List<String> folders})> known, {
    required bool deep,
  }) => readAside(() {
    final there = <String>[];
    final read = <String, _Folder>{};
    void look(String path, {required int depth}) {
      if (ReadsOver.stands) throw ReadsOver();
      final holds = deep || depth > 0;
      final goesOn = deep || depth == 0;
      final now = DateTime.now();
      final stat = FileStat.statSync(path);
      if (stat.type != FileSystemEntityType.directory) return;
      final List<String> folders;
      if (known[path] case (
        :final changed?,
        folders: final held,
      ) when changed == stat.modified) {
        folders = held;
      } else {
        final transcripts = <String, String>{};
        folders = [];
        final List<FileSystemEntity> entries;
        try {
          entries = Directory(path).listSync(followLinks: false);
        } on PathNotFoundException {
          return;
        }
        for (final entry in entries) {
          if (entry is Directory) {
            if (goesOn) folders.add(entry.path);
          } else if (holds) {
            if (sessionIn(entry) case (:final session, path: final at)) {
              transcripts[session] = at;
            }
          }
        }
        read[path] = (
          changed: now.difference(stat.modified) < _settles
              ? null
              : stat.modified,
          transcripts: transcripts,
          folders: folders,
        );
      }
      there.add(path);
      for (final folder in folders) {
        look(folder, depth: depth + 1);
      }
    }

    look(root, depth: 0);
    return (there: there, read: read);
  });
}
