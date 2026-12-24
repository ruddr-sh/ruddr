import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/state.dart';

import 'app.dart';
import 'state_page_fixtures.dart';
import 'state_strip.dart';

/// A unit of Sync v2's team named [name], standing at [status].
StateUnit unitAt(String name, UnitStatus status) =>
    StatePage.unit(name, 'Unit $name', status: status, place: 1);

/// An item of Sync v2's own list named [id], [next] or under way.
StateBlock itemAt(String id, {bool next = false}) => StateBlock(
  id: id,
  title: 'Item $id',
  lines: [StatePage.line(1, 18, 0, 'Written')],
  changedAt: StatePage.at(18, 0),
  upNext: next,
);

/// Tells [backend]'s watches of Sync v2's state [state], and lets what it
/// opens or folds end.
Future<void> tellSyncV2(
  WidgetTester tester,
  FakeBackend backend,
  StateView state,
) async {
  backend.tellState(StatePage.syncV2.id, state);
  await deliver(tester);
  await letMotionEnd(tester);
}

/// Whether the strip draws its line under the chat's header.
bool stripStands(WidgetTester tester) =>
    onStrip(find.byType(AnimatedRotation)).evaluate().isNotEmpty &&
    tester.getSize(stateStrip).height > 1;
