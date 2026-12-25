import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/shell/team.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';

import 'app.dart';
import 'motion.dart';
import 'phone.dart';

// The window L586 measured (docs/probes/l586-idle-window.md): a coordinator's
// chat with a team of 26, whose faces its head shows, and rows its strip.

/// The coordinator of a team of 26.
const lead = ChatId(5);

/// When the window shows them.
final largeTeamAt = DateTime.utc(2026, 12, 24, 15);

/// The chat of the team's member at [index], the oldest at 0.
ChatId memberAt(int index) => ChatId(100 + index);

/// The team's member at [index], as [name], or `member-<index>`.
Chat largeTeamMember(int index, {required bool atWork, String? name}) => Chat(
  id: memberAt(index),
  name: name ?? 'member-$index',
  project: 'atlas',
  projectId: const ProjectId(1),
  agentId: 't${100 + index}',
  state: atWork ? AgentState.working : AgentState.idle,
  machineAtWork: atWork,
  word: atWork ? 'working' : 'idle',
  latest: 'Reads the brief',
  latestAt: largeTeamAt.subtract(Duration(minutes: index)),
  seed: 'seed$index',
  coordinator: lead,
  memberName: name ?? 'member-$index',
);

/// The coordinator, at work when [atWork], of the members at [members].
Chat largeTeamLead({required bool atWork, required Iterable<int> members}) =>
    Chat(
      id: lead,
      name: 'Build team',
      project: 'atlas',
      projectId: const ProjectId(1),
      agentId: 't5',
      state: atWork ? AgentState.working : AgentState.idle,
      machineAtWork: atWork,
      latest: 'Lands the units',
      latestAt: largeTeamAt,
      newsAt: largeTeamAt,
      seed: 'lead',
      members: [
        for (final index in members)
          Member(chat: memberAt(index), name: 'member-$index'),
      ],
    );

/// The team, of which the first [atWork] members work, its coordinator too
/// when [leadAtWork].
List<Chat> largeTeam({required int atWork, required bool leadAtWork}) => [
  largeTeamLead(atWork: leadAtWork, members: Iterable.generate(26)),
  for (var i = 0; i < 26; i++) largeTeamMember(i, atWork: i < atWork),
];

/// Opens the coordinator's chat among [chats] in a window that fills a large
/// screen, its team's strip open, and lets it all come in.
Future<FakeBackend> openLargeTeam(WidgetTester tester, List<Chat> chats) async {
  setWindowSize(tester, const Size(2560, 1392));
  final backend = FakeBackend(chats: chats);
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(largeTeamAt),
  );
  await showChat(tester, lead);
  ProviderScope.containerOf(
    tester.element(find.byType(RuddrApp)),
  ).read(openTeamStripProvider.notifier).toggle(lead);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump(motionLimit);
  return backend;
}

/// The faces drawn in the window that work.
Finder get workingFaces =>
    find.byWidgetPredicate((widget) => widget is Avatar && widget.working);

/// Tells [backend] that chat [id] changed as [change] makes it anew, and lets
/// the window build with it, no more time passing than that takes.
Future<void> tellChat(
  WidgetTester tester,
  FakeBackend backend,
  ChatId id,
  Chat Function(Chat chat) change,
) async {
  backend.chats = [
    for (final chat in backend.chats) chat.id == id ? change(chat) : chat,
  ];
  await deliver(tester);
}

/// The seeds of the faces the head's team button shows, in their order.
List<String> headFaces(WidgetTester tester) => [
  for (final face in tester.widgetList<Avatar>(
    find.descendant(of: find.byType(TeamButton), matching: find.byType(Avatar)),
  ))
    face.seed,
];
