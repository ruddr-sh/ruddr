import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/phone/machine_foot.dart';
import 'package:ruddr_flutter/src/phone/page_screen.dart';
import 'package:ruddr_flutter/src/phone/project_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/needs_you.dart';
import 'package:ruddr_flutter/src/shell/notes_state.dart';
import 'package:ruddr_flutter/src/shell/project_decisions.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/shell/projects_rail.dart';
import 'package:ruddr_flutter/src/theme/sizes.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';

import '../shell/projects_rail_test.dart'
    show footNames, footRow, footValue, projectView, viewLink;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

// Projects on the phone (the shell page's phone, its Projects state; A83):
// Chats and Projects switch in Home's app bar, the open project's views
// stand over its chats, each opening as a screen, and every project sits at
// the foot, folded to the open one.

/// Taps what [finder] finds, and lets what that moves come to rest.
Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await settle(tester);
}

/// The names of the chats Home lists, top to bottom.
List<String> homeChats(WidgetTester tester) => [
  for (final row in tester.widgetList<ChatRow>(find.byType(ChatRow)))
    row.chat.name,
];

/// The names of the open project's views on Home, top to bottom.
List<String> viewNames(WidgetTester tester) => [
  for (final row in tester.widgetList<ProjectViewRow>(
    find.byType(ProjectViewRow),
  ))
    row.label,
];

/// What the app bar of the screen over Home reads: its title, and what it
/// is of.
(String, String?) screenTitle(WidgetTester tester) {
  final screen = tester.widget<ListScreen>(find.byType(ListScreen));
  return (screen.title, screen.detail);
}

void main() {
  group(
    "Given the chats of five projects on the phone, pebble_sync's Retry fix asking an Allow?, Home in Chats,",
    () {
      late FakeBackend backend;

      setUp(() => backend = FakeBackend(chats: ChatState.atRest));

      testWidgets('when you tap Projects in the app bar, '
          "then Home lists Larch's chats alone, by activity.", (tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);

        await tapAndSettle(tester, viewLink('Projects'));

        expect(homeChats(tester), ['Search', 'Home']);
      });

      testWidgets(
        'when you tap Projects in the app bar, '
        "then Larch's views stand over its chats: Overview, Decisions, Pages and Notes.",
        (tester) async {
          setPhoneDrawingSize(tester);
          await pumpApp(tester, backend: backend);

          await tapAndSettle(tester, viewLink('Projects'));

          expect(viewNames(tester), [
            'Overview',
            'Decisions',
            'Pages',
            'Notes',
          ]);
          expect(
            tester.getRect(projectView('Notes')).bottom,
            lessThan(tester.getRect(find.byType(ChatRow).first).top),
          );
        },
      );

      testWidgets('when you tap Projects in the app bar, '
          'then no view opens as a screen over Home.', (tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);

        await tapAndSettle(tester, viewLink('Projects'));

        expect(find.byType(ProjectScreen), findsNothing);
      });

      testWidgets('when you tap Projects in the app bar, '
          'then Needs you folds away.', (tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);

        await tapAndSettle(tester, viewLink('Projects'));

        expect(find.byType(NeedsYou), findsNothing);
      });

      testWidgets('when you tap Projects in the app bar, '
          'then midway Needs you is folding up.', (tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        final open = tester.getSize(find.byType(NeedsYou)).height;

        await tester.tap(viewLink('Projects'));
        await tester.pump();
        await tester.pump(midMotion);
        final midway = tester
            .getSize(
              find
                  .ancestor(
                    of: find.byType(NeedsYou),
                    matching: find.bySubtype<SizeTransition>(),
                  )
                  .first,
            )
            .height;
        await settle(tester);

        expect(midway, inExclusiveRange(0, open));
      });

      testWidgets('when you tap Projects in the app bar, '
          "then within motion.md's limit Home is at rest.", (tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);

        await tester.tap(viewLink('Projects'));
        await tester.pump();
        final moved = await settle(tester);

        expect(moved, lessThanOrEqualTo(motionLimit));
      });

      testWidgets(
        'when you tap Projects in the app bar, '
        "then the projects take the machine's place at the foot, folded to Larch.",
        (tester) async {
          setPhoneDrawingSize(tester);
          await pumpApp(tester, backend: backend);

          await tapAndSettle(tester, viewLink('Projects'));

          expect(find.byType(MachineFoot), findsNothing);
          expect(footNames(tester), ['Larch']);
        },
      );

      testWidgets('when you tap Projects in the app bar, '
          "then Larch's row counts the one folded project that needs you.", (
        tester,
      ) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);

        await tapAndSettle(tester, viewLink('Projects'));

        expect(footValue(tester, 'Larch'), '1 folded project needs you');
      });

      testWidgets('when you tap Projects in the app bar, '
          "then the views and the projects are rows of the phone's size.", (
        tester,
      ) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);

        await tapAndSettle(tester, viewLink('Projects'));

        expect(
          (
            tester.getSize(projectView('Overview')).height,
            tester.getSize(footRow('Larch')).height,
          ),
          (Sizes.phone.menuRow, Sizes.phone.menuRow),
        );
      });

      testWidgets('when you tap Projects and then Chats, '
          'then Home lists every chat again.', (tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);

        await tapAndSettle(tester, viewLink('Projects'));
        await tapAndSettle(tester, viewLink('Chats'));

        expect(homeChats(tester), [
          'Retry fix',
          'Search',
          'Design pages',
          'Observações',
          'Contagens',
          'Triage',
          'Cadernos',
          'Home',
        ]);
      });

      testWidgets('when you tap Projects and then Chats, '
          'then the machine is back at the foot, in place of the projects.', (
        tester,
      ) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);

        await tapAndSettle(tester, viewLink('Projects'));
        await tapAndSettle(tester, viewLink('Chats'));

        expect(find.byType(MachineFoot), findsOneWidget);
        expect(find.byType(ProjectList), findsNothing);
      });
    },
  );

  group(
    "Given Home in Projects on Larch, on the phone, pebble_sync's Retry fix asking an Allow?,",
    () {
      late FakeBackend backend;

      setUp(() => backend = FakeBackend(chats: ChatState.atRest));

      testWidgets(
        'when you tap Overview, '
        "then Larch's Overview opens as a screen, its app bar reading Overview over Larch.",
        (tester) async {
          setPhoneDrawingSize(tester);
          await pumpApp(tester, backend: backend);
          await tapAndSettle(tester, viewLink('Projects'));

          await tapAndSettle(tester, projectView('Overview'));

          expect(screenTitle(tester), ('Overview', 'Larch'));
          expect(find.byType(ProjectOverview), findsOneWidget);
        },
      );

      testWidgets('when you tap Decisions, '
          "then Larch's Decisions opens as a screen, Find in its app bar.", (
        tester,
      ) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await tapAndSettle(tester, viewLink('Projects'));

        await tapAndSettle(tester, projectView('Decisions'));

        expect(screenTitle(tester), ('Decisions', 'Larch'));
        expect(find.byType(ProjectDecisions), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(PhoneAppBar),
            matching: find.byType(DecisionsFind),
          ),
          findsOneWidget,
        );
      });

      testWidgets('when you tap Notes, '
          "then Larch's Notes opens as a screen over Home.", (tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await tapAndSettle(tester, viewLink('Projects'));

        await tapAndSettle(tester, projectView('Notes'));

        expect(screenTitle(tester), ('Notes', 'Larch'));
        expect(find.byType(ProjectNotes), findsOneWidget);
      });

      testWidgets('when you tap Overview and then Back, '
          "then Home shows Larch's views and chats again.", (tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await tapAndSettle(tester, viewLink('Projects'));

        await tapAndSettle(tester, projectView('Overview'));
        await tapAndSettle(
          tester,
          find.descendant(
            of: find.byType(ProjectScreen),
            matching: find.bySemanticsLabel('Back'),
          ),
        );

        expect(find.byType(ProjectScreen), findsNothing);
        expect(homeChats(tester), ['Search', 'Home']);
      });

      testWidgets('when you tap Overview and its New chat, '
          'then a new chat opens in Larch.', (tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await tapAndSettle(tester, viewLink('Projects'));

        await tapAndSettle(tester, projectView('Overview'));
        await tapAndSettle(
          tester,
          find.descendant(
            of: find.byType(ProjectScreen),
            matching: find.text('New chat'),
          ),
        );

        expect(find.widgetWithText(HeaderChip, 'Larch'), findsOneWidget);
      });

      testWidgets("when you choose New chat in the app bar's +, "
          'then a new chat opens in Larch.', (tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await tapAndSettle(tester, viewLink('Projects'));

        await chooseNewChat(tester);
        await settle(tester);

        expect(find.widgetWithText(HeaderChip, 'Larch'), findsOneWidget);
      });

      testWidgets('when you tap Larch at the foot, '
          'then every project shows, in the order they were made.', (
        tester,
      ) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await tapAndSettle(tester, viewLink('Projects'));

        await tapAndSettle(tester, footRow('Larch'));

        expect(footNames(tester), [
          'Larch',
          'field_notebook',
          'herdr',
          'Basalt upkeep',
          'pebble_sync',
        ]);
      });

      testWidgets('when you tap Larch at the foot twice, '
          'then the list folds to Larch again.', (tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await tapAndSettle(tester, viewLink('Projects'));

        await tapAndSettle(tester, footRow('Larch'));
        await tapAndSettle(tester, footRow('Larch'));

        expect(footNames(tester), ['Larch']);
      });

      testWidgets('when you tap Larch at the foot and then field_notebook, '
          "then Home lists field_notebook's chats alone, by activity.", (
        tester,
      ) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await tapAndSettle(tester, viewLink('Projects'));

        await tapAndSettle(tester, footRow('Larch'));
        await tapAndSettle(tester, footRow('field_notebook'));

        expect(homeChats(tester), [
          'Observações',
          'Contagens',
          'Cadernos',
        ]);
      });

      testWidgets('when you tap Larch at the foot and then field_notebook, '
          'then no view opens as a screen over Home.', (tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await tapAndSettle(tester, viewLink('Projects'));

        await tapAndSettle(tester, footRow('Larch'));
        await tapAndSettle(tester, footRow('field_notebook'));

        expect(find.byType(ProjectScreen), findsNothing);
      });

      testWidgets('when you tap Overview, '
          'then midway its screen is sliding in from the right.', (
        tester,
      ) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await tapAndSettle(tester, viewLink('Projects'));

        await tester.tap(projectView('Overview'));
        await tester.pump();
        await tester.pump(midMotion);

        expect(
          tester.getTopLeft(find.byType(ProjectScreen)).dx,
          inExclusiveRange(0, phoneDrawing.width),
        );
      });

      testWidgets('when you tap Overview, '
          "then within motion.md's limit its screen is in place.", (
        tester,
      ) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await tapAndSettle(tester, viewLink('Projects'));

        await tester.tap(projectView('Overview'));
        await tester.pump();
        await tester.pump(motionLimit);

        expect(tester.getTopLeft(find.byType(ProjectScreen)).dx, 0);
      });
    },
  );

  testWidgets(
    "Given reduced motion and Home in Chats on the phone, pebble_sync's Retry fix asking an Allow?, "
    'when you tap Projects in the app bar, '
    "then the next frame shows Larch's views and its chats alone in place, with nothing moving.",
    (tester) async {
      setPhoneDrawingSize(tester);
      setReducedMotion(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

      await tester.tap(viewLink('Projects'));
      await tester.pump();

      expect(opacityOf(tester, projectView('Overview')), 1);
      expect(homeChats(tester), ['Search', 'Home']);
      expect(tester.hasRunningAnimations, isFalse);
    },
  );

  testWidgets(
    "Given reduced motion and Home in Projects on Larch, on the phone, pebble_sync's Retry fix asking an Allow?, "
    'when you tap Overview, '
    "then the next frame shows Larch's Overview in place, with nothing moving.",
    (tester) async {
      setPhoneDrawingSize(tester);
      setReducedMotion(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await tapAndSettle(tester, viewLink('Projects'));

      await tester.tap(projectView('Overview'));
      await tester.pump();

      expect(tester.getTopLeft(find.byType(ProjectScreen)).dx, 0);
      expect(tester.hasRunningAnimations, isFalse);
    },
  );

  testWidgets(
    "Given herdr's Notes open from Projects on the phone, a new note's text holding the keyboard, "
    'when you write a line between blank lines and a moment passes, '
    'then the note is saved as the line alone.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: [ChatState.designPages],
        projects: [Projects.herdr],
      );
      await pumpApp(tester, backend: backend);
      await tapAndSettle(tester, viewLink('Projects'));
      await tapAndSettle(tester, projectView('Notes'));
      await tapAndSettle(tester, find.widgetWithText(Button, 'Note'));
      final text = find
          .descendant(
            of: find.byType(NoteCard),
            matching: find.byType(EditableText),
          )
          .last;

      await tester.enterText(text, '\n\nCheck the emulator first.\n\n');
      await tester.pump(NotesNotifier.saveAfter);
      await settle(tester);

      expect(
        [for (final note in backend.savedNotes) note.text],
        ['Check the emulator first.'],
      );
    },
  );

  testWidgets(
    "Given herdr's Notes open from Projects on the phone, a new note's text holding the keyboard, "
    'when you write a note of 40 lines and scroll the notes to their end, '
    'then its caret stands above the keyboard.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [ChatState.designPages],
          projects: [Projects.herdr],
        ),
      );
      await tapAndSettle(tester, viewLink('Projects'));
      await tapAndSettle(tester, projectView('Notes'));
      await tapAndSettle(tester, find.widgetWithText(Button, 'Note'));
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await tester.pump();
      final text = find
          .descendant(
            of: find.byType(NoteCard),
            matching: find.byType(EditableText),
          )
          .last;

      await tester.enterText(
        text,
        [
          for (var line = 1; line <= 40; line++) 'Line $line of the note.',
        ].join('\n'),
      );
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.drag(find.byType(ProjectNotes), const Offset(0, -1800));
      await settle(tester);

      expect(caretBottom(tester, text), lessThanOrEqualTo(keyboardTop(tester)));
    },
  );
}

/// How far down the screen the caret of the text field [text] finds ends.
double caretBottom(WidgetTester tester, Finder text) {
  final field = tester.state<EditableTextState>(text);
  final caret = field.renderEditable.getLocalRectForCaret(
    field.widget.controller.selection.extent,
  );
  return field.renderEditable.localToGlobal(caret.bottomRight).dy;
}

/// How far down the screen the keyboard's top stands.
double keyboardTop(WidgetTester tester) =>
    (tester.view.physicalSize.height - tester.view.viewInsets.bottom) /
    tester.view.devicePixelRatio;
