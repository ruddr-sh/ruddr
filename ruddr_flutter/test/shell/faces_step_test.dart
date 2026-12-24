import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/shell/team.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';

import '../support/app.dart';
import '../support/builds.dart';
import '../support/motion.dart';
import '../support/phone.dart';

// L596: a step of the working faces builds and lays out nothing, and paints
// them alone (avatars.md, *Light on the GPU*). Built, one face's rise painted
// the chat's head and strip whole, 1,067 objects a step
// (docs/probes/l586-idle-window.md).

/// The coordinator of a team of 26.
const lead = ChatId(5);

final _now = DateTime.utc(2026, 12, 24, 15);

/// The team, of which the first [atWork] members work, its coordinator too
/// when [leadAtWork].
List<Chat> team({required int atWork, required bool leadAtWork}) => [
  Chat(
    id: lead,
    name: 'Build team',
    project: 'atlas',
    projectId: const ProjectId(1),
    state: leadAtWork ? AgentState.working : AgentState.idle,
    latest: 'Lands the units',
    latestAt: _now,
    seed: 'lead',
    members: [
      for (var i = 0; i < 26; i++)
        Member(chat: ChatId(100 + i), name: 'member-$i'),
    ],
  ),
  for (var i = 0; i < 26; i++)
    Chat(
      id: ChatId(100 + i),
      name: 'member-$i',
      project: 'atlas',
      projectId: const ProjectId(1),
      state: i < atWork ? AgentState.working : AgentState.idle,
      latest: 'Reads the brief',
      latestAt: _now.subtract(Duration(minutes: i)),
      seed: 'seed$i',
      coordinator: lead,
      memberName: 'member-$i',
    ),
];

/// Opens the coordinator's chat among [chats] in a window that fills a large
/// screen, its team's strip open, and lets it all come in.
Future<void> openTeam(WidgetTester tester, List<Chat> chats) async {
  setWindowSize(tester, const Size(2560, 1392));
  await pumpApp(
    tester,
    backend: FakeBackend(chats: chats),
    frame: FakeFrame(),
    clock: drawingClock(_now),
  );
  await showChat(tester, lead);
  ProviderScope.containerOf(
    tester.element(find.byType(RuddrApp)),
  ).read(openTeamStripProvider.notifier).toggle(lead);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump(motionLimit);
}

/// The faces drawn in the window that work.
Finder get working =>
    find.byWidgetPredicate((widget) => widget is Avatar && widget.working);

void main() {
  testWidgets(
    "Given a team of 26 in its chat's head and its open strip, one of them at work, "
    'when a step of its faces passes, '
    'then the app builds and lays out nothing, and paints nothing but them.',
    (tester) async {
      await openTeam(tester, team(atWork: 1, leadAtWork: false));

      final work = await workUnder(
        find.byType(RuddrApp),
        apart: working,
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
      await openTeam(tester, team(atWork: 26, leadAtWork: true));
      final faces = working.evaluate().length;

      final painted = await paintsOf<RenderObject>(
        () => tester.pump(Motion.loopStep),
      );

      expect(painted, inInclusiveRange(faces, faces * 4));
    },
  );
}
