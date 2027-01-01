import '../generated/protocol.dart';
import 'team_settings.dart' show LandGenerator;

/// A coordinator's team's units as its review reads them (S131; review.md,
/// Round 3): the units' own ([Units]).
abstract interface class TeamUnits {
  /// Done once every unit is read (S1040): a start reads those landed or dropped
  /// after the rest, or as this is asked. [unitsOf] and [reports] tell them all
  /// from then on; before it, those neither landed nor dropped.
  Future<void> get whole;

  /// Coordinator [chatId]'s units, wherever they stand, in the order they
  /// were added.
  List<TeamUnit> unitsOf(int chatId);

  /// Whether member chat [chatId] is to be handed a unit next, none in its
  /// hand (S783): work that waits for it, before any line of it is written.
  bool handsNext(int chatId);

  /// Each unit as it's written: a step of it, or its place.
  Stream<TeamUnit> get changes;

  /// How many checks GitHub runs for [unit]'s land, and how many of them haven't
  /// ended (S1027); null while it runs none, and for a check on this computer,
  /// which has no count.
  ({int checks, int running})? checksOf(TeamUnit unit);

  /// Each coordinator's chat whose units' lands moved, as their checks do
  /// (S1027).
  Stream<int> get landMoves;

  /// Where [unit]'s patch of [round] is, as the server copied it.
  String patchOf(TeamUnit unit, int round);

  /// Where [unit]'s patch of [round] is as it lands, what the units built
  /// over it apply over: the one with its reviewer's tests (S513) when its
  /// sha256 is [sha], or the unit's own while it's at [round] with none
  /// given, else [patchOf]'s.
  Future<String> landingPatchOf(TeamUnit unit, int round, {String? sha});

  /// The folder of each team's units' reports (S794), by its coordinator's
  /// chat: of those with a unit that handed one in.
  Map<int, String> get reports;

  /// The units [unit] is built over, not landed, whose patches apply
  /// before its own, the one on the branch first.
  List<TeamUnit> overOf(TeamUnit unit);

  /// [unit]'s findings, each its round's text, by the one who gave them,
  /// the oldest first.
  Future<List<UnitStep>> findingsOf(TeamUnit unit);

  /// Where [unit]'s round [round] was checked as it was handed in: the
  /// commit, its place's HEAD then ([UnitStep.base]), and the units it was
  /// checked over, the one on the branch first, each at its round then
  /// with the sha256 of the patch it was checked over, null for a done
  /// from before S513 ([UnitStep.over]), a unit landed since among them;
  /// null for none kept, as a round handed in before they were.
  Future<({String base, List<({TeamUnit unit, int round, String? sha})> over})?>
  checkedOf(TeamUnit unit, int round);

  /// The units each of [commits] landed (S199; review.md, Round 4, Blame
  /// on the cursor's line), by its sha: those of the land that made it, in
  /// its order, each with its patch as the land applied it; none for a
  /// commit no land made.
  Future<Map<String, List<({TeamUnit unit, String patch})>>> landedIn(
    Set<String> commits,
  );

  /// What writes the files of coordinator [chatId]'s team's units that no
  /// patch's are merged into (S759; [LandGenerator]), as its project's
  /// settings list it; none for no such chat.
  Future<List<LandGenerator>> generatorsOf(int chatId);

  /// The folder coordinator [chatId]'s team's units are checked at, their
  /// reviews made at and landed from (S134): its worktree when its
  /// project's `teams:` name it, else its coordinator's folder; null for
  /// no such chat.
  Future<String?> folderOf(int chatId);

  /// The folder coordinator [chatId]'s team's units land from where its
  /// project's `teams:` name its team (S571), whichever folder its
  /// coordinator runs in, that one too; null where they name none, as
  /// [folderOf] takes its coordinator's folder then, and for no such chat.
  Future<String?> teamFolderOf(int chatId);
}
