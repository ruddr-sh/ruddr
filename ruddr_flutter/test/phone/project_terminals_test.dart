import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/app.dart' show deliver;
import '../support/chat_menu.dart' show menuInSheet, menuOf;
import '../support/chat_terminals.dart' show tabsRead, terminalsSheet;
import '../support/motion.dart';
import '../support/project_terminals.dart';
import 'projects_test.dart' show screenTitle;

// A project's Terminals on the phone (A258; terminal.md, *A chat's own
// terminals*, p8 A): among the project's views on Home, a screen of its
// own over it, the desktop's same list, a row raising its chat's sheet on
// it.

void main() {
  group(
    "Given field_notebook's terminals: Observações's flutter run -d chrome, printed while hidden, and bash, Contagens's team's dart test, ended, and none of Cadernos's, on the phone,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FieldNotebookTerminals.backend([
          FieldNotebookTerminals.flutterRun,
          FieldNotebookTerminals.bash,
          FieldNotebookTerminals.dartTest,
        ]),
      );

      testWidgets(
        'when Home shows field_notebook, '
        'then its views end in Code, then Terminals, dotted (terminal/p8 A).',
        (tester) async {
          await startPhoneOnFieldNotebook(tester, backend);

          expect(viewsRead(tester).skip(4), ['Code', 'Terminals']);
          expect(terminalsViewDotted(tester), isTrue);
        },
      );

      testWidgets('when you tap Terminals, '
          'then its screen reads Terminals over field_notebook.', (
        tester,
      ) async {
        await startPhoneOnFieldNotebook(tester, backend);

        await tester.tap(projectViewNamed('Terminals'));
        await settle(tester);

        expect(screenTitle(tester), ('Terminals', 'field_notebook'));
      });

      testWidgets(
        'when you tap Terminals, '
        "then it lists Observações with flutter run -d chrome and bash, then Contagens with its team's dart test (terminal/p8 A).",
        (tester) async {
          await startPhoneOnFieldNotebook(tester, backend);

          await tester.tap(projectViewNamed('Terminals'));
          await settle(tester);

          expect(
            [for (final row in treeRead(tester)) row.split(' | ').first],
            [
              'Observações',
              'flutter run -d chrome',
              'bash',
              'Contagens',
              'dart test',
            ],
          );
        },
      );

      testWidgets(
        'when you tap Terminals, '
        "then each terminal's row reads what runs and its step, and under its name whether it runs and since when (A258's answer 1).",
        (tester) async {
          await startPhoneOnFieldNotebook(tester, backend);

          await tester.tap(projectViewNamed('Terminals'));
          await settle(tester);

          expect(treeRead(tester), [
            'Observações',
            'flutter run -d chrome | Printed at 14:06 | running · since 13:58',
            'bash | Quiet since 14:02 | running · since 14:02',
            'Contagens',
            'dart test | Ended at 14:01 | ended · 13:55 to 14:01',
          ]);
        },
      );

      testWidgets(
        'when you tap Terminals, '
        "then what stands under bash's name starts where it does, below it, inside its row.",
        (tester) async {
          await startPhoneOnFieldNotebook(tester, backend);

          await tester.tap(projectViewNamed('Terminals'));
          await settle(tester);

          final row = tester.getRect(terminalRowOf('bash'));
          final name = tester.getRect(
            find.descendant(
              of: terminalRowOf('bash'),
              matching: find.text('bash'),
            ),
          );
          final under = tester.getRect(
            find.descendant(
              of: terminalRowOf('bash'),
              matching: find.text('running · since 14:02'),
            ),
          );
          expect(
            (
              aligned: under.left == name.left,
              below: under.top >= name.bottom,
              inside: row.top <= name.top && under.bottom <= row.bottom,
            ),
            (aligned: true, below: true, inside: true),
          );
        },
      );

      testWidgets(
        "when you tap Terminals, then bash's row, "
        "then Observações opens with its terminals' sheet risen on bash (terminal/p8 A).",
        (tester) async {
          await startPhoneOnFieldNotebook(tester, backend);
          await tester.tap(projectViewNamed('Terminals'));
          await settle(tester);

          await tester.tap(terminalRowOf('bash'));
          await deliver(tester);
          await settle(tester);

          expect(terminalsSheet, findsOneWidget);
          expect(tabsRead(tester), ['flutter run -d chrome', 'bash']);
          expect(backend.watchingYours, {'t-bash': 1});
        },
      );

      testWidgets(
        "when you tap Terminals, then long-press Contagens's row, "
        "then its chat's sheet rises, holding what its desktop menu holds (navigation.md, Doors, menus and keys, rule 2; L379).",
        (tester) async {
          await startPhoneOnFieldNotebook(tester, backend);
          await tester.tap(projectViewNamed('Terminals'));
          await settle(tester);

          await tester.longPress(chatRowOf('Contagens'));
          await settle(tester);

          expect(
            (sheet: menuInSheet(tester), items: menuOf(tester)),
            (
              sheet: true,
              items:
                  'New thread, New page, New terminal, Rename, Save as a template…, Start fresh, '
                  'Review its work, Terminal, Pause, —, Archive, Delete…',
            ),
          );
        },
      );
    },
  );

  group(
    "Given field_notebook's terminals, Observações's bash, that the server can't list while hc is unavailable, on the phone,",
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
        'when you tap Terminals, '
        "then \"Couldn't read the terminals\" stands on Ruddr's face where they'd list (loading.md).",
        (tester) async {
          await startPhoneOnFieldNotebook(tester, backend);

          await tester.tap(projectViewNamed('Terminals'));
          await settle(tester);

          expect(
            onTerminalsFace("Couldn't read the terminals"),
            findsOneWidget,
          );
        },
      );
    },
  );
}
