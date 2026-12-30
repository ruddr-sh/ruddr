import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/live_terminal.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart'
    show WaitFace, onItsWayAfter;
import 'package:ruddr_flutter/src/shell/project_terminals.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/shell/time.dart' show Hours;
import 'package:ruddr_flutter/src/widgets/key_layout.dart';

import '../support/app.dart' show deliver;
import '../support/chat_menu.dart' show menuOf, rightClick;
import '../support/chat_terminals.dart' show tabsRead;
import '../support/wait_faces.dart' show faceRead, faceWorks;
import '../support/fixtures.dart';
import '../support/key_layouts.dart' show germanKeyboard;
import '../support/motion.dart';
import '../support/project_terminals.dart';

// A project's Terminals on the desktop (A258; terminal.md, *A chat's own
// terminals*, p8 A; design page 38 v10, section 8's A): a section after
// Code, dotted while one printed hidden, its page the Overview's tree of
// the chats that have terminals, each with its own and its team's under
// it, a row's click opening its chat with the door's panel on it.

/// When [hour]:[minute] is on the project state's day, 14:31 there.
DateTime at(int hour, int minute) {
  final day = ProjectState.drawnAt;
  return DateTime(day.year, day.month, day.day, hour, minute);
}

void main() {
  group(
    "Given field_notebook's terminals: Observações's flutter run -d chrome, printed while hidden, and bash, Contagens's team's dart test, ended, and none of Cadernos's,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FieldNotebookTerminals.backend([
          FieldNotebookTerminals.flutterRun,
          FieldNotebookTerminals.bash,
          FieldNotebookTerminals.dartTest,
        ]),
      );

      testWidgets("when field_notebook's Overview shows, "
          'then its views end in Code, then Terminals (terminal/p8 A).', (
        tester,
      ) async {
        await startOnFieldNotebook(tester, backend);

        expect(viewsRead(tester), [
          'Overview',
          'Decisions',
          'Pages',
          'Notes',
          'Code',
          'Terminals',
        ]);
      });

      testWidgets("when field_notebook's Overview shows, "
          'then its Terminals is dotted (terminal/p8 A).', (tester) async {
        await startOnFieldNotebook(tester, backend);

        expect(terminalsViewDotted(tester), isTrue);
      });

      testWidgets(
        'when you click Terminals, '
        'then its head reads Terminals, then field_notebook · 2 running, 1 ended (terminal/p8 A).',
        (tester) async {
          await startOnFieldNotebook(tester, backend);

          await tester.tap(projectViewNamed('Terminals'));
          await waitOutMotion(tester);

          expect(
            viewReading('field_notebook · 2 running, 1 ended'),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when you click Terminals, '
        "then it lists Observações with flutter run -d chrome and bash, then Contagens with its team's dart test once, no member and not Cadernos (terminal/p8 A).",
        (tester) async {
          await startOnFieldNotebook(tester, backend);

          await tester.tap(projectViewNamed('Terminals'));
          await waitOutMotion(tester);

          expect(treeRead(tester), [
            'Observações',
            'flutter run -d chrome | running | Printed at 14:06 | since 13:58',
            'bash | running | Quiet since 14:02 | since 14:02',
            'Contagens',
            'dart test | ended | Ended at 14:01 | 13:55 to 14:01',
          ]);
        },
      );

      testWidgets('when you click Terminals, '
          "then flutter run -d chrome's row alone is dotted.", (tester) async {
        await startOnFieldNotebook(tester, backend);

        await tester.tap(projectViewNamed('Terminals'));
        await waitOutMotion(tester);

        expect(
          (
            flutterRun: rowDotted(tester, 'flutter run -d chrome'),
            bash: rowDotted(tester, 'bash'),
            dartTest: rowDotted(tester, 'dart test'),
          ),
          (flutterRun: true, bash: false, dartTest: false),
        );
      });

      testWidgets("when you click Terminals, then bash's row, "
          'then Observações opens with its panel on bash (terminal/p8 A).', (
        tester,
      ) async {
        await startOnFieldNotebook(
          tester,
          backend,
          page: ProjectPage.terminals,
        );

        await tester.tap(terminalRowOf('bash'));
        await deliver(tester);
        await waitOutMotion(tester);

        expect(tabsRead(tester), ['flutter run -d chrome', 'bash']);
        expect(backend.watchingYours, {'t-bash': 1});
      });

      testWidgets("when you click Terminals, then flutter run -d chrome's row, "
          "then Terminals' dot fades out a step each frame.", (tester) async {
        await startOnFieldNotebook(
          tester,
          backend,
          page: ProjectPage.terminals,
        );

        await tester.tap(terminalRowOf('flutter run -d chrome'));
        await deliver(tester);
        final fading = await eachFrame(
          tester,
          motionLimit,
          () => drawnOpacityOf(
            tester,
            find.descendant(
              of: terminalsViewDot,
              matching: find.byType(Container),
            ),
          ),
        );

        expect(fading, stepsEachFrameTo(0));
      });

      testWidgets(
        "when Contagens's row in its Terminals is right-clicked, "
        "then its chat's menu opens, as on its Overview's row: New's thread, page and terminal, a line, Rename, Find in this chat, Start fresh, Agent's terminal, Pause…, a line, Archive and Delete… (navigation.md, Doors, menus and keys, rule 2; L379; small-r4/p2 A).",
        (tester) async {
          await startOnFieldNotebook(
            tester,
            backend,
            page: ProjectPage.terminals,
          );

          await rightClick(tester, chatRowOf('Contagens'));
          await waitOutMotion(tester);

          expect(
            menuOf(tester),
            "New: New thread · New page · New terminal, —, Rename, Find in this chat, Start fresh, Agent's terminal, Pause…, —, Archive, Delete…",
          );
        },
      );

      testWidgets(
        "when you click Terminals, and bash's shell then ends at 14:31, "
        "then bash's row reads ended, from 14:02 to 14:31, and the head 1 running, 2 ended.",
        (tester) async {
          await startOnFieldNotebook(
            tester,
            backend,
            page: ProjectPage.terminals,
          );

          backend.changeChatTerminal(
            ChatTerminal(
              address: 't-bash',
              chat: ProjectState.observacoes.id,
              name: 'bash',
              startedAt: at(14, 2),
              running: false,
              endedAt: at(14, 31),
              printedAt: at(14, 2),
            ),
          );
          await deliver(tester);
          await waitOutMotion(tester);

          expect(
            (
              row: treeRead(tester)[2],
              head: viewReading(
                'field_notebook · 1 running, 2 ended',
              ).evaluate().length,
            ),
            (row: 'bash | ended | Ended at 14:31 | 14:02 to 14:31', head: 1),
          );
        },
      );
    },
  );

  group('Given field_notebook with no terminals,', () {
    late FakeBackend backend;

    setUp(() => backend = FieldNotebookTerminals.backend(const []));

    testWidgets('when you click Terminals, '
        "then Ruddr's face rests over No terminals, and where one starts.", (
      tester,
    ) async {
      await startOnFieldNotebook(tester, backend);

      await tester.tap(projectViewNamed('Terminals'));
      await waitOutMotion(tester);

      expect(faceRead(tester, terminalsTree), [
        'No terminals',
        "New terminal in a chat's ⋯, or Ctrl+Shift+`, starts one",
      ]);
      expect(faceWorks(tester, terminalsTree), isFalse);
    });

    testWidgets('when you click Terminals, typing on a German keyboard, '
        'then it names Ctrl+Shift+^ as what starts one.', (tester) async {
      KeyLayout.now.value = germanKeyboard;
      addTearDown(() => KeyLayout.now.value = KeyLayout.unread);
      await startOnFieldNotebook(tester, backend);

      await tester.tap(projectViewNamed('Terminals'));
      await waitOutMotion(tester);

      expect(faceRead(tester, terminalsTree), [
        'No terminals',
        "New terminal in a chat's ⋯, or Ctrl+Shift+^, starts one",
      ]);
    });

    testWidgets('when you click Terminals, '
        'then its head reads field_notebook alone.', (tester) async {
      await startOnFieldNotebook(tester, backend);

      await tester.tap(projectViewNamed('Terminals'));
      await waitOutMotion(tester);

      expect(viewReading('field_notebook'), findsOneWidget);
    });
  });

  group(
    "Given field_notebook's terminals: Observações's flutter run -d chrome, printed while hidden, Observações archived at 14:20, and Contagens's team's dart test, ended,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FieldNotebookTerminals.backend(
          [FieldNotebookTerminals.flutterRun, FieldNotebookTerminals.dartTest],
          chats: [
            for (final chat in ProjectState.chats)
              chat.id == ProjectState.observacoes.id
                  ? chat.copyWith(archivedAt: at(14, 20))
                  : chat,
          ],
        ),
      );

      testWidgets(
        'when you click Terminals, '
        "then it lists Contagens with dart test, then the Archived foot, folded, counting 1 (terminal/p8 A; A258's answer 3).",
        (tester) async {
          await startOnFieldNotebook(tester, backend);

          await tester.tap(projectViewNamed('Terminals'));
          await waitOutMotion(tester);

          expect(treeRead(tester), [
            'Contagens',
            'dart test | ended | Ended at 14:01 | 13:55 to 14:01',
          ]);
          expect(archivedFootRead(tester), (count: 1, open: false));
        },
      );

      testWidgets(
        'when you click Terminals, then its Archived foot, '
        "then Observações opens under it with flutter run -d chrome, dotted (A258's answer 3).",
        (tester) async {
          await startOnFieldNotebook(
            tester,
            backend,
            page: ProjectPage.terminals,
          );

          await tester.tap(terminalsArchivedFoot);
          await waitOutMotion(tester);

          expect(treeRead(tester).sublist(2), [
            'Observações',
            'flutter run -d chrome | running | Printed at 14:06 | since 13:58',
          ]);
          expect(rowDotted(tester, 'flutter run -d chrome'), isTrue);
        },
      );

      testWidgets(
        'when you click Terminals, '
        "then its head counts Observações's too: field_notebook · 1 running, 1 ended (A258's answer 3).",
        (tester) async {
          await startOnFieldNotebook(tester, backend);

          await tester.tap(projectViewNamed('Terminals'));
          await waitOutMotion(tester);

          expect(
            viewReading('field_notebook · 1 running, 1 ended'),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    "Given field_notebook's flutter run -d chrome, Observações's, printing since 14:30,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FieldNotebookTerminals.backend([
          ChatTerminal(
            address: 't-flutter',
            chat: ProjectState.observacoes.id,
            name: 'flutter run -d chrome',
            startedAt: at(13, 58),
            printing: true,
            printedAt: at(14, 30),
          ),
        ]),
      );

      testWidgets('when you click Terminals, '
          'then its row reads running, Printing, since 13:58.', (tester) async {
        await startOnFieldNotebook(tester, backend);

        await tester.tap(projectViewNamed('Terminals'));
        await waitOutMotion(tester);

        expect(treeRead(tester), [
          'Observações',
          'flutter run -d chrome | running | Printing | since 13:58',
        ]);
      });
    },
  );

  group(
    "Given field_notebook's terminals, Observações's bash, on their way from the server,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FieldNotebookTerminals.backend([
          FieldNotebookTerminals.bash,
        ]),
      );

      testWidgets(
        "when you click Terminals and they're still on their way a moment later, "
        "then Ruddr's face stands where they'll list, with no line that there are none (loading.md).",
        (tester) async {
          // In the test's own time, so that its frames can let them come.
          backend.projectTerminalsWait.add(Completer<void>().future);
          await startOnFieldNotebook(tester, backend);

          await tester.tap(projectViewNamed('Terminals'));

          await tester.pump();
          await tester.pump(onItsWayAfter);
          await waitOutMotion(tester);

          expect(
            (
              face: terminalsFace.evaluate().length,
              none: onTerminalsFace('No terminals').evaluate().length,
            ),
            (face: 1, none: 0),
          );
        },
      );

      testWidgets('when you click Terminals, they come a moment later, '
          'then they list in place of the face.', (tester) async {
        // In the test's own time, so that its frames can let them come.
        final listed = Completer<void>();
        backend.projectTerminalsWait.add(listed.future);
        await startOnFieldNotebook(tester, backend);
        await tester.tap(projectViewNamed('Terminals'));
        await tester.pump();
        await tester.pump(onItsWayAfter);
        await waitOutMotion(tester);

        listed.complete();
        await deliver(tester);
        await waitOutMotion(tester);

        expect(terminalsFace, findsNothing);
        expect(treeRead(tester), [
          'Observações',
          'bash | running | Quiet since 14:02 | since 14:02',
        ]);
      });
    },
  );

  group(
    "Given field_notebook's terminals, Observações's bash, that the server can't list while hc is unavailable,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend =
            FieldNotebookTerminals.backend([FieldNotebookTerminals.bash])
              ..projectTerminalsFailure = const Refused(
                'hc is unavailable',
                passes: true,
              ),
      );

      testWidgets(
        'when you click Terminals, '
        "then Ruddr's face stands still where they'd list, over \"Couldn't read the terminals\", and why under that (loading.md).",
        (tester) async {
          await startOnFieldNotebook(tester, backend);

          await tester.tap(projectViewNamed('Terminals'));
          await waitOutMotion(tester);

          expect(
            (
              working: tester
                  .widget<WaitFace>(
                    find.descendant(
                      of: terminalsFace,
                      matching: find.byType(WaitFace),
                    ),
                  )
                  .working,
              why:
                  tester.getTopLeft(onTerminalsFace('hc is unavailable')).dy >=
                  tester
                      .getBottomLeft(
                        onTerminalsFace("Couldn't read the terminals"),
                      )
                      .dy,
            ),
            (working: false, why: true),
          );
        },
      );

      testWidgets(
        'when you click Terminals, the server lists them again, and "Couldn\'t read the terminals" is clicked, '
        'then bash lists under Observações, and no face stands.',
        (tester) async {
          await startOnFieldNotebook(tester, backend);
          await tester.tap(projectViewNamed('Terminals'));
          await waitOutMotion(tester);

          backend.projectTerminalsFailure = null;
          await tester.tap(onTerminalsFace("Couldn't read the terminals"));
          await deliver(tester);
          await waitOutMotion(tester);

          expect(terminalsFace, findsNothing);
          expect(treeRead(tester), [
            'Observações',
            'bash | running | Quiet since 14:02 | since 14:02',
          ]);
        },
      );
    },
  );

  test('Given bash, started at 14:02 and never printed, at 14:31, '
      'when its row\'s step is read, '
      'then it reads Quiet since 14:02.', () {
    final step = terminalStep(
      ChatTerminal(
        address: 't-bash',
        chat: ProjectState.observacoes.id,
        name: 'bash',
        startedAt: at(14, 2),
      ),
      at(14, 31),
      Hours.twentyFour,
    );

    expect(step, 'Quiet since 14:02');
  });

  test('Given dart test, from 13:55 to 14:01 yesterday, at 14:31, '
      'when its row\'s step and since when are read, '
      'then they read Ended yesterday, and yesterday to yesterday.', () {
    final yesterday = at(13, 55).subtract(const Duration(days: 1));
    final terminal = ChatTerminal(
      address: 't-dart',
      chat: ProjectState.contagens.id,
      name: 'dart test',
      startedAt: yesterday,
      running: false,
      endedAt: yesterday.add(const Duration(minutes: 6)),
    );

    expect(
      (
        step: terminalStep(terminal, at(14, 31), Hours.twentyFour),
        since: terminalSince(terminal, at(14, 31), Hours.twentyFour),
      ),
      (step: 'Ended yesterday', since: 'yesterday to yesterday'),
    );
  });
}
