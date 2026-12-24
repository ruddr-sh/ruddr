import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/state.dart';

import 'fixtures.dart' show ChatState;

// A project as heavy as one a team has worked in for months (A421): many
// chats, half of them teams' with a long state, and all they opened. Every
// name and word is made up.

/// Atlas, the heavy project, beside Harbor and Tide, two light ones.
abstract final class HeavyProject {
  static const atlas = Project(
    id: ProjectId(1),
    name: 'atlas',
    folder: '~/code/atlas',
    palette: ProjectPalette.warm,
  );

  static const harbor = Project(
    id: ProjectId(2),
    name: 'harbor',
    folder: '~/code/harbor',
    palette: ProjectPalette.green,
  );

  static const tide = Project(
    id: ProjectId(3),
    name: 'tide',
    folder: '~/code/tide',
    palette: ProjectPalette.blue,
  );

  /// When its newest line came.
  static final DateTime now = ChatState.drawnAt;

  /// How many agents a team has, its coordinator among them.
  static const teamOf = 10;

  /// Harbor's first chat, the newest of every chat.
  static const docks = ChatId(900);

  /// The ids of atlas's [count] chats, in their order.
  static List<ChatId> idsOf(int count) => [
    for (var at = 0; at < count; at++) ChatId(100 + at),
  ];

  static Chat _chat(
    ChatId id,
    String name,
    Project project, {
    required int minutesAgo,
    bool working = false,
    ChatId? coordinator,
    List<Member> members = const [],
  }) {
    final at = now.subtract(Duration(minutes: minutesAgo));
    return Chat(
      id: id,
      name: name,
      project: project.name,
      projectId: project.id,
      palette: project.palette,
      folder: project.folder,
      state: working ? AgentState.working : AgentState.idle,
      word: working ? 'working' : 'idle',
      status: 'Reading part ${id.value} of the map before it draws it again',
      latest: 'Part ${id.value} of the map is drawn, and its paths meet.',
      latestAt: at,
      turnEndedAt: working ? null : at,
      seenAt: now,
      seed: 'seed${id.value}',
      kind: id.value.isEven ? AgentKind.claude : AgentKind.codex,
      coordinator: coordinator,
      memberName: coordinator == null ? null : name,
      members: members,
    );
  }

  /// Whether atlas's chat [at] is at work: one in three of the first
  /// twenty, and none past them, as those at work lead the list, so that a
  /// longer one shows the same first rows as a shorter one.
  static bool _working(int at) => at < 2 * teamOf && at % 3 == 0;

  /// Atlas's [count] chats, a team of [teamOf], a coordinator and its
  /// members, then as many alone, and so on, so that a longer list starts
  /// as a shorter one does. And four of harbor's and tide's, the first the
  /// newest of all.
  static List<Chat> chats(int count) {
    final ids = idsOf(count);
    return [
      for (final (at, id) in ids.indexed)
        if (at % (2 * teamOf) case final place when place < teamOf)
          _chat(
            id,
            place == 0 ? 'Survey ${at ~/ (2 * teamOf) + 1}' : 'mapper $place',
            atlas,
            minutesAgo: 2 + at,
            working: _working(at),
            coordinator: place == 0 ? null : ids[at - place],
            members: [
              if (place == 0)
                for (final (n, member)
                    in ids.skip(at + 1).take(teamOf - 1).indexed)
                  Member(chat: member, name: 'mapper ${n + 1}'),
            ],
          )
        else
          _chat(
            id,
            'Sheet $at',
            atlas,
            minutesAgo: 2 + at,
            working: _working(at),
          ),
      _chat(docks, 'Docks', harbor, minutesAgo: 1),
      _chat(const ChatId(901), 'Cranes', harbor, minutesAgo: 60),
      _chat(const ChatId(902), 'Buoys', harbor, minutesAgo: 90),
      _chat(const ChatId(903), 'Tables', tide, minutesAgo: 120),
    ];
  }

  /// [count] decisions of atlas's [chats], the newest [open] of them open.
  static List<Decision> decisions(
    int count, {
    required int open,
    required List<ChatId> chats,
  }) => [
    for (var at = 0; at < count; at++)
      Decision(
        id: DecisionId(1000 + at),
        project: atlas.id,
        topic: 'sheet-${at % 40}',
        code: 'p${at + 1}',
        chat: chats[at % chats.length],
        state: at < open ? DecisionState.waiting : DecisionState.settled,
        kind: DecisionKind.one,
        latestVersion: 1,
        seenVersion: 1,
        question: 'Where does path ${at + 1} of the map go?',
        openedAt: now.subtract(Duration(hours: 1 + at)),
        chosen: at < open ? null : const [TitledOption('A', 'Along the river')],
        settledAt: at < open ? null : now.subtract(Duration(minutes: 30 + at)),
      ),
  ];

  /// [count] pages of atlas's [chats], and the views of each, a long
  /// thread of notes on the first of them.
  static List<AgentPage> pages(int count, {required List<ChatId> chats}) => [
    for (var at = 0; at < count; at++)
      AgentPage(
        id: PageId(500 + at),
        project: atlas.id,
        topic: 'sheet-$at',
        chat: chats[at % chats.length],
        file: 'design/sheet-$at/index.html',
        latestVersion: 1 + at % 5,
        seenVersion: 1 + at % 5,
        openedAt: now.subtract(Duration(hours: 2 + at)),
        title: 'Sheet $at',
      ),
  ];

  /// The views of [pages], each with its versions and [notes] of yours,
  /// each answered.
  static Map<PageId, AgentPageView> pageViews(
    List<AgentPage> pages, {
    required int notes,
  }) => {
    for (final page in pages)
      page.id: AgentPageView(
        page: page.id,
        version: page.latestVersion,
        file: page.file,
        thread: [
          for (var n = 1; n <= notes; n++) ...[
            PageEntry(
              kind: PageEntryKind.note,
              at: now.subtract(Duration(minutes: 90 - n)),
              id: 'n${2 * n - 1}',
              note: 'n${2 * n - 1}',
              words: 'Move path $n nearer the river.',
            ),
            PageEntry(
              kind: PageEntryKind.reply,
              at: now.subtract(Duration(minutes: 89 - n)),
              id: 'n${2 * n}',
              note: 'n${2 * n - 1}',
              words: 'Path $n runs along the river now.',
            ),
          ],
        ],
      ),
  };

  /// [count] notes of atlas's.
  static List<Note> notes(int count) => [
    for (var at = 0; at < count; at++)
      Note(
        id: 'note-$at',
        project: atlas.id,
        title: 'Path ${at + 1}',
        text: 'It crosses the river twice, and the bridge is on neither map.',
        updatedAt: now.subtract(Duration(minutes: at)),
      ),
  ];

  /// A coordinator's state, with [count] of its team's units, most landed.
  static StateView state(int count) => StateView(
    units: [
      for (var at = 0; at < count; at++)
        StateUnit(
          name: 'U${at + 1}',
          title: 'Path ${at + 1} meets the river where the survey says',
          kind: at.isEven ? StateKind.feature : StateKind.fix,
          member: 'mapper ${1 + at % (teamOf - 1)}',
          status: switch (at) {
            < 5 => UnitStatus.working,
            < 15 => UnitStatus.queued,
            _ => UnitStatus.landed,
          },
          place: at,
          steps: [
            UnitStep(
              at: now.subtract(Duration(hours: at + 2)),
              kind: UnitStepKind.started,
              by: 'coordinator',
            ),
          ],
        ),
    ],
  );

  /// Everything on the fake: atlas's [chats], [decisions], [open] of them,
  /// [pages] and [notes], its coordinators' [units].
  static FakeBackend backend({
    int chats = 40,
    int decisions = 300,
    int open = 15,
    int pages = 110,
    int notes = 900,
    int units = 60,
  }) {
    final ids = idsOf(chats);
    final itsPages = HeavyProject.pages(pages, chats: ids);
    final listed = HeavyProject.chats(chats);
    return FakeBackend(
      chats: listed,
      projects: const [atlas, harbor, tide],
      decisions: HeavyProject.decisions(decisions, open: open, chats: ids),
      pages: itsPages,
      pageViews: pageViews(itsPages, notes: 4),
      notes: {atlas.id: HeavyProject.notes(notes)},
      states: {
        for (final chat in listed)
          if (chat.members.isNotEmpty) chat.id: state(units),
      },
    );
  }
}
