import 'dart:ui' show SemanticsAction;

import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart' show openRunsOn;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../shell/agent_card_test.dart' show openAgents;
import 'popover_sheet_test.dart' as sheet;

void main() {
  testWidgets('Given a project sheet open on the phone, '
      'when a downward swipe is cancelled, '
      'then the sheet settles open or closed within the motion limit.', (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    await sheet.pumpNewChat(tester);
    await sheet.openMenu(tester, 'Larch');
    final open = tester.getRect(sheet.menu);

    final gesture = await tester.startGesture(open.center);
    await gesture.moveBy(const Offset(0, 20));
    await gesture.moveBy(const Offset(0, 16));
    await tester.pump();
    final followed = tester.getRect(sheet.menu).top > open.top;
    await gesture.cancel();
    await tester.pump();
    final duration = await settle(tester);
    final settled =
        sheet.menu.evaluate().isEmpty || tester.getRect(sheet.menu) == open;

    expect(followed, isTrue);
    expect(duration, lessThanOrEqualTo(motionLimit));
    expect(settled, isTrue);
  });

  testWidgets('Given a new chat on the phone with a screen reader, '
      'when its card opens and its agents drop down, '
      'then the screen reader can find the Codex choice and its press.', (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    final semantics = tester.ensureSemantics();
    await sheet.pumpNewChat(tester);

    await openRunsOn(tester);
    await openAgents(tester);

    final choices = tester.semantics
        .simulatedAccessibilityTraversal()
        .map((node) => node.getSemanticsData())
        .where((data) => data.label == 'Codex')
        .toList();
    semantics.dispose();

    expect(choices, hasLength(1));
    expect(choices.single.hasAction(SemanticsAction.tap), isTrue);
  });

  testWidgets('Given a new chat on the desktop with a screen reader, '
      'when its card opens and its agents drop down, '
      'then the screen reader can find the Codex choice and its press.', (
    tester,
  ) async {
    setWindowSize(tester, const Size(1280, 800));
    final semantics = tester.ensureSemantics();
    await sheet.pumpNewChat(tester);

    await openRunsOn(tester);
    await openAgents(tester);
    final choices = tester.semantics
        .simulatedAccessibilityTraversal()
        .map((node) => node.getSemanticsData())
        .where((data) => data.label == 'Codex')
        .toList();
    semantics.dispose();

    expect(choices, hasLength(1));
    expect(choices.single.hasAction(SemanticsAction.tap), isTrue);
  });

  testWidgets(
    'Given a phone menu with more projects than fit above its keyboard, '
    'when the first project is brought into view and tapped, '
    'then that project can be chosen.',
    (tester) async {
      setPhoneDrawingSize(tester);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await sheet.pumpNewChat(
        tester,
        chats: [
          ChatState.search,
          for (var index = 0; index < 30; index++)
            Chat(
              id: ChatId(100 + index),
              name: 'Task $index',
              project: 'Folder $index',
              projectId: ProjectId(100 + index),
              folder: '/scratch/Folder $index',
              latestAt: DateTime(
                2026,
                11,
                7,
              ).subtract(Duration(minutes: index)),
            ),
        ],
      );
      await sheet.openMenu(tester, 'Larch');

      await tester.ensureVisible(find.text('Folder 0'));
      await tester.tap(find.text('Folder 0'), warnIfMissed: false);
      await tester.pump();

      expect(sheet.chip('Folder 0'), findsOneWidget);
    },
  );

  testWidgets('Given a phone button inside a clipped scrolling region, '
      'when the area outside that region is tapped, '
      'then the clipped button does not receive the tap.', (tester) async {
    setPhoneDrawingSize(tester);
    final pressed = <String>[];
    await pumpFrame(
      tester,
      Ground(
        child: Stack(
          children: [
            Positioned(
              left: 100,
              top: 100,
              width: 100,
              height: 100,
              child: ListView(
                children: [
                  Align(
                    alignment: Alignment.topLeft,
                    child: IconButtonGhost(
                      glyph: Glyphs.plus,
                      label: 'Add',
                      onPressed: () => pressed.add('Add'),
                    ),
                  ),
                  const SizedBox(height: 300),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    await tester.tapAt(const Offset(112, 95));
    await tester.pump();

    expect(pressed, isEmpty);
  });

  testWidgets('Given a phone button with extra touch space on a static page, '
      'when a finger starts in that space and drags away before release, '
      'then the button is not pressed.', (tester) async {
    setPhoneDrawingSize(tester);
    final presses = <String>[];
    await pumpFrame(
      tester,
      Ground(
        child: Center(
          child: IconButtonGhost(
            glyph: Glyphs.plus,
            label: 'Add',
            onPressed: () => presses.add('Add'),
          ),
        ),
      ),
    );
    final centre = tester.getCenter(find.byType(IconButtonGhost));

    await tester.dragFrom(centre + const Offset(20, 0), const Offset(0, 150));
    await tester.pump();

    expect(presses, isEmpty);
  });
}
