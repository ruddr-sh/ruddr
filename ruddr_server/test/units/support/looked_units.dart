import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/units/unit_rows.dart';

/// The units' rows, which note each unit looked at (S711), by its name: one
/// found by its id or its name, and each of those a walk goes over.
final class LookedUnits extends UnitRows {
  /// The units looked at since it was last cleared.
  final looked = <String>{};

  TeamUnit _look(TeamUnit unit) {
    looked.add(unit.name);
    return unit;
  }

  @override
  TeamUnit? operator [](Object? key) => switch (super[key]) {
    final unit? => _look(unit),
    null => null,
  };

  @override
  TeamUnit? named(int teamId, String name) => switch (super.named(
    teamId,
    name,
  )) {
    final unit? => _look(unit),
    null => null,
  };

  @override
  List<TeamUnit> openIn(int teamId) => [...super.openIn(teamId).map(_look)];

  @override
  List<TeamUnit> of(UnitMember member) => [...super.of(member).map(_look)];

  @override
  Iterable<TeamUnit> get values => super.values.map(_look);
}
