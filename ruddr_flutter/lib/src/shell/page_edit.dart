import 'package:flutter/foundation.dart';

import '../model/markdown_edits.dart';
import '../model/page_typing.dart';

// A Markdown page edited where you read it (docs.md, *You type into the page*;
// A268, A758), or a Markdown file in Files (A269): how its view reads it, and your
// changes to it, kept with its view's life as long as they wait for Save
// (page_life.dart).

/// How a Markdown page's view reads it, its bar's switch (design page 73's
/// `.pmode`): as it's drawn; as it's drawn, with a caret to type in it; or its
/// whole Markdown as text.
enum PageMode {
  read('Read'),
  edit('Edit'),
  markdown('Markdown');

  const PageMode(this.label);

  /// What its tab says.
  final String label;
}

/// What the pane showing a page does of your changes, as its bar's switch,
/// its count, Discard and Save ask (design page 73's `#doc-b`).
abstract interface class PageEditActions {
  void choose(PageMode mode);

  /// Shows your changes in the page itself, or goes back to typing in it.
  void showChanges();
  void discard();
  void save();
}

/// Your edit of a Markdown page where you read it (A268): how its view
/// reads it, the page as you type in it, your changes with it, and whether a save
/// is on its way, which takes no typing until its answer comes. It lives with the
/// page's view, which is kept while it [holds] them (page_views.dart), a save going
/// on as its pane goes; what it can do is the pane's that shows the view, [actions].
class PageEditing extends ChangeNotifier {
  PageMode get mode => _mode;
  var _mode = PageMode.read;
  set mode(PageMode mode) {
    if (mode == _mode) return;
    _mode = mode;
    notifyListeners();
  }

  /// The page as you type in it, from the version's text on, once Edit or Markdown
  /// first showed it; null before.
  PageTyping? get typing => _typing;
  PageTyping? _typing;
  set typing(PageTyping? typing) {
    if (identical(typing, _typing)) return;
    _typing?.removeListener(_typed);
    _typing = typing?..addListener(_typed);
    _told = typing?.edits;
    onTyped?.call(_told);
    showsChanges.value = false;
    _settles();
    notifyListeners();
  }

  /// Hears your changes as each letter leaves them, null for none.
  void Function(MarkdownEdits? edits)? onTyped;

  /// Your changes to the version you edit; null before it has a [typing].
  MarkdownEdits? get edits => _typing?.edits;
  MarkdownEdits? _told;

  /// Tells of what you typed: the whole Markdown, which shows it, of each letter;
  /// else of what's more than letters in lines that were changed already, as what
  /// shows your edit says how many changes there are, and where lines stand by them.
  void _typed() {
    final (was, now) = (_told, edits);
    if (identical(now, was)) return;
    _told = now;
    onTyped?.call(now);
    if (count == 0) showsChanges.value = false;
    if (mode == PageMode.markdown ||
        was == null ||
        now == null ||
        !_isShapedAs(now, was)) {
      notifyListeners();
    }
  }

  static bool _isShapedAs(MarkdownEdits edits, MarkdownEdits others) =>
      edits.version == others.version &&
      edits.changes.length == others.changes.length &&
      edits.changes.indexed.every((each) {
        final (at, change) = each;
        final other = others.changes[at];
        return change.from == other.from &&
            change.to == other.to &&
            change.lines.length == other.lines.length &&
            change.saved == other.saved &&
            change.refused == other.refused;
      });

  /// Whether the page is yours to type in for as long as your changes wait, as on
  /// the phone, whose head has no way back to typing then (design page 151; A762),
  /// and never shows its whole Markdown, for which the phone has no room.
  bool get opens => _opens;
  var _opens = false;
  set opens(bool opens) {
    if (opens == _opens) return;
    _opens = opens;
    if (_settles()) notifyListeners();
  }

  bool _settles() {
    if (!_opens) return false;
    final was = _mode;
    if (holds) {
      _mode = PageMode.edit;
    } else if (_mode == PageMode.markdown) {
      _mode = PageMode.read;
    }
    return _mode != was;
  }

  /// Whether the phone's keyboard leaves so little of the page that its head goes
  /// meanwhile, where you type in it.
  final takesAll = ValueNotifier(false);

  /// Whether the page shows your changes in it, as a review draws a document's, in
  /// place of the caret.
  final showsChanges = ValueNotifier(false);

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

  /// How many changes wait for Save.
  int get count => edits?.count ?? 0;

  /// Whether it holds words of yours that wait for Save or Discard: its view
  /// is kept for them, and a newer version waits beside the one you edit.
  bool get holds => count > 0;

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

  /// Whether your changes stay on the device you type them on, their file too large to
  /// go to your others, as the count's tip says (A772).
  var staysHere = false;

  /// Your changes are [edits] now, to the same version, as you typed them on another
  /// device: on the phone, the page is yours to type in from then on ([opens]).
  void comes(MarkdownEdits edits) {
    _typing!.edits = edits;
    if (_settles()) notifyListeners();
  }

  /// None of your changes waits any more, dropped here, or saved or dropped on another
  /// device: the page is as its version has it, and, where it was yours to type in for
  /// them alone ([opens]), read again.
  void drops() {
    if (_typing case final typing?) typing.edits = typing.edits.dropped();
    failed = false;
    if (_opens) mode = PageMode.read;
  }

  /// A save wrote every change: you read what it wrote.
  void clear() {
    _failed = false;
    _mode = PageMode.read;
    typing = null;
  }

  @override
  void dispose() {
    _typing?.removeListener(_typed);
    takesAll.dispose();
    showsChanges.dispose();
    saved.dispose();
    super.dispose();
  }
}
