import 'package:flutter/foundation.dart';

/// The numbers a project's views show in the rail and on Home, as the
/// server counts them (S621's projects.watchNumbers), each what its view's
/// list counts, by the same rule, so that none of the lists is read to
/// show one (A440).
@immutable
class ProjectNumbers {
  const ProjectNumbers({
    this.pages = 0,
    this.decisions = 0,
    this.work,
    this.printed,
  });

  /// How many of its pages wait on you.
  final int pages;

  /// How many of its decisions wait on you.
  final int decisions;

  /// How many rows of its work wait on you; null while the server doesn't
  /// hold them yet, or can't read them.
  final int? work;

  /// Whether one of its terminals printed since you last looked at it; null
  /// until the server knows its terminals.
  final bool? printed;

  /// These over [before], the ones told before them: what the server
  /// doesn't know yet, as it starts again, stands as it was.
  ProjectNumbers over(ProjectNumbers? before) => ProjectNumbers(
    pages: pages,
    decisions: decisions,
    work: work ?? before?.work,
    printed: printed ?? before?.printed,
  );

  @override
  bool operator ==(Object other) =>
      other is ProjectNumbers &&
      other.pages == pages &&
      other.decisions == decisions &&
      other.work == work &&
      other.printed == printed;

  @override
  int get hashCode => Object.hash(pages, decisions, work, printed);
}
