part of 'decision_service.dart';

/// What a decision's folder holds that the start holds of it (S527): its
/// latest version [version], its Markdown as sent and in blocks, its code
/// references' lines, whether its options name their states, and its
/// captures.
typedef _DecisionRead = ({
  int version,
  String markdown,
  List<DecisionBlock> blocks,
  List<DecisionCode>? code,
  bool addresses,
  _Captures captures,
});

/// What a page's folder holds that the start holds of it (S527, S600): its
/// latest version [version], the files it carries and those missing, and
/// its `<title>`.
typedef _PageRead = ({
  int version,
  List<String> files,
  List<String> missing,
  String? title,
});

/// The decisions' and pages' folders as the start reads them, together, in
/// an isolate of its own (S723): each thread by its file's path, and each
/// decision and page by its folder's. Read one file after another on the
/// server's own, they took 1.8 s of each start, before hc was asked.
///
/// One whose files can't be read is left out, for the start's own read of
/// it to say why, as is a page with no file, a review's or an issue's.
/// What was written since is never taken over: a version by its row's
/// number, a thread by its file's length.
final class _StartReads {
  const _StartReads(this.threads, this.decisions, this.pages);

  final Map<String, ThreadRead> threads;
  final Map<String, _DecisionRead> decisions;
  final Map<String, _PageRead> pages;

  /// Reads the folders of [decisions] and [pages], rows as the database has
  /// them, under [directory].
  static Future<_StartReads> of(
    String directory,
    List<Decision> decisions,
    List<Page> pages,
  ) {
    final asked = [
      for (final row in decisions)
        (
          folder: '$directory/${row.folder}',
          version: row.latestVersion,
          kind: row.kind,
        ),
    ];
    final paged = [
      for (final row in pages)
        (
          folder: '$directory/${row.folder}',
          version: row.latestVersion,
          opened: row.hasFile ? PageService._openedAs(row.file) : null,
        ),
    ];
    return Isolate.run(() => _read(asked, paged));
  }

  static _StartReads _read(
    List<({String folder, int version, DecisionKind kind})> decisions,
    List<({String folder, int version, String? opened})> pages,
  ) {
    final threads = <String, ThreadRead>{};
    void thread(String folder) {
      final path = '$folder/thread.jsonl';
      _reading(() => threads[path] = ThreadFile.readAt(path));
    }

    final decided = <String, _DecisionRead>{};
    final paged = <String, _PageRead>{};
    for (final (:folder, :version, :kind) in decisions) {
      thread(folder);
      _reading(() {
        final markdown = File('$folder/v$version.md').readAsStringSync();
        final addresses = File(
          '$folder/${DecisionService._addressesMark}',
        ).existsSync();
        final code = File(DecisionService._codePath(folder, version));
        decided[folder] = (
          version: version,
          markdown: markdown,
          blocks: decisionBlocks(markdown, kind, addresses: addresses),
          code: code.existsSync()
              ? DecisionService._codeIn(code.readAsStringSync())
              : null,
          addresses: addresses,
          captures: _capturesIn(folder),
        );
      });
    }
    for (final (:folder, :version, :opened) in pages) {
      thread(folder);
      if (opened == null) continue;
      _reading(() {
        final (:files, :missing) = PageService._filesIn(
          File('$folder/v$version/version.json').readAsStringSync(),
        );
        paged[folder] = (
          version: version,
          files: files,
          missing: missing,
          title: PageService._titleOf(
            File('$folder/v$version/files/$opened').readAsStringSync(),
          ),
        );
      });
    }
    return _StartReads(threads, decided, paged);
  }

  /// Runs [read], leaving out what can't be read.
  static void _reading(void Function() read) {
    try {
      read();
    } on Object {
      return;
    }
  }

  /// The captures [folder] holds, each with its size.
  static _Captures _capturesIn(String folder) {
    final captures = Directory('$folder/captures');
    if (!captures.existsSync()) return DecisionService._noCaptures;
    return DecisionService._capturesBy({
      for (final entry in captures.listSync(followLinks: false))
        if (entry is File && entry.path.endsWith('.png'))
          DecisionService._nameOf(entry): _sizeOf(entry),
    });
  }

  /// The size of the PNG [file]; null for one that can't be read, or is none.
  static (int, int)? _sizeOf(File file) {
    try {
      final open = file.openSync();
      try {
        return PageService._pngSizeIn(open.readSync(PageService._pngHead));
      } finally {
        open.closeSync();
      }
    } on FileSystemException {
      return null;
    }
  }
}
