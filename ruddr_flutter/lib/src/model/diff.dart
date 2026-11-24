import 'dart:math' as math;

import 'package:flutter/foundation.dart';

// The diff two lists of items take, as a page's versions and a change's
// words compare them (lifted from page_changes.dart for the review's
// changed words, A136).

/// What changed from [a] to [b], item by item: the indexes of [a]'s items
/// that went, and of [b]'s that came, by Myers' diff, after their common
/// start and end; as few as a longest common subsequence leaves. Null when
/// more than [maxEdits] differ.
({List<int> deleted, List<int> inserted})? diffOf(
  List<String> a,
  List<String> b, {
  int maxEdits = 3000,
}) {
  var start = 0;
  while (start < a.length && start < b.length && a[start] == b[start]) {
    start++;
  }
  var endA = a.length, endB = b.length;
  while (endA > start && endB > start && a[endA - 1] == b[endB - 1]) {
    endA--;
    endB--;
  }
  final n = endA - start, m = endB - start;
  if (n == 0 || m == 0) {
    return (
      deleted: [for (var i = 0; i < n; i++) start + i],
      inserted: [for (var j = 0; j < m; j++) start + j],
    );
  }
  bool same(int x, int y) => a[start + x] == b[start + y];
  final most = math.min(n + m, maxEdits);
  final offset = most + 1;
  final v = Int32List(2 * most + 3);
  // Each round's furthest points, for the walk back.
  final trace = <Int32List>[];
  var found = -1;
  for (var d = 0; d <= most && found < 0; d++) {
    trace.add(Int32List.fromList(v.sublist(offset - d, offset + d + 1)));
    for (var k = -d; k <= d; k += 2) {
      var x = k == -d || (k != d && v[offset + k - 1] < v[offset + k + 1])
          ? v[offset + k + 1]
          : v[offset + k - 1] + 1;
      var y = x - k;
      while (x < n && y < m && same(x, y)) {
        x++;
        y++;
      }
      v[offset + k] = x;
      if (x >= n && y >= m) {
        found = d;
        break;
      }
    }
  }
  if (found < 0) return null;
  final deleted = <int>[], inserted = <int>[];
  var x = n, y = m;
  for (var d = found; d > 0; d--) {
    final round = trace[d];
    int at(int k) => round[k + d];
    final k = x - y;
    final before = k == -d || (k != d && at(k - 1) < at(k + 1)) ? k + 1 : k - 1;
    final beforeX = at(before), beforeY = beforeX - before;
    while (x > beforeX && y > beforeY) {
      x--;
      y--;
    }
    if (x == beforeX) {
      inserted.add(start + beforeY);
    } else {
      deleted.add(start + beforeX);
    }
    x = beforeX;
    y = beforeY;
  }
  return (
    deleted: deleted.reversed.toList(),
    inserted: inserted.reversed.toList(),
  );
}
