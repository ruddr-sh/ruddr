import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';

import '../support/app.dart';
import '../support/ask_once.dart' show inQuestion;
import '../support/chat_menu.dart'
    show chatMenu, inDeleteSheet, menuInSheet, menuItem, menuOf, rightClick;
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart' show setPhoneDrawingSize;
import '../support/overview.dart' show treeRow;
import 'project_overview_test.dart' show treeNames;

// An agent's row in its project's Overview opens its chat's menu, the one
// its ⋯ opens, on a right-click under the pointer, and on the phone on a
// long press, as its sheet (navigation.md, *Doors, menus and keys*, rule 2;
// agents.md, *A chat's menu*; L379).

/// Shows field_notebook's Overview on [backend], at the desktop drawing's
/// size and the time the shell page draws it.
Future<void> showOverview(WidgetTester tester, FakeBackend backend) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    clock: drawingClock(ProjectState.drawnAt),
  );
  await showProject(tester, Projects.fieldNotebook.id);
}

/// The Overview's row of the agent [chat].
Finder rowOf(ChatId chat) => find.byWidgetPredicate(
  (widget) => widget is TreeRow && widget.chat.id == chat,
);

/// Right-clicks the Overview's row of [chat] and chooses [item] in the
/// menu it opens, letting what each moves end.
Future<void> chooseOnRow(WidgetTester tester, ChatId chat, String item) async {
  await rightClick(tester, rowOf(chat));
  await settle(tester);
  await tester.tap(menuItem(item));
  await settle(tester);
}

void main() {
  group(
    "Given field_notebook's Overview on the desktop, its three chats and their teams at 14:31,",
    () {
      late FakeBackend backend;

      setUp(() => backend = FakeBackend(chats: ProjectState.chats));

      testWidgets(
        "when Contagens's row is right-clicked, "
        "then its chat's menu opens: New's thread, page and terminal, a line, Rename, Find in this chat, Start fresh, Agent's terminal, Pause…, a line, Archive and Delete… (A257; small-r4/p2 A).",
        (tester) async {
          await showOverview(tester, backend);

          await rightClick(tester, treeRow('Contagens'));
          await settle(tester);

          expect(
            menuOf(tester),
            "New: New thread · New page · New terminal, —, Rename, Find in this chat, Start fresh, Agent's terminal, Pause…, —, Archive, Delete…",
          );
        },
      );

      testWidgets("when Cadernos's row is right-clicked off its centre, "
          'then its menu opens under the pointer, its corner there.', (
        tester,
      ) async {
        await showOverview(tester, backend);
        final pointer =
            tester.getTopLeft(treeRow('Cadernos')) + const Offset(300, 20);

        await rightClick(
          tester,
          treeRow('Cadernos'),
          at: const Offset(300, 20),
        );
        await settle(tester);

        final corner = tester.getTopLeft(chatMenu);
        expect(
          (
            left: (corner.dx - pointer.dx).abs() < 1,
            under: corner.dy >= pointer.dy && corner.dy - pointer.dy < 8,
          ),
          (left: true, under: true),
        );
      });

      testWidgets(
        "when Pause… is chosen on Contagens's implementer's row, at work, and Pause in what it asks, "
        'then the server is asked to pause the implementer alone.',
        (tester) async {
          await showOverview(tester, backend);
          await chooseOnRow(tester, ProjectState.implementer.id, 'Pause…');

          await tester.tap(inQuestion(find.text('Pause')));
          await settle(tester);

          expect(backend.pauses, [ProjectState.implementer.id]);
        },
      );

      testWidgets("when Archive is chosen on Contagens's row, "
          'then Contagens, its implementer and its reviewer leave the tree.', (
        tester,
      ) async {
        await showOverview(tester, backend);

        await chooseOnRow(tester, ProjectState.contagens.id, 'Archive');

        expect(backend.archives, [ProjectState.contagens.id]);
        expect(treeNames(tester), [
          'Observações',
          'prototyper',
          'Cadernos',
          'implementer',
        ]);
      });

      testWidgets(
        "when Delete… is chosen on Contagens's row and Delete in its sheet, "
        'then Contagens, its implementer and its reviewer leave the tree.',
        (tester) async {
          await showOverview(tester, backend);
          await chooseOnRow(tester, ProjectState.contagens.id, 'Delete…');

          await tester.tap(inDeleteSheet(find.text('Delete')));
          await settle(tester);

          expect(backend.deletes, [ProjectState.contagens.id]);
          expect(treeNames(tester), [
            'Observações',
            'prototyper',
            'Cadernos',
            'implementer',
          ]);
        },
      );
    },
  );

  group(
    "Given field_notebook's Overview on the phone, its three chats and their teams at 14:31,",
    () {
      late FakeBackend backend;

      setUp(() => backend = FakeBackend(chats: ProjectState.chats));

      testWidgets("when Contagens's row is long-pressed, "
          "then its chat's sheet rises, holding what its desktop menu holds.", (
        tester,
      ) async {
        setPhoneDrawingSize(tester);
        await pumpApp(
          tester,
          backend: backend,
          clock: drawingClock(ProjectState.drawnAt),
        );
        await showProject(tester, Projects.fieldNotebook.id);

        await tester.longPress(treeRow('Contagens'));
        await settle(tester);

        expect(
          (sheet: menuInSheet(tester), items: menuOf(tester)),
          (
            sheet: true,
            items:
                "New: New thread · New page · New terminal, —, Rename, Find in this chat, Start fresh, Agent's terminal, Pause…, —, Archive, Delete…",
          ),
        );
      });
    },
  );
}
