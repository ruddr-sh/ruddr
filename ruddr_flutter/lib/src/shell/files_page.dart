import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ruddr_client/page_kit.dart' show isMarkdownFile;

import '../backend/backend.dart';
import '../model/files.dart';
import '../model/markdown_edits.dart' show MarkdownEdits;
import '../model/review.dart' show CodeSide;
import '../widgets/reported.dart';
import 'files_state.dart';
import 'page_edits_kept.dart';
import 'page_life.dart';
import 'page_texts.dart';
import 'page_web.dart';
import 'review_state.dart' show linesMoved;

// A Markdown file in Files read as its page (docs.md, *A Markdown file in
// Files*; design page 73's #files-b to #files-d; A269): the page view a
// page's pane shows, its versions the texts Files reads of the file, kept
// while your changes to it wait for Save, as a page's view is (A268).

/// Whether Files reads the file at [path] as its page: a Markdown file
/// (BRIEF §3: code stays VS Code's to edit).
bool filesReadsAsPage(String path) => isMarkdownFile(path);

/// A Markdown file of Files' read as its page (A269): its view's life
/// ([AgentPageLife]), whose versions are the texts Files reads of the file,
/// each drawn by the app itself (A756), and the texts your edit can be of.
///
/// Where a web view shows one, as in your browser, a version is its text and that
/// text's drawing by the server (S433), which its address serves the same at each
/// load ([PageWeb.fileRoot]). The server draws the file as it stands, naming no
/// text: once drawn, the file is read again, and a text that moved meanwhile is
/// the next version.
class FilesPage extends ChangeNotifier {
  FilesPage(this.at, PageWeb web, this._backend, {this._kept}) {
    _root = _DrawnFirst(
      web.fileRoot(
        at.project,
        at.worktree,
        at.path,
        drawn: (version) => _versions[version]?.drawn,
      ),
      _draw,
    );
    life = AgentPageLife.at(
      web,
      _root,
      // Files' notes are on lines (A301).
      onLines: true,
      stands: _standIn,
      texts: FilesPageTexts(_backend, at, textOf),
      kept: _kept,
      markdown: true,
    );
  }

  /// The file it reads.
  final FilesAt at;

  final Backend _backend;
  late final PageRoot _root;

  /// Your changes to it as this device keeps them (A758); null where it keeps none.
  final PageEditKept? _kept;

  /// Its view's life, and your edit of it ([AgentPageLife.editing]).
  late final AgentPageLife life;

  /// The lines of [fileShown] that its page's [lines] stand for, which its
  /// blocks are named by as you type in it (A301): your changes waiting
  /// move them; with none, they're the same, as on the phone, where it isn't
  /// edited (A302).
  BlockLines linesInFile(BlockLines lines) => switch (life.editing.edits) {
    final edits? => edits.writtenOf(lines.first, lines.last),
    null => lines,
  };

  /// The file as its page shows it, with what Save wrote of your changes to
  /// it: what you read there, which a note on it is on, whatever the file
  /// reads by now (A617). A later text waits beside it while your changes
  /// hold it, and until it's drawn. Null before a version shows.
  FilesFile? get fileShown {
    final file = _versions[life.shown]?.file;
    final edits = life.editing.edits;
    if (file == null || edits == null || !edits.changes.any((e) => e.saved)) {
      return file;
    }
    if (_saved case (:final of, :final saved) when identical(of, edits)) {
      return saved;
    }
    final saved = _reading(file, edits.written.join('\n'));
    _saved = (of: edits, saved: saved);
    return saved;
  }

  ({MarkdownEdits of, FilesFile saved})? _saved;

  /// Where [lines] of [file], the file as Files reads it now, which its notes
  /// are on, stand on its page: in [fileShown], moved by what changed between
  /// the two ([linesMoved]; A617), then where your changes waiting for Save
  /// move them, as [linesInFile] reads them back (A301).
  BlockLines linesOnPage(BlockLines lines, FilesFile? file) {
    final (:first, :last) = _inShown(lines, file);
    return switch (life.editing.edits) {
      final edits? => edits.editedOf(first, last),
      null => (first: first, last: last),
    };
  }

  /// Where its page's [lines] stand in version [version]'s, which is about to
  /// take its place (A625).
  BlockLines _standIn(BlockLines lines, int version) {
    final from = fileShown, to = _versions[version]?.file;
    final (:first, :last) = linesInFile(lines);
    final moved = linesMoved(
      (file: at.path, first: first, last: last, side: CodeSide.head),
      from: from?.lines,
      to: to?.lines,
    );
    return (first: moved.first, last: moved.last);
  }

  BlockLines _inShown(BlockLines lines, FilesFile? file) {
    final shown = fileShown;
    if (file == null || shown == null || file.text == shown.text) return lines;
    if (!identical(file, _movedFrom) || !identical(shown, _movedTo)) {
      _movedFrom = file;
      _movedTo = shown;
      _moved.clear();
    }
    return _moved[lines] ??= switch (linesMoved(
      (
        file: at.path,
        first: lines.first,
        last: lines.last,
        side: CodeSide.head,
      ),
      from: file.lines,
      to: shown.lines,
    )) {
      final moved => (
        first: math.min(moved.first, math.max(1, shown.lines.length)),
        last: math.min(moved.last, math.max(1, shown.lines.length)),
      ),
    };
  }

  /// Where lines of the one text stand in the other, each found once.
  final _moved = <BlockLines, BlockLines>{};
  FilesFile? _movedFrom;
  FilesFile? _movedTo;

  /// The layer the Files showing it wants on its page, whether the page
  /// shows its own scrollbar, and the block of the lines a thread's go takes
  /// it to next, in the middle of the room a sheet leaves above it ([put]).
  var _layer = const PageLayer();
  var _ownBar = true;
  ({BlockLines lines, FilesFile? of, double covered})? _going;
  var _layering = false;

  /// Has its page take [layer], its own scrollbar shown while [ownBar], and,
  /// with [goTo], go to the block that holds those lines [of] the file as
  /// Files reads it now ([linesOnPage]), to
  /// the middle of the room the share [covered] of it under a sheet leaves
  /// above (A301; A340): once its page shows, as Files on the desktop and on
  /// the phone each ask for it, what they ask meanwhile after, in turn.
  void put(
    PageLayer layer, {
    bool ownBar = true,
    BlockLines? goTo,
    FilesFile? of,
    double covered = 0,
  }) {
    _layer = layer;
    _ownBar = ownBar;
    if (goTo != null) _going = (lines: goTo, of: of, covered: covered);
    unawaited(_putNow());
  }

  Future<void> _putNow() async {
    if (life.shown == null) return life.opensWith(_layer);
    if (_gone || _layering) return;
    final (layer, ownBar, going) = (_layer, _ownBar, _going);
    if (layer == life.put && going == null && ownBar == life.ownBar) return;
    _layering = true;
    _going = null;
    var put = false;
    try {
      if (ownBar != life.ownBar) await life.showOwnBar(ownBar);
      if (layer != life.put) await life.layer(layer);
      if (going case (:final lines, :final of, :final covered)) {
        final on = linesOnPage(lines, of);
        await life.surface.go(null, lines: on, covered: covered);
      }
      put = true;
    } catch (error, stack) {
      reportError(error, stack, "while putting Files' layer on its page");
    } finally {
      _layering = false;
    }
    // What came meanwhile goes on now.
    if (put) unawaited(_putNow());
  }

  /// The version of the last text it drew, null before any.
  int? get version => _version;
  int? _version;

  /// The text it read last, by its hash.
  String? _hash;

  /// What it tells once the text it read moved as the server drew it,
  /// which it shows in its place: Files, to read it again too, its
  /// Markdown showing the same text; none while Files doesn't show it.
  void Function()? onMoved;

  var _gone = false;

  /// Each version's file, as it read, and drawing by the server, once it has
  /// one, while the view shows it or your edit is of it.
  final _versions = <int, ({FilesFile file, String? drawn})>{};

  /// Version [version]'s text; null for one it no longer keeps.
  String? textOf(int version) => _versions[version]?.file.text;

  /// Files read [file] as it stands: a text it hadn't is its next version,
  /// which its view shows, beside the one shown, as a page's newer version is,
  /// and which waits there while your changes hold the one shown.
  void read(FilesFile file) {
    if (_gone || file.text == null || file.hash == _hash) return;
    if (_version == null) _takesKept(file);
    _hash = file.hash;
    final version = (_version ?? 0) + 1;
    _version = version;
    _versions[version] = (file: file, drawn: null);
    final kept = {
      version,
      life.shown ?? _firstText,
      ?life.editing.edits?.version,
    };
    _versions.removeWhere((each, _) => !kept.contains(each));
    life.show((version: version, file: '${at.path}.html'));
    notifyListeners();
  }

  /// Your changes that waited as Ruddr ended are to its first text here: [file]'s,
  /// or, where that has changed since, the one they were made on, which it shows
  /// before it.
  void _takesKept(FilesFile file) {
    final kept = _kept?.edit;
    if (kept == null) return;
    final (:edits, :text) = kept;
    _kept!.edit = (edits: edits.asOf(_firstText), text: text);
    if (text == file.text) return;
    _version = _firstText;
    _versions[_firstText] = (file: _reading(file, text), drawn: null);
  }

  static const _firstText = 1;

  /// [file] where it reads [text].
  static FilesFile _reading(FilesFile file, String text) => FilesFile(
    worktree: file.worktree,
    path: file.path,
    full: file.full,
    text: text,
    language: file.language,
    wslDistro: file.wslDistro,
  );

  /// Has the server draw version [version], before a web view loads it. Where the
  /// file has moved on since, what it reads now is the next version, and this one
  /// has no drawing any more.
  Future<void> _draw(int version) async {
    if (_versions[version] case (:final file, drawn: null)?) {
      final drawn = await _backend.filesPage(at.project, at.worktree, at.path);
      final now = await _backend.filesFile(at.project, at.worktree, at.path);
      if (_gone || !_versions.containsKey(version)) return;
      if (now.hash != file.hash) {
        onMoved?.call();
        read(now);
        throw StateError('${at.path} was written as it was drawn');
      }
      _versions[version] = (file: file, drawn: drawn);
    }
  }

  /// Where its page is served, the last text it read; null before any.
  Future<Uri?> get address async => switch (_version) {
    final version? => _root.urlOf(version, '${at.path}.html', address: ''),
    null => null,
  };

  @override
  void dispose() {
    _gone = true;
    life.dispose();
    super.dispose();
  }
}

/// A root whose versions are each drawn before a web view asks for them.
class _DrawnFirst implements PageRoot {
  const _DrawnFirst(this._root, this._draw);

  final PageRoot _root;
  final Future<void> Function(int version) _draw;

  @override
  Future<Uri> urlOf(int version, String file, {String address = ''}) async {
    await _draw(version);
    return _root.urlOf(version, file, address: address);
  }

  @override
  Future<void> drop() => _root.drop();
}

/// The Markdown files Files reads as pages: each made as Files opens it,
/// and let go as it closes it, but for one holding your changes, kept
/// asleep until you come back to it, Save or Discard, as a page's view is
/// (A268; page_views.dart).
class FilesPages {
  FilesPages(this._web, this._backend, this._edits);

  final PageWeb _web;
  final Backend _backend;
  final PageEditsKept _edits;
  final _kept = <FilesAt, FilesPage>{};

  /// The page of the file at [at]: the one kept, awake again, or a new one.
  FilesPage take(FilesAt at) {
    final kept = _kept.remove(at);
    if (kept == null) {
      return FilesPage(
        at,
        _web,
        _backend,
        kept: _edits.of(
          'file ${jsonEncode([at.project.value, at.worktree, at.path])}',
        ),
      );
    }
    kept.life.resume();
    return kept;
  }

  /// [page] as Files closes it: kept asleep while it holds your changes,
  /// else let go.
  void release(FilesPage page) {
    if (!page.life.editing.holds) return page.dispose();
    page.life.pause();
    _kept.remove(page.at)?.dispose();
    _kept[page.at] = page;
  }

  void dispose() {
    for (final page in _kept.values) {
      page.dispose();
    }
    _kept.clear();
  }
}

/// The Markdown files Files reads as pages, for the window's life.
final filesPagesProvider = Provider<FilesPages>((ref) {
  final pages = FilesPages(
    ref.watch(pageWebProvider),
    ref.watch(backendProvider),
    ref.watch(pageEditsKeptProvider),
  );
  ref.onDispose(pages.dispose);
  return pages;
});
