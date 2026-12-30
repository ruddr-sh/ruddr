import 'dart:async';

import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/new_chat.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/agent_card_test.dart' show agentMenu, openAgents;
import '../support/app.dart' show floatingMenus;
import '../support/corners.dart' show cornerIn;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

/// The header chip that reads [label].
Finder chip(String label) => find.widgetWithText(HeaderChip, label);

/// The menu item that reads [label].
Finder item(String label) => find.widgetWithText(MenuItem, label);

/// The open menu's panel.
final menu = floatingMenus;

/// The composer's field.
final composerField = find.descendant(
  of: find.byType(Composer),
  matching: find.byType(EditableText),
);

/// The project menu's field for a folder's path.
final pathField = find.descendant(
  of: menu,
  matching: find.byType(EditableText),
);

/// The scrim a sheet stands over, its route's barrier.
final scrim = find.descendant(
  of: find.byType(AnimatedModalBarrier),
  matching: find.byType(ModalBarrier),
);

/// Starts the chat area on the phone, with Search open and a new chat
/// opened from it, as + does, and waits for it to come in.
Future<void> pumpNewChat(WidgetTester tester, {List<Chat>? chats}) async {
  await pumpFrame(
    tester,
    const Ground(child: ChatArea()),
    backend: FakeBackend(chats: chats ?? ChatState.atRest),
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

/// Opens the menu of the chip that reads [label] and lets it rise.
Future<void> openMenu(WidgetTester tester, String label) async {
  await tester.tap(chip(label));
  await tester.pump();
  await tester.pump(motionLimit);
}

void main() {
  group('Given a new chat on the phone,', () {
    testWidgets('when you open its project chip, '
        'then its menu starts rising from the screen\'s foot.', (tester) async {
      setPhoneDrawingSize(tester);
      await pumpNewChat(tester);

      await tester.tap(chip('Larch'));
      await tester.pump();
      final moving = tester.hasRunningAnimations;
      await tester.pump(midMotion);
      final rising = tester.getRect(menu);
      await tester.pump(motionLimit);
      final risen = tester.getRect(menu);

      expect(moving, isTrue);
      expect(rising.top, inExclusiveRange(risen.top, phoneDrawing.height));
    });

    testWidgets(
      'when you open its project chip, '
      'then within motion.md\'s limit its menu stands on the screen\'s foot, as wide as the screen.',
      (tester) async {
        setPhoneDrawingSize(tester);
        await pumpNewChat(tester);

        await tester.tap(chip('Larch'));
        await tester.pump();
        final moved = await settle(tester);

        final risen = tester.getRect(menu);
        expect(moved, lessThanOrEqualTo(motionLimit));
        expect(risen.left, 0);
        expect(risen.width, phoneDrawing.width);
        expect(risen.bottom, phoneDrawing.height);
      },
    );

    testWidgets('when you open its project chip, '
        'then its menu stands over the scrim, which covers the screen.', (
      tester,
    ) async {
      setPhoneDrawingSize(tester);
      await pumpNewChat(tester);

      await openMenu(tester, 'Larch');

      expect(tester.widget<ModalBarrier>(scrim).color, Palette.light.scrim);
      expect(tester.getRect(scrim), Offset.zero & phoneDrawing);
    });

    testWidgets(
      'when you open its project chip, '
      "then its menu is drawn on the surface with the top corners of the phone's sheets, a square foot and no outline, as a sheet is.",
      (tester) async {
        setPhoneDrawingSize(tester);
        await pumpNewChat(tester);

        await openMenu(tester, 'Larch');

        final ground = tester.widget<Container>(
          find.descendant(of: menu, matching: find.byType(Container)).first,
        );
        final decoration = ground.decoration! as BoxDecoration;
        expect(
          decoration.borderRadius,
          const BorderRadius.vertical(top: Radius.circular(Radii.sheet)),
        );
        expect(decoration.color, Palette.light.surface);
        expect(decoration.border, isNull);
      },
    );

    testWidgets('when you open its project menu and tap above it, '
        'then the menu starts going back down.', (tester) async {
      setPhoneDrawingSize(tester);
      await pumpNewChat(tester);

      await openMenu(tester, 'Larch');
      final risen = tester.getRect(menu);

      await tester.tapAt(const Offset(200, 300));
      await tester.pump();
      await tester.pump(midMotion);

      expect(
        tester.getRect(menu).top,
        inExclusiveRange(risen.top, phoneDrawing.height),
      );
    });

    testWidgets(
      'when you open its project menu and tap above it, '
      'then within motion.md\'s limit the menu is gone and its chip still reads Larch.',
      (tester) async {
        setPhoneDrawingSize(tester);
        await pumpNewChat(tester);

        await openMenu(tester, 'Larch');

        await tester.tapAt(const Offset(200, 300));
        await tester.pump();
        final moved = await settle(tester);

        expect(moved, lessThanOrEqualTo(motionLimit));
        expect(menu, findsNothing);
        expect(scrim, findsNothing);
        expect(chip('Larch'), findsOneWidget);
      },
    );

    testWidgets('when you open its project menu and swipe it down, '
        'then the menu follows your finger.', (tester) async {
      setPhoneDrawingSize(tester);
      await pumpNewChat(tester);

      await openMenu(tester, 'Larch');
      final swipe = await tester.startGesture(tester.getCenter(menu));
      // Past the slop, from where the swipe takes the menu.
      await swipe.moveBy(const Offset(0, 20));
      await tester.pump();
      final before = tester.getRect(menu).top;

      await swipe.moveBy(const Offset(0, 16));
      await tester.pump();
      final after = tester.getRect(menu).top;
      await swipe.up();

      expect(after - before, 16);
    });

    testWidgets(
      'when you open its project menu and swipe it down by its height, '
      'then within motion.md\'s limit after you let go the menu is gone.',
      (tester) async {
        setPhoneDrawingSize(tester);
        await pumpNewChat(tester);

        await openMenu(tester, 'Larch');
        final height = tester.getSize(menu).height;

        await tester.drag(menu, Offset(0, height));
        await tester.pump();
        final moved = await settle(tester);

        expect(moved, lessThanOrEqualTo(motionLimit));
        expect(menu, findsNothing);
      },
    );

    testWidgets(
      'when you open its project menu and swipe it down a little, '
      'then within motion.md\'s limit after you let go it stands on the screen\'s foot again.',
      (tester) async {
        setPhoneDrawingSize(tester);
        await pumpNewChat(tester);

        await openMenu(tester, 'Larch');
        final risen = tester.getRect(menu);

        // The slop and a little more.
        await tester.drag(menu, const Offset(0, 24));
        await tester.pump();
        final settling = tester.getRect(menu).top;
        final moved = await settle(tester);

        expect(settling, greaterThan(risen.top));
        expect(moved, lessThanOrEqualTo(motionLimit));
        expect(tester.getRect(menu), risen);
      },
    );

    testWidgets(
      'when you open its project menu and fling it down a third of its height, '
      'then within motion.md\'s limit after you let go the menu is gone.',
      (tester) async {
        setPhoneDrawingSize(tester);
        await pumpNewChat(tester);

        await openMenu(tester, 'Larch');
        final height = tester.getSize(menu).height;

        await tester.fling(menu, Offset(0, height / 3), 1000);
        await tester.pump();
        final moved = await settle(tester);

        expect(moved, lessThanOrEqualTo(motionLimit));
        expect(menu, findsNothing);
      },
    );

    testWidgets(
      'when you open its project menu and press Back, '
      'then within motion.md\'s limit the menu is gone and the new chat stays.',
      (tester) async {
        setPhoneDrawingSize(tester);
        await pumpNewChat(tester);

        await openMenu(tester, 'Larch');

        await tester.binding.handlePopRoute();
        await tester.pump();
        final moved = await settle(tester);

        expect(moved, lessThanOrEqualTo(motionLimit));
        expect(menu, findsNothing);
        expect(find.text('New chat'), findsOneWidget);
      },
    );

    testWidgets('when you open its project menu and press Escape, '
        'then within motion.md\'s limit the menu is gone.', (tester) async {
      setPhoneDrawingSize(tester);
      await pumpNewChat(tester);

      await openMenu(tester, 'Larch');

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(menu, findsNothing);
    });

    testWidgets(
      'when you open its project menu, a screen opens over it and goes, Escape pressed while it stands there, '
      'then the menu stands as it did (A660).',
      (tester) async {
        setPhoneDrawingSize(tester);
        await pumpNewChat(tester);
        await openMenu(tester, 'Larch');
        final navigator = Navigator.of(tester.element(item('kestrel')));
        unawaited(
          navigator.push(
            PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => const SizedBox.expand(),
            ),
          ),
        );
        await settle(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);
        navigator.pop();
        await settle(tester);

        expect(item('kestrel'), findsOneWidget);
      },
    );

    testWidgets('when you open its project menu and choose kestrel, '
        'then the chat moves to kestrel and the menu goes back down.', (
      tester,
    ) async {
      setPhoneDrawingSize(tester);
      await pumpNewChat(tester);

      await openMenu(tester, 'Larch');

      await tester.tap(item('kestrel'));
      await tester.pump();
      final moved = await settle(tester);

      expect(chip('kestrel'), findsOneWidget);
      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(menu, findsNothing);
    });

    testWidgets('when you open its project chip, '
        'then the composer keeps the focus.', (tester) async {
      setPhoneDrawingSize(tester);
      await pumpNewChat(tester);

      await openMenu(tester, 'Larch');

      expect(
        tester.widget<EditableText>(composerField).focusNode.hasFocus,
        isTrue,
      );
    });

    testWidgets(
      'when you choose Another folder… in its project menu, '
      "then its field takes the sheet's corners less how far in from the sheet's edge it stands.",
      (tester) async {
        setPhoneDrawingSize(tester);
        await pumpNewChat(tester);
        await openMenu(tester, 'Larch');

        await tester.tap(item('Another folder…'));
        await tester.pump();
        await tester.pump(motionLimit);

        final palette = Palette.of(tester.element(pathField));
        final (:corner, :inset) = cornerIn(
          tester,
          find.ancestor(
            of: pathField,
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is DecoratedBox &&
                  widget.decoration is BoxDecoration &&
                  (widget.decoration as BoxDecoration).color == palette.well,
            ),
          ),
          menu,
        );
        expect(corner, Radii.inside(Radii.sheet, inset));
      },
    );

    testWidgets(
      'when you open its project menu, focus a typed path and dismiss it, '
      'then the composer has the focus back.',
      (tester) async {
        setPhoneDrawingSize(tester);
        await pumpNewChat(tester);

        await openMenu(tester, 'Larch');
        await tester.tap(item('Another folder…'));
        await tester.pump();
        await tester.pump(motionLimit);
        await tester.tap(pathField);
        await tester.pump();
        final pathHadFocus = tester
            .widget<EditableText>(pathField)
            .focusNode
            .hasFocus;

        await tester.tapAt(const Offset(200, 300));
        await tester.pump();

        expect(pathHadFocus, isTrue);
        expect(
          tester.widget<EditableText>(composerField).focusNode.hasFocus,
          isTrue,
        );
      },
    );

    testWidgets(
      'when you open the agents on its card, dismiss them and immediately tap the project chip, '
      'then the project menu opens as the agents go down.',
      (tester) async {
        setPhoneDrawingSize(tester);
        await pumpNewChat(tester);

        await openAgents(tester);

        await tester.tapAt(const Offset(200, 300));
        await tester.pump();
        await tester.tap(chip('Larch'));
        await tester.pump();
        await settle(tester);

        expect(item('Another folder…'), findsOneWidget);
        expect(agentMenu, findsNothing);
      },
    );
  });

  testWidgets(
    'Given a new chat on the phone, on a screen pushed over another, with its project menu open, '
    'when you press Back, '
    'then the menu goes and the new chat\'s screen stays.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpFrame(
        tester,
        const Ground(child: Center(child: Text('Home'))),
        backend: FakeBackend(chats: ChatState.atRest),
        seeds: () => 'as56',
      );
      unawaited(
        tester
            .state<NavigatorState>(find.byType(Navigator))
            .push(
              PageRouteBuilder<void>(
                pageBuilder: (_, _, _) => const Ground(child: ChatArea()),
                transitionDuration: Duration.zero,
                reverseTransitionDuration: Duration.zero,
              ),
            ),
      );
      await tester.pump();
      await tester.pump();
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
      await openMenu(tester, 'Larch');

      await tester.binding.handlePopRoute();
      await tester.pump();
      await settle(tester);

      expect(menu, findsNothing);
      expect(find.byType(ChatArea), findsOneWidget);
    },
  );

  group('Given reduced motion and a new chat on the phone,', () {
    testWidgets(
      'when you open its project chip, '
      'then the next frame shows its menu on the screen\'s foot, and nothing moves.',
      (tester) async {
        setPhoneDrawingSize(tester);
        setReducedMotion(tester);
        await pumpNewChat(tester);

        await tester.tap(chip('Larch'));
        await tester.pump();

        expect(tester.getRect(menu).bottom, phoneDrawing.height);
        expect(tester.hasRunningAnimations, isFalse);
      },
    );

    testWidgets('when you open its project menu and tap above it, '
        'then the next frame shows it gone, and nothing moves.', (
      tester,
    ) async {
      setPhoneDrawingSize(tester);
      setReducedMotion(tester);
      await pumpNewChat(tester);
      await tester.tap(chip('Larch'));
      await tester.pump();

      await tester.tapAt(const Offset(200, 300));
      await tester.pump();

      expect(menu, findsNothing);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  testWidgets(
    'Given the keyboard up, 300 px tall, and a new chat on the phone, '
    'when you open its project chip, '
    'then its menu stands on the keyboard.',
    (tester) async {
      setPhoneDrawingSize(tester);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await pumpNewChat(tester);

      await openMenu(tester, 'Larch');

      expect(tester.getRect(menu).bottom, phoneDrawing.height - 300);
    },
  );

  testWidgets(
    'Given the system\'s bar at the screen\'s foot, 24 px tall, and a new chat on the phone, '
    'when you open its project chip, '
    'then its menu\'s ground runs under the bar, and its items stay above it.',
    (tester) async {
      setPhoneDrawingSize(tester);
      tester.view.padding = const FakeViewPadding(bottom: 24);
      await pumpNewChat(tester);

      await openMenu(tester, 'Larch');

      expect(tester.getRect(menu).bottom, phoneDrawing.height);
      expect(
        tester.getRect(item('Another folder…')).bottom,
        lessThanOrEqualTo(phoneDrawing.height - 24),
      );
    },
  );
}
