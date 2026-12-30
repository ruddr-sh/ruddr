import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/live_terminal.dart';
import 'package:ruddr_flutter/src/model/routine.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_menu.dart';
import 'package:ruddr_flutter/src/shell/composer.dart' show Composer;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/reopen.dart'
    show reopenArgs, startViewOf;
import 'package:ruddr_flutter/src/shell/side_panel.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart' show BubbleView;

import '../support/app.dart';
import '../support/chat_menu.dart' show inMenuToast;
import '../support/chat_terminals.dart' show terminalsDoor;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/no_project_fixtures.dart';
import '../support/pages.dart' show doorTipOf;
import '../support/routines.dart';
import '../support/system.dart' show setReducedMotion;

// A chat's routines on the desktop (A477; routines.md, *In its chat*; design
// page 117 v2, `#chat`): a clock after the chat's other doors, the side
// panel with their list or one opened, its switch, Edit and Delete, and
// their lines in the thread. The rows' day is Friday 6 November 2026.

/// The routine that writes the week's posts, on Sundays at 10:00.
final _posts = Routine(
  id: const RoutineId(1),
  chat: ChatState.search.id,
  name: "The week's posts",
  instructions: "Write the week's posts, Monday to Friday.",
  runs: 'Sundays at 10:00',
  nextAt: DateTime(2026, 11, 8, 10),
);

/// The same, which starts its chat fresh at each run.
final _freshPosts = Routine(
  id: _posts.id,
  chat: _posts.chat,
  name: _posts.name,
  instructions: _posts.instructions,
  runs: _posts.runs,
  nextAt: _posts.nextAt,
  startsFresh: true,
);

/// The same, as a device reads it whose clock stands three hours behind the
/// PC's.
final _postsFromAfar = Routine(
  id: _posts.id,
  chat: _posts.chat,
  name: _posts.name,
  instructions: _posts.instructions,
  runs: _posts.runs,
  clockOffset: _posts.nextAt!.timeZoneOffset + const Duration(hours: 3),
  nextAt: _posts.nextAt,
);

/// One its agent named with a sentence, as long as a name can be.
final _longNamed = Routine(
  id: const RoutineId(3),
  chat: ChatState.search.id,
  name:
      'Sum up what each open request waits for by its author and who reads it next',
  instructions: 'Read each open request, and say who it waits for.',
  runs: 'Weekdays at 09:00',
  nextAt: DateTime(2026, 11, 9, 9),
);

/// The routine that counts the week's visits, on Fridays at 18:00, off.
final _visits = Routine(
  id: const RoutineId(2),
  chat: ChatState.search.id,
  name: 'Stars and visits',
  instructions: 'Count the stars and the visits since last Friday.',
  runs: 'Fridays at 18:00',
  active: false,
);

void main() {
  group('Given Search with no routine and a terminal of yours,', () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(chats: ChatState.chats)
        ..addChatTerminal(
          ChatTerminal(
            address: 't-run',
            chat: ChatState.search.id,
            name: 'flutter run',
            startedAt: DateTime(2026, 11, 6, 13, 58),
          ),
        );
    });

    testWidgets('when Search shows, '
        'then its head has no clock (schedules/p2 A).', (tester) async {
      await startOnRoutines(tester, backend, chat: ChatState.search.id);

      expect(routinesDoor, findsNothing);
    });

    testWidgets(
      'when its agent sets its first routine, '
      'then a clock named Routines stands after Terminals, before ⋯ (schedules/p2 A).',
      (tester) async {
        await startOnRoutines(tester, backend, chat: ChatState.search.id);

        backend.tellRoutine(_posts);
        await letRoutines(tester);

        expect(doorTipOf(PanelKind.routines, 'Routines'), findsOneWidget);
        expect(
          tester.getRect(routinesDoor).left,
          greaterThanOrEqualTo(tester.getRect(terminalsDoor).right),
        );
        expect(
          tester.getRect(routinesDoor).right,
          lessThan(tester.getRect(find.byType(ChatMenuButton)).left),
        );
      },
    );
  });

  group("Given Search with one routine, The week's posts,", () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(chats: ChatState.chats, routines: [_posts]);
    });

    testWidgets(
      'when you click its clock, '
      'then the side panel opens on the routine itself, with no ‹ (schedules/p2 A).',
      (tester) async {
        await startOnRoutines(tester, backend, chat: ChatState.search.id);

        await openRoutines(tester);

        expect(headNamed("The week's posts"), findsOneWidget);
        expect(textsIn(tester, routineOpened), [
          'Active',
          'Runs',
          'Sundays at 10:00',
          'Next run',
          '8 November, 10:00',
          'Instructions',
          "Write the week's posts, Monday to Friday.",
          'Delete',
          'Edit',
        ]);
        expect(backToRoutines, findsNothing);
      },
    );

    testWidgets('when you click its clock twice, '
        'then the side panel closes (A793).', (tester) async {
      await startOnRoutines(tester, backend, chat: ChatState.search.id);

      await openRoutines(tester);
      await openRoutines(tester);

      expect(find.byType(SidePanelView), findsNothing);
    });

    testWidgets('when its agent sets another while it shows, '
        'then it goes on showing, and ‹ stands before its name.', (
      tester,
    ) async {
      await startOnRoutines(tester, backend, chat: ChatState.search.id);
      await openRoutines(tester);

      backend.tellRoutine(_visits);
      await letRoutines(tester);

      expect(routineOpened, findsOneWidget);
      expect(headNamed("The week's posts"), findsOneWidget);
      expect(backToRoutines, findsOneWidget);
    });

    testWidgets(
      'when its agent changes its times and its instructions while it shows, '
      'then it reads the new ones in place.',
      (tester) async {
        await startOnRoutines(tester, backend, chat: ChatState.search.id);
        await openRoutines(tester);

        backend.tellRoutine(
          Routine(
            id: _posts.id,
            chat: _posts.chat,
            name: _posts.name,
            instructions: 'Write two posts, for Tuesday and Thursday.',
            runs: 'Every day at 08:00',
            nextAt: DateTime(2026, 11, 7, 8),
          ),
        );
        await letRoutines(tester);

        expect(textsIn(tester, routineOpened).sublist(1, 7), [
          'Runs',
          'Every day at 08:00',
          'Next run',
          'Tomorrow, 08:00',
          'Instructions',
          'Write two posts, for Tuesday and Thursday.',
        ]);
      },
    );

    testWidgets('when its agent has it start fresh while it shows, '
        'then its Runs line says so after its time (schedules/p2 A).', (
      tester,
    ) async {
      await startOnRoutines(tester, backend, chat: ChatState.search.id);
      await openRoutines(tester);

      backend.tellRoutine(_freshPosts);
      await letRoutines(tester);

      expect(textsIn(tester, routineOpened).sublist(1, 5), [
        'Runs',
        'Sundays at 10:00, starts fresh',
        'Next run',
        '8 November, 10:00',
      ]);
    });

    testWidgets(
      "when the PC's clock turns out three hours ahead of this device's, "
      "then its Runs line says whose time it is, over its next run in this one's (L700).",
      (tester) async {
        await startOnRoutines(tester, backend, chat: ChatState.search.id);
        await openRoutines(tester);

        backend.tellRoutine(_postsFromAfar);
        await letRoutines(tester);

        expect(textsIn(tester, routineOpened).sublist(1, 5), [
          'Runs',
          "Sundays at 10:00, your PC's time",
          'Next run',
          '8 November, 10:00',
        ]);
      },
    );

    testWidgets('when its agent drops it while it shows, '
        'then the side panel closes, and the clock goes.', (tester) async {
      await startOnRoutines(tester, backend, chat: ChatState.search.id);
      await openRoutines(tester);

      backend.dropRoutine(_posts.id);
      await letRoutines(tester);

      expect(find.byType(SidePanelView), findsNothing);
      expect(routinesDoor, findsNothing);
    });

    testWidgets('when you press Escape while it shows, '
        'then the side panel closes.', (tester) async {
      await startOnRoutines(tester, backend, chat: ChatState.search.id);
      await openRoutines(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await letRoutines(tester);

      expect(find.byType(SidePanelView), findsNothing);
    });
  });

  group(
    "Given Search with one routine, The week's posts, which starts fresh at each run,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(chats: ChatState.chats, routines: [_freshPosts]);
      });

      testWidgets('when you click its clock, '
          'then its Runs line says so after its time (schedules/p2 A).', (
        tester,
      ) async {
        await startOnRoutines(tester, backend, chat: ChatState.search.id);

        await openRoutines(tester);

        expect(textsIn(tester, routineOpened).sublist(1, 5), [
          'Runs',
          'Sundays at 10:00, starts fresh',
          'Next run',
          '8 November, 10:00',
        ]);
      });

      testWidgets(
        'when its agent has it go on from its last run while it shows, '
        'then its Runs line says its time alone.',
        (tester) async {
          await startOnRoutines(tester, backend, chat: ChatState.search.id);
          await openRoutines(tester);

          backend.tellRoutine(_posts);
          await letRoutines(tester);

          expect(textsIn(tester, routineOpened).sublist(1, 3), [
            'Runs',
            'Sundays at 10:00',
          ]);
        },
      );

      testWidgets('when you turn it off before the server answers, '
          'then its Runs line still says that it starts fresh.', (
        tester,
      ) async {
        await startOnRoutines(tester, backend, chat: ChatState.search.id);
        await openRoutines(tester);
        _held(backend);

        await tester.tap(switchOf("The week's posts"));
        await tester.pump();

        expect(textsIn(tester, routineOpened).sublist(1, 5), [
          'Runs',
          'Sundays at 10:00, starts fresh',
          'Next run',
          'off',
        ]);
      });

      testWidgets('when its agent sets another and you go back to the list, '
          'then its row there says its time and its next run alone.', (
        tester,
      ) async {
        await startOnRoutines(tester, backend, chat: ChatState.search.id);
        await openRoutines(tester);
        backend.tellRoutine(_visits);
        await letRoutines(tester);

        await clickRoutines(tester, backToRoutines);

        expect(textsIn(tester, routinesList).sublist(0, 2), [
          "The week's posts",
          'Sundays at 10:00, next on 8 November',
        ]);
      });
    },
  );

  testWidgets(
    'Given Search with one routine that starts fresh, at times Ruddr has no words for, '
    'when you click its clock, '
    'then its Runs line says that it starts fresh alone.',
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.chats,
        routines: [
          Routine(
            id: const RoutineId(4),
            chat: ChatState.search.id,
            name: 'The queue',
            instructions: 'Read what waits in the queue.',
            nextAt: DateTime(2026, 11, 7, 9, 20),
            startsFresh: true,
          ),
        ],
      );
      await startOnRoutines(tester, backend, chat: ChatState.search.id);

      await openRoutines(tester);

      expect(textsIn(tester, routineOpened).sublist(1, 5), [
        'Runs',
        'Starts fresh',
        'Next run',
        'Tomorrow, 09:20',
      ]);
    },
  );

  testWidgets(
    'Given Search with one routine that goes on from its last run, at times Ruddr has no words for, '
    'when you click its clock, '
    'then it has no Runs line, and its next run alone says when.',
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.chats,
        routines: [
          Routine(
            id: const RoutineId(4),
            chat: ChatState.search.id,
            name: 'The queue',
            instructions: 'Read what waits in the queue.',
            nextAt: DateTime(2026, 11, 7, 9, 20),
          ),
        ],
      );
      await startOnRoutines(tester, backend, chat: ChatState.search.id);

      await openRoutines(tester);

      expect(textsIn(tester, routineOpened).sublist(0, 3), [
        'Active',
        'Next run',
        'Tomorrow, 09:20',
      ]);
    },
  );

  group(
    'Given Search with a routine named Sum up what each open request waits for by its author and who reads it next,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(chats: ChatState.chats, routines: [_longNamed]);
      });

      testWidgets(
        'when you click its clock, '
        "then its name is cut before the panel's buttons, which stand where they do over a short one.",
        (tester) async {
          await startOnRoutines(tester, backend, chat: ChatState.search.id);

          await openRoutines(tester);

          final name = tester.getRect(headNamed(_longNamed.name));
          final expand = tester.getRect(panelButton('Expand'));
          final close = tester.getRect(panelButton('Close the panel'));
          final panel = tester.getRect(find.byType(SidePanelView));
          expect(
            (
              apart: name.right <= expand.left,
              inside: close.right < panel.right,
              reached: panelButton(
                'Close the panel',
              ).hitTestable().evaluate().length,
            ),
            (apart: true, inside: true, reached: 1),
          );
        },
      );

      testWidgets(
        'when its agent sets another while it shows, '
        "then ‹ comes before its name, still cut before the panel's buttons.",
        (tester) async {
          await startOnRoutines(tester, backend, chat: ChatState.search.id);
          await openRoutines(tester);
          final close = tester.getRect(panelButton('Close the panel'));

          backend.tellRoutine(_visits);
          await letRoutines(tester);

          expect(
            (
              back: backToRoutines.evaluate().length,
              apart:
                  tester.getRect(headNamed(_longNamed.name)).right <=
                  tester.getRect(panelButton('Expand')).left,
              close: tester.getRect(panelButton('Close the panel')),
            ),
            (back: 1, apart: true, close: close),
          );
        },
      );
    },
  );

  group("Given Search with The week's posts, and Stars and visits off,", () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(
        chats: ChatState.chats,
        routines: [_posts, _visits],
      );
    });

    testWidgets(
      'when you click its clock, '
      'then each stands with when it runs and its next run, the one that is off saying so (schedules/p2 A).',
      (tester) async {
        await startOnRoutines(tester, backend, chat: ChatState.search.id);

        await openRoutines(tester);

        expect(headNamed('Routines'), findsOneWidget);
        expect(textsIn(tester, routinesList), [
          "The week's posts",
          'Sundays at 10:00, next on 8 November',
          'Stars and visits',
          'Fridays at 18:00, off',
        ]);
        expect(
          (isOn(tester, "The week's posts"), isOn(tester, 'Stars and visits')),
          (true, false),
        );
      },
    );

    testWidgets('when you click one in the list, '
        'then it opens in the panel, ‹ before its name (schedules/p2 A).', (
      tester,
    ) async {
      await startOnRoutines(tester, backend, chat: ChatState.search.id);
      await openRoutines(tester);

      await clickRoutines(tester, routineNamed('Stars and visits'));

      expect(headNamed('Stars and visits'), findsOneWidget);
      expect(backToRoutines, findsOneWidget);
      expect(textsIn(tester, routineOpened).sublist(0, 5), [
        'Active',
        'Runs',
        'Fridays at 18:00',
        'Next run',
        'off',
      ]);
    });

    testWidgets('when you click one, then its clock, '
        'then the list shows again.', (tester) async {
      await startOnRoutines(tester, backend, chat: ChatState.search.id);
      await openRoutines(tester);
      await clickRoutines(tester, routineNamed('Stars and visits'));

      await openRoutines(tester);

      expect(headNamed('Routines'), findsOneWidget);
      expect(routinesList, findsOneWidget);
      expect(routineOpened, findsNothing);
    });

    testWidgets('when you click one, then its clock twice, '
        'then the side panel closes (A793).', (tester) async {
      await startOnRoutines(tester, backend, chat: ChatState.search.id);
      await openRoutines(tester);
      await clickRoutines(tester, routineNamed('Stars and visits'));

      await openRoutines(tester);
      await openRoutines(tester);

      expect(find.byType(SidePanelView), findsNothing);
    });

    testWidgets('when you click one, then ‹, '
        'then the list shows again.', (tester) async {
      await startOnRoutines(tester, backend, chat: ChatState.search.id);
      await openRoutines(tester);
      await clickRoutines(tester, routineNamed('Stars and visits'));

      await clickRoutines(tester, backToRoutines);

      expect(headNamed('Routines'), findsOneWidget);
      expect(routinesList, findsOneWidget);
      expect(routineOpened, findsNothing);
    });

    testWidgets('when you click one, then press Escape, '
        'then the list shows again.', (tester) async {
      await startOnRoutines(tester, backend, chat: ChatState.search.id);
      await openRoutines(tester);
      await clickRoutines(tester, routineNamed('Stars and visits'));

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await letRoutines(tester);

      expect(headNamed('Routines'), findsOneWidget);
      expect(routinesList, findsOneWidget);
    });

    testWidgets(
      "when you turn The week's posts off before the server answers, "
      'then it says off at once, in its place in the list (schedules/p2 A).',
      (tester) async {
        await startOnRoutines(tester, backend, chat: ChatState.search.id);
        await openRoutines(tester);
        final answer = _held(backend);

        await tester.tap(switchOf("The week's posts"));
        await tester.pump();

        expect(textsIn(tester, routinesList), [
          "The week's posts",
          'Sundays at 10:00, off',
          'Stars and visits',
          'Fridays at 18:00, off',
        ]);
        expect(isOn(tester, "The week's posts"), isFalse);
        expect(answer.isCompleted, isFalse);
      },
    );

    testWidgets(
      'when you turn Stars and visits on, which the server has run next on Friday, '
      'then its row says that run.',
      (tester) async {
        backend.routineNextRuns[_visits.id] = DateTime(2026, 11, 13, 18);
        await startOnRoutines(tester, backend, chat: ChatState.search.id);
        await openRoutines(tester);

        await clickRoutines(tester, switchOf('Stars and visits'));

        expect(
          textsIn(tester, routinesList).last,
          'Fridays at 18:00, next on 13 November',
        );
        expect(isOn(tester, 'Stars and visits'), isTrue);
      },
    );

    testWidgets("when the server refuses to turn The week's posts off, "
        'then its switch goes back on, and a toast says why.', (tester) async {
      await startOnRoutines(tester, backend, chat: ChatState.search.id);
      await openRoutines(tester);
      backend.routineRefusal = const Refused('Its chat is being moved.');

      await clickRoutines(tester, switchOf("The week's posts"));
      final reported = tester.takeException();

      expect(reported, isA<Refused>());
      expect(isOn(tester, "The week's posts"), isTrue);
      expect(
        inMenuToast(find.textContaining('Its chat is being moved.')),
        findsOneWidget,
      );
    });

    testWidgets("when The week's posts goes off on your phone while it shows, "
        'then its row here says so.', (tester) async {
      await startOnRoutines(tester, backend, chat: ChatState.search.id);
      await openRoutines(tester);

      await backend.setRoutineActive(_posts.id, active: false);
      await letRoutines(tester);

      expect(textsIn(tester, routinesList)[1], 'Sundays at 10:00, off');
    });

    testWidgets(
      "when you open The week's posts and click Delete, "
      'then the list has the other alone, opened, and the toast names it with Undo (schedules/p2 A).',
      (tester) async {
        await startOnRoutines(tester, backend, chat: ChatState.search.id);
        await openRoutines(tester);
        await clickRoutines(tester, routineNamed("The week's posts"));

        await clickRoutines(tester, routineButton('Delete'));

        expect(headNamed('Stars and visits'), findsOneWidget);
        expect(inMenuToast(find.text('Routine deleted')), findsOneWidget);
        expect(inMenuToast(find.text("The week's posts")), findsOneWidget);
        expect(inMenuToast(find.text('Undo')), findsOneWidget);
      },
    );

    testWidgets("when you delete The week's posts, then click Undo, "
        'then it is back in the list as it was.', (tester) async {
      await startOnRoutines(tester, backend, chat: ChatState.search.id);
      await openRoutines(tester);
      await clickRoutines(tester, routineNamed("The week's posts"));
      await clickRoutines(tester, routineButton('Delete'));

      await clickRoutines(tester, inMenuToast(find.text('Undo')));
      await clickRoutines(tester, backToRoutines);

      expect(textsIn(tester, routinesList).sublist(0, 2), [
        "The week's posts",
        'Sundays at 10:00, next on 8 November',
      ]);
    });

    testWidgets(
      "when you delete The week's posts and click Undo before the server took the Delete, "
      'then it is back once the server has.',
      (tester) async {
        await startOnRoutines(tester, backend, chat: ChatState.search.id);
        await openRoutines(tester);
        await clickRoutines(tester, routineNamed("The week's posts"));
        final answer = _held(backend);
        await clickRoutines(tester, routineButton('Delete'));

        await clickRoutines(tester, inMenuToast(find.text('Undo')));
        answer.complete();
        await letRoutines(tester);
        await clickRoutines(tester, backToRoutines);

        expect(routineNamed("The week's posts"), findsOneWidget);
      },
    );

    testWidgets("when the server refuses to delete The week's posts, "
        'then it is back in the list, and the toast says why.', (tester) async {
      await startOnRoutines(tester, backend, chat: ChatState.search.id);
      await openRoutines(tester);
      await clickRoutines(tester, routineNamed("The week's posts"));
      backend.routineRefusal = const Refused('Its chat is being moved.');

      await clickRoutines(tester, routineButton('Delete'));
      final reported = tester.takeException();
      await clickRoutines(tester, backToRoutines);

      expect(reported, isA<Refused>());
      expect(routineNamed("The week's posts"), findsOneWidget);
      expect(
        inMenuToast(find.textContaining('Its chat is being moved.')),
        findsOneWidget,
      );
    });
  });

  group("Given Search's The week's posts opened,", () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(chats: ChatState.chats, routines: [_posts]);
    });

    testWidgets(
      'when you click Edit, '
      "then your message to its agent starts in Search's box, the cursor after it (schedules/p2 A).",
      (tester) async {
        await startOnRoutines(tester, backend, chat: ChatState.search.id);
        await openRoutines(tester);

        await clickRoutines(tester, routineButton('Edit'));

        const lead = "Change your routine “The week's posts”: ";
        expect(
          boxValue(tester),
          const TextEditingValue(
            text: lead,
            selection: TextSelection.collapsed(offset: lead.length),
          ),
        );
        expect(
          tester.widget<EditableText>(composerField).focusNode.hasFocus,
          isTrue,
        );
      },
    );

    testWidgets(
      'when you click Expand, then Edit, '
      'then the panel is back beside Search, and the message starts in its box, in your reach.',
      (tester) async {
        await startOnRoutines(tester, backend, chat: ChatState.search.id);
        await openRoutines(tester);
        await clickRoutines(tester, panelButton('Expand'));

        await clickRoutines(tester, routineButton('Edit'));

        expect(
          (
            box: find.byType(Composer).hitTestable().evaluate().length,
            says: boxValue(tester).text,
            opened: routineOpened.evaluate().length,
            beside:
                tester.getRect(find.byType(Composer)).right <=
                tester.getRect(find.byType(SidePanelView)).left,
          ),
          (
            box: 1,
            says: "Change your routine “The week's posts”: ",
            opened: 1,
            beside: true,
          ),
        );
      },
    );

    testWidgets('when you click Edit over words you had written in the box, '
        'then they stay, and the message starts under them (schedules/p2 A).', (
      tester,
    ) async {
      await startOnRoutines(tester, backend, chat: ChatState.search.id);
      await openRoutines(tester);
      await writeInComposer(tester, 'Look at the narrow layout too');

      await clickRoutines(tester, routineButton('Edit'));

      const text =
          'Look at the narrow layout too\n\n'
          "Change your routine “The week's posts”: ";
      expect(
        boxValue(tester),
        const TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        ),
      );
    });

    testWidgets('when you click Edit twice, '
        'then the message starts once.', (tester) async {
      await startOnRoutines(tester, backend, chat: ChatState.search.id);
      await openRoutines(tester);
      await clickRoutines(tester, routineButton('Edit'));

      await clickRoutines(tester, routineButton('Edit'));

      expect(boxValue(tester).text, "Change your routine “The week's posts”: ");
    });
  });

  group(
    "Given Search's thread, where its agent set The week's posts and changed it, and you turned it off and on,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: ChatState.chats,
          routines: [_posts, _visits],
          threads: {
            ChatState.search.id: [
              RoutineLine(
                id: 'r1',
                at: DateTime(2026, 11, 2, 9),
                step: RoutineStep.set,
                name: "The week's posts",
                runs: 'Sundays at 09:00',
              ),
              RoutineLine(
                id: 'r2',
                at: DateTime(2026, 11, 2, 9, 5),
                step: RoutineStep.changed,
                name: "The week's posts",
                runs: 'Sundays at 10:00',
              ),
              RoutineLine(
                id: 'r3',
                at: DateTime(2026, 11, 3, 9),
                step: RoutineStep.off,
                name: "The week's posts",
                yours: true,
              ),
              RoutineLine(
                id: 'r4',
                at: DateTime(2026, 11, 3, 10),
                step: RoutineStep.on,
                name: "The week's posts",
                runs: 'Sundays at 10:00',
                yours: true,
              ),
              RoutineLine(
                id: 'r5',
                at: DateTime(2026, 11, 4, 10),
                step: RoutineStep.deleted,
                name: 'Old captures',
              ),
            ],
          },
        );
      });

      testWidgets(
        'when Search shows, '
        'then each step is a line of its own, saying whose it was where it was yours (schedules/p2 A).',
        (tester) async {
          await startOnRoutines(tester, backend, chat: ChatState.search.id);

          expect(routineLinesDown(tester), [
            "Set a routine · The week's posts, Sundays at 09:00",
            "Changed a routine · The week's posts, Sundays at 10:00",
            "You turned a routine off · The week's posts",
            "You turned a routine on · The week's posts, Sundays at 10:00",
            'Deleted a routine · Old captures',
          ]);
        },
      );

      testWidgets("when you click the line that set The week's posts, "
          'then the side panel opens on it (schedules/p2 A).', (tester) async {
        await startOnRoutines(tester, backend, chat: ChatState.search.id);

        await clickRoutines(
          tester,
          routineLine("Set a routine · The week's posts, Sundays at 09:00"),
        );

        expect(headNamed("The week's posts"), findsOneWidget);
        expect(routineOpened, findsOneWidget);
      });

      testWidgets('when you click the line of Old captures, which is gone, '
          'then nothing opens.', (tester) async {
        await startOnRoutines(tester, backend, chat: ChatState.search.id);

        await clickRoutines(
          tester,
          routineLine('Deleted a routine · Old captures'),
        );

        expect(find.byType(SidePanelView), findsNothing);
      });
    },
  );

  group(
    "Given Search's thread, where The week's posts ran on Sunday at 10:00 after your message, and its agent answered at 10:15,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: ChatState.chats,
          routines: [_posts, _visits],
          threads: {
            ChatState.search.id: [
              YourMessage(
                id: 'y1',
                at: DateTime(2026, 10, 30, 16, 31),
                text: 'Good. Leave the post about it for next week.',
              ),
              RoutineRun(
                id: 'r1',
                at: DateTime(2026, 11, 1, 10),
                name: "The week's posts",
              ),
              AgentMessage(
                id: 'a1',
                at: DateTime(2026, 11, 1, 10, 15),
                text: "The week's posts are ready to read.",
              ),
            ],
          },
        );
      });

      testWidgets(
        'when Search shows, '
        'then the run opens its turn with its time and its name, never as your message (schedules/p2 A).',
        (tester) async {
          await startOnRoutines(tester, backend, chat: ChatState.search.id);

          expect(textsIn(tester, routineLines), [
            "Sunday 10:00 · The week's posts",
          ]);
          expect(
            find.descendant(
              of: find.byType(BubbleView),
              matching: find.textContaining('Sunday 10:00'),
            ),
            findsNothing,
          );
        },
      );

      testWidgets("when Search shows, "
          "then its agent's words after the run are its reply.", (
        tester,
      ) async {
        await startOnRoutines(tester, backend, chat: ChatState.search.id);

        expect(
          find.ancestor(
            of: find.text("The week's posts are ready to read."),
            matching: find.byType(BubbleView),
          ),
          findsOneWidget,
        );
      });

      testWidgets("when you click the run's line, "
          'then the side panel opens on its routine (schedules/p2 A).', (
        tester,
      ) async {
        await startOnRoutines(tester, backend, chat: ChatState.search.id);

        await clickRoutines(tester, routineLines);

        expect(headNamed("The week's posts"), findsOneWidget);
        expect(routineOpened, findsOneWidget);
      });
    },
  );

  testWidgets(
    "Given The week's posts, due on Sunday at 10:00 while your PC was off, "
    'when it ran on Monday at 08:12 and Search shows, '
    'then its line says when it was due (schedules/p2 A).',
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.chats,
        routines: [_posts],
        threads: {
          ChatState.search.id: [
            RoutineRun(
              id: 'r1',
              at: DateTime(2026, 11, 2, 8, 12),
              name: "The week's posts",
              dueAt: DateTime(2026, 11, 1, 10),
            ),
          ],
        },
      );

      await startOnRoutines(tester, backend, chat: ChatState.search.id);

      expect(textsIn(tester, routineLines), [
        "Monday 08:12 · The week's posts, due Sunday 10:00",
      ]);
    },
  );

  testWidgets('Given a chat in no project with a routine, '
      'when you click its clock, '
      'then the side panel opens on the routine.', (tester) async {
    final backend = FakeBackend(
      chats: [NoProject.tripPlans, ...ChatState.chats],
      routines: [
        Routine(
          id: const RoutineId(3),
          chat: NoProject.tripPlans.id,
          name: 'Morning mail',
          instructions: 'Sum up what came overnight.',
          runs: 'Every day at 08:00',
          nextAt: DateTime(2026, 11, 7, 8),
        ),
      ],
    );
    await startOnRoutines(tester, backend, chat: NoProject.tripPlans.id);

    await openRoutines(tester);

    expect(headNamed('Morning mail'), findsOneWidget);
    expect(routineOpened, findsOneWidget);
  });

  testWidgets(
    'Given reduced motion, and Search with two routines in their list, '
    'when you click one, '
    'then it stands alone in the next frame, with nothing moving (motion.md, Side panel).',
    (tester) async {
      setReducedMotion(tester);
      await startOnRoutines(
        tester,
        FakeBackend(chats: ChatState.chats, routines: [_posts, _visits]),
        chat: ChatState.search.id,
      );
      await openRoutines(tester);

      await tester.tap(routineNamed('Stars and visits'));
      await deliver(tester);

      expect(routineOpened, findsOneWidget);
      expect(routinesList, findsNothing);
      expect(tester.hasRunningAnimations, isFalse);
    },
  );

  testWidgets(
    'Given Search with two routines in their list, '
    'when you click one and its opening is half over, '
    'then it fades in over the list as it fades out (motion.md, Side panel).',
    (tester) async {
      await startOnRoutines(
        tester,
        FakeBackend(chats: ChatState.chats, routines: [_posts, _visits]),
        chat: ChatState.search.id,
      );
      await openRoutines(tester);

      await tester.tap(routineNamed('Stars and visits'));
      await tester.pump();
      await tester.pump(midMotion);

      expect(
        [opacityOf(tester, routineOpened), opacityOf(tester, routinesList)],
        [inExclusiveRange(0, 1), inExclusiveRange(0, 1)],
      );
    },
  );

  test("Given Search's side panel expanded on its routine Stars and visits, "
      'when the window reopens after a restart, '
      'then Search comes back on that routine, as wide.', () {
    final search = ChatState.search.id;
    final panel = SidePanel(
      kind: PanelKind.routines,
      routines: (of: search, name: 'Stars and visits'),
      expanded: true,
    );

    final reopened = startViewOf(reopenArgs(chat: search, panel: panel));

    final shown = reopened.panels[search as Object?];
    expect(
      (
        chat: shown?.routinesShown,
        routine: shown?.routines?.name,
        expanded: shown?.expanded,
      ),
      (chat: search, routine: 'Stars and visits', expanded: true),
    );
  });
}

/// Holds the next call [backend] takes of a routine's switch, Delete or
/// Undo, for as long as the test runs or until it completes, made in the
/// test's own zone, where its frames run.
Completer<void> _held(FakeBackend backend) {
  final held = Completer<void>();
  addTearDown(() => held.isCompleted ? null : held.complete());
  backend.routineWaits.add(held.future);
  return held;
}
