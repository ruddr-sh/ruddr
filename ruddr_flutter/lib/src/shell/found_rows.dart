import 'package:flutter/foundation.dart' show Key;

import '../widgets/glide_list.dart' show GlideList;
import '../widgets/wheel_glide.dart' show ScrollSpot;

/// How a list that builds the rows in sight alone ([GlideList]) changes as Find
/// looks in it: Pages' (A711) and Threads' (A719).
class FoundRows {
  /// Whether Find looks, and whether it did as the list was last built.
  var _finding = false;
  var _found = false;

  /// The rows the list last had, for how many a letter changes, and those
  /// that left it as Find looks, which may still be folding away.
  var _had = const <Key>{};
  var _went = const <Key>{};

  /// How many times the list came back from Find to where it was left. One you
  /// left scrolled down comes back as another view, which stands there from
  /// its first frame: rows that open over what it shows would move it (A344).
  int get returns => _returns;
  var _returns = 0;

  /// The list is built, Find looking in it or not ([finding]), [left] where it
  /// was scrolled to.
  void looks({required bool finding, required ScrollSpot? left}) {
    _found = _first ? finding : _finding;
    _first = false;
    _finding = finding;
    if (_found && !finding && (left?.opens ?? false)) _returns++;
  }

  var _first = true;

  /// The rows that come and go at once ([GlideList.whole]) as the list has
  /// [keys] now, [fits] of which its view shows at the most: all of them, for a
  /// letter that takes away or brings more than those, none of them moving;
  /// what stays glides.
  Set<Key> atOnce(Set<Key> keys, {required int fits}) {
    final gone = _had.difference(keys);
    final came = keys.difference(_had);
    _had = keys;
    final looks = _finding || _found;
    _went = {if (looks) ..._went, ...gone}.difference(keys);
    return looks && gone.length + came.length > fits
        ? {..._went, ...came}
        : const {};
  }
}
