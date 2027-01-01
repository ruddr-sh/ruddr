import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/units/unit_rows.dart';
import 'package:test/test.dart';

/// The units a start reads after the rest, those landed or dropped (S1040), take
/// their places among them: what lists a team's units, or its reports, does so
/// in the order they were added, however the server came to know them.
void main() {
  TeamUnit unitOf(int id, String name, UnitStatus status) => TeamUnit(
    id: id,
    coordinatorChatId: 10,
    name: name,
    title: 'One of four',
    member: 'server-implementer',
    lane: 'standard',
    status: status,
    place: id,
    round: 0,
    addedAt: DateTime.utc(2026, 12, 30),
    steppedAt: DateTime.utc(2026, 12, 30),
  );

  test(
    'Given a team\'s units S2 and S4, open, as a start read them, '
    'when S1 and S3, landed, join them, '
    'then the four are in the order they were added.',
    () {
      final units = UnitRows()
        ..[2] = unitOf(2, 'S2', UnitStatus.queued)
        ..[4] = unitOf(4, 'S4', UnitStatus.queued);

      units.joined([
        unitOf(1, 'S1', UnitStatus.landed),
        unitOf(3, 'S3', UnitStatus.landed),
      ]);

      expect(
        [for (final unit in units.values) unit.name],
        ['S1', 'S2', 'S3', 'S4'],
      );
    },
  );
}
