import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/new_project.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import 'projects_rail_test.dart' show footRow, footValue, showView, viewLink;

// New project folds with the projects (polish.md, *1*): folded, it goes
// with the projects folded away, the open row still counting those that
// need you; unfolded, it shows last, after them, on the desktop and on the
// phone, whose foot is the same list; with no project yet, it stands
// alone.

/// New project at the foot of the projects.
final newProject = find.byType(NewProjectRow);

/// Whether New project stands under the row of the project named [last].
bool newProjectUnder(WidgetTester tester, String last) =>
    tester.getTopLeft(newProject).dy >= tester.getBottomLeft(footRow(last)).dy;

void main() {
  group(
    "Given the chats of five projects, pebble_sync's Retry fix asking an Allow?,",
    () {
      late FakeBackend backend;

      setUp(() => backend = FakeBackend(chats: ChatState.atRest));

      testWidgets(
        'when Projects opens, its projects folded to Larch, '
        "then New project doesn't show, and Larch's row counts the one folded project that needs you.",
        (tester) async {
          setDesktopDrawingSize(tester);
          await pumpApp(tester, backend: backend);

          await showView(tester, 'Projects');

          expect(
            (
              newProject: newProject.evaluate().length,
              counts: footValue(tester, 'Larch'),
            ),
            (newProject: 0, counts: '1 folded project needs you'),
          );
        },
      );

      testWidgets('when Projects opens and you click Larch at the foot, '
          'then New project shows after pebble_sync, the last project.', (
        tester,
      ) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await showView(tester, 'Projects');

        await tester.tap(footRow('Larch'));
        await settle(tester);

        expect(newProjectUnder(tester, 'pebble_sync'), isTrue);
      });

      testWidgets(
        'when Home on the phone shows Projects, its projects folded to Larch, '
        "then New project doesn't show at Home's foot.",
        (tester) async {
          setPhoneDrawingSize(tester);
          await pumpApp(tester, backend: backend);

          await tester.tap(viewLink('Projects'));
          await settle(tester);

          expect(newProject, findsNothing);
        },
      );

      testWidgets(
        'when Home on the phone shows Projects and you tap Larch at the foot, '
        'then New project shows after pebble_sync, the last project.',
        (tester) async {
          setPhoneDrawingSize(tester);
          await pumpApp(tester, backend: backend);
          await tester.tap(viewLink('Projects'));
          await settle(tester);

          await tester.tap(footRow('Larch'));
          await settle(tester);

          expect(newProjectUnder(tester, 'pebble_sync'), isTrue);
        },
      );
    },
  );

  testWidgets('Given no project yet, '
      'when Projects opens, '
      'then New project shows, alone.', (tester) async {
    setDesktopDrawingSize(tester);
    await pumpApp(
      tester,
      backend: FakeBackend(chats: const [], projects: const []),
    );

    await showView(tester, 'Projects');

    expect(newProject, findsOneWidget);
  });
}
