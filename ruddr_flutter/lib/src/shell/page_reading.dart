import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show WidgetsBinding;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/find_words.dart';

import '../model/page_text.dart' show RowsChange;
import '../model/page_work.dart';
import 'find_through.dart';

// What you set of a Markdown page as you read it, which the page the app draws
// keeps as its versions come (docs.md, *You type into the page*; A756).

/// How large a page's words are and what its Find looks for, the same in each of
/// its views: kept as long as the page stays open, and at 100% as it next opens.
final class PageReading {
  /// How many times their size its words are, one of [steps].
  ValueListenable<double> get zoom => _zoom;
  final _zoom = ValueNotifier<double>(1);

  /// The sizes they go through, a browser's.
  static const steps = [
    .5,
    .67,
    .75,
    .8,
    .9,
    1.0,
    1.1,
    1.25,
    1.5,
    1.75,
    2.0,
    2.5,
    3.0,
  ];

  /// Takes them [by] steps larger, or smaller for less than none.
  void step(int by) => _zoom.value =
      steps[(steps.indexOf(_zoom.value) + by).clamp(0, steps.length - 1)];

  /// Back at 100%.
  void whole() => _zoom.value = 1;

  /// How much of the way to the next step fingers go to reach it: past half, so
  /// that fingers that hold still between two leave the words where they are.
  static const _reaches = .7;

  /// Takes them to the step that fingers that want them [size] times as large have
  /// reached.
  void reach(double size) {
    var at = steps.indexOf(_zoom.value);
    double toward(int next) => steps[at] + (steps[next] - steps[at]) * _reaches;
    while (at < steps.length - 1 && size >= toward(at + 1)) {
      at++;
    }
    while (at > 0 && size <= toward(at - 1)) {
      at--;
    }
    _zoom.value = steps[at];
  }

  void dispose() => _zoom.dispose();
}

/// The Find of a page the app draws, while something shows it.
final pageFindProvider = NotifierProvider.autoDispose
    .family<PageFind, Finding, PageReading>(PageFind.new);

class PageFind extends FindThrough {
  PageFind(this.of);

  final PageReading of;

  /// The rows of the page it looks in, in order, which its lines' numbers count: the
  /// same list for as long as it's that page, and none comes or goes as you type.
  List<Object> get page => _page;
  var _page = const <Object>[];

  /// What the row at a place among them says.
  String Function(int at)? _says;

  /// The words it looked for last, and what it found in each row of the page; none
  /// before it looked in this one.
  FindWords? _looked;
  var _rows = <_RowFound>[];

  /// It looks in [page] from now on, each of whose rows says what [says] has it say:
  /// the page's next version, after the first, or the page as it opens; none, for null.
  void looksIn(List<Object>? page, [String Function(int at)? says]) {
    if (identical(page, _page)) return;
    _page = page ?? const [];
    _says = says;
    _looked = null;
    looksAgain();
  }

  @override
  Future<FoundLines> finds(String words) async {
    _looked = FindWords.of(words);
    _rows = [for (var at = 0; at < _page.length; at++) _RowFound()];
    _looksOver();
    return _found;
  }

  /// You typed in the page, which is [page] now: the rows at [rows] say something else,
  /// or some came or went, as [came] says. It looks in one at once, and in more once
  /// they're drawn; it keeps what it found in every other.
  void typed(List<Object> page, List<int> rows, RowsChange? came) {
    _page = page;
    if (_looked == null || state.found == null) return;
    for (final at in rows) {
      _rows[at].isRead = false;
    }
    if (came case (:final from, :final to, :final was)) {
      // Till it's looked in, what stands where another did holds what that held.
      _rows.replaceRange(from, was, [
        for (var at = from; at < to; at++)
          _RowFound(holds: at < was && _rows[at].holds),
      ]);
    }
    assert(worksThrough(PageWork.found, _rows.length));
    if (_rows.where((row) => !row.isRead).length <= 1) {
      _looksOver();
    } else if (!_waits) {
      _waits = true;
      WidgetsBinding.instance
        ..addPostFrameCallback((_) {
          _waits = false;
          if (!ref.mounted || _looked == null || state.found == null) return;
          _looksOver();
          findsNow(_found);
        })
        ..ensureVisualUpdate();
    }
    findsNow(_found);
  }

  /// Whether it's to look in some rows once they're drawn.
  var _waits = false;

  /// Looks in each row that it hasn't since it says what it does.
  void _looksOver() {
    assert(worksThrough(PageWork.found, _rows.length));
    for (final (at, row) in _rows.indexed) {
      if (row.isRead) continue;
      row
        ..isRead = true
        ..holds = _looked!.heldBy(_says!(at));
    }
  }

  FoundLines get _found {
    assert(worksThrough(PageWork.found, _rows.length));
    final lines = [
      for (final (at, row) in _rows.indexed)
        if (row.holds) at,
    ];
    return (lines: lines, all: lines.length);
  }
}

/// What a page's Find found in a row: whether it [holds] your words, once it
/// [isRead].
final class _RowFound {
  _RowFound({this.holds = false});

  bool holds;
  var isRead = false;
}
