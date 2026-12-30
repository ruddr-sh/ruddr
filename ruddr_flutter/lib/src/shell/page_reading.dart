import 'package:flutter/foundation.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/find_words.dart';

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

  /// What each row of the page says, in order, which its lines' numbers count.
  List<String> get rows => _rows;
  var _rows = const <String>[];

  /// It looks in the page of [rows] from now on: the page's next version, after
  /// the first.
  void looksIn(List<String> rows) {
    if (identical(rows, _rows)) return;
    _rows = rows;
    looksAgain();
  }

  @override
  Future<FoundLines> finds(String words) async {
    final looked = FindWords.of(words);
    final lines = [
      for (final (place, says) in _rows.indexed)
        if (looked.heldBy(says)) place,
    ];
    return (lines: lines, all: lines.length);
  }
}
