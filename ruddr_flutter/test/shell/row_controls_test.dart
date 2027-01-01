import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart' show rowGround;
import 'package:ruddr_flutter/src/shell/code_path.dart';
import 'package:ruddr_flutter/src/shell/files_state.dart';
import 'package:ruddr_flutter/src/shell/list_groups.dart';
import 'package:ruddr_flutter/src/shell/projects_rail.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show ThreadFocus;
import 'package:ruddr_flutter/src/shell/margin.dart' show ThreadCardLook;
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadView;
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/layout_table.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:ruddr_flutter/src/widgets/touch_target.dart';

import '../support/app.dart';
import '../support/buttons.dart' show paletteOf;
import '../support/chat_menu.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/selection.dart' show paragraphOf;
import '../support/semantics.dart';
import '../support/templates.dart' show openChatOf;
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart' show setReducedMotion;
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import '../widgets/control_test.dart'
    show endOfText, groundShareOf, inSelection, mouseDrag, placed, startOfText;
import '../widgets/touch_target_test.dart' show pumpOnGround;

// The rows' controls stand on the one control piece (A335), as the buttons
// do (A322): each row's tap, secondary tap and long press where it has
// them, its hover's ground, what a mouse's drag that starts on it selects,
// and around it, its touch room, and what screen readers find of it, as
// they were before.

/// [row] on the page, 320 px wide, with its top left corner at 100, 100.
Widget placedWide(Widget row) =>
    Stack(children: [Positioned(left: 100, top: 100, width: 320, child: row)]);

/// [row], 320 px wide, at the end of a line whose words join a selection
/// around it, as [inSelection] places a control.
Widget wideInSelection(Widget row, ValueChanged<String?> selected) =>
    inSelection(SizedBox(width: 320, child: row), selected);

/// Hovers [finder] with a mouse that comes in from the window's corner,
/// and gives back how far [ground] reads, from the frame the mouse comes
/// in, then at each frame after it.
Future<List<double>> hoverIn(
  WidgetTester tester,
  Finder finder,
  double Function() ground,
) async {
  final mouse = await mouseIn(tester);
  await mouse.moveTo(tester.getCenter(finder));
  await tester.pump();
  final onto = ground();
  return [onto, ...await eachFrame(tester, motionLimit, ground)];
}

/// Hovers [finder] until its ground stands, then takes the mouse away to
/// the window's corner, and gives back how far [ground] reads, from the
/// frame the mouse leaves, then at each frame after it.
Future<List<double>> hoverOut(
  WidgetTester tester,
  Finder finder,
  double Function() ground,
) async {
  final mouse = await mouseIn(tester);
  await mouse.moveTo(tester.getCenter(finder));
  await tester.pumpAndSettle();
  await mouse.moveTo(Offset.zero);
  await tester.pump();
  final leaving = ground();
  return [leaving, ...await eachFrame(tester, motionLimit, ground)];
}

/// The touch room of the row control that draws [finder].
Finder controlOf(Finder finder) =>
    find.ancestor(of: finder, matching: find.byType(TouchTarget)).first;

/// The tree for a path bar over lib/src/app.dart.
final appTree = FilesTree.ofPaths(const [
  'lib/src/app.dart',
  'lib/main.dart',
  'pubspec.yaml',
]);

void main() {
  readsSemantics();

  group('Given a list row, Overview, on the desktop,', () {
    final row = find.byType(ListRowGround);

    testWidgets('when it is clicked, '
        'then it opens Overview.', (tester) async {
      setWindowSize(tester, const Size(1280, 800));
      final opened = <String>[];
      await pumpOnGround(
        tester,
        placedWide(
          ListRowGround(
            padding: const EdgeInsets.all(4),
            onTap: () => opened.add('Overview'),
            child: const Text('Overview'),
          ),
        ),
      );

      await tester.tap(row);
      await tester.pump();

      expect(opened, ['Overview']);
    });

    testWidgets(
      'when the mouse comes onto it, '
      "then from the next frame its hover's ground comes in a step at each frame until it stands whole.",
      (tester) async {
        setWindowSize(tester, const Size(1280, 800));
        await pumpOnGround(
          tester,
          placedWide(
            ListRowGround(
              padding: const EdgeInsets.all(4),
              onTap: () {},
              child: const Text('Overview'),
            ),
          ),
        );
        final palette = paletteOf(tester, row);
        double ground() => groundShareOf(
          tester,
          row,
          rest: palette.hover.withValues(alpha: 0),
          whole: palette.hover,
        );

        final frames = await hoverIn(tester, row, ground);

        expect(frames, stepsEachFrameTo(1));
      },
    );

    testWidgets(
      'when the mouse leaves it, '
      "then from the next frame its hover's ground goes out a step at each frame until none of it stands.",
      (tester) async {
        setWindowSize(tester, const Size(1280, 800));
        await pumpOnGround(
          tester,
          placedWide(
            ListRowGround(
              padding: const EdgeInsets.all(4),
              onTap: () {},
              child: const Text('Overview'),
            ),
          ),
        );
        final palette = paletteOf(tester, row);
        double ground() => groundShareOf(
          tester,
          row,
          rest: palette.hover.withValues(alpha: 0),
          whole: palette.hover,
        );

        final frames = await hoverOut(tester, row, ground);

        expect(frames, stepsEachFrameTo(0));
      },
    );

    testWidgets(
      'when what it opens comes to show beside its list, '
      "then from the next frame the hover's ground comes in a step at each frame until it stands whole (A659).",
      (tester) async {
        setWindowSize(tester, const Size(1280, 800));
        final beside = ValueNotifier(false);
        addTearDown(beside.dispose);
        await pumpOnGround(
          tester,
          placedWide(
            ValueListenableBuilder(
              valueListenable: beside,
              builder: (context, shows, _) => ListRowGround(
                padding: const EdgeInsets.all(4),
                onTap: () {},
                selected: shows,
                child: const Text('Overview'),
              ),
            ),
          ),
        );
        final palette = paletteOf(tester, row);
        double ground() => groundShareOf(
          tester,
          row,
          rest: palette.hover.withValues(alpha: 0),
          whole: palette.hover,
        );

        beside.value = true;
        await tester.pump();
        final frames = [
          ground(),
          ...await eachFrame(tester, motionLimit, ground),
        ];

        expect(frames, stepsEachFrameTo(1));
      },
    );

    testWidgets('when a screen reader reads the page, '
        'then it finds Overview as a button it can press.', (tester) async {
      setWindowSize(tester, const Size(1280, 800));
      final semantics = tester.ensureSemantics();
      await pumpOnGround(
        tester,
        placedWide(
          ListRowGround(
            padding: const EdgeInsets.all(4),
            onTap: () {},
            child: const Text('Overview'),
          ),
        ),
      );

      final node = tester.getSemantics(find.text('Overview'));
      semantics.dispose();

      expect(
        node,
        matchesSemantics(label: 'Overview', isButton: true, hasTapAction: true),
      );
    });
  });

  group(
    'Given a list row, Overview, at the end of a line whose words join a selection around it, on the desktop,',
    () {
      testWidgets(
        'when a mouse drags from the row to the end of the line after it, '
        'then nothing is selected.',
        (tester) async {
          setWindowSize(tester, const Size(1280, 800));
          String? selected;
          await pumpOnGround(
            tester,
            wideInSelection(
              ListRowGround(
                padding: const EdgeInsets.all(4),
                onTap: () {},
                child: const Text('Overview'),
              ),
              (words) => selected = words,
            ),
          );

          await mouseDrag(
            tester,
            tester.getCenter(find.text('Overview')),
            endOfText(tester, 'After the row'),
          );

          expect(selected ?? '', isEmpty);
        },
      );

      testWidgets(
        'when a mouse drags from the line before it to the end of the one after it, '
        "then the selection holds the three lines' words, the row's among them.",
        (tester) async {
          setWindowSize(tester, const Size(1280, 800));
          String? selected;
          await pumpOnGround(
            tester,
            wideInSelection(
              ListRowGround(
                padding: const EdgeInsets.all(4),
                onTap: () {},
                child: const Text('Overview'),
              ),
              (words) => selected = words,
            ),
          );

          await mouseDrag(
            tester,
            startOfText(tester, 'Before the row'),
            endOfText(tester, 'After the row'),
          );

          expect(selected, 'Before the rowA row to readOverviewAfter the row');
        },
      );
    },
  );

  testWidgets(
    'Given a list row, Overview, on the desktop, under reduced motion, '
    'when the mouse comes onto it, '
    "then at the next frame its hover's ground stands whole, nothing of it easing (motion.md).",
    (tester) async {
      setReducedMotion(tester);
      setWindowSize(tester, const Size(1280, 800));
      await pumpOnGround(
        tester,
        placedWide(
          ListRowGround(
            padding: const EdgeInsets.all(4),
            onTap: () {},
            child: const Text('Overview'),
          ),
        ),
      );
      final row = find.byType(ListRowGround);
      final palette = paletteOf(tester, row);
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(row));
      await tester.pump();

      expect(
        (
          ground: groundShareOf(
            tester,
            row,
            rest: palette.hover.withValues(alpha: 0),
            whole: palette.hover,
          ),
          easing: tester.hasRunningAnimations,
        ),
        (ground: 1.0, easing: false),
      );
    },
  );

  testWidgets(
    "Given a list row, Overview, on the desktop, its hover's ground coming in as the mouse comes onto it, "
    "when a click selects it, its own ground taking the hover's place, "
    'then at the next frame it stands on its own ground, nothing on it easing.',
    (tester) async {
      setWindowSize(tester, const Size(1280, 800));
      var selected = false;
      await pumpOnGround(
        tester,
        placedWide(
          StatefulBuilder(
            builder: (context, setState) => ListRowGround(
              padding: const EdgeInsets.all(4),
              onTap: () => setState(() => selected = true),
              ground: selected ? Palette.of(context).hoverRaised : null,
              child: const Text('Overview'),
            ),
          ),
        ),
      );
      final row = find.byType(ListRowGround);
      final palette = paletteOf(tester, row);
      Color? ground() =>
          (tester
                      .widgetList<DecoratedBox>(
                        find.descendant(
                          of: row,
                          matching: find.byType(DecoratedBox),
                        ),
                      )
                      .first
                      .decoration
                  as BoxDecoration)
              .color;
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(row));
      await tester.pump();

      await mouse.down(tester.getCenter(row));
      await mouse.up();
      await tester.pump();

      expect(
        (ground: ground(), easing: tester.hasRunningAnimations),
        (ground: palette.hoverRaised, easing: false),
      );
    },
  );

  testWidgets('Given a list row, Overview, on the phone, '
      'when you tap 20 px below its centre, '
      'then it opens Overview.', (tester) async {
    setPhoneDrawingSize(tester);
    final opened = <String>[];
    await pumpOnGround(
      tester,
      placedWide(
        ListRowGround(
          padding: const EdgeInsets.all(4),
          onTap: () => opened.add('Overview'),
          child: const Text('Overview'),
        ),
      ),
    );

    await tester.tapAt(
      tester.getCenter(find.byType(ListRowGround)) + const Offset(0, 20),
    );
    await tester.pump();

    expect(opened, ['Overview']);
  });

  testWidgets(
    'Given a list row, Overview, at the end of a line whose words join a selection around it, on the phone, '
    'when its name is pressed long, '
    'then nothing is selected (L144).',
    (tester) async {
      setPhoneDrawingSize(tester);
      String? selected;
      await pumpOnGround(
        tester,
        inSelection(
          SizedBox(
            width: 200,
            child: ListRowGround(
              padding: const EdgeInsets.all(4),
              onTap: () {},
              child: const Text('Overview'),
            ),
          ),
          (words) => selected = words,
        ),
      );

      await tester.longPress(find.text('Overview'));
      await tester.pump();

      expect(selected ?? '', isEmpty);
    },
  );

  group('Given a group row, Reviewed, folded, on the desktop,', () {
    final row = find.byType(GroupRow);

    testWidgets('when it is clicked, '
        'then it unfolds.', (tester) async {
      setWindowSize(tester, const Size(1280, 800));
      final presses = <String>[];
      await pumpOnGround(
        tester,
        placedWide(
          GroupRow(
            label: 'Reviewed',
            info: '4 files',
            onTap: () => presses.add('unfold'),
          ),
        ),
      );

      await tester.tap(row);
      await tester.pump();

      expect(presses, ['unfold']);
    });

    testWidgets(
      'when the mouse comes onto it, '
      "then from the next frame its hover's ground comes in a step at each frame until it stands whole.",
      (tester) async {
        setWindowSize(tester, const Size(1280, 800));
        await pumpOnGround(
          tester,
          placedWide(
            GroupRow(label: 'Reviewed', info: '4 files', onTap: () {}),
          ),
        );
        final palette = paletteOf(tester, row);
        double ground() => groundShareOf(
          tester,
          row,
          rest: palette.hover.withValues(alpha: 0),
          whole: palette.hover,
        );

        final frames = await hoverIn(tester, row, ground);

        expect(frames, stepsEachFrameTo(1));
      },
    );

    testWidgets(
      'when the mouse leaves it, '
      "then from the next frame its hover's ground goes out a step at each frame until none of it stands.",
      (tester) async {
        setWindowSize(tester, const Size(1280, 800));
        await pumpOnGround(
          tester,
          placedWide(
            GroupRow(label: 'Reviewed', info: '4 files', onTap: () {}),
          ),
        );
        final palette = paletteOf(tester, row);
        double ground() => groundShareOf(
          tester,
          row,
          rest: palette.hover.withValues(alpha: 0),
          whole: palette.hover,
        );

        final frames = await hoverOut(tester, row, ground);

        expect(frames, stepsEachFrameTo(0));
      },
    );

    testWidgets(
      'when a screen reader reads the page, '
      'then it finds a folded button labelled Reviewed that it can press, as before.',
      (tester) async {
        setWindowSize(tester, const Size(1280, 800));
        final semantics = tester.ensureSemantics();
        await pumpOnGround(
          tester,
          placedWide(
            GroupRow(label: 'Reviewed', info: '4 files', onTap: () {}),
          ),
        );

        final node = tester.getSemantics(find.bySemanticsLabel('Reviewed'));
        semantics.dispose();

        expect(
          node,
          matchesSemantics(
            label: 'Reviewed',
            isButton: true,
            hasExpandedState: true,
            hasTapAction: true,
          ),
        );
      },
    );
  });

  group(
    'Given a group row, Reviewed, at the end of a line whose words join a selection around it, on the desktop,',
    () {
      testWidgets(
        'when a mouse drags from the row to the end of the line after it, '
        'then nothing is selected.',
        (tester) async {
          setWindowSize(tester, const Size(1280, 800));
          String? selected;
          await pumpOnGround(
            tester,
            wideInSelection(
              GroupRow(label: 'Reviewed', info: '4 files', onTap: () {}),
              (words) => selected = words,
            ),
          );

          await mouseDrag(
            tester,
            tester.getCenter(find.text('Reviewed')),
            endOfText(tester, 'After the row'),
          );

          expect(selected ?? '', isEmpty);
        },
      );

      testWidgets(
        'when a mouse drags from the line before it to the end of the one after it, '
        "then the selection holds the three lines' words, and none of the row's.",
        (tester) async {
          setWindowSize(tester, const Size(1280, 800));
          String? selected;
          await pumpOnGround(
            tester,
            wideInSelection(
              GroupRow(label: 'Reviewed', info: '4 files', onTap: () {}),
              (words) => selected = words,
            ),
          );

          await mouseDrag(
            tester,
            startOfText(tester, 'Before the row'),
            endOfText(tester, 'After the row'),
          );

          expect(selected, 'Before the rowA row to readAfter the row');
        },
      );
    },
  );

  testWidgets(
    'Given a group row, Reviewed, folded, on the desktop, under reduced motion, '
    'when the mouse comes onto it, '
    "then at the next frame its hover's ground stands whole, nothing of it easing (motion.md).",
    (tester) async {
      setReducedMotion(tester);
      setWindowSize(tester, const Size(1280, 800));
      await pumpOnGround(
        tester,
        placedWide(GroupRow(label: 'Reviewed', info: '4 files', onTap: () {})),
      );
      final row = find.byType(GroupRow);
      final palette = paletteOf(tester, row);
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(row));
      await tester.pump();

      expect(
        (
          ground: groundShareOf(
            tester,
            row,
            rest: palette.hover.withValues(alpha: 0),
            whole: palette.hover,
          ),
          easing: tester.hasRunningAnimations,
        ),
        (ground: 1.0, easing: false),
      );
    },
  );

  testWidgets('Given a group row, Reviewed, on the phone, '
      'when you tap 20 px below its centre, '
      'then it unfolds.', (tester) async {
    setPhoneDrawingSize(tester);
    final presses = <String>[];
    await pumpOnGround(
      tester,
      placedWide(
        GroupRow(
          label: 'Reviewed',
          info: '4 files',
          onTap: () => presses.add('unfold'),
        ),
      ),
    );

    await tester.tapAt(
      tester.getCenter(find.byType(GroupRow)) + const Offset(0, 20),
    );
    await tester.pump();

    expect(presses, ['unfold']);
  });

  group('Given the rail at rest, on the desktop,', () {
    final search = railRowOf('Search');

    testWidgets("when Search's row is clicked, "
        'then Search opens.', (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

      await tester.tap(search);
      await letItEnd(tester);

      expect(openChatOf(tester), ChatState.search.id);
    });

    testWidgets("when Search's row is right-clicked, "
        'then its menu opens.', (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

      await rightClick(tester, search);

      expect(chatMenu, findsOneWidget);
    });

    testWidgets(
      "when the mouse comes onto Search's row, "
      "then from the next frame its hover's ground comes in a step at each frame until it stands whole.",
      (tester) async {
        await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
        final whole = rowGround(tester.element(search));
        double ground() => groundShareOf(
          tester,
          search,
          rest: whole.withValues(alpha: 0),
          whole: whole,
        );

        final frames = await hoverIn(tester, search, ground);

        expect(frames, stepsEachFrameTo(1));
      },
    );

    testWidgets(
      "when the mouse leaves Search's row, "
      "then from the next frame its hover's ground goes out a step at each frame until none of it stands.",
      (tester) async {
        await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
        final whole = rowGround(tester.element(search));
        double ground() => groundShareOf(
          tester,
          search,
          rest: whole.withValues(alpha: 0),
          whole: whole,
        );

        final frames = await hoverOut(tester, search, ground);

        expect(frames, stepsEachFrameTo(0));
      },
    );

    testWidgets(
      'when a screen reader reads the rail, '
      "then it finds Search's row, which it can press, saying its name, its project, its line and its time.",
      (tester) async {
        final semantics = tester.ensureSemantics();
        await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

        final row = tester.getSemantics(
          find.descendant(of: search, matching: find.byType(LayoutTable)),
        );
        final heard = (
          pressed: row.getSemanticsData().hasAction(SemanticsAction.tap),
          words: row.label,
        );
        semantics.dispose();

        expect(heard, (
          pressed: true,
          words:
              'Search, Larch\n'
              'Two layouts are ready, captured at both widths in light and dark.\n'
              '14:29',
        ));
      },
    );
  });

  testWidgets(
    'Given the rail at rest, on the desktop, under reduced motion, '
    "when the mouse comes onto Search's row, "
    "then at the next frame its hover's ground stands whole, nothing of it easing (motion.md).",
    (tester) async {
      setReducedMotion(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      final search = railRowOf('Search');
      final whole = rowGround(tester.element(search));
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(search));
      await tester.pump();

      expect(
        (
          ground: groundShareOf(
            tester,
            search,
            rest: whole.withValues(alpha: 0),
            whole: whole,
          ),
          easing: tester.hasRunningAnimations,
        ),
        (ground: 1.0, easing: false),
      );
    },
  );

  group("Given Design pages open on its threads' lines, on the desktop,", () {
    late FakeBackend backend;
    final pill = pillOf(Threaded.context);

    setUp(() {
      backend = Threaded.backend();
    });

    testWidgets("when A context with no window's line is clicked, "
        'then the panel shows its thread whole, focused.', (tester) async {
      await startThreaded(tester, backend);

      await tester.tap(pill);
      await tester.pumpAndSettle();

      expect(
        (
          threads: panelOf(tester).threadsShown,
          shows: panelOf(tester).threadShows,
          look: lookOf(tester, Threaded.context),
        ),
        (
          threads: Threaded.chat.id,
          shows: ThreadFocus(Threaded.context.id),
          look: ThreadCardLook.whole,
        ),
      );
    });

    testWidgets(
      "when the mouse comes onto A context with no window's line, "
      "then from the next frame its hover's ground comes in a step at each frame until it stands whole.",
      (tester) async {
        await startThreaded(tester, backend);
        final palette = paletteOf(tester, pill);
        double ground() => groundShareOf(
          tester,
          pill,
          rest: palette.hoverRaised.withValues(alpha: 0),
          whole: palette.hoverRaised,
        );

        final frames = await hoverIn(tester, pill, ground);

        expect(frames, stepsEachFrameTo(1));
      },
    );

    testWidgets(
      "when the mouse leaves A context with no window's line, "
      "then from the next frame its hover's ground goes out a step at each frame until none of it stands.",
      (tester) async {
        await startThreaded(tester, backend);
        final palette = paletteOf(tester, pill);
        double ground() => groundShareOf(
          tester,
          pill,
          rest: palette.hoverRaised.withValues(alpha: 0),
          whole: palette.hoverRaised,
        );

        final frames = await hoverOut(tester, pill, ground);

        expect(frames, stepsEachFrameTo(0));
      },
    );

    testWidgets(
      "when a mouse drags from A context with no window's line to the end of the message after it, "
      'then nothing is selected.',
      (tester) async {
        await startThreaded(tester, backend);
        final answer = find.descendant(
          of: find.byType(ThreadView),
          matching: find.text(Threaded.answerContext.text),
        );

        await mouseDrag(
          tester,
          tester.getCenter(pill),
          tester.getRect(answer).bottomRight - const Offset(2, 4),
        );

        expect(paragraphOf(tester, answer).selections, isEmpty);
      },
    );

    testWidgets(
      'when a screen reader reads the chat, '
      'then it finds a button it can press for the thread A context with no window.',
      (tester) async {
        final semantics = tester.ensureSemantics();
        await startThreaded(tester, backend);

        final node = tester.getSemantics(pill);
        semantics.dispose();

        expect(
          node,
          matchesSemantics(
            label: 'Thread A context with no window, 4 replies',
            isButton: true,
            hasSelectedState: true,
            hasTapAction: true,
          ),
        );
      },
    );
  });

  testWidgets(
    "Given Design pages open on its threads' lines, on the desktop, under reduced motion, "
    "when the mouse comes onto A context with no window's line, "
    "then at the next frame its hover's ground stands whole, nothing of it easing (motion.md).",
    (tester) async {
      setReducedMotion(tester);
      await startThreaded(tester, Threaded.backend());
      final pill = pillOf(Threaded.context);
      final palette = paletteOf(tester, pill);
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(pill));
      await tester.pump();

      expect(
        (
          ground: groundShareOf(
            tester,
            pill,
            rest: palette.hoverRaised.withValues(alpha: 0),
            whole: palette.hoverRaised,
          ),
          easing: tester.hasRunningAnimations,
        ),
        (ground: 1.0, easing: false),
      );
    },
  );

  testWidgets("Given Design pages open on its threads' lines, on the phone, "
      "when you tap 20 px below the centre of A context with no window's line, "
      'then its thread opens whole, focused.', (tester) async {
    await startThreadedPhone(tester, Threaded.backend());

    await tester.tapAt(
      tester.getCenter(pillOf(Threaded.context)) + const Offset(0, 20),
    );
    await tester.pumpAndSettle();

    expect(
      (
        threads: panelOf(tester).threadsShown,
        shows: panelOf(tester).threadShows,
        look: lookOf(tester, Threaded.context),
      ),
      (
        threads: Threaded.chat.id,
        shows: ThreadFocus(Threaded.context.id),
        look: ThreadCardLook.whole,
      ),
    );
  });

  group("Given the page's machine on the status bar,", () {
    late FakeBackend backend;
    final ram = controlOf(onBar(find.text('55%')));

    setUp(() {
      backend = FakeBackend(machine: MachinePage.drawn);
    });

    testWidgets("when RAM's figure is clicked, "
        'then the Machine panel opens.', (tester) async {
      await showDesktop(tester, backend);

      await openMachinePanel(tester, find.text('55%'));

      expect(machinePanel, findsOneWidget);
    });

    testWidgets(
      "when the mouse comes onto RAM's figure, "
      "then from the next frame its hover's ground comes in a step at each frame until it stands whole.",
      (tester) async {
        await showDesktop(tester, backend);
        final palette = paletteOf(tester, ram);
        double ground() => groundShareOf(
          tester,
          ram,
          rest: palette.hoverRaised.withValues(alpha: 0),
          whole: palette.hoverRaised,
        );

        final frames = await hoverIn(tester, ram, ground);

        expect(frames, stepsEachFrameTo(1));
      },
    );

    testWidgets(
      "when the mouse leaves RAM's figure, "
      "then from the next frame its hover's ground goes out a step at each frame until none of it stands.",
      (tester) async {
        await showDesktop(tester, backend);
        final palette = paletteOf(tester, ram);
        double ground() => groundShareOf(
          tester,
          ram,
          rest: palette.hoverRaised.withValues(alpha: 0),
          whole: palette.hoverRaised,
        );

        final frames = await hoverOut(tester, ram, ground);

        expect(frames, stepsEachFrameTo(0));
      },
    );

    testWidgets(
      'when a screen reader reads the bar, '
      "then it finds RAM's button, labelled with its tip, that it can press, as before.",
      (tester) async {
        final semantics = tester.ensureSemantics();
        await showDesktop(tester, backend);

        final node = tester.getSemantics(
          find.bySemanticsLabel('Memory: 44 of 80 GB in use'),
        );
        semantics.dispose();

        expect(
          node,
          matchesSemantics(
            label: 'Memory: 44 of 80 GB in use',
            isButton: true,
            hasTapAction: true,
          ),
        );
      },
    );
  });

  testWidgets(
    "Given the page's machine on the status bar, under reduced motion, "
    "when the mouse comes onto RAM's figure, "
    "then from the next frame its hover's ground stands whole at each frame, none of it easing (motion.md).",
    (tester) async {
      setReducedMotion(tester);
      await showDesktop(tester, FakeBackend(machine: MachinePage.drawn));
      final ram = controlOf(onBar(find.text('55%')));
      final palette = paletteOf(tester, ram);
      double ground() => groundShareOf(
        tester,
        ram,
        rest: palette.hoverRaised.withValues(alpha: 0),
        whole: palette.hoverRaised,
      );

      final frames = await hoverIn(tester, ram, ground);

      expect(frames, everyElement(1.0));
    },
  );

  group("Given a project's view row, Notes, counting 2, on the desktop,", () {
    final row = find.byType(ProjectViewRow);

    testWidgets('when it is clicked, '
        'then it opens Notes.', (tester) async {
      setWindowSize(tester, const Size(1280, 800));
      final opened = <String>[];
      await pumpOnGround(
        tester,
        placedWide(
          ProjectViewRow(
            glyph: Glyphs.note,
            label: 'Notes',
            count: 2,
            selected: false,
            onTap: () => opened.add('Notes'),
          ),
        ),
      );

      await tester.tap(row);
      await tester.pump();

      expect(opened, ['Notes']);
    });

    testWidgets(
      'when the mouse comes onto it, '
      "then from the next frame its hover's ground comes in a step at each frame until it stands whole.",
      (tester) async {
        setWindowSize(tester, const Size(1280, 800));
        await pumpOnGround(
          tester,
          placedWide(
            ProjectViewRow(
              glyph: Glyphs.note,
              label: 'Notes',
              count: 2,
              selected: false,
              onTap: () {},
            ),
          ),
        );
        final whole = rowGround(tester.element(row));
        double ground() => groundShareOf(
          tester,
          row,
          rest: whole.withValues(alpha: 0),
          whole: whole,
        );

        final frames = await hoverIn(tester, row, ground);

        expect(frames, stepsEachFrameTo(1));
      },
    );

    testWidgets(
      'when the mouse leaves it, '
      "then from the next frame its hover's ground goes out a step at each frame until none of it stands.",
      (tester) async {
        setWindowSize(tester, const Size(1280, 800));
        await pumpOnGround(
          tester,
          placedWide(
            ProjectViewRow(
              glyph: Glyphs.note,
              label: 'Notes',
              count: 2,
              selected: false,
              onTap: () {},
            ),
          ),
        );
        final whole = rowGround(tester.element(row));
        double ground() => groundShareOf(
          tester,
          row,
          rest: whole.withValues(alpha: 0),
          whole: whole,
        );

        final frames = await hoverOut(tester, row, ground);

        expect(frames, stepsEachFrameTo(0));
      },
    );

    testWidgets(
      'when it is selected, '
      'then from the next frame its icon darkens from ink-2 a step at each frame until it stands in ink.',
      (tester) async {
        setWindowSize(tester, const Size(1280, 800));
        final selected = ValueNotifier(false);
        addTearDown(selected.dispose);
        await pumpOnGround(
          tester,
          placedWide(
            ValueListenableBuilder(
              valueListenable: selected,
              builder: (context, chosen, _) => ProjectViewRow(
                glyph: Glyphs.note,
                label: 'Notes',
                count: 2,
                selected: chosen,
                onTap: () {},
              ),
            ),
          ),
        );
        final palette = paletteOf(tester, row);
        double darker() {
          final colour = tester
              .widget<Glyph>(
                find.descendant(of: row, matching: find.byType(Glyph)),
              )
              .color!;
          return (colour.r - palette.ink2.r) / (palette.ink.r - palette.ink2.r);
        }

        selected.value = true;
        await tester.pump();
        final choosing = darker();
        final frames = await eachFrame(tester, motionLimit, darker);

        expect([choosing, ...frames], stepsEachFrameTo(1));
      },
    );

    testWidgets(
      'when a screen reader reads the page, '
      'then it finds a button labelled Notes, its value 2, that it can press, as before.',
      (tester) async {
        setWindowSize(tester, const Size(1280, 800));
        final semantics = tester.ensureSemantics();
        await pumpOnGround(
          tester,
          placedWide(
            ProjectViewRow(
              glyph: Glyphs.note,
              label: 'Notes',
              count: 2,
              selected: false,
              onTap: () {},
            ),
          ),
        );

        final node = tester.getSemantics(find.bySemanticsLabel('Notes'));
        semantics.dispose();

        expect(
          node,
          matchesSemantics(
            label: 'Notes',
            value: '2',
            isButton: true,
            hasSelectedState: true,
            hasTapAction: true,
          ),
        );
      },
    );
  });

  testWidgets(
    "Given a project's view row, Notes, counting 2, on the desktop, under reduced motion, "
    'when the mouse comes onto it, '
    "then at the next frame its hover's ground stands whole, nothing of it easing (motion.md).",
    (tester) async {
      setReducedMotion(tester);
      setWindowSize(tester, const Size(1280, 800));
      await pumpOnGround(
        tester,
        placedWide(
          ProjectViewRow(
            glyph: Glyphs.note,
            label: 'Notes',
            count: 2,
            selected: false,
            onTap: () {},
          ),
        ),
      );
      final row = find.byType(ProjectViewRow);
      final whole = rowGround(tester.element(row));
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(row));
      await tester.pump();

      expect(
        (
          ground: groundShareOf(
            tester,
            row,
            rest: whole.withValues(alpha: 0),
            whole: whole,
          ),
          // The tip with its name stands beside it by then, and follows it
          // from a callback that asks for no frame.
          easing: moving(tester),
        ),
        (ground: 1.0, easing: false),
      );
    },
  );

  testWidgets(
    "Given a project's view row, Notes, selected, on the desktop, "
    'when the mouse comes onto it, '
    'then its icon and its ground stand as they stood at each frame, nothing on it easing.',
    (tester) async {
      setWindowSize(tester, const Size(1280, 800));
      await pumpOnGround(
        tester,
        placedWide(
          ProjectViewRow(
            glyph: Glyphs.note,
            label: 'Notes',
            selected: true,
            onTap: () {},
          ),
        ),
      );
      final row = find.byType(ProjectViewRow);
      // Read on the row alone: the tip with its name fades in beside it.
      ({Color? ink, Color? ground}) look() => (
        ink: tester
            .widget<Glyph>(
              find.descendant(of: row, matching: find.byType(Glyph)),
            )
            .color,
        ground:
            (tester
                        .widgetList<DecoratedBox>(
                          find.descendant(
                            of: row,
                            matching: find.byType(DecoratedBox),
                          ),
                        )
                        .first
                        .decoration
                    as BoxDecoration)
                .color,
      );
      final stood = look();
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(row));
      await tester.pump();
      final onto = look();
      final frames = await eachFrame(tester, motionLimit, look);

      expect([onto, ...frames], everyElement(stood));
    },
  );

  testWidgets("Given a project's view row, Notes, on the phone, "
      'when you tap 1 px below its bottom edge, '
      'then it opens Notes.', (tester) async {
    setPhoneDrawingSize(tester);
    final opened = <String>[];
    await pumpOnGround(
      tester,
      placedWide(
        ProjectViewRow(
          glyph: Glyphs.note,
          label: 'Notes',
          selected: false,
          onTap: () => opened.add('Notes'),
        ),
      ),
    );

    await tester.tapAt(
      tester.getRect(find.byType(ProjectViewRow)).bottomCenter +
          const Offset(0, 1),
    );
    await tester.pump();

    expect(opened, ['Notes']);
  });

  group('Given the path bar over lib/src/app.dart, on the desktop,', () {
    final lib = controlOf(find.text('lib'));

    testWidgets(
      "when lib's segment is clicked, "
      'then its menu opens on what stands beside it, pubspec.yaml among them.',
      (tester) async {
        setWindowSize(tester, const Size(1280, 800));
        await pumpOnGround(
          tester,
          placed(
            CodePathBar(
              path: 'lib/src/app.dart',
              tree: appTree,
              onFile: (_) {},
            ),
          ),
        );

        await tester.tap(lib);
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byType(MenuPanel),
            matching: find.text('pubspec.yaml'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      "when the mouse comes onto lib's segment, "
      "then from the next frame its hover's ground comes in a step at each frame until it stands whole.",
      (tester) async {
        setWindowSize(tester, const Size(1280, 800));
        await pumpOnGround(
          tester,
          placed(
            CodePathBar(
              path: 'lib/src/app.dart',
              tree: appTree,
              onFile: (_) {},
            ),
          ),
        );
        final palette = paletteOf(tester, lib);
        double ground() => groundShareOf(
          tester,
          lib,
          rest: palette.hover.withValues(alpha: 0),
          whole: palette.hover,
        );

        final frames = await hoverIn(tester, lib, ground);

        expect(frames, stepsEachFrameTo(1));
      },
    );

    testWidgets(
      "when the mouse leaves lib's segment, "
      "then from the next frame its hover's ground goes out a step at each frame until none of it stands.",
      (tester) async {
        setWindowSize(tester, const Size(1280, 800));
        await pumpOnGround(
          tester,
          placed(
            CodePathBar(
              path: 'lib/src/app.dart',
              tree: appTree,
              onFile: (_) {},
            ),
          ),
        );
        final palette = paletteOf(tester, lib);
        double ground() => groundShareOf(
          tester,
          lib,
          rest: palette.hover.withValues(alpha: 0),
          whole: palette.hover,
        );

        final frames = await hoverOut(tester, lib, ground);

        expect(frames, stepsEachFrameTo(0));
      },
    );

    testWidgets(
      'when a screen reader reads the bar, '
      "then it finds lib's segment, a button labelled lib that it can press.",
      (tester) async {
        setWindowSize(tester, const Size(1280, 800));
        final semantics = tester.ensureSemantics();
        await pumpOnGround(
          tester,
          placed(
            CodePathBar(
              path: 'lib/src/app.dart',
              tree: appTree,
              onFile: (_) {},
            ),
          ),
        );

        final node = tester.getSemantics(lib);
        semantics.dispose();

        expect(
          node,
          matchesSemantics(label: 'lib', isButton: true, hasTapAction: true),
        );
      },
    );
  });

  group(
    'Given the path bar over lib/src/app.dart, at the end of a line whose words join a selection around it, on the desktop,',
    () {
      testWidgets(
        "when a mouse drags from lib's segment to the end of the line after it, "
        'then nothing is selected.',
        (tester) async {
          setWindowSize(tester, const Size(1280, 800));
          String? selected;
          await pumpOnGround(
            tester,
            inSelection(
              CodePathBar(
                path: 'lib/src/app.dart',
                tree: appTree,
                onFile: (_) {},
              ),
              (words) => selected = words,
            ),
          );

          await mouseDrag(
            tester,
            tester.getCenter(find.text('lib')),
            endOfText(tester, 'After the row'),
          );

          expect(selected ?? '', isEmpty);
        },
      );

      testWidgets(
        'when a mouse drags from the line before it to the end of the one after it, '
        "then the selection holds the three lines' words, and none of the bar's.",
        (tester) async {
          setWindowSize(tester, const Size(1280, 800));
          String? selected;
          await pumpOnGround(
            tester,
            inSelection(
              CodePathBar(
                path: 'lib/src/app.dart',
                tree: appTree,
                onFile: (_) {},
              ),
              (words) => selected = words,
            ),
          );

          await mouseDrag(
            tester,
            startOfText(tester, 'Before the row'),
            endOfText(tester, 'After the row'),
          );

          expect(selected, 'Before the rowA row to readAfter the row');
        },
      );
    },
  );

  testWidgets(
    'Given the path bar over lib/src/app.dart, on the phone, '
    "when you tap 20 px below the centre of lib's segment, "
    'then its menu opens on what stands beside it, pubspec.yaml among them.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpOnGround(
        tester,
        placed(
          CodePathBar(path: 'lib/src/app.dart', tree: appTree, onFile: (_) {}),
        ),
      );

      await tester.tapAt(
        tester.getCenter(controlOf(find.text('lib'))) + const Offset(0, 20),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(MenuPanel),
          matching: find.text('pubspec.yaml'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given the path bar over lib/src/app.dart, on the desktop, under reduced motion, '
    "when the mouse comes onto lib's segment, "
    "then at the next frame its hover's ground stands whole, nothing of it easing (motion.md).",
    (tester) async {
      setReducedMotion(tester);
      setWindowSize(tester, const Size(1280, 800));
      await pumpOnGround(
        tester,
        placed(
          CodePathBar(path: 'lib/src/app.dart', tree: appTree, onFile: (_) {}),
        ),
      );
      final lib = controlOf(find.text('lib'));
      final palette = paletteOf(tester, lib);
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(lib));
      await tester.pump();

      expect(
        (
          ground: groundShareOf(
            tester,
            lib,
            rest: palette.hover.withValues(alpha: 0),
            whole: palette.hover,
          ),
          easing: tester.hasRunningAnimations,
        ),
        (ground: 1.0, easing: false),
      );
    },
  );
}
