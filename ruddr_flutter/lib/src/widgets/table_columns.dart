import 'dart:math' as math;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart';

// How a table's columns share the room they have (scroll.md, *What's wider
// than its room*; design page 152), one rule for a page's table, a message's,
// a note's and a decision's.

/// How wide each column of a table stands in [room]: each as [wide] as its
/// widest cell where there's room for them all, else the narrow ones keeping
/// their own and the others sharing what those leave, alike, with none
/// narrower than its [least], as its longest word: a table of those wider
/// than the room stands past it.
List<double> sharedWidths(
  List<double> wide,
  double room, {
  List<double>? least,
}) {
  final sum = wide.fold(0.0, (sum, each) => sum + each);
  if (sum <= room + precisionErrorTolerance || wide.isEmpty) return wide;
  double leastOf(int at) => math.min(least?[at] ?? 0, wide[at]);
  final widths = List<double?>.filled(wide.length, null);
  var left = room;
  var others = wide.length;
  while (others > 0) {
    final share = left / others;
    // Those that keep their own leave the rest more, and those whose least is
    // more take of it: which of the two weighs more is settled first.
    var narrow = 0.0, broad = 0.0;
    for (final (at, each) in wide.indexed) {
      if (widths[at] != null) continue;
      narrow += math.max(0, share - each);
      broad += math.max(0, leastOf(at) - share);
    }
    for (final (at, each) in wide.indexed) {
      if (widths[at] != null) continue;
      if (each <= share && narrow >= broad) {
        widths[at] = each;
      } else if (leastOf(at) >= share && broad >= narrow) {
        widths[at] = leastOf(at);
      } else if (narrow == broad) {
        widths[at] = share;
      } else {
        continue;
      }
      left -= widths[at]!;
      others--;
    }
  }
  return [for (final width in widths) width!];
}

/// A table's column by [sharedWidths], in the room the table is laid out in:
/// its widest cell's width, its longest word its least. Each column of a table
/// takes it, as they share the one room.
class SharedColumnWidth extends TableColumnWidth {
  const SharedColumnWidth();

  @override
  double minIntrinsicWidth(Iterable<RenderBox> cells, double containerWidth) =>
      _least(cells);

  @override
  double maxIntrinsicWidth(Iterable<RenderBox> cells, double containerWidth) {
    final table = cells.firstOrNull?.parent;
    if (table is! RenderTable || !containerWidth.isFinite) return _wide(cells);
    final columns = [
      for (var at = 0; at < table.columns; at++) table.column(at),
    ];
    final own = columns.indexWhere(
      (column) => identical(column.firstOrNull, cells.first),
    );
    return sharedWidths(
      [for (final column in columns) _wide(column)],
      containerWidth,
      least: [for (final column in columns) _least(column)],
    )[own];
  }

  static double _wide(Iterable<RenderBox> cells) => cells.fold(
    0,
    (most, cell) => math.max(most, cell.getMaxIntrinsicWidth(double.infinity)),
  );

  static double _least(Iterable<RenderBox> cells) => cells.fold(
    0,
    (most, cell) => math.max(most, cell.getMinIntrinsicWidth(double.infinity)),
  );
}
