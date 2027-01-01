import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/units/team_settings.dart' show LandGenerator;
import 'package:ruddr_server/src/units/team_units.dart';

/// A team's units as a review that has no team of its own reads them
/// (S374): the units a land made of each commit, by its sha, as [landed]
/// holds them, and where each team in [teamFolders] is placed (S1020), and
/// nothing else. It stands in for Units where a review's
/// commits come from GitHub alone, as a force push's replaced ones do.
final class LandedUnits implements TeamUnits {
  LandedUnits(this.landed);

  /// The folder its project's `teams:` place each team in (S571), by its
  /// coordinator's chat.
  final teamFolders = <int, String>{};

  /// The units that landed each commit, by its sha.
  final Map<String, List<TeamUnit>> landed;

  /// The commits each ask of what landed named, in order (S597).
  final asked = <Set<String>>[];

  @override
  Future<void> get whole async {}

  @override
  bool handsNext(int chatId) => false;

  @override
  Map<int, String> get reports => const {};

  @override
  Future<Map<String, List<({TeamUnit unit, String patch})>>> landedIn(
    Set<String> commits,
  ) async {
    asked.add({...commits});
    return {
      for (final sha in commits)
        if (landed[sha] case final units?)
          sha: [for (final unit in units) (unit: unit, patch: '')],
    };
  }

  @override
  List<TeamUnit> unitsOf(int chatId) => const [];

  @override
  Stream<TeamUnit> get changes => const Stream.empty();

  @override
  ({int checks, int running})? checksOf(TeamUnit unit) => null;

  @override
  Stream<int> get landMoves => const Stream.empty();

  @override
  String patchOf(TeamUnit unit, int round) =>
      throw UnsupportedError('no patches here');

  @override
  Future<String> landingPatchOf(TeamUnit unit, int round, {String? sha}) =>
      throw UnsupportedError('no patches here');

  @override
  List<TeamUnit> overOf(TeamUnit unit) => const [];

  @override
  Future<List<UnitStep>> findingsOf(TeamUnit unit) async => const [];

  @override
  Future<({String base, List<({TeamUnit unit, int round, String? sha})> over})?>
  checkedOf(TeamUnit unit, int round) async => null;

  @override
  Future<List<LandGenerator>> generatorsOf(int chatId) async => const [];

  @override
  Future<String?> folderOf(int chatId) async => null;

  @override
  Future<String?> teamFolderOf(int chatId) async => teamFolders[chatId];
}

/// Unit [name], [title], built by [member], landed in round [round] by the
/// team of coordinator [coordinatorChatId], as its row holds it.
TeamUnit landedUnit(
  String name, {
  required String title,
  required String member,
  required int round,
  int coordinatorChatId = 1,
}) {
  final at = DateTime.utc(2026, 11, 29, 9);
  return TeamUnit(
    coordinatorChatId: coordinatorChatId,
    name: name,
    title: title,
    member: member,
    lane: 'standard',
    status: UnitStatus.landed,
    place: 0,
    round: round,
    addedAt: at,
    landedAt: at,
    steppedAt: at,
  );
}
