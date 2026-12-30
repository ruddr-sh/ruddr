import 'package:flutter/widgets.dart';

/// A list's rows as it last built them, by their keys: one the list hands the
/// same comes again itself, so that as the list builds, the rows that changed
/// build, and no other (A131). Chats' list and a project's Overview each hold
/// one.
final class BuiltRows<W extends Widget> {
  /// Rows that [_handedAs] says were handed the same.
  BuiltRows(this._handedAs);

  final bool Function(W last, W row) _handedAs;

  var _last = <Key, W>{};
  var _made = <Key, W>{};

  /// [row], or the one last built under its key where the list hands it the
  /// same.
  W row(W row) => _made[row.key!] = switch (_last[row.key]) {
    final last? when _handedAs(last, row) => last,
    _ => row,
  };

  /// The list has every row it holds now. Those it held before go, but the ones
  /// it [keeps] out of sight, which come back as they left (A181).
  void done({bool Function(Key key)? keeps}) {
    _last = {
      if (keeps != null)
        for (final MapEntry(:key, :value) in _last.entries)
          if (keeps(key) && !_made.containsKey(key)) key: value,
      ..._made,
    };
    _made = {};
  }
}
