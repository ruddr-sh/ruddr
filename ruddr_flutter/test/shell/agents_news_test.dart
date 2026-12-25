import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/chat_draws.dart' show OfChat;
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/team.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';

import '../support/app.dart';
import '../support/builds.dart';
import '../support/decision_panel.dart' show wordsIn;
import '../support/large_team.dart';
import '../support/motion.dart';
import '../support/team_rows.dart';

// A507: an agent's news builds and paints its own row, and nothing beside it.
// One member's line built every row of its team's strip and every face of the
// head again, 1,338 widgets, and a call in the open chat painted the strip
// whole (docs/probes/l586-idle-window.md, sections 3 and 4).

/// [count] more chats, each at work, under the team's in the list, the first
/// on top.
List<Chat> othersAtWork(int count) => [
  for (var i = 0; i < count; i++)
    Chat(
      id: ChatId(10 + i),
      name: 'Chat $i',
      project: 'atlas',
      projectId: const ProjectId(1),
      agentId: 't${10 + i}',
      state: AgentState.working,
      machineAtWork: true,
      latest: 'Reads the brief',
      latestAt: largeTeamAt.subtract(Duration(minutes: 1 + i)),
      newsAt: largeTeamAt.subtract(Duration(minutes: 1 + i)),
      seed: 'other$i',
    ),
];

/// The team's strip's row of the member at [index].
Finder stripRow(int index) => find.byWidgetPredicate(
  (widget) => widget is StripRow && widget.member == memberAt(index),
);

/// The list's row of [chat].
Finder listRow(ChatId chat) => find.byWidgetPredicate(
  (widget) => widget is ListedRow && widget.chat == chat,
);

/// The words of the strip's row of the member at [index], from its name.
List<String> rowWords(WidgetTester tester, int index) =>
    wordsIn(tester, stripRow(index));

/// The face the head shows of the member at [index].
Avatar headFace(WidgetTester tester, int index) => tester.widget<Avatar>(
  find.descendant(
    of: find.byType(TeamButton),
    matching: find.byWidgetPredicate(
      (widget) => widget is Avatar && widget.seed == 'seed$index',
    ),
  ),
);

/// Nothing built, made, laid out or painted.
const nothing = (built: 0, made: 0, laidOut: 0, painted: 0);

void main() {
  group("Given a team of 26 at work in its chat's head and its open strip,", () {
    testWidgets(
      "when a member's latest line comes, which neither shows, "
      'then nothing in the window builds, lays out or paints but the faces that move.',
      (tester) async {
        final backend = await openLargeTeam(
          tester,
          largeTeam(atWork: 26, leadAtWork: true),
        );

        final work = await workUnder(
          find.byType(RuddrApp),
          apart: workingFaces,
          () => tellChat(
            tester,
            backend,
            memberAt(3),
            (member) => member.copyWith(
              latest: 'Runs the tests',
              latestAt: largeTeamAt.add(const Duration(seconds: 1)),
            ),
          ),
        );

        expect(work, nothing);
      },
    );

    testWidgets(
      "when a member's row is told again as it was, "
      'then nothing in the window builds, lays out or paints but the faces that move.',
      (tester) async {
        final backend = await openLargeTeam(
          tester,
          largeTeam(atWork: 26, leadAtWork: true),
        );

        final work = await workUnder(
          find.byType(RuddrApp),
          apart: workingFaces,
          () => tellChat(
            tester,
            backend,
            memberAt(3),
            (member) => member.copyWith(),
          ),
        );

        expect(work, nothing);
      },
    );

    testWidgets('when a member says another step, '
        "then its row in the strip builds and paints, and nothing beside it.", (
      tester,
    ) async {
      final backend = await openLargeTeam(
        tester,
        largeTeam(atWork: 26, leadAtWork: true),
      );
      late final Work beside;

      final rows = await builtOf<StripRow>(() async {
        beside = await workUnder(
          find.byType(RuddrApp),
          apart: find.byWidgetPredicate(
            (widget) =>
                widget is Avatar && widget.working ||
                widget is StripRow && widget.member == memberAt(3),
          ),
          () => tellChat(
            tester,
            backend,
            memberAt(3),
            (member) => member.copyWith(status: 'Reads the plan'),
          ),
        );
      });

      expect(
        (beside, rows.length, rows.first.member),
        (nothing, 1, memberAt(3)),
      );
    });

    testWidgets(
      'when the open chat runs a call, '
      'then its thread builds, and nothing around the thread and the composer builds, lays out or paints but the faces that move.',
      (tester) async {
        final backend = await openLargeTeam(
          tester,
          largeTeam(atWork: 26, leadAtWork: true),
        );

        final work = await workUnder(
          find.byType(RuddrApp),
          apart: find.byWidgetPredicate(
            (widget) =>
                widget is Avatar && widget.working || widget is ChatBody,
          ),
          () async {
            backend.write(lead, [
              ToolCall(
                id: 'call',
                at: largeTeamAt,
                name: 'Bash',
                summary: 'Runs the tests',
                running: true,
              ),
            ]);
            await deliver(tester);
          },
        );

        expect(
          (work, find.textContaining('Runs the tests').evaluate().length),
          (nothing, 1),
        );
      },
    );

    testWidgets(
      "when the open chat's latest line comes, "
      'then its row in the list shows it, nothing beside that row and the thread builds, and the head and the strip lay out and paint nothing but the faces that move.',
      (tester) async {
        final backend = await openLargeTeam(
          tester,
          largeTeam(atWork: 26, leadAtWork: true),
        );
        late final Work inChat;

        final beside = await workUnder(
          find.byType(RuddrApp),
          apart: find.byWidgetPredicate(
            (widget) =>
                widget is Avatar && widget.working ||
                widget is OfChat ||
                widget is ListedRow && widget.chat == lead,
          ),
          () async {
            inChat = await workUnder(
              find.byType(ChatArea),
              apart: find.byWidgetPredicate(
                (widget) =>
                    widget is Avatar && widget.working || widget is OfChat,
              ),
              () => tellChat(
                tester,
                backend,
                lead,
                (chat) => chat.copyWith(
                  latest: 'Lands the last unit',
                  latestAt: largeTeamAt.add(const Duration(seconds: 1)),
                ),
              ),
            );
          },
        );

        expect(
          (
            shows: wordsIn(
              tester,
              listRow(lead),
            ).contains('Lands the last unit'),
            built: beside.built,
            made: beside.made,
            inChat: inChat,
          ),
          (shows: true, built: 0, made: 0, inChat: nothing),
        );
      },
    );

    testWidgets(
      'when a member pauses, '
      'then its row says paused and since when, and its face in the head fades.',
      (tester) async {
        final backend = await openLargeTeam(
          tester,
          largeTeam(atWork: 26, leadAtWork: false),
        );

        await changeChat(
          tester,
          backend,
          memberAt(3),
          (member) => member.copyWith(
            state: AgentState.idle,
            machineAtWork: false,
            agentId: null,
            pausedAt: largeTeamAt.toLocal(),
          ),
        );

        expect(
          (
            word: rowWords(tester, 3)[2],
            since: rowWords(tester, 3)[3].startsWith('Since '),
            faded: headFace(tester, 3).dim,
          ),
          (word: 'paused', since: true, faded: true),
        );
      },
    );
  });

  group(
    'Given the open chat of a team, and thirty more chats at work in a list that shows some of them,',
    () {
      testWidgets(
        'when one in sight has a new latest line, '
        'then its row shows it, nothing beside it builds, and the chat lays out and paints nothing but the faces that move.',
        (tester) async {
          final backend = await openLargeTeam(tester, [
            ...largeTeam(atWork: 26, leadAtWork: true),
            ...othersAtWork(30),
          ]);
          late final Work inChat;

          final beside = await workUnder(
            find.byType(RuddrApp),
            apart: find.byWidgetPredicate(
              (widget) =>
                  widget is Avatar && widget.working ||
                  widget is ListedRow && widget.chat == const ChatId(12),
            ),
            () async {
              inChat = await workUnder(
                find.byType(ChatArea),
                apart: workingFaces,
                () => tellChat(
                  tester,
                  backend,
                  const ChatId(12),
                  (chat) => chat.copyWith(
                    latest: 'Runs the tests',
                    latestAt: largeTeamAt.add(const Duration(seconds: 1)),
                  ),
                ),
              );
            },
          );

          expect(
            (
              shows: wordsIn(
                tester,
                listRow(const ChatId(12)),
              ).contains('Runs the tests'),
              built: beside.built,
              made: beside.made,
              inChat: inChat,
            ),
            (shows: true, built: 0, made: 0, inChat: nothing),
          );
        },
      );

      testWidgets(
        'when the last of them, whose row is out of sight, says another step and line, '
        'then nothing in the window builds, lays out or paints but the faces that move.',
        (tester) async {
          final backend = await openLargeTeam(tester, [
            ...largeTeam(atWork: 26, leadAtWork: true),
            ...othersAtWork(30),
          ]);

          final work = await workUnder(
            find.byType(RuddrApp),
            apart: workingFaces,
            () => tellChat(
              tester,
              backend,
              const ChatId(39),
              (chat) => chat.copyWith(
                status: 'Reads the plan',
                latest: 'Runs the tests',
                latestAt: largeTeamAt.add(const Duration(seconds: 1)),
              ),
            ),
          );

          expect(
            (rows: listRow(const ChatId(39)).evaluate().length, work: work),
            (rows: 0, work: nothing),
          );
        },
      );
    },
  );

  group("Given a team of 26 at rest in its chat's head and its open strip,", () {
    testWidgets(
      'when a member starts to work, '
      'then its row says working, and its faces in the strip and the head move, no other doing.',
      (tester) async {
        final backend = await openLargeTeam(
          tester,
          largeTeam(atWork: 0, leadAtWork: false),
        );

        await changeChat(
          tester,
          backend,
          memberAt(3),
          (member) => member.copyWith(
            state: AgentState.working,
            word: 'working',
            machineAtWork: true,
          ),
        );

        expect(
          (
            words: rowWords(tester, 3).contains('working'),
            moving: [
              for (final face in tester.widgetList<Avatar>(
                find.descendant(
                  of: find.byType(ChatArea),
                  matching: workingFaces,
                ),
              ))
                face.seed,
            ].join(' '),
          ),
          (words: true, moving: 'seed3 seed3'),
        );
      },
    );

    testWidgets('when a member says another step, '
        'then its row says it.', (tester) async {
      final backend = await openLargeTeam(
        tester,
        largeTeam(atWork: 0, leadAtWork: false),
      );

      await changeChat(
        tester,
        backend,
        memberAt(3),
        (member) => member.copyWith(status: 'Reads the plan'),
      );

      expect(rowWords(tester, 3), contains('Reads the plan'));
    });

    testWidgets(
      'when a member runs a command for four minutes more, nothing else of it changing, '
      'then its row says how long it has run.',
      (tester) async {
        final backend = await openLargeTeam(
          tester,
          largeTeam(atWork: 0, leadAtWork: false),
        );
        await changeChat(
          tester,
          backend,
          memberAt(3),
          (member) => member.copyWith(
            state: AgentState.working,
            machineAtWork: true,
            running: true,
            command: 'make test',
            commandSince: largeTeamAt.subtract(const Duration(minutes: 2)),
          ),
        );

        await tester.pump(const Duration(minutes: 4));
        await tester.pump();

        expect(rowWords(tester, 3), contains('make test · 6 min'));
      },
    );

    testWidgets(
      'when a member asks an Allow?, '
      'then its row says it is blocked, and its faces in the strip and the head carry their dot.',
      (tester) async {
        final backend = await openLargeTeam(
          tester,
          largeTeam(atWork: 0, leadAtWork: false),
        );

        await changeChat(
          tester,
          backend,
          memberAt(3),
          (member) => member.copyWith(
            word: 'blocked',
            approvals: [
              Approval(
                id: 'ask',
                summary: 'git push',
                requestedAt: largeTeamAt,
              ),
            ],
          ),
        );

        expect(
          (
            says: rowWords(tester, 3)[2],
            dots: [
              for (final face in tester.widgetList<Avatar>(
                find.descendant(
                  of: find.byType(ChatArea),
                  matching: find.byType(Avatar),
                ),
              ))
                if (face.mark case final mark?) '${face.seed} ${mark.name}',
            ].join(' '),
          ),
          (says: 'blocked', dots: 'seed3 need seed3 need'),
        );
      },
    );

    testWidgets(
      'when a member stops on an error, '
      'then its row says so with why, and its face in the head carries the stop.',
      (tester) async {
        final backend = await openLargeTeam(
          tester,
          largeTeam(atWork: 0, leadAtWork: false),
        );

        await changeChat(
          tester,
          backend,
          memberAt(3),
          (member) => member.copyWith(
            state: AgentState.stopped,
            word: 'error',
            stop: AgentStop.error,
          ),
        );

        expect(
          (
            word: rowWords(tester, 3)[2],
            why: rowWords(tester, 3)[3],
            face: headFace(tester, 3).mark,
          ),
          (word: 'error', why: 'Stopped on an error', face: AvatarMark.stop),
        );
      },
    );

    testWidgets('when a member takes in more, '
        'then its row says how full its context is.', (tester) async {
      final backend = await openLargeTeam(
        tester,
        largeTeam(atWork: 0, leadAtWork: false),
      );

      await changeChat(
        tester,
        backend,
        memberAt(3),
        (member) => member.copyWith(
          context: const AgentContext(tokens: 96000, window: 200000),
        ),
      );

      expect(rowWords(tester, 3), contains('96k'));
    });

    testWidgets('when a member runs on another model, '
        'then its row says which.', (tester) async {
      final backend = await openLargeTeam(
        tester,
        largeTeam(atWork: 0, leadAtWork: false),
      );

      await changeChat(
        tester,
        backend,
        memberAt(3),
        (member) => member.copyWith(runsOn: const RunsOn('Opus', 'high')),
      );

      expect(rowWords(tester, 3), contains('Opus · high'));
    });

    testWidgets("when a member's word is wider than any other's, "
        "then every row's step stands past it, in one column.", (tester) async {
      final backend = await openLargeTeam(tester, [
        for (final chat in largeTeam(atWork: 0, leadAtWork: false))
          chat.copyWith(status: 'Reads the plan'),
      ]);
      double stepAt(int index) => tester
          .getTopLeft(
            find.descendant(
              of: stripRow(index),
              matching: find.text('Reads the plan'),
            ),
          )
          .dx;
      final before = stepAt(0);

      await changeChat(
        tester,
        backend,
        memberAt(3),
        (member) =>
            member.copyWith(word: 'waits for the machine to come back at noon'),
      );

      expect(
        ({for (var i = 0; i < 26; i++) stepAt(i)}.length, stepAt(0) > before),
        (1, true),
      );
    });

    testWidgets('when a member takes another name, '
        'then its row says it, in its place.', (tester) async {
      final backend = await openLargeTeam(
        tester,
        largeTeam(atWork: 0, leadAtWork: false),
      );

      await changeChat(
        tester,
        backend,
        memberAt(3),
        (_) => largeTeamMember(3, atWork: false, name: 'reviewer'),
      );

      expect(teamRowNames(tester).take(5), [
        'member-0',
        'member-1',
        'member-2',
        'reviewer',
        'member-4',
      ]);
    });

    testWidgets("when the team's order changes, "
        'then its rows and its faces in the head follow it.', (tester) async {
      final backend = await openLargeTeam(
        tester,
        largeTeam(atWork: 0, leadAtWork: false),
      );

      await changeChat(
        tester,
        backend,
        lead,
        (_) => largeTeamLead(
          atWork: false,
          members: Iterable.generate(26, (index) => 25 - index),
        ),
      );

      expect(
        (
          teamRowNames(tester).take(3).join(' '),
          headFaces(tester).take(3).join(' '),
        ),
        ('member-25 member-24 member-23', 'seed25 seed24 seed23'),
      );
    });

    testWidgets('when a member joins, '
        'then its row and its face come last.', (tester) async {
      final backend = await openLargeTeam(
        tester,
        largeTeam(atWork: 0, leadAtWork: false),
      );

      backend.chats = [
        for (final chat in backend.chats)
          chat.id == lead
              ? largeTeamLead(atWork: false, members: Iterable.generate(27))
              : chat,
        largeTeamMember(26, atWork: true),
      ];
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(
        (
          teamRowNames(tester).length,
          teamRowNames(tester).last,
          headFaces(tester).length,
          headFaces(tester).last,
        ),
        (27, 'member-26', 27, 'seed26'),
      );
    });

    testWidgets('when a member goes, '
        'then its row and its face go, the rest in their order.', (
      tester,
    ) async {
      final backend = await openLargeTeam(
        tester,
        largeTeam(atWork: 0, leadAtWork: false),
      );

      backend.chats = [
        for (final chat in backend.chats)
          if (chat.id == lead)
            largeTeamLead(
              atWork: false,
              members: [
                for (var i = 0; i < 26; i++)
                  if (i != 1) i,
              ],
            )
          else if (chat.id != memberAt(1))
            chat,
      ];
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(
        (
          teamRowNames(tester).take(2).join(' '),
          headFaces(tester).take(2).join(' '),
          headFaces(tester).length,
        ),
        ('member-0 member-2', 'seed0 seed2', 25),
      );
    });
  });
}
