import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart' show AgentAvatar;
import 'package:ruddr_flutter/src/model/pause_all.dart';
import 'package:ruddr_flutter/src/model/project.dart' show ProjectRenaming;
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/shell/pause.dart';
import 'package:ruddr_flutter/src/shell/team.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import 'compaction_test.dart' show openAt, restOn;
import 'team_test.dart' show rowAvatar;

/// Where the header's Pause, or Resume in its place, is drawn.
final pauseButton = find.descendant(
  of: find.byType(PauseButton),
  matching: find.byType(IconButtonGhost),
);

/// The header's Pause, or Resume in its place.
IconButtonGhost pauseIn(WidgetTester tester) =>
    tester.widget<IconButtonGhost>(pauseButton);

/// The avatar before the open chat's name in its header: the chat's own,
/// the only one in its area that is a chat's.
Avatar headerAvatar(WidgetTester tester) => tester.widget<Avatar>(
  find.descendant(
    of: find.descendant(
      of: find.byType(ChatArea),
      matching: find.byType(AgentAvatar),
    ),
    matching: find.byType(Avatar),
  ),
);

/// The information line that says [what].
InfoLineRow lineSaying(WidgetTester tester, String what) =>
    tester.widget<InfoLineRow>(
      find.byWidgetPredicate(
        (widget) => widget is InfoLineRow && widget.what == what,
      ),
    );

/// [chats] with [changed] in place of the chats of their ids.
List<Chat> withChats(List<Chat> chats, List<Chat> changed) => [
  for (final chat in chats)
    changed.where((each) => each.id == chat.id).firstOrNull ?? chat,
];

/// Search's team at rest, with Search and its team paused at [at], their
/// terminals gone.
List<Chat> teamPausedAt(DateTime at) => withChats(PauseOneState.atRest, [
  for (final chat in [
    PauseOneState.search,
    TeamState.prototyper.copyWith(state: AgentState.idle, word: 'idle'),
    TeamState.implementer,
  ])
    chat.copyWith(agentId: null, pausedAt: at),
]);

/// A backend whose server answers each pause and resume once the test lets
/// it, in [answers], which can refuse it instead; then as [FakeBackend]
/// does.
class AnsweringLater extends FakeBackend {
  AnsweringLater({super.chats, super.threads, super.clock});

  /// The answer to each pause or resume asked for, in order.
  final answers = <Completer<void>>[];

  @override
  Future<void> pause(ChatId chat) async {
    final answer = Completer<void>();
    answers.add(answer);
    await answer.future;
    await super.pause(chat);
  }

  @override
  Future<void> resume(ChatId chat) async {
    final answer = Completer<void>();
    answers.add(answer);
    await answer.future;
    await super.resume(chat);
  }
}

/// A backend whose agents' turns go on until the test ends them, as the
/// server's pause answers once it is under way (SPEC §21): the chat's row
/// says pausing until the agent's turn ends and it pauses, or until the
/// pause can't finish, which leaves the row as it was. A resume answers at
/// once too, the row saying resuming until the test lets a terminal join.
class TurnsGoOn extends FakeBackend {
  TurnsGoOn({super.chats, super.threads, super.clock, super.pauseAllTold});

  @override
  Future<void> pause(ChatId chat) async =>
      _change(chat, (row) => row.copyWith(pausing: true));

  /// Ends [chat]'s agent's turn, so that its pause finishes.
  Future<void> endTurn(ChatId chat) => super.pause(chat);

  /// Ends [chat]'s pause before its mark, as when its agent ended meanwhile.
  void dropPause(ChatId chat) =>
      _change(chat, (row) => row.copyWith(pausing: false));

  @override
  Future<void> resume(ChatId chat) async =>
      _change(chat, (row) => row.copyWith(resuming: true));

  /// Lets a terminal join [chat], so that its resume finishes.
  Future<void> join(ChatId chat) => super.resume(chat);

  void _change(ChatId chat, Chat Function(Chat row) change) =>
      chats = [for (final row in chats) row.id == chat ? change(row) : row];
}

/// A backend whose server accepts a pause once the test lets it, and does
/// no more: its pause, under way when it answers, fails before its row says
/// so, and the row stays as it was.
class AcceptsLater extends FakeBackend {
  AcceptsLater({super.chats, super.clock});

  /// The answer to the pause asked for.
  final acceptance = Completer<void>();

  @override
  Future<void> pause(ChatId chat) => acceptance.future;
}

void main() {
  group(
    'Given Search open at rest with its team, its agent at its terminal, and the clock at 15:12,',
    () {
      final now = DateTime(2026, 11, 6, 15, 12);

      testWidgets('when it is open, '
          'then its header has Pause right after its name and project, '
          "apart from its team's button at the row's end.", (tester) async {
        await openAt(
          tester,
          FakeBackend(chats: PauseOneState.atRest, clock: drawingClock(now)),
          now: now,
          chat: PauseOneState.search.id,
        );

        final project = tester.getRect(find.byType(ProjectLink));
        final pause = tester.getRect(pauseButton);
        final team = tester.getRect(find.byType(TeamButton));
        expect(pauseIn(tester).label, 'Pause Search');
        expect(pause.left, greaterThanOrEqualTo(project.right));
        expect(pause.right, lessThan(team.left));
        // Beside the project, far from the team.
        expect(pause.left - project.right, lessThan(team.left - pause.right));
      });

      testWidgets(
        'when the pointer rests on Pause, '
        'then its tip says Search and its members pause, their sessions staying.',
        (tester) async {
          await openAt(
            tester,
            FakeBackend(chats: PauseOneState.atRest, clock: drawingClock(now)),
            now: now,
            chat: PauseOneState.search.id,
          );

          await restOn(tester, pauseButton);

          expect(
            find.text(
              'Pause Search and its members: their terminals end, their sessions stay',
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets('when Pause is clicked, '
          'then the server is asked to pause Search.', (tester) async {
        final backend = FakeBackend(
          chats: PauseOneState.atRest,
          clock: drawingClock(now),
        );
        await openAt(tester, backend, now: now, chat: PauseOneState.search.id);

        await tester.tap(pauseButton);
        await tester.pump();

        expect(backend.pauses, [PauseOneState.search.id]);
      });

      testWidgets('when Pause is clicked and Search has paused, '
          'then Resume takes its place.', (tester) async {
        await openAt(
          tester,
          FakeBackend(chats: PauseOneState.atRest, clock: drawingClock(now)),
          now: now,
          chat: PauseOneState.search.id,
        );

        await tester.tap(pauseButton);
        await deliver(tester);
        await settle(tester);

        expect(
          (pauseIn(tester).label, pauseIn(tester).glyph),
          ('Resume Search', Glyphs.resume),
        );
      });

      testWidgets('when Pause is clicked and Search has paused, '
          'then its thread says Paused at 15:12, after the pause glyph.', (
        tester,
      ) async {
        await openAt(
          tester,
          FakeBackend(chats: PauseOneState.atRest, clock: drawingClock(now)),
          now: now,
          chat: PauseOneState.search.id,
        );

        await tester.tap(pauseButton);
        await deliver(tester);
        await settle(tester);

        expect(lineSaying(tester, 'Paused at 15:12').glyph, Glyphs.pause);
      });

      testWidgets('when Pause is clicked and Search has paused, '
          'then its avatar in the header fades and stops.', (tester) async {
        await openAt(
          tester,
          FakeBackend(chats: PauseOneState.atRest, clock: drawingClock(now)),
          now: now,
          chat: PauseOneState.search.id,
        );

        await tester.tap(pauseButton);
        await deliver(tester);
        await settle(tester);

        final avatar = headerAvatar(tester);
        expect((avatar.dim, avatar.working), (true, false));
      });

      testWidgets('when Pause is clicked and Search has paused, '
          'then Resume fades in over Pause within the motion limit.', (
        tester,
      ) async {
        await openAt(
          tester,
          FakeBackend(chats: PauseOneState.atRest, clock: drawingClock(now)),
          now: now,
          chat: PauseOneState.search.id,
        );
        final resume = find.byWidgetPredicate(
          (widget) =>
              widget is IconButtonGhost && widget.label == 'Resume Search',
        );

        await tester.tap(pauseButton);
        await deliver(tester);
        await tester.pump(midMotion);
        final fading = opacityOf(tester, resume);
        final remaining = await settle(tester);

        expect(fading, inExclusiveRange(0, 1));
        expect(opacityOf(tester, resume), 1);
        expect(midMotion + remaining, lessThanOrEqualTo(motionLimit));
      });
    },
  );

  testWidgets(
    'Given reduced motion, and Search open at rest with its team, its agent at its terminal, '
    'when Pause is clicked and Search has paused, '
    'then Resume is whole in its place on the next frame.',
    (tester) async {
      final now = DateTime(2026, 11, 6, 15, 12);
      setReducedMotion(tester);
      await openAt(
        tester,
        FakeBackend(chats: PauseOneState.atRest, clock: drawingClock(now)),
        now: now,
        chat: PauseOneState.search.id,
      );

      await tester.tap(pauseButton);
      await deliver(tester);
      final moving = tester.hasRunningAnimations;

      expect(moving, isFalse);
      expect(pauseIn(tester).label, 'Resume Search');
    },
  );

  group(
    "Given Search open at rest with its team, whose agent's turn goes on until the test ends it, and the clock at 15:12,",
    () {
      final now = DateTime(2026, 11, 6, 15, 12);

      testWidgets('when Pause is clicked, '
          'then Pause shows off, as Search pauses.', (tester) async {
        await openAt(
          tester,
          TurnsGoOn(chats: PauseOneState.atRest, clock: drawingClock(now)),
          now: now,
          chat: PauseOneState.search.id,
        );

        await tester.tap(pauseButton);
        await deliver(tester);
        await settle(tester);

        expect(
          (pauseIn(tester).label, pauseIn(tester).onPressed),
          ('Pausing Search', null),
        );
      });

      testWidgets('when Pause is clicked and the pointer rests on it, '
          'then its tip says Search pauses once its turn ends.', (
        tester,
      ) async {
        await openAt(
          tester,
          TurnsGoOn(chats: PauseOneState.atRest, clock: drawingClock(now)),
          now: now,
          chat: PauseOneState.search.id,
        );

        await tester.tap(pauseButton);
        await deliver(tester);
        await settle(tester);
        await restOn(tester, pauseButton);

        expect(find.text('Pausing Search once its turn ends'), findsOneWidget);
      });

      testWidgets(
        'when Pause is clicked on a server that stops an agent at its step, and the pointer rests on it, '
        'then its tip says Search pauses once its step ends (handbrake/p1 A).',
        (tester) async {
          await openAt(
            tester,
            TurnsGoOn(
              chats: PauseOneState.atRest,
              clock: drawingClock(now),
              pauseAllTold: const PauseAllTold(),
            ),
            now: now,
            chat: PauseOneState.search.id,
          );

          await tester.tap(pauseButton);
          await deliver(tester);
          await settle(tester);
          await restOn(tester, pauseButton);

          expect(
            find.text('Pausing Search once its step ends'),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when its project's rename pauses it, on a server that stops your own pauses at a step, and the pointer rests on Pause, "
        'then its tip says Search pauses once its turn ends (SPEC §21, One agent, 1).',
        (tester) async {
          final backend = TurnsGoOn(
            chats: PauseOneState.atRest,
            clock: drawingClock(now),
            pauseAllTold: const PauseAllTold(),
          );
          await openAt(
            tester,
            backend,
            now: now,
            chat: PauseOneState.search.id,
          );

          backend.projects = [
            for (final project in Projects.all)
              project.id == PauseOneState.search.projectId
                  ? project.renamed(
                      renaming: const ProjectRenaming(name: 'kite'),
                    )
                  : project,
          ];
          await backend.pause(PauseOneState.search.id);
          await deliver(tester);
          await settle(tester);
          await restOn(tester, pauseButton);

          expect(
            find.text('Pausing Search once its turn ends'),
            findsOneWidget,
          );
        },
      );

      testWidgets('when Pause is clicked and its turn ends, '
          'then Resume takes its place.', (tester) async {
        final backend = TurnsGoOn(
          chats: PauseOneState.atRest,
          clock: drawingClock(now),
        );
        await openAt(tester, backend, now: now, chat: PauseOneState.search.id);

        await tester.tap(pauseButton);
        await deliver(tester);
        await backend.endTurn(PauseOneState.search.id);
        await deliver(tester);
        await settle(tester);

        expect(pauseIn(tester).label, 'Resume Search');
      });

      testWidgets(
        "when Pause is clicked and the pause can't finish, its row as it was, "
        'then Pause shows again.',
        (tester) async {
          final backend = TurnsGoOn(
            chats: PauseOneState.atRest,
            clock: drawingClock(now),
          );
          await openAt(
            tester,
            backend,
            now: now,
            chat: PauseOneState.search.id,
          );

          await tester.tap(pauseButton);
          await deliver(tester);
          backend.dropPause(PauseOneState.search.id);
          await deliver(tester);
          await settle(tester);

          expect(
            (pauseIn(tester).label, pauseIn(tester).onPressed != null),
            ('Pause Search', true),
          );
        },
      );
    },
  );

  group(
    'Given Search open at rest with its team, whose server answers a pause once the test lets it, and the clock at 15:12,',
    () {
      final now = DateTime(2026, 11, 6, 15, 12);

      testWidgets('when Pause is clicked, '
          'then Pause shows off before the server answers.', (tester) async {
        await openAt(
          tester,
          AnsweringLater(chats: PauseOneState.atRest, clock: drawingClock(now)),
          now: now,
          chat: PauseOneState.search.id,
        );

        await tester.tap(pauseButton);
        await settle(tester);

        expect(
          (pauseIn(tester).label, pauseIn(tester).onPressed),
          ('Pausing Search', null),
        );
      });

      testWidgets('when Pause is clicked and the server refuses, '
          'then Pause comes back, and the refusal is reported.', (
        tester,
      ) async {
        final backend = AnsweringLater(
          chats: PauseOneState.atRest,
          clock: drawingClock(now),
        );
        await openAt(tester, backend, now: now, chat: PauseOneState.search.id);

        await tester.tap(pauseButton);
        await tester.pump();
        backend.answers.single.completeError(const Refused('refused'));
        await settle(tester);
        final refusal = tester.takeException();

        expect(
          (pauseIn(tester).label, pauseIn(tester).onPressed != null),
          ('Pause Search', true),
        );
        expect(
          refusal,
          isA<Refused>().having((error) => error.reason, 'reason', 'refused'),
        );
      });

      testWidgets(
        'when Pause is clicked, and another chat opened and Search opened again before the server answers, '
        'then Pause still shows off.',
        (tester) async {
          await openAt(
            tester,
            AnsweringLater(
              chats: PauseOneState.atRest,
              clock: drawingClock(now),
            ),
            now: now,
            chat: PauseOneState.search.id,
          );

          await tester.tap(pauseButton);
          await settle(tester);
          await showChat(tester, ChatState.designPages.id);
          await showChat(tester, PauseOneState.search.id);

          expect(pauseIn(tester).label, 'Pausing Search');
        },
      );
    },
  );

  testWidgets(
    "Given Search pausing, as another device asked, its turn going on, "
    'when it is open, '
    'then Pause shows off, as Search pauses.',
    (tester) async {
      final now = DateTime(2026, 11, 6, 15, 12);
      await openAt(
        tester,
        FakeBackend(
          chats: withChats(PauseOneState.atRest, [
            PauseOneState.search.copyWith(pausing: true),
          ]),
          clock: drawingClock(now),
        ),
        now: now,
        chat: PauseOneState.search.id,
      );

      expect(
        (pauseIn(tester).label, pauseIn(tester).onPressed),
        ('Pausing Search', null),
      );
    },
  );

  group(
    'Given Search and its team paused at 15:10, and the clock at 15:12,',
    () {
      final now = DateTime(2026, 11, 6, 15, 12);
      final paused = teamPausedAt(DateTime(2026, 11, 6, 15, 10));

      testWidgets('when it is open, '
          'then its header has Resume in place of Pause.', (tester) async {
        await openAt(
          tester,
          FakeBackend(chats: paused, clock: drawingClock(now)),
          now: now,
          chat: PauseOneState.search.id,
        );

        expect(
          (pauseIn(tester).label, pauseIn(tester).glyph),
          ('Resume Search', Glyphs.resume),
        );
      });

      testWidgets('when the pointer rests on Resume, '
          'then its tip says Resume Search.', (tester) async {
        await openAt(
          tester,
          FakeBackend(chats: paused, clock: drawingClock(now)),
          now: now,
          chat: PauseOneState.search.id,
        );

        await restOn(tester, pauseButton);

        expect(find.text('Resume Search'), findsOneWidget);
      });

      testWidgets('when Resume is clicked, '
          'then the server is asked to resume Search.', (tester) async {
        final backend = FakeBackend(chats: paused, clock: drawingClock(now));
        await openAt(tester, backend, now: now, chat: PauseOneState.search.id);

        await tester.tap(pauseButton);
        await tester.pump();

        expect(backend.resumes, [PauseOneState.search.id]);
      });

      testWidgets('when Resume is clicked and Search is back, '
          'then Pause is back.', (tester) async {
        await openAt(
          tester,
          FakeBackend(chats: paused, clock: drawingClock(now)),
          now: now,
          chat: PauseOneState.search.id,
        );

        await tester.tap(pauseButton);
        await deliver(tester);
        await settle(tester);

        expect(pauseIn(tester).label, 'Pause Search');
      });

      testWidgets('when it is open, '
          'then its avatar in the header is faded and still.', (tester) async {
        await openAt(
          tester,
          FakeBackend(chats: paused, clock: drawingClock(now)),
          now: now,
          chat: PauseOneState.search.id,
        );

        final avatar = headerAvatar(tester);
        expect((avatar.dim, avatar.working), (true, false));
      });

      testWidgets('when it is open, '
          'then its row in the list has its avatar faded.', (tester) async {
        await openAt(
          tester,
          FakeBackend(chats: paused, clock: drawingClock(now)),
          now: now,
          chat: PauseOneState.search.id,
        );

        expect(rowAvatar(tester, PauseOneState.search).dim, isTrue);
      });
    },
  );

  group(
    'Given Search and its team paused at 15:10, a terminal joining Search once the test lets it, and the clock at 15:12,',
    () {
      final now = DateTime(2026, 11, 6, 15, 12);
      final paused = teamPausedAt(DateTime(2026, 11, 6, 15, 10));

      testWidgets('when Resume is clicked, '
          'then Resume shows off, as Search resumes.', (tester) async {
        await openAt(
          tester,
          TurnsGoOn(chats: paused, clock: drawingClock(now)),
          now: now,
          chat: PauseOneState.search.id,
        );

        await tester.tap(pauseButton);
        await deliver(tester);
        await settle(tester);

        expect(
          (pauseIn(tester).label, pauseIn(tester).onPressed),
          ('Resuming Search', null),
        );
      });

      testWidgets('when Resume is clicked and a terminal joins Search, '
          'then Pause is back.', (tester) async {
        final backend = TurnsGoOn(chats: paused, clock: drawingClock(now));
        await openAt(tester, backend, now: now, chat: PauseOneState.search.id);

        await tester.tap(pauseButton);
        await deliver(tester);
        await backend.join(PauseOneState.search.id);
        await deliver(tester);
        await settle(tester);

        expect(pauseIn(tester).label, 'Pause Search');
      });
    },
  );

  group(
    'Given Search and its team paused at 15:10, whose server answers a resume once the test lets it, and the clock at 15:12,',
    () {
      final now = DateTime(2026, 11, 6, 15, 12);
      final paused = teamPausedAt(DateTime(2026, 11, 6, 15, 10));

      testWidgets('when Resume is clicked, '
          'then Resume shows off before the server answers.', (tester) async {
        await openAt(
          tester,
          AnsweringLater(chats: paused, clock: drawingClock(now)),
          now: now,
          chat: PauseOneState.search.id,
        );

        await tester.tap(pauseButton);
        await settle(tester);

        expect(
          (pauseIn(tester).label, pauseIn(tester).onPressed),
          ('Resuming Search', null),
        );
      });

      testWidgets('when Resume is clicked and the server refuses, '
          'then Resume comes back, and the refusal is reported.', (
        tester,
      ) async {
        final backend = AnsweringLater(chats: paused, clock: drawingClock(now));
        await openAt(tester, backend, now: now, chat: PauseOneState.search.id);

        await tester.tap(pauseButton);
        await tester.pump();
        backend.answers.single.completeError(const Refused('refused'));
        await settle(tester);
        final refusal = tester.takeException();

        expect(
          (pauseIn(tester).label, pauseIn(tester).onPressed != null),
          ('Resume Search', true),
        );
        expect(refusal, isA<Refused>());
      });
    },
  );

  testWidgets(
    'Given Search paused at 15:10 and resuming, as another device asked, and the clock at 15:12, '
    'when it is open, '
    'then Resume shows off, as Search resumes.',
    (tester) async {
      final now = DateTime(2026, 11, 6, 15, 12);
      await openAt(
        tester,
        FakeBackend(
          chats: withChats(teamPausedAt(DateTime(2026, 11, 6, 15, 10)), [
            PauseOneState.search.copyWith(
              agentId: null,
              pausedAt: DateTime(2026, 11, 6, 15, 10),
              resuming: true,
            ),
          ]),
          clock: drawingClock(now),
        ),
        now: now,
        chat: PauseOneState.search.id,
      );

      expect(
        (pauseIn(tester).label, pauseIn(tester).onPressed),
        ('Resuming Search', null),
      );
    },
  );

  testWidgets("Given Search's reviewer open, at its terminal and done, "
      'when the pointer rests on Pause, '
      'then its tip says the reviewer pauses, its session staying.', (
    tester,
  ) async {
    final now = DateTime(2026, 11, 6, 15, 12);
    await openAt(
      tester,
      FakeBackend(chats: TeamState.atRest, clock: drawingClock(now)),
      now: now,
      chat: TeamState.reviewer.id,
    );

    await restOn(tester, pauseButton);

    expect(
      find.text('Pause reviewer: its terminal ends, its session stays'),
      findsOneWidget,
    );
  });

  testWidgets('Given Search open, its agent not at a terminal and not paused, '
      'when it is open, '
      'then its header has no Pause.', (tester) async {
    final now = DateTime(2026, 11, 6, 15, 12);
    await openAt(
      tester,
      FakeBackend(
        chats: withChats(PauseOneState.atRest, [
          PauseOneState.search.copyWith(agentId: null),
        ]),
        clock: drawingClock(now),
      ),
      now: now,
      chat: PauseOneState.search.id,
    );

    expect(pauseButton, findsNothing);
  });

  testWidgets('Given Search open, its agent stopped as it exited, '
      'when it is open, '
      'then its header has no Pause.', (tester) async {
    final now = DateTime(2026, 11, 6, 15, 12);
    await openAt(
      tester,
      FakeBackend(
        chats: withChats(PauseOneState.atRest, [
          PauseOneState.search.copyWith(
            state: AgentState.stopped,
            stop: AgentStop.exited,
          ),
        ]),
        clock: drawingClock(now),
      ),
      now: now,
      chat: PauseOneState.search.id,
    );

    expect(pauseButton, findsNothing);
  });

  testWidgets(
    'Given Search open, its agent at its terminal and stopped at its own dialog, '
    'when it is open, '
    'then its header has Pause, which waits out its turn.',
    (tester) async {
      final now = DateTime(2026, 11, 6, 15, 12);
      await openAt(
        tester,
        FakeBackend(
          chats: withChats(PauseOneState.atRest, [
            PauseOneState.search.copyWith(
              state: AgentState.stopped,
              stop: AgentStop.ownDialog,
            ),
          ]),
          clock: drawingClock(now),
        ),
        now: now,
        chat: PauseOneState.search.id,
      );

      expect(
        (pauseIn(tester).label, pauseIn(tester).onPressed != null),
        ('Pause Search', true),
      );
    },
  );

  group(
    'Given Search open at rest, whose server accepts a pause once the test lets it, its row never saying pausing, as when the window missed it while cut off and the pause then failed,',
    () {
      final now = DateTime(2026, 11, 6, 15, 12);

      testWidgets(
        'when Pause is clicked, the server accepts it, and the reconnect lists Search at rest, '
        'then Pause shows again.',
        (tester) async {
          final backend = AcceptsLater(
            chats: PauseOneState.atRest,
            clock: drawingClock(now),
          );
          await openAt(
            tester,
            backend,
            now: now,
            chat: PauseOneState.search.id,
          );

          await tester.tap(pauseButton);
          await deliver(tester);
          backend.acceptance.complete();
          await deliver(tester);
          backend.relist(PauseOneState.atRest);
          await deliver(tester);
          await settle(tester);

          expect(
            (pauseIn(tester).label, pauseIn(tester).onPressed != null),
            ('Pause Search', true),
          );
        },
      );

      testWidgets(
        'when Pause is clicked, the reconnect lists Search at rest, and then the server accepts it, '
        'then Pause shows again.',
        (tester) async {
          final backend = AcceptsLater(
            chats: PauseOneState.atRest,
            clock: drawingClock(now),
          );
          await openAt(
            tester,
            backend,
            now: now,
            chat: PauseOneState.search.id,
          );

          await tester.tap(pauseButton);
          await deliver(tester);
          backend.relist(PauseOneState.atRest);
          await deliver(tester);
          backend.acceptance.complete();
          await deliver(tester);
          await settle(tester);

          expect(
            (pauseIn(tester).label, pauseIn(tester).onPressed != null),
            ('Pause Search', true),
          );
        },
      );
    },
  );
}
