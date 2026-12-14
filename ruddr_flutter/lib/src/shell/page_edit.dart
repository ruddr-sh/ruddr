import 'package:flutter/foundation.dart';

import '../model/markdown_edits.dart';

// A Markdown page edited where you read it (docs.md, *Read, Edit,
// Markdown*; A268), or a Markdown file in Files (A269): how its view reads
// it, and your changes to it, kept with its view's life as long as they
// wait for Save (page_life.dart).

/// How a Markdown page's view reads it, its bar's switch (design page 73's
/// `.pmode`): as it's drawn, today's page; as it's drawn, a click opening
/// a block as its Markdown; or its whole Markdown as text.
enum PageMode {
  read('Read'),
  edit('Edit'),
  markdown('Markdown');

  const PageMode(this.label);

  /// What its tab says.
  final String label;
}

/// What the pane showing a page does of your changes, as its bar's switch,
/// Discard and Save ask (design page 73's `#doc-b`).
abstract interface class PageEditActions {
  void choose(PageMode mode);
  void discard();
  void save();
}

/// Your edit of a Markdown page where you read it (A268): how its view
/// reads it, your changes to the version you edit, whether a block is open
/// with words of yours, and whether a save is on its way, which takes no
/// typing until its answer comes. It lives with the page's view, which is
/// kept while it [holds] them (page_views.dart), a save going on as its
/// pane goes; what it can do is the pane's that shows the view, [actions].
class PageEditing extends ChangeNotifier {
  PageMode get mode => _mode;
  var _mode = PageMode.read;
  set mode(PageMode mode) {
    if (mode == _mode) return;
    _mode = mode;
    notifyListeners();
  }

  /// Your changes, once Edit or Markdown first read the version's text;
  /// null before.
  MarkdownEdits? get edits => _edits;
  MarkdownEdits? _edits;
  set edits(MarkdownEdits? edits) {
    if (edits == _edits) return;
    _edits = edits;
    notifyListeners();
  }

  /// Whether a block is open on the page, its words not yet among [edits].
  bool get open => _open;
  var _open = false;
  set open(bool open) {
    if (open == _open) return;
    _open = open;
    notifyListeners();
  }

  /// Whether a save is on its way.
  bool get saving => _saving;
  var _saving = false;
  set saving(bool saving) {
    if (saving == _saving) return;
    _saving = saving;
    notifyListeners();
  }

  /// Whether the last save failed, or no answer came within the server's
  /// time, its words given back as they were: the bar says so until the
  /// next save, or Discard.
  bool get failed => _failed;
  var _failed = false;
  set failed(bool failed) {
    if (failed == _failed) return;
    _failed = failed;
    notifyListeners();
  }

  /// Whether the page's drawing lags the text you edit, as after you typed
  /// in the whole Markdown, until the page draws it again.
  var behind = false;

  /// How many changes wait for Save.
  int get count => _edits?.count ?? 0;

  /// Whether it holds words of yours that wait for Save or Discard: its view
  /// is kept for them, and a newer version waits beside the one you edit.
  bool get holds => count > 0 || _open;

  /// What the pane showing the page does, while one does.
  PageEditActions? actions;

  /// The last save that wrote your changes, which its toast says: the
  /// page's version it wrote, none for a file in Files (A269), and how many
  /// did, so that each shows its own; null before any. It stays with the
  /// page's view, so that a save whose pane went before its answer came
  /// still says so (design page 73's #doc-d).
  final saved = ValueNotifier<({int? version, int shown})?>(null);
  var _saves = 0;

  /// A save wrote your changes, as the page's [version], or, a file's, as
  /// none.
  void wrote(int? version) => saved.value = (version: version, shown: ++_saves);

  @override
  void dispose() {
    saved.dispose();
    super.dispose();
  }

  /// Drops every change, as Discard does or a save that wrote them all.
  void clear() {
    final had = _edits != null || _open || _failed;
    _edits = null;
    _open = false;
    _failed = false;
    if (had) notifyListeners();
  }
}
