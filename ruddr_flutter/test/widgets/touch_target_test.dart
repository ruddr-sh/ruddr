import 'package:clock/clock.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/copy_button.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/shell/needs_you.dart';
import 'package:ruddr_flutter/src/shell/new_chat.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:ruddr_flutter/src/widgets/jump_button.dart';
import 'package:ruddr_flutter/src/widgets/quiet_scrollbar.dart';
import 'package:ruddr_flutter/src/widgets/touch_target.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart' show AgentValue;

import '../shell/agent_card_test.dart' show agentValue, openAgents;
import '../support/app.dart' show newChatDoor;
import '../support/fixtures.dart';
import '../support/keys.dart' show justAbove, tipSays;
import '../support/motion.dart';
import '../shell/team_lines_test.dart' show clipboardOf;
import '../support/phone.dart';
import 'quiet_scrollbar_test.dart' show thumbRect;

/// A 24 px button, labelled [label], whose presses go into [presses].
IconButtonGhost button(String label, List<String> presses) => IconButtonGhost(
  glyph: Glyphs.plus,
  label: label,
  onPressed: () => presses.add(label),
);

/// Finds the button labelled [label].
Finder buttonOf(String label) => find.byWidgetPredicate(
  (widget) => widget is IconButtonGhost && widget.label == label,
);

/// Starts [content] on the page's ground, under the app's root.
Future<void> pumpOnGround(WidgetTester tester, Widget content) =>
    pumpFrame(tester, Ground(child: content));

/// Finds [text] in the open chat's thread.
Finder inThread(String text) =>
    find.descendant(of: find.byType(ThreadView), matching: find.text(text));

/// The ⋯ over an open run's lines.
final rest = find.byTooltip('Show the rest');

/// [rows] 40 px rows on [controller], after [above], with the app's one
/// scrollbar at their edge.
Widget rowsWithThumb(
  ScrollController controller, {
  required int rows,
  required Widget above,
}) => ScrollConfiguration(
  behavior: const AppScrollBehavior(),
  child: ListView(
    controller: controller,
    children: [
      above,
      for (var row = 0; row < rows; row++)
        SizedBox(height: 40, child: Text('Row $row')),
    ],
  ),
);

/// Scrolls the rows up [by] with a drag, as you do, and lets their thumb
/// show.
Future<void> scrollRows(WidgetTester tester, double by) async {
  await tester.drag(find.text('Row 2'), Offset(0, -by));
  await settle(tester);
}

/// Starts Search's chat on the phone, with its thread as the page draws it.
Future<void> pumpSearch(WidgetTester tester, {FakeBackend? backend}) async {
  setPhoneDrawingSize(tester);
  await pumpFrame(
    tester,
    PhoneChat(chat: ChatState.search.id),
    backend:
        backend ??
        FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
  );
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Starts the chat area on the phone, with a new chat opened from Search,
/// as + does.
Future<void> pumpNewChat(WidgetTester tester) async {
  setPhoneDrawingSize(tester);
  await pumpFrame(
    tester,
    const Ground(child: ChatArea()),
    backend: FakeBackend(chats: ChatState.atRest),
    seeds: () => 'as56',
  );
  final container = ProviderScope.containerOf(
    tester.element(find.byType(ChatArea)),
  );
  container.read(openChatIdProvider.notifier).open(ChatState.search.id);
  await tester.pump();
  await tester.pump(motionLimit);
  container.read(newChatProvider.notifier).open();
  await tester.pump();
  await tester.pump();
  await tester.pump(motionLimit);
}

void main() {
  group('Given a 24 px button on the phone,', () {
    testWidgets('when you tap 20 px right of its centre, '
        'then the button is pressed.', (tester) async {
      setPhoneDrawingSize(tester);
      final presses = <String>[];
      await pumpOnGround(
        tester,
        Stack(
          children: [
            Positioned(left: 100, top: 100, child: button('New chat', presses)),
          ],
        ),
      );

      await tester.tapAt(const Offset(112 + 20, 112));
      await tester.pump();

      expect(presses, ['New chat']);
    });

    testWidgets('when you press long 20 px right of its centre, '
        'then its tip says New chat.', (tester) async {
      setPhoneDrawingSize(tester);
      await pumpOnGround(
        tester,
        Stack(
          children: [
            Positioned(left: 100, top: 100, child: button('New chat', [])),
          ],
        ),
      );

      await tester.longPressAt(const Offset(112 + 20, 112));
      await tester.pump();

      expect(tipSays(buttonOf('New chat'), 'New chat'), findsOneWidget);
    });

    testWidgets('when you tap 23 px right of its centre and 23 px below it, '
        'then the button is pressed.', (tester) async {
      setPhoneDrawingSize(tester);
      final presses = <String>[];
      await pumpOnGround(
        tester,
        Stack(
          children: [
            Positioned(left: 100, top: 100, child: button('New chat', presses)),
          ],
        ),
      );

      await tester.tapAt(const Offset(112 + 23, 112 + 23));
      await tester.pump();

      expect(presses, ['New chat']);
    });

    testWidgets('when you tap 25 px right of its centre, '
        'then nothing is pressed.', (tester) async {
      setPhoneDrawingSize(tester);
      final presses = <String>[];
      await pumpOnGround(
        tester,
        Stack(
          children: [
            Positioned(left: 100, top: 100, child: button('New chat', presses)),
          ],
        ),
      );

      await tester.tapAt(const Offset(112 + 25, 112));
      await tester.pump();

      expect(presses, isEmpty);
    });

    testWidgets('when it shows, '
        'then it is drawn smaller than its touch.', (tester) async {
      setPhoneDrawingSize(tester);
      await pumpOnGround(
        tester,
        Stack(
          children: [
            Positioned(left: 100, top: 100, child: button('New chat', [])),
          ],
        ),
      );

      expect(
        tester.getSize(buttonOf('New chat')),
        lessThan(const Size.square(minTouch)),
      );
    });

    testWidgets(
      'when it shows, '
      'then screen readers find it 48 px square, with its label and its press.',
      (tester) async {
        setPhoneDrawingSize(tester);
        final semantics = tester.ensureSemantics();
        await pumpOnGround(
          tester,
          Stack(
            children: [
              Positioned(left: 100, top: 100, child: button('New chat', [])),
            ],
          ),
        );

        final node = tester.getSemantics(buttonOf('New chat'));
        semantics.dispose();

        expect(node.rect.size, const Size.square(minTouch));
        expect(
          node,
          matchesSemantics(
            label: 'New chat',
            isButton: true,
            hasEnabledState: true,
            isEnabled: true,
            hasTapAction: true,
          ),
        );
      },
    );
  });

  testWidgets('Given a 24 px button on the desktop, '
      'when you tap 20 px right of its centre, '
      'then nothing is pressed.', (tester) async {
    setWindowSize(tester, const Size(1280, 800));
    final presses = <String>[];
    await pumpOnGround(
      tester,
      Stack(
        children: [
          Positioned(left: 100, top: 100, child: button('New chat', presses)),
        ],
      ),
    );

    await tester.tapAt(const Offset(112 + 20, 112));
    await tester.pump();

    expect(presses, isEmpty);
  });

  group('Given two 24 px buttons 8 px apart on the phone,', () {
    testWidgets('when you tap 3 px right of the left one, '
        'then the left one is pressed.', (tester) async {
      setPhoneDrawingSize(tester);
      final presses = <String>[];
      await pumpOnGround(
        tester,
        Stack(
          children: [
            Positioned(left: 100, top: 100, child: button('Left', presses)),
            Positioned(left: 132, top: 100, child: button('Right', presses)),
          ],
        ),
      );

      await tester.tapAt(const Offset(124 + 3, 112));
      await tester.pump();

      expect(presses, ['Left']);
    });

    testWidgets('when you tap 3 px left of the right one, '
        'then the right one is pressed.', (tester) async {
      setPhoneDrawingSize(tester);
      final presses = <String>[];
      await pumpOnGround(
        tester,
        Stack(
          children: [
            Positioned(left: 100, top: 100, child: button('Left', presses)),
            Positioned(left: 132, top: 100, child: button('Right', presses)),
          ],
        ),
      );

      await tester.tapAt(const Offset(132 - 3, 112));
      await tester.pump();

      expect(presses, ['Right']);
    });
  });

  testWidgets('Given a 24 px button 4 px above a 28 px button, on the phone, '
      'when you tap the lower one 2 px under its top, '
      'then the lower one is pressed.', (tester) async {
    setPhoneDrawingSize(tester);
    final presses = <String>[];
    await pumpOnGround(
      tester,
      Stack(
        children: [
          Positioned(left: 100, top: 100, child: button('Upper', presses)),
          Positioned(
            left: 100,
            top: 128,
            child: Button(
              label: 'Lower',
              onPressed: () => presses.add('Lower'),
            ),
          ),
        ],
      ),
    );

    await tester.tapAt(const Offset(112, 128 + 2));
    await tester.pump();

    expect(presses, ['Lower']);
  });

  testWidgets(
    'Given Search\'s chat row 4 px under a 24 px button, on the phone, '
    'when you tap the row 2 px under its top, '
    'then the row opens Search, and the button is not pressed.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final presses = <String>[];
      await pumpFrame(
        tester,
        Ground(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: button('Filter', presses),
              ),
              const SizedBox(height: 4),
              ChatRow(chat: ChatState.search),
            ],
          ),
        ),
      );

      await tester.tapAt(
        tester.getRect(find.byType(ChatRow)).topLeft + const Offset(12, 2),
      );
      await tester.pump();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(ChatRow)),
      );
      expect(container.read(openChatIdProvider), ChatState.search.id);
      expect(presses, isEmpty);
    },
  );

  testWidgets(
    'Given Retry fix\'s row of Needs you 4 px over a 24 px button, on the phone, '
    'when you tap the row 2 px above its foot, '
    'then the row opens Retry fix, and the button is not pressed.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final presses = <String>[];
      await pumpFrame(
        tester,
        Ground(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              NeedRow(
                need: Need(
                  ChatState.retryFix,
                  ChatState.retryFix.approvals.single,
                ),
              ),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: button('Filter', presses),
              ),
            ],
          ),
        ),
      );

      await tester.tapAt(
        tester.getRect(find.byType(NeedRow)).bottomLeft + const Offset(12, -2),
      );
      await tester.pump();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(NeedRow)),
      );
      expect(container.read(openChatIdProvider), ChatState.retryFix.id);
      expect(presses, isEmpty);
    },
  );

  testWidgets(
    'Given a 28 px button drawn over the right half of a 24 px button, on the phone, '
    'when you tap where the two meet, '
    'then the button on top is pressed.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final presses = <String>[];
      await pumpOnGround(
        tester,
        Stack(
          children: [
            Positioned(left: 100, top: 100, child: button('Under', presses)),
            Positioned(
              left: 116,
              top: 98,
              child: Button(
                label: 'Over',
                onPressed: () => presses.add('Over'),
              ),
            ),
          ],
        ),
      );

      await tester.tapAt(const Offset(120, 112));
      await tester.pump();

      expect(presses, ['Over']);
    },
  );

  testWidgets('Given a 24 px button and Send 8 px apart, on the phone, '
      'when you tap halfway between them, '
      'then the smaller, the 24 px button, is pressed.', (tester) async {
    setPhoneDrawingSize(tester);
    final presses = <String>[];
    await pumpOnGround(
      tester,
      Stack(
        children: [
          Positioned(left: 100, top: 100, child: button('New chat', presses)),
          Positioned(
            left: 132,
            top: 98,
            child: SendButton(onPressed: () => presses.add('Send')),
          ),
        ],
      ),
    );

    await tester.tapAt(const Offset(128, 112));
    await tester.pump();

    expect(presses, ['New chat']);
  });

  testWidgets(
    'Given a 24 px button with a box drawn over its centre, on the phone, '
    'when you tap 20 px right of its centre, '
    'then nothing is pressed.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final presses = <String>[];
      await pumpOnGround(
        tester,
        Stack(
          children: [
            Positioned(left: 100, top: 100, child: button('New chat', presses)),
            const Positioned(
              left: 106,
              top: 106,
              child: SizedBox.square(
                dimension: 12,
                child: ColoredBox(color: Color(0xFF000000)),
              ),
            ),
          ],
        ),
      );

      await tester.tapAt(const Offset(112 + 20, 112));
      await tester.pump();

      expect(presses, isEmpty);
    },
  );

  testWidgets('Given a 24 px button on a ground that takes taps, on the phone, '
      'when you tap the ground 20 px right of the button\'s centre, '
      'then the button is pressed and the ground is not.', (tester) async {
    setPhoneDrawingSize(tester);
    final presses = <String>[];
    await pumpOnGround(
      tester,
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => presses.add('Ground'),
        child: Stack(
          children: [
            Positioned(left: 100, top: 100, child: button('Send', presses)),
          ],
        ),
      ),
    );

    await tester.tapAt(const Offset(112 + 20, 112));
    await tester.pump();

    expect(presses, ['Send']);
  });

  testWidgets(
    "Given a 24 px button drawn over a hundred rows' edge, 4 px in from it, on the phone, "
    "when you scroll the rows and drag up from 3 px above the button, within its touch and the thumb's, "
    'then the rows scroll the way your finger goes.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final presses = <String>[];
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await pumpOnGround(
        tester,
        Stack(
          children: [
            rowsWithThumb(
              scroll,
              rows: 100,
              above: const SizedBox(height: 100),
            ),
            Positioned(right: 4, top: 100, child: button('Over', presses)),
          ],
        ),
      );
      await scrollRows(tester, 120);
      final was = scroll.offset;

      await tester.dragFrom(
        justAbove(tester, buttonOf('Over')),
        const Offset(0, -100),
      );
      await tester.pump();

      expect(scroll.offset, greaterThan(was));
    },
  );

  testWidgets(
    "Given a 24 px button drawn over a hundred rows' edge, 14 px in from it, on the phone, "
    "when you scroll the rows and drag the thumb down from level with the button, within its touch, "
    'then the thumb takes the touch, the rows going down with it.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final presses = <String>[];
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await pumpOnGround(
        tester,
        Stack(
          children: [
            rowsWithThumb(
              scroll,
              rows: 100,
              above: const SizedBox(height: 100),
            ),
            Positioned(right: 14, top: 100, child: button('Over', presses)),
          ],
        ),
      );
      await scrollRows(tester, 120);
      final was = scroll.offset;

      await tester.dragFrom(
        Offset(
          thumbRect(tester).center.dx,
          tester.getCenter(buttonOf('Over')).dy,
        ),
        const Offset(0, 100),
      );
      await tester.pump();

      expect(scroll.offset, greaterThan(was));
    },
  );

  testWidgets(
    "Given a 24 px button standing over a hundred rows and their thumb, its face ending 49 px in from their edge, on the phone, "
    "when you scroll the rows and tap 3 px right of the button, within its touch and the thumb's, "
    'then the button is pressed.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final presses = <String>[];
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await pumpOnGround(
        tester,
        QuietScrollbar(
          controller: scroll,
          over: Positioned(right: 49, top: 100, child: button('Over', presses)),
          child: ListView(
            controller: scroll,
            children: [
              const SizedBox(height: 100),
              for (var row = 0; row < 100; row++)
                SizedBox(height: 40, child: Text('Row $row')),
            ],
          ),
        ),
      );
      await scrollRows(tester, 120);

      await tester.tapAt(
        tester.getRect(buttonOf('Over')).centerRight.translate(3, 0),
      );
      await tester.pump();

      expect(presses, ['Over']);
    },
  );

  testWidgets(
    "Given a code's Copy in a hundred rows, right above a jump button standing over them and their thumb, on the phone, "
    "when you scroll the rows and tap the Copy while the thumb shows, within the jump's touch, "
    'then the clipboard holds the code.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final copied = clipboardOf(tester);
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await pumpOnGround(
        tester,
        QuietScrollbar(
          controller: scroll,
          over: Positioned(
            right: 8,
            top: 125,
            child: JumpButton(
              glyph: Glyphs.chevronsUp,
              label: 'Your previous message',
              shown: true,
              onPressed: () => scroll.jumpTo(0),
            ),
          ),
          child: ListView(
            controller: scroll,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 190, right: 14),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: CopyButton(
                    text: 'warmSearchCache();',
                    label: 'Copy the code',
                  ),
                ),
              ),
              for (var row = 0; row < 100; row++)
                SizedBox(height: 40, child: Text('Row $row')),
            ],
          ),
        ),
      );
      await scrollRows(tester, 100);
      scroll.jumpTo(80);
      await tester.pump();

      await tester.tapAt(tester.getCenter(find.byType(CopyButton)));
      await settle(tester);

      expect(copied, ['warmSearchCache();']);
    },
  );

  testWidgets(
    "Given a 24 px button in a hundred rows, its centre 50 px in from their edge, on the phone, "
    "when you scroll the rows and drag up from 30 px in from the edge, level with the button, within its touch and the thumb's, "
    'then the thumb takes the touch, the rows going the other way.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final presses = <String>[];
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await pumpOnGround(
        tester,
        rowsWithThumb(
          scroll,
          rows: 100,
          above: Padding(
            padding: const EdgeInsets.only(top: 200, right: 38),
            child: Align(
              alignment: Alignment.centerRight,
              child: button('Under', presses),
            ),
          ),
        ),
      );
      await scrollRows(tester, 120);
      final was = scroll.offset;

      await tester.dragFrom(
        Offset(
          tester.getRect(find.byType(ListView)).right - 30,
          tester.getCenter(buttonOf('Under')).dy,
        ),
        const Offset(0, -100),
      );
      await tester.pump();

      expect(scroll.offset, lessThan(was));
    },
  );

  testWidgets(
    "Given a 24 px button under 25 rows, a little more than their room holds, at their edge, on the phone, "
    "when you scroll the rows to their end and drag up from 9 px above the button, within its touch and the thumb's, "
    'then the thumb takes the touch, the rows going the other way.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final presses = <String>[];
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await pumpOnGround(
        tester,
        Column(
          children: [
            Expanded(
              child: rowsWithThumb(
                scroll,
                rows: 25,
                above: const SizedBox.shrink(),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: button('Below', presses),
              ),
            ),
          ],
        ),
      );
      await scrollRows(tester, 200);
      final was = scroll.offset;

      await tester.dragFrom(
        tester.getRect(buttonOf('Below')).topCenter.translate(0, -9),
        const Offset(0, -100),
      );
      await tester.pump();

      expect(scroll.offset, lessThan(was));
    },
  );

  testWidgets('Given a 24 px button in a list that scrolls, on the phone, '
      'when you drag up from 20 px right of its centre, '
      'then the list scrolls and nothing is pressed.', (tester) async {
    setPhoneDrawingSize(tester);
    final presses = <String>[];
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await pumpOnGround(
      tester,
      ListView(
        controller: scroll,
        children: [
          const SizedBox(height: 100),
          Row(
            children: [const SizedBox(width: 100), button('New chat', presses)],
          ),
          const SizedBox(height: 2000),
        ],
      ),
    );

    await tester.dragFrom(const Offset(112 + 20, 112), const Offset(0, -100));
    await tester.pump();

    expect(scroll.offset, greaterThan(0));
    expect(presses, isEmpty);
  });

  testWidgets(
    'Given a control that does nothing now, 2 px right of a 24 px button, on the phone, '
    'when you tap on the idle control, within the button\'s touch, '
    'then the button is pressed.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final presses = <String>[];
      await pumpOnGround(
        tester,
        Stack(
          children: [
            Positioned(left: 100, top: 100, child: button('New chat', presses)),
            const Positioned(
              left: 126,
              top: 107,
              child: TouchTarget(
                active: false,
                child: SizedBox.square(
                  dimension: 10,
                  child: ColoredBox(color: Color(0xFF000000)),
                ),
              ),
            ),
          ],
        ),
      );

      await tester.tapAt(const Offset(131, 112));
      await tester.pump();

      expect(presses, ['New chat']);
    },
  );

  testWidgets('Given Search\'s chat on the phone with a message written, '
      'when you tap 20 px right of Send\'s centre, '
      'then the message is sent.', (tester) async {
    final backend = FakeBackend(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: ChatState.searchThread},
    );
    await pumpSearch(tester, backend: backend);
    await tester.enterText(
      find.descendant(
        of: find.byType(Composer),
        matching: find.byType(EditableText),
      ),
      'Same screen in dark theme, for comparison.',
    );

    await tester.tapAt(
      tester.getCenter(find.byType(SendButton)) + const Offset(20, 0),
    );
    await tester.pump();

    expect(backend.sent, [
      (ChatState.search.id, 'Same screen in dark theme, for comparison.'),
    ]);
  });

  group('Given Search\'s chat on the phone,', () {
    testWidgets('when you tap 8 px above its run\'s line, '
        'then the run opens on its last four lines.', (tester) async {
      await pumpSearch(tester);

      await tester.tapAt(
        tester
                .getRect(
                  find.descendant(
                    of: find.byType(InfoRun),
                    matching: find.byType(InfoLine),
                  ),
                )
                .topCenter -
            const Offset(0, 8),
      );
      await tester.pump();
      await tester.pump(motionLimit);

      expect(inThread('Start a reviewer'), findsOneWidget);
      expect(rest, findsOneWidget);
    });

    testWidgets('when you open its run and tap 8 px above its ⋯, '
        'then the run shows all its lines.', (tester) async {
      await pumpSearch(tester);
      await tester.tap(inThread('Ask the reviewer to compare A and B'));
      await tester.pump();
      await tester.pump(motionLimit);

      await tester.tapAt(tester.getRect(rest).topCenter - const Offset(0, 8));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(inThread("List the team's agents"), findsOneWidget);
    });

    testWidgets('when you open its run and tap the run 3 px under its ⋯, '
        'then the run shows all its lines rather than closing.', (
      tester,
    ) async {
      await pumpSearch(tester);
      await tester.tap(inThread('Ask the reviewer to compare A and B'));
      await tester.pump();
      await tester.pump(motionLimit);

      await tester.tapAt(
        tester.getRect(rest).bottomCenter + const Offset(0, 3),
      );
      await tester.pump();
      await tester.pump(motionLimit);

      expect(inThread("List the team's agents"), findsOneWidget);
      expect(inThread('Start a reviewer'), findsOneWidget);
    });
  });

  testWidgets('Given a message from another agent in Search\'s thread on the '
      'phone, '
      'when you tap 8 px below its line, '
      'then the message opens under it.', (tester) async {
    await pumpSearch(
      tester,
      backend: FakeBackend(
        chats: ChatState.atRest,
        threads: {
          ChatState.search.id: [
            ChatState.searchThread.first,
            ChatState.reviewerReport,
            ChatState.searchThread.last,
          ],
        },
      ),
    );

    await tester.tapAt(
      tester.getRect(find.byType(InfoLine)).bottomCenter + const Offset(0, 8),
    );
    await tester.pump();
    await tester.pump(motionLimit);

    expect(find.text(ChatState.reviewerReport.text), findsOneWidget);
  });

  testWidgets('Given Retry fix asking to push, on the phone, '
      'when you tap 8 px below Allow, '
      'then the push is allowed.', (tester) async {
    setPhoneDrawingSize(tester);
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.asking),
      threads: {ChatState.retryFix.id: FailedState.thread},
    );
    await pumpFrame(
      tester,
      PhoneChat(chat: ChatState.retryFix.id),
      backend: backend,
      clock: Clock.fixed(FailedState.askedAt),
    );
    await tester.pump(motionLimit);
    await tester.pump();

    await tester.tapAt(
      tester
              .getRect(
                find.ancestor(
                  of: inThread('Allow'),
                  matching: find.byType(Button),
                ),
              )
              .bottomCenter +
          const Offset(0, 8),
    );
    await tester.pump();

    expect(backend.answered, [('push', true)]);
  });

  testWidgets(
    'Given your message queued while Design pages works, on the phone, '
    'when you tap 12 px below Interrupt and send, '
    'then its agent is interrupted.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [
            YourMessage(
              id: 'ask',
              at: DateTime(2026, 11, 6, 14, 10),
              text: 'Draw the Projects view.',
            ),
          ],
        },
      );
      await pumpFrame(
        tester,
        PhoneChat(chat: ChatState.designPages.id),
        backend: backend,
      );
      await tester.pump(motionLimit);
      backend.write(ChatState.designPages.id, [
        YourMessage(
          id: 'q:1',
          at: DateTime(2026, 11, 6, 14, 30),
          text: 'And the same in dark theme.',
          queued: true,
        ),
      ]);
      await tester.pump();
      await tester.pump();
      await tester.pump(motionLimit);

      await tester.tapAt(
        tester.getCenter(find.text('Interrupt and send')) + const Offset(0, 12),
      );
      await tester.pump();

      expect(backend.interrupted, [ChatState.designPages.id]);
    },
  );

  group('Given a new chat on the phone,', () {
    testWidgets('when you tap 10 px below its project chip, '
        'then its menu opens.', (tester) async {
      await pumpNewChat(tester);

      await tester.tapAt(
        tester.getRect(find.widgetWithText(HeaderChip, 'Larch')).bottomCenter +
            const Offset(0, 10),
      );
      await tester.pump();
      await tester.pump(motionLimit);

      expect(find.widgetWithText(MenuItem, 'Another folder…'), findsOneWidget);
    });

    testWidgets(
      'when you open its card and its agents, and tap 10 px below Codex, '
      'then the new chat runs on Codex.',
      (tester) async {
        await pumpNewChat(tester);
        await tester.tap(newChatDoor);
        await tester.pump();
        await tester.pump(motionLimit);
        await openAgents(tester);

        await tester.tapAt(
          tester.getRect(find.text('Codex')).bottomCenter + const Offset(0, 10),
        );
        await tester.pump();

        expect(
          tester.widget<AgentValue>(agentValue).agent.kind,
          AgentKind.codex,
        );
      },
    );

    testWidgets(
      'when you open its project menu and tap 3 px above its first project, '
      'then the chat moves to that folder.',
      (tester) async {
        await pumpNewChat(tester);
        await tester.tap(find.widgetWithText(HeaderChip, 'Larch'));
        await tester.pump();
        await tester.pump(motionLimit);
        final first = find.byType(MenuItem).first;
        final label = tester.widget<MenuItem>(first).label;

        await tester.tapAt(
          tester.getRect(first).topCenter - const Offset(0, 3),
        );
        await tester.pump();
        await tester.pump(motionLimit);

        expect(find.widgetWithText(HeaderChip, label), findsOneWidget);
      },
    );
  });

  testWidgets('Given the phone\'s list, '
      'when it shows, '
      'then each of its controls takes Android\'s minimum of touch.', (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    final semantics = tester.ensureSemantics();
    await pumpFrame(
      tester,
      const PhoneList(),
      backend: FakeBackend(chats: ChatState.atRest),
    );
    await tester.pump(motionLimit);

    final controls = tester.semantics
        .simulatedAccessibilityTraversal()
        .map((node) => node.getSemanticsData())
        .where((data) => data.hasAction(SemanticsAction.tap))
        .toList();
    final result = await androidTapTargetGuideline.evaluate(tester);
    semantics.dispose();

    expect(controls, isNotEmpty);
    expect(result.passed, isTrue, reason: result.reason);
  });

  group(
    'Given Search\'s chat on the phone with "Same screen, dark." written,',
    () {
      testWidgets(
        'when you tap 54 px left of the composer\'s right edge, 2 px above its bottom, '
        'then the message is sent.',
        (tester) async {
          final backend = await pumpSearchWritten(tester, 'Same screen, dark.');

          await tester.tapAt(
            composerBox(tester).bottomRight - const Offset(54, 2),
          );
          await tester.pump();

          expect(backend.sent, [(ChatState.search.id, 'Same screen, dark.')]);
        },
      );

      testWidgets('when you tap 54 px left of the composer\'s right edge, '
          'level with Send, '
          'then the message is sent.', (tester) async {
        final backend = await pumpSearchWritten(tester, 'Same screen, dark.');

        await tester.tapAt(
          Offset(
            composerBox(tester).right - 54,
            tester.getCenter(find.byType(SendButton)).dy,
          ),
        );
        await tester.pump();

        expect(backend.sent, [(ChatState.search.id, 'Same screen, dark.')]);
      });

      testWidgets('when you tap the field 2 px above its bottom, over Send, '
          'then nothing is sent.', (tester) async {
        final backend = await pumpSearchWritten(tester, 'Same screen, dark.');

        await tester.tapAt(
          Offset(
            tester.getCenter(find.byType(SendButton)).dx,
            tester.getRect(composerField).bottom - 2,
          ),
        );
        await tester.pump();

        expect(backend.sent, isEmpty);
      });
    },
  );

  group('Given Send, 28 px across, on the desktop,', () {
    testWidgets('when you click 5 px right of its circle, '
        'then it is pressed.', (tester) async {
      final presses = await pumpSendOnDesktop(tester);

      await tester.tapAt(
        tester.getCenter(find.byType(SendButton)) + const Offset(14 + 5, 0),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();

      expect(presses, ['Send']);
    });

    testWidgets('when you click 7 px right of its circle, '
        'then nothing is pressed.', (tester) async {
      final presses = await pumpSendOnDesktop(tester);

      await tester.tapAt(
        tester.getCenter(find.byType(SendButton)) + const Offset(14 + 7, 0),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();

      expect(presses, isEmpty);
    });

    testWidgets('when you click 5 px past the corner of the square it fills, '
        'then nothing is pressed.', (tester) async {
      final presses = await pumpSendOnDesktop(tester);

      await tester.tapAt(
        tester.getRect(find.byType(SendButton)).bottomRight +
            const Offset(5, 5),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();

      expect(presses, isEmpty);
    });

    testWidgets('when the pointer rests 5 px right of its circle, '
        'then the cursor is the click\'s.', (tester) async {
      await pumpSendOnDesktop(tester);

      await restPointer(
        tester,
        tester.getCenter(find.byType(SendButton)) + const Offset(14 + 5, 0),
      );

      expect(
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
        SystemMouseCursors.click,
      );
    });

    testWidgets('when the pointer rests 5 px right of its circle, '
        'then Send turns from its colour at rest, as under the pointer.', (
      tester,
    ) async {
      await pumpSendOnDesktop(tester);
      final atRest = sendGround(tester);

      await restPointer(
        tester,
        tester.getCenter(find.byType(SendButton)) + const Offset(14 + 5, 0),
      );

      expect(sendGround(tester), isNot(atRest));
    });
  });
}

/// Starts Search's chat on the phone with [message] written in its
/// composer; returns its backend, which keeps what is sent.
Future<FakeBackend> pumpSearchWritten(
  WidgetTester tester,
  String message,
) async {
  final backend = FakeBackend(
    chats: ChatState.atRest,
    threads: {ChatState.search.id: ChatState.searchThread},
  );
  await pumpSearch(tester, backend: backend);
  await tester.enterText(composerField, message);
  return backend;
}

/// The composer's field, where you write.
final composerField = find.descendant(
  of: find.byType(Composer),
  matching: find.byType(EditableText),
);

/// The composer's box, which draws its ground.
Rect composerBox(WidgetTester tester) => tester.getRect(
  find
      .descendant(
        of: find.descendant(
          of: find.byType(Composer),
          matching: find.byType(ComposerColumn),
        ),
        matching: find.byType(GestureDetector),
      )
      .first,
);

/// Starts Send on the desktop's ground at 100, 100; returns its presses.
Future<List<String>> pumpSendOnDesktop(WidgetTester tester) async {
  setWindowSize(tester, const Size(1280, 800));
  final presses = <String>[];
  await pumpOnGround(
    tester,
    Stack(
      children: [
        Positioned(
          left: 100,
          top: 100,
          child: SendButton(onPressed: () => presses.add('Send')),
        ),
      ],
    ),
  );
  return presses;
}

/// Rests the mouse at [where], once what it starts has run.
Future<void> restPointer(WidgetTester tester, Offset where) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: where);
  await tester.pump();
  await tester.pump(motionLimit);
}

/// The colour Send's circle is drawn in now.
Color? sendGround(WidgetTester tester) =>
    ((tester.widget<Container>(
              find.descendant(
                of: find.byType(SendButton),
                matching: find.byType(Container),
              ),
            )).decoration!
            as BoxDecoration)
        .color;
