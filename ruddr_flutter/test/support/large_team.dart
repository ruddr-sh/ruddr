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
import 'builds.dart';
import 'face_dots.dart';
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

/// The team, 26 members or [of] them, of which the first [atWork] work, its
/// coordinator too when [leadAtWork].
List<Chat> largeTeam({
  required int atWork,
  required bool leadAtWork,
  int of = 26,
}) => [
  largeTeamLead(atWork: leadAtWork, members: Iterable.generate(of)),
  for (var i = 0; i < of; i++) largeTeamMember(i, atWork: i < atWork),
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

/// Tells [backend] that the member [id] changed as [change] makes it anew, and
/// lets the head's faces come to rest with it.
Future<void> changeTeam(
  WidgetTester tester,
  FakeBackend backend,
  ChatId id,
  Chat Function(Chat member) change,
) async {
  await tellChat(tester, backend, id, change);
  await tester.pump(motionLimit);
  // Those that folded away go in the frame after.
  await tester.pump();
}

/// The seeds of the faces the head's team button built while [during] ran,
/// new ones and those it built again, one for each build. The head fades those
/// at rest, where the list's rows don't.
Future<String> headBuilds(Future<void> Function() during) async => [
  for (final avatar in await builtOf<MemberAvatar>(during))
    if (avatar.dim) avatar.face.seed,
].join(' ');

/// The seeds of the faces the head's team button shows, in their order.
List<String> headFaces(WidgetTester tester) => [
  for (final face in _inHead(tester)) face.seed,
];

Iterable<Avatar> _inHead(WidgetTester tester) => tester.widgetList<Avatar>(
  find.descendant(of: find.byType(TeamButton), matching: find.byType(Avatar)),
);

/// What the head's team button shows: which of its members' faces, in their
/// order, by their places in the team; which of them move, stand faded and
/// have a dot drawn on them, and which dot; and the words after them.
({String faces, String moving, String faded, String dots, String words})
headShows(WidgetTester tester) {
  String of(bool Function(Avatar face) shows) => [
    for (final face in _inHead(tester))
      if (shows(face)) face.seed.substring('seed'.length),
  ].join(' ');
  return (
    faces: of((_) => true),
    moving: of((face) => face.working),
    faded: of((face) => face.dim),
    dots: [
      for (final dot in dotsIn(tester, find.byType(TeamButton)))
        dot.replaceFirst('seed', ''),
    ].join(' '),
    words: [
      for (final text in tester.widgetList<Text>(
        find.descendant(
          of: find.byType(TeamButton),
          matching: find.byType(Text),
        ),
      ))
        text.data!,
    ].join(' '),
  );
}

/// What a screen reader says of the head's team button.
String teamSays(WidgetTester tester) => tester
    .getSemantics(
      find.descendant(
        of: find.byType(TeamButton),
        matching: find.byType(TeamAvatars),
      ),
    )
    .label;

/// Where the face of the member at [index] stands in the head's team button.
Rect headFaceAt(WidgetTester tester, int index) => tester.getRect(
  find.descendant(
    of: find.byType(TeamButton),
    matching: find.byWidgetPredicate(
      (widget) => widget is Avatar && widget.seed == 'seed$index',
    ),
  ),
);

/// [member] with its turn ended.
Chat ended(Chat member) =>
    member.copyWith(state: AgentState.idle, word: 'idle', machineAtWork: false);

/// [member] on a turn of its own.
Chat started(Chat member) => member.copyWith(
  state: AgentState.working,
  word: 'working',
  machineAtWork: true,
);

/// [member] stopped on an error, which its coordinator [forwarded] to you
/// with its note, else has to deal with itself.
Chat stopped(Chat member, {required String? forwarded}) => member.copyWith(
  state: AgentState.stopped,
  word: 'error',
  machineAtWork: false,
  stop: AgentStop.error,
  stopForward: forwarded,
);

/// [member] waiting at an Allow?, which its coordinator [forwarded] to you
/// with its note, else has to answer itself.
Chat asking(Chat member, {required String? forwarded}) => member.copyWith(
  word: 'blocked',
  approvals: [
    Approval(
      id: 'ask',
      summary: 'git push',
      requestedAt: largeTeamAt,
      forward: forwarded,
    ),
  ],
);

/// [member] at rest, its Allow? answered.
Chat answered(Chat member) =>
    member.copyWith(word: 'idle', approvals: const []);
