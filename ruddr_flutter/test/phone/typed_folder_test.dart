import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../shell/new_chat_test.dart' show chip, item, pathField;
import '../shell/new_project_test.dart' show pathIn, typePath;
import '../support/app.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/new_project_fixtures.dart';
import '../support/phone.dart';
import '../support/templates.dart';
import '../support/typed_folder.dart';

// The folder you type in New project's Another folder… on the phone is the
// one Create the project takes (L697), as on the desktop. Its list, a new
// chat's too, names no key there (L747).

void main() {
  group(
    'Given the phone, and ~/Codes/sketches the one folder in ~/Codes that begins with sketch,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ProjectOfYourOwn.backend());

      testWidgets(
        "when you type ~/Codes/sketch in New project's Another folder…, "
        'then sketches and the new folder sketch stand under it, and neither says Tab (L747).',
        (tester) async {
          await showAgentsPageOnPhone(tester, backend);
          await openNewProject(tester);

          await typePath(tester, '~/Codes/sketch');

          expect(rowsUnderPath(tester), [
            '~/Codes/sketches',
            'New folder ~/Codes/sketch',
          ]);
          expect(rowsSayingTab(tester), isEmpty);
        },
      );

      testWidgets(
        "when you type ~/Codes/sketch in New project's Another folder… and create the project, "
        'then it offers to make ~/Codes/sketch, and no project is made of sketches.',
        (tester) async {
          await showAgentsPageOnPhone(tester, backend);
          await openNewProject(tester);
          await typePath(tester, '~/Codes/sketch');

          await tester.tap(buttonSaying('Create the project'));
          await settle(tester);

          expect(
            (
              inNewProject('No folder at ~/Codes/sketch yet').evaluate().length,
              backend.projects.length,
            ),
            (1, Projects.all.length),
          );
        },
      );

      testWidgets(
        "when you type ~/Codes/sketch/ in New project's Another folder…, a slash at its end, and create the project, "
        'then it offers to make ~/Codes/sketch.',
        (tester) async {
          await showAgentsPageOnPhone(tester, backend);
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
        "when you type ~/Codes/sketch in New project's Another folder…, tap the new folder sketch and create the folder and project, "
        'then the project made is at ~/Codes/sketch, named sketch.',
        (tester) async {
          await showAgentsPageOnPhone(tester, backend);
          await openNewProject(tester);
          await typePath(tester, '~/Codes/sketch');

          await tester.tap(rowUnderPath('New folder ~/Codes/sketch'));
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
    },
  );

  testWidgets(
    "Given a new chat's project menu on the phone, its PC with ~/code/kestrel and ~/code/kestrel_site, "
    'when you type ~/code/kes in its Another folder…, '
    'then both stand under it, and neither says Tab (L747).',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          folders: {'~/code/kestrel', '~/code/kestrel_site'},
        ),
        seeds: () => 'as56',
      );
      await tapPlus(tester);
      await settle(tester);
      await tester.tap(chip('No project'));
      await tester.pump();
      await settle(tester);
      await tester.tap(item('Another folder…'));
      await tester.pump();
      await settle(tester);

      await tester.enterText(pathField, '~/code/kes');
      await settle(tester);

      expect(find.text('~/code/kestrel'), findsOneWidget);
      expect(find.text('~/code/kestrel_site'), findsOneWidget);
      expect(rowsSayingTab(tester), isEmpty);
    },
  );

  testWidgets(
    'Given the phone, and three folders in ~/Codes that begin with sk, '
    "when you type ~/Codes/sk in New project's Another folder… and create the project, "
    'then it offers to make ~/Codes/sk, and no project is made of the three.',
    (tester) async {
      final backend = ProjectOfYourOwn.backend();
      await showAgentsPageOnPhone(tester, backend);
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

  group(
    r'Given the phone, and a server in WSL, which reaches C:\Users\you\shop at /mnt/c/Users/you/shop,',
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
          await showAgentsPageOnPhone(tester, backend);
          await openNewProject(tester);

          await typePath(tester, r'"C:\Users\you\shop"');

          expect(pathIn(tester), '/mnt/c/Users/you/shop');
        },
      );
    },
  );
}
