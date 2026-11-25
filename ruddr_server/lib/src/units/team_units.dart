import '../generated/protocol.dart';

/// A coordinator's team's units as its review reads them (S131; review.md,
/// Round 3): the units' own ([Units]).
abstract interface class TeamUnits {
  /// Coordinator [chatId]'s units, wherever they stand, in the order they
  /// were added.
  List<TeamUnit> unitsOf(int chatId);

  /// Each unit as it's written: a step of it, or its place.
  Stream<TeamUnit> get changes;

  /// Where [unit]'s patch of [round] is, as the server copied it.
  String patchOf(TeamUnit unit, int round);

  /// The units [unit] is built over, not landed, whose patches apply
  /// before its own, the one on the branch first.
  List<TeamUnit> overOf(TeamUnit unit);

  /// [unit]'s findings, each its round's text, by the one who gave them,
  /// the oldest first.
  Future<List<UnitStep>> findingsOf(TeamUnit unit);

  /// Where [unit]'s round [round] was checked as it was handed in: the
  /// commit, its place's HEAD then ([UnitStep.base]), and the units it was
  /// checked over, the one on the branch first, each at its round then
  /// ([UnitStep.over]), a unit landed since among them; null for none
  /// kept, as a round handed in before they were.
  Future<({String base, List<({TeamUnit unit, int round})> over})?> checkedOf(
    TeamUnit unit,
    int round,
  );

  /// The units each of [commits] landed (S199; review.md, Round 4, Blame
  /// on the cursor's line), by its sha: those of the land that made it, in
  /// its order, each with its patch as the land applied it; none for a
  /// commit no land made.
  Future<Map<String, List<({TeamUnit unit, String patch})>>> landedIn(
    Set<String> commits,
  );

  /// The folder coordinator [chatId]'s team's units are checked at, their
  /// reviews made at and landed from (S134): its worktree when its
  /// project's `teams:` name it, else its coordinator's folder; null for
  /// no such chat.
  Future<String?> folderOf(int chatId);
}
