import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'review_checks.dart';

// A PR's checks by kind (A750; design page 149, *Many failed*): a matrix's
// jobs, which GitHub names one by one, as one line.

/// [name], a check's, as its kind and which of them it is: `Integration tests`
/// and `embedded PG, ubuntu-latest` of `Integration tests (embedded PG,
/// ubuntu-latest)`. What's in the last parentheses, however many it holds, is
/// none of its kind.
({String kind, String? which}) checkNameOf(String name) {
  final whole = (kind: name, which: null);
  if (!name.endsWith(')')) return whole;
  var depth = 0;
  for (var at = name.length - 1; at > 0; at--) {
    switch (name[at]) {
      case ')':
        depth++;
      case '(' when --depth == 0:
        final kind = name.substring(0, at).trimRight();
        final which = name.substring(at + 1, name.length - 1).trim();
        return kind.isEmpty || which.isEmpty
            ? whole
            : (kind: kind, which: which);
    }
  }
  return whole;
}

/// Checks of one kind that stand one way.
@immutable
class CheckKind {
  const CheckKind(this.name, this.rows, {required this.of});

  final String name;

  /// Those of it, by their names as numbers count (`station 2` before `station
  /// 10`).
  final List<ReviewChecksRow> rows;

  /// How many of the kind there are, whichever way they stand.
  final int of;

  /// Whether it's the only check of its kind, which is none.
  bool get alone => of == 1;

  int get count => rows.length;
}

/// The kinds of [checks] that stand as [state], those with the most first,
/// each other's equal in the order their first stands; of [rows] alone, where
/// it's given.
List<CheckKind> checkKindsOf(
  ReviewChecks checks,
  ReviewChecksState state, {
  List<ReviewChecksRow>? rows,
}) {
  final all = <String, int>{};
  for (final row in checks.rows) {
    all.update(
      checkNameOf(row.name).kind,
      (many) => many + 1,
      ifAbsent: () => 1,
    );
  }
  final kinds = <String, List<ReviewChecksRow>>{};
  for (final row in rows ?? checks.standing(state)) {
    (kinds[checkNameOf(row.name).kind] ??= []).add(row);
  }
  final order = {for (final (at, name) in kinds.keys.indexed) name: at};
  return [
    for (final MapEntry(:key, :value) in kinds.entries)
      CheckKind(
        key,
        List.unmodifiable(value..sort((a, b) => _byNumbers(a.name, b.name))),
        // One you ask about may stand here that went on elsewhere.
        of: math.max(all[key] ?? 0, value.length),
      ),
  ]..sort(
    (a, b) => switch (b.count.compareTo(a.count)) {
      0 => order[a.name]!.compareTo(order[b.name]!),
      final by => by,
    },
  );
}

final _numbers = RegExp(r'\d+');

/// [a] before [b] as their letters stand, each number in them by how much it is.
int _byNumbers(String a, String b) {
  var inA = 0, inB = 0;
  while (true) {
    final numberA = _numbers.allMatches(a, inA).firstOrNull;
    final numberB = _numbers.allMatches(b, inB).firstOrNull;
    if (numberA == null || numberB == null) break;
    final words = a
        .substring(inA, numberA.start)
        .compareTo(b.substring(inB, numberB.start));
    if (words != 0) break;
    final by = BigInt.parse(numberA[0]!).compareTo(BigInt.parse(numberB[0]!));
    if (by != 0) return by;
    inA = numberA.end;
    inB = numberB.end;
  }
  return a.substring(inA).compareTo(b.substring(inB));
}
