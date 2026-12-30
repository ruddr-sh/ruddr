import 'package:flutter/material.dart' show TextField;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/new_project_fixtures.dart';
import '../support/templates.dart';
import '../support/typed_folder.dart';
import 'new_project_test.dart'
    show nameField, pathField, pathIn, press, typePath;

// The folder you type in New project's Another folder… is the one Create the
// project takes (L697): never one there it only begins, and while none has its
// name, the list under it ends with it, to be made.

void main() {
  group(
    'Given ~/Codes/sketches, the one folder in ~/Codes that begins with sketch,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ProjectOfYourOwn.backend());

      testWidgets(
        "when you type ~/Codes/sketch in New project's Another folder…, "
        'then sketches completes it, highlighted, and the new folder sketch ends the list.',
        (tester) async {
          await showAgentsPage(tester, backend);
          await openNewProject(tester);

          await typePath(tester, '~/Codes/sketch');

          expect(
            (rowsUnderPath(tester).join(', '), highlightedUnderPath(tester)),
            ('~/Codes/sketches, New folder ~/Codes/sketch', '~/Codes/sketches'),
          );
        },
      );

      testWidgets(
        "when you type ~/Codes/sketch in New project's Another folder…, "
        'then sketches alone says Tab, which writes it (L747).',
        (tester) async {
          await showAgentsPage(tester, backend);
          await openNewProject(tester);

          await typePath(tester, '~/Codes/sketch');

          expect(rowsSayingTab(tester), ['~/Codes/sketches']);
        },
      );

      testWidgets(
        "when you type ~/Codes/sketch in New project's Another folder… and create the project, "
        'then it offers to make ~/Codes/sketch, and no project is made of sketches.',
        (tester) async {
          await showAgentsPage(tester, backend);
          await openNewProject(tester);
          await typePath(tester, '~/Codes/sketch');

          await tester.tap(buttonSaying('Create the project'));
          await settle(tester);

          expect(
            (
              inNewProject('No folder at ~/Codes/sketch yet').evaluate().length,
              buttonSaying('Create the folder and project').evaluate().length,
              backend.projects.length,
            ),
            (1, 1, Projects.all.length),
          );
        },
      );

      testWidgets(
        "when you type ~/Codes/sketch in New project's Another folder…, create the project, and then create the folder and project, "
        'then the project made is at ~/Codes/sketch, named sketch.',
        (tester) async {
          await showAgentsPage(tester, backend);
          await openNewProject(tester);
          await typePath(tester, '~/Codes/sketch');
          await tester.tap(buttonSaying('Create the project'));
          await settle(tester);

          await tester.tap(buttonSaying('Create the folder and project'));
          await settle(tester);

          final made = backend.projects.last;
          expect(
            (made.folder, made.name),
            ('/home/you/Codes/sketch', 'sketch'),
          );
        },
      );

      testWidgets(
        "when you type ~/Codes/sketch/ in New project's Another folder…, a slash at its end, and create the project, "
        'then it offers to make ~/Codes/sketch.',
        (tester) async {
          await showAgentsPage(tester, backend);
          await openNewProject(tester);
          await typePath(tester, '~/Codes/sketch/');

          await tester.tap(buttonSaying('Create the project'));
          await settle(tester);

          expect(
            inNewProject('No folder at ~/Codes/sketch yet'),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when you type ~/Codes/sketch in New project's Another folder… and press ↓, "
        'then the new folder sketch is highlighted.',
        (tester) async {
          await showAgentsPage(tester, backend);
          await openNewProject(tester);
          await typePath(tester, '~/Codes/sketch');

          await press(tester, LogicalKeyboardKey.arrowDown);

          expect(highlightedUnderPath(tester), 'New folder ~/Codes/sketch');
        },
      );

      testWidgets(
        "when you type ~/Codes/sketch in New project's Another folder…, press ↓ and press Enter, "
        'then its folder is ~/Codes/sketch, which it offers to make at once.',
        (tester) async {
          await showAgentsPage(tester, backend);
          await openNewProject(tester);
          await typePath(tester, '~/Codes/sketch');

          await press(tester, LogicalKeyboardKey.arrowDown);
          await press(tester, LogicalKeyboardKey.enter);

          expect(
            (
              inNewProject('~/Codes/sketch').evaluate().length,
              buttonSaying('Create the folder and project').evaluate().length,
            ),
            (1, 1),
          );
        },
      );

      testWidgets(
        "when you type ~/Codes/sketch in New project's Another folder…, press ↓ and press Tab, "
        'then the path reads ~/Codes/sketch/.',
        (tester) async {
          await showAgentsPage(tester, backend);
          await openNewProject(tester);
          await typePath(tester, '~/Codes/sketch');

          await press(tester, LogicalKeyboardKey.arrowDown);
          await press(tester, LogicalKeyboardKey.tab);

          expect(pathIn(tester), '~/Codes/sketch/');
        },
      );

      testWidgets(
        "when you type ~/Codes/sketch in New project's Another folder…, press ↓ twice, round to sketches, and create the project, "
        'then the project made is at ~/Codes/sketches, the row you moved to.',
        (tester) async {
          await showAgentsPage(tester, backend);
          await openNewProject(tester);
          await typePath(tester, '~/Codes/sketch');

          await press(tester, LogicalKeyboardKey.arrowDown);
          await press(tester, LogicalKeyboardKey.arrowDown);
          await tester.tap(buttonSaying('Create the project'));
          await settle(tester);

          expect(backend.projects.last.folder, '/home/you/Codes/sketches');
        },
      );

      testWidgets(
        "when you type ~/Codes/sketches, its whole name, in New project's Another folder…, "
        'then sketches alone completes it, with no new folder to make.',
        (tester) async {
          await showAgentsPage(tester, backend);
          await openNewProject(tester);

          await typePath(tester, '~/Codes/sketches');

          expect(rowsUnderPath(tester).join(', '), '~/Codes/sketches');
        },
      );

      testWidgets(
        "when you type ~/Codes/sketch in New project's Another folder… and the server hasn't listed its folders yet, "
        'then no new folder is offered.',
        (tester) async {
          backend.completionsWait = true;
          await showAgentsPage(tester, backend);
          await openNewProject(tester);

          await typePath(tester, '~/Codes/sketch');

          expect(rowsUnderPath(tester), isEmpty);
        },
      );
    },
  );

  group(
    'Given ~/Codes/sketches, ~/Codes/skills-demo and ~/Codes/skyline, the three folders in ~/Codes that begin with sk,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ProjectOfYourOwn.backend());

      testWidgets("when you type ~/Codes/sk in New project's Another folder…, "
          'then the three complete it, and the new folder sk ends the list.', (
        tester,
      ) async {
        await showAgentsPage(tester, backend);
        await openNewProject(tester);

        await typePath(tester, '~/Codes/sk');

        expect(
          rowsUnderPath(tester).join(', '),
          '~/Codes/sketches, ~/Codes/skills-demo, ~/Codes/skyline, '
          'New folder ~/Codes/sk',
        );
      });

      testWidgets(
        "when you type ~/Codes/sk in New project's Another folder… and create the project, "
        'then it offers to make ~/Codes/sk, and no project is made of the three.',
        (tester) async {
          await showAgentsPage(tester, backend);
          await openNewProject(tester);
          await typePath(tester, '~/Codes/sk');

          await tester.tap(buttonSaying('Create the project'));
          await settle(tester);

          expect(
            (
              inNewProject('No folder at ~/Codes/sk yet').evaluate().length,
              backend.projects.length,
            ),
            (1, Projects.all.length),
          );
        },
      );
    },
  );

  group(
    r'Given a server in WSL, which reaches C:\Users\you\shop at /mnt/c/Users/you/shop,',
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = ProjectOfYourOwn.backend()
              ..windowsFolders[r'C:\Users\you\shop'] = '/mnt/c/Users/you/shop',
      );

      testWidgets(
        "when you paste it in New project's Another folder…, in quotes, as Explorer copies it, "
        'then the path reads /mnt/c/Users/you/shop.',
        (tester) async {
          await showAgentsPage(tester, backend);
          await openNewProject(tester);

          await typePath(tester, r'"C:\Users\you\shop"');

          expect(pathIn(tester), '/mnt/c/Users/you/shop');
        },
      );

      testWidgets(
        "when you paste it in New project's Another folder… and type on after it, as Windows writes a path, "
        "then the path reads with the server's slashes.",
        (tester) async {
          await showAgentsPage(tester, backend);
          await openNewProject(tester);
          await typePath(tester, r'C:\Users\you\shop');

          await tester.enterText(pathField, r'/mnt/c/Users/you/shop\till');
          await settle(tester);

          expect(pathIn(tester), '/mnt/c/Users/you/shop/till');
        },
      );

      testWidgets(
        "when you paste it in New project's Another folder…, create the project, and then create the folder and project, "
        'then the project made is at /mnt/c/Users/you/shop, named shop.',
        (tester) async {
          await showAgentsPage(tester, backend);
          await openNewProject(tester);
          await typePath(tester, r'C:\Users\you\shop');

          await tester.tap(buttonSaying('Create the project'));
          await settle(tester);
          await tester.tap(buttonSaying('Create the folder and project'));
          await settle(tester);

          final made = backend.projects.last;
          expect((made.folder, made.name), ('/mnt/c/Users/you/shop', 'shop'));
        },
      );
    },
  );

  testWidgets('Given a server on a Mac, which reaches no folder of Windows, '
      r"when you paste C:\Users\you\shop in New project's Another folder…, "
      'then the path stays as pasted, and its name suggests shop.', (
    tester,
  ) async {
    await showAgentsPage(tester, ProjectOfYourOwn.backend());
    await openNewProject(tester);

    await typePath(tester, r'C:\Users\you\shop');

    final name = tester.widget<TextField>(nameField);
    expect(
      (pathIn(tester), name.decoration!.hintText),
      (r'C:\Users\you\shop', 'shop'),
    );
  });
}
