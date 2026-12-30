import 'package:flutter/widgets.dart';

/// What a box said, change by change, with what it kept beside its words then
/// (A723): its field's own history brings back the words alone, so an undo or a
/// redo there brings back from here what they were kept with.
class BoxHistory {
  final _said = <({String words, Object? kept})>[];

  /// Where in [_said] the box is; -1 before the first.
  var _at = -1;

  /// The box says [words], keeping [kept] with them. What was undone past them
  /// goes, as from its field's history. Nothing is held until something is kept.
  void says(String words, Object? kept) {
    _said.length = _at + 1;
    if (_said.isEmpty && kept == null) return;
    if (_said.isNotEmpty && _said.last.words == words) _said.removeLast();
    _said.add((words: words, kept: kept));
    _at = _said.length - 1;
  }

  /// What the box kept with [words], which an undo, or a redo where it isn't
  /// [back], brought back; null for nothing.
  Object? broughtBack(String words, {required bool back}) {
    final found = back
        ? _said.lastIndexWhere((said) => said.words == words, _at - 1)
        : _said.indexWhere((said) => said.words == words, _at + 1);
    _at = found < 0 && !back ? _said.length - 1 : found;
    return found < 0 ? null : _said[found].kept;
  }

  /// Its box is put away, its field's history gone with it.
  void clear() {
    _said.clear();
    _at = -1;
  }
}

/// An undo or a redo in the field under it, which [take] is given to do: the
/// field's own.
class HistoryStep<T extends Intent> extends Action<T> {
  HistoryStep(this.take);

  final void Function(VoidCallback own) take;

  @override
  bool get isActionEnabled => callingAction?.isActionEnabled ?? false;

  @override
  bool consumesKey(T intent) => callingAction?.consumesKey(intent) ?? false;

  @override
  Object? invoke(T intent) {
    final own = callingAction;
    take(() => own?.invoke(intent));
    return null;
  }
}
