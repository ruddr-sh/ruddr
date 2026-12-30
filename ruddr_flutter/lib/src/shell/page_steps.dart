part of 'page_field.dart';

// What Ctrl+Z goes back through in a page you type in, and Ctrl+Shift+Z comes forward
// through again (docs.md, *You type into the page*): changes made within half a second
// of each other as one, as Flutter's own UndoHistory takes them. It can't be that one:
// it knows a change only half a second after it was made, and loses it where you go
// back meanwhile, as Undo over a phone's keyboard does of the word being spelled; and
// it goes back though the page takes no change, as while Save waits (A762).

/// The page as a change left it, and as it stood last before the next one, the caret
/// where you had taken it.
class _Step {
  _Step(this.typed) : left = typed;

  final PageTyped typed;
  PageTyped left;
}

/// The page's steps, from [first] on.
class _Steps extends ChangeNotifier {
  _Steps(PageTyped first) : _all = [_Step(first)];

  static const _together = Duration(milliseconds: 500);

  final List<_Step> _all;
  var _at = 0;

  /// While what changes is of the step it's at.
  Timer? _open;

  /// The page as the step it's at left it.
  PageTyped get now => _all[_at].typed;

  bool get canUndo => _at > 0;
  bool get canRedo => _at < _all.length - 1;

  /// The page stands as [now], about to change or changing.
  void leaves(PageTyped now) {
    final step = _all[_at];
    if (now.text == step.typed.text) step.left = now;
  }

  /// The page became [now].
  void takes(PageTyped now) {
    if (now.text == this.now.text) return;
    _all.removeRange(_at + 1, _all.length);
    if (_open?.isActive ?? false) {
      _all[_at] = _Step(now);
    } else {
      _all.add(_Step(now));
      _at++;
      _open = Timer(_together, () {});
    }
    notifyListeners();
  }

  /// What comes next is a step of its own.
  void closes() => _open?.cancel();

  /// The page a step back, or [forward] one, for the field to take, which says so once
  /// it has; null where there's none.
  PageTyped? goes({required bool forward}) {
    if (forward ? !canRedo : !canUndo) return null;
    closes();
    forward ? _at++ : _at--;
    return forward ? _all[_at].typed : _all[_at].left;
  }

  @override
  void dispose() {
    closes();
    super.dispose();
  }
}
