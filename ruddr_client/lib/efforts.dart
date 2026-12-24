/// How an effort goes with a model it moves to (A191; picker.md,
/// *Effort*): the one way the app's picker and the server's move onto a
/// tab's latest (S568) choose it, and rank an agent's efforts to. Apart
/// from the client's main library, as it holds no protocol.
library;

/// The effort that goes with a model taking [takes], none of them empty,
/// once it's picked at [effort]: [effort] where it takes it, else the
/// highest it takes below it, else its lowest, ranked by [levels], lowest
/// first ([effortLevels]), as sol · max, then luna, is luna · xhigh.
String nearestEffort(List<String> takes, String effort, List<String> levels) {
  if (takes.contains(effort)) return effort;
  int rank(String effort) => levels.indexOf(effort);
  final below = [
    for (final each in takes)
      if (rank(each) < rank(effort)) each,
  ];
  return below.isNotEmpty
      ? below.reduce((a, b) => rank(a) >= rank(b) ? a : b)
      : takes.reduce((a, b) => rank(a) <= rank(b) ? a : b);
}

/// Every effort an agent's models take, lowest first, in the order each
/// listed model's own efforts, [lists], give them, lowest to highest
/// (L274): one stands before another where any model lists it first.
/// [efforts], its tabs' together, which the server gathers model by model
/// rather than in one order, only settles which of two comes first where
/// no model's own list does, as for an agent whose list was never read.
List<String> effortLevels(List<List<String>> lists, List<String> efforts) {
  final all = {...efforts, for (final list in lists) ...list}.toList();
  // Each effort's efforts just above it in some model's list, and how
  // many stand just below it in one.
  final above = {for (final effort in all) effort: <String>{}};
  final below = {for (final effort in all) effort: 0};
  for (final list in lists) {
    for (var at = 1; at < list.length; at++) {
      if (above[list[at - 1]]!.add(list[at])) {
        below[list[at]] = below[list[at]]! + 1;
      }
    }
  }
  // The lowest left each time: the first, in [all]'s order, that no
  // effort left stands below. Lists that disagree leave the rest in
  // [all]'s order.
  final levels = <String>[];
  while (levels.length < all.length) {
    final next = all
        .where((effort) => !levels.contains(effort) && below[effort] == 0)
        .firstOrNull;
    if (next == null) {
      levels.addAll(all.where((effort) => !levels.contains(effort)));
      break;
    }
    levels.add(next);
    for (final effort in above[next]!) {
      below[effort] = below[effort]! - 1;
    }
  }
  return levels;
}
