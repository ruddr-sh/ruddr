import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/builds.dart';
import '../support/large_team.dart';

// L596: a step of the working faces builds and lays out nothing, and paints
// them alone (avatars.md, *Light on the GPU*). Built, one face's rise painted
// the chat's head and strip whole, 1,067 objects a step
// (docs/probes/l586-idle-window.md).

void main() {
  testWidgets(
    "Given a team of 26 in its chat's head and its open strip, one of them at work, "
    'when a step of its faces passes, '
    'then the app builds and lays out nothing, and paints nothing but them.',
    (tester) async {
      await openLargeTeam(tester, largeTeam(atWork: 1, leadAtWork: false));

      final work = await workUnder(
        find.byType(RuddrApp),
        apart: workingFaces,
        () => tester.pump(Motion.loopStep),
      );

      expect(work, (built: 0, made: 0, laidOut: 0, painted: 0));
    },
  );

  testWidgets(
    "Given a team of 26 in its chat's head and its open strip, all of them at work, "
    'when a step of its faces passes, '
    'then the app paints no more than the few objects each face is drawn by.',
    (tester) async {
      await openLargeTeam(tester, largeTeam(atWork: 26, leadAtWork: true));
      final faces = workingFaces.evaluate().length;

      final painted = await paintsOf<RenderObject>(
        () => tester.pump(Motion.loopStep),
      );

      expect(painted, inInclusiveRange(faces, faces * 4));
    },
  );
}
