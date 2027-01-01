import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart' show AgentValue;
import 'package:ruddr_flutter/src/shell/new_chat.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';

import '../shell/agent_card_test.dart' show agentValue, openAgents;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/semantics.dart';

/// The header chip that reads [label].
Finder chip(String label) => find.widgetWithText(HeaderChip, label);

/// The menu item that reads [label].
Finder item(String label) => find.widgetWithText(MenuItem, label);

/// The open menu's panel.
final menu = floatingMenus;

/// The labels a screen reader reaches, in its order.
List<String> readLabels(WidgetTester tester) => [
  for (final node in tester.semantics.simulatedAccessibilityTraversal())
    node.getSemanticsData().label,
];

void main() {
  readsSemantics();

  testWidgets(
    'Given a new chat pushed over Home with a screen reader on, '
    'when you open its project menu, '
    'then the screen reader reaches only the menu while the composer keeps focus.',
    (tester) async {
      final semantics = tester.ensureSemantics();
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        seeds: () => 'as56',
      );
      await chooseNewChat(tester);
      await settle(tester);

      final behind = readLabels(
        tester,
      ).where((label) => label.isNotEmpty && label != 'pebble_sync').toSet();
      final composer = tester
          .widget<EditableText>(
            find.descendant(
              of: find.byType(Composer),
              matching: find.byType(EditableText),
            ),
          )
          .focusNode;
      final focusedBefore = composer.hasFocus;

      await tester.tap(chip('pebble_sync'));
      await settle(tester);

      final labels = readLabels(tester);
      semantics.dispose();
      expect(
        labels,
        containsAll(['pebble_sync', 'kestrel', 'Larch', 'Another folder…']),
      );
      expect(behind, contains('New chat'));
      expect(labels.toSet().intersection(behind), isEmpty);
      expect(focusedBefore, isTrue);
      expect(composer.hasFocus, isTrue);
    },
  );

  group(
    'Given a new chat pushed over Home, the keyboard up, with more projects than its sheet has room for,',
    () {
      testWidgets('when you pull its project menu down from the top, '
          'then the sheet follows your finger.', (tester) async {
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        final chats = [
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
        ];
        setPhoneDrawingSize(tester);
        await pumpApp(
          tester,
          backend: FakeBackend(chats: chats),
          seeds: () => 'as56',
        );
        await chooseNewChat(tester);
        await settle(tester);
        await tester.tap(chip('Folder 0'));
        await settle(tester);
        final pull = await tester.startGesture(tester.getCenter(menu));
        // Past the slop, from where the pull takes the sheet.
        await pull.moveBy(const Offset(0, 20));
        await tester.pump();
        final before = tester.getRect(menu).top;

        await pull.moveBy(const Offset(0, 16));
        await tester.pump();
        final after = tester.getRect(menu).top;
        await pull.up();

        expect(after - before, moreOrLessEquals(16));
      });

      testWidgets(
        'when you pull its project menu down a little from the top and let go, '
        'then within motion.md\'s limit the sheet stands where it stood.',
        (tester) async {
          tester.view.viewInsets = const FakeViewPadding(bottom: 300);
          final chats = [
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
          ];
          setPhoneDrawingSize(tester);
          await pumpApp(
            tester,
            backend: FakeBackend(chats: chats),
            seeds: () => 'as56',
          );
          await chooseNewChat(tester);
          await settle(tester);
          await tester.tap(chip('Folder 0'));
          await settle(tester);
          final risen = tester.getRect(menu);

          // The slop and a little more.
          await tester.drag(menu, const Offset(0, 24));
          await tester.pump();
          final settling = tester.getRect(menu).top;
          // Its own way back alone, to the limit and no further: what it covers
          // goes still once it's there.
          const frames = 20;
          for (var frame = 0; frame < frames; frame++) {
            await tester.pump(motionLimit ~/ frames);
          }
          final atLimit = tester.getRect(menu);
          await settle(tester);

          expect(settling, greaterThan(risen.top));
          expect(atLimit, risen);
          expect(tester.getRect(menu), risen);
        },
      );

      testWidgets(
        'when you pull its project menu down from the top past half the sheet\'s height and let go, '
        'then within motion.md\'s limit the menu is gone.',
        (tester) async {
          tester.view.viewInsets = const FakeViewPadding(bottom: 300);
          final chats = [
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
          ];
          setPhoneDrawingSize(tester);
          await pumpApp(
            tester,
            backend: FakeBackend(chats: chats),
            seeds: () => 'as56',
          );
          await chooseNewChat(tester);
          await settle(tester);
          await tester.tap(chip('Folder 0'));
          await settle(tester);
          final sheet = tester.getRect(menu);

          await tester.dragFrom(
            sheet.topCenter + const Offset(0, 40),
            Offset(0, sheet.height * .6),
          );
          await tester.pump();
          final moved = await settle(tester);

          expect(moved, lessThanOrEqualTo(motionLimit));
          expect(menu, findsNothing);
        },
      );

      testWidgets(
        'when you fling its project menu down from the top a third of the sheet\'s height, '
        'then within motion.md\'s limit the menu is gone.',
        (tester) async {
          tester.view.viewInsets = const FakeViewPadding(bottom: 300);
          final chats = [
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
          ];
          setPhoneDrawingSize(tester);
          await pumpApp(
            tester,
            backend: FakeBackend(chats: chats),
            seeds: () => 'as56',
          );
          await chooseNewChat(tester);
          await settle(tester);
          await tester.tap(chip('Folder 0'));
          await settle(tester);
          final height = tester.getSize(menu).height;

          await tester.fling(menu, Offset(0, height / 3), 1000);
          await tester.pump();
          final moved = await settle(tester);

          expect(moved, lessThanOrEqualTo(motionLimit));
          expect(menu, findsNothing);
        },
      );

      testWidgets(
        'when you scroll its project menu down and then pull it back down, '
        'then the menu scrolls back with your finger and the sheet stays where it stood.',
        (tester) async {
          tester.view.viewInsets = const FakeViewPadding(bottom: 300);
          final chats = [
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
          ];
          setPhoneDrawingSize(tester);
          await pumpApp(
            tester,
            backend: FakeBackend(chats: chats),
            seeds: () => 'as56',
          );
          await chooseNewChat(tester);
          await settle(tester);
          await tester.tap(chip('Folder 0'));
          await settle(tester);
          final risen = tester.getRect(menu);
          await tester.drag(menu, const Offset(0, -300));
          await settle(tester);
          final pull = await tester.startGesture(tester.getCenter(menu));
          // Past the slop, from where the pull scrolls the menu.
          await pull.moveBy(const Offset(0, 20));
          await tester.pump();
          final before = tester.getRect(find.text('Folder 12')).top;

          await pull.moveBy(const Offset(0, 50));
          await tester.pump();
          final after = tester.getRect(find.text('Folder 12')).top;
          final sheet = tester.getRect(menu);
          await pull.up();

          expect(after - before, moreOrLessEquals(50));
          expect(sheet, risen);
        },
      );
    },
  );

  group(
    'Given a new chat pushed over Home, with its project menu going back down after a tap above it,',
    () {
      testWidgets('when you tap its project chip again, '
          'then the one menu rises again from where it was going.', (
        tester,
      ) async {
        setPhoneDrawingSize(tester);
        await pumpApp(
          tester,
          backend: FakeBackend(chats: ChatState.atRest),
          seeds: () => 'as56',
        );
        await chooseNewChat(tester);
        await settle(tester);
        await tester.tap(chip('pebble_sync'));
        await settle(tester);
        final risen = tester.getRect(menu);
        await tester.tapAt(const Offset(200, 300));
        await tester.pump();
        await tester.pump(midMotion);
        final going = tester.getRect(menu).top;

        await tester.tap(chip('pebble_sync'));
        await tester.pump();
        await tester.pump(midMotion);
        final rising = tester.getRect(menu).top;
        final menus = menu.evaluate().length;
        await settle(tester);

        expect(rising, inExclusiveRange(risen.top, going));
        expect(menus, 1);
        expect(tester.getRect(menu), risen);
      });

      testWidgets('when you press Back, '
          'then the new chat goes too, back to Home.', (tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(
          tester,
          backend: FakeBackend(chats: ChatState.atRest),
          seeds: () => 'as56',
        );
        await chooseNewChat(tester);
        await settle(tester);
        await tester.tap(chip('pebble_sync'));
        await settle(tester);
        await tester.tapAt(const Offset(200, 300));
        await tester.pump();

        await tester.binding.handlePopRoute();
        await settle(tester);

        expect(find.byType(ChatScreen), findsNothing);
        expect(find.byType(Home), findsOneWidget);
      });
    },
  );

  // A9's frame for the new chat, whose page doesn't come again as the draft
  // changes, as the phone's stack does: there a menu fed by its chip would
  // show a choice a frame late.
  group('Given a new chat on the phone,', () {
    testWidgets('when you choose Codex from the agents on its card, '
        'then the next frame shows Codex in its Agent row.', (tester) async {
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
      await settle(tester);
      container.read(newChatProvider.notifier).open();
      await tester.pump();
      await settle(tester);
      await openAgents(tester);

      await tester.tap(find.text('Codex'));
      await tester.pump();

      expect(tester.widget<AgentValue>(agentValue).agent.kind, AgentKind.codex);
    });

    testWidgets('when you open its project menu and choose kestrel, '
        'then the next frame shows kestrel checked as the menu goes down.', (
      tester,
    ) async {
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
      await settle(tester);
      container.read(newChatProvider.notifier).open();
      await tester.pump();
      await settle(tester);
      await tester.tap(chip('Larch'));
      await settle(tester);

      await tester.tap(item('kestrel'));
      await tester.pump();

      expect(
        find.descendant(of: item('kestrel'), matching: findGlyph(Glyphs.check)),
        findsOneWidget,
      );
    });
  });

  testWidgets(
    'Given a sheet open on the phone over a chip that counts, its menu showing the count, '
    'when the count goes up, '
    'then the menu shows the new count by the frame after the chip does.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final count = ValueNotifier(0);
      addTearDown(count.dispose);
      await pumpFrame(
        tester,
        Ground(
          child: Center(
            child: ValueListenableBuilder(
              valueListenable: count,
              builder: (context, value, _) => Popover(
                anchor: (context, toggle) =>
                    HeaderChip(label: 'Count $value', onTap: toggle),
                panel: (context, close) =>
                    MenuPanel(children: [MenuItem(label: 'Holds $value')]),
              ),
            ),
          ),
        ),
      );
      await tester.tap(chip('Count 0'));
      await settle(tester);

      final before = tester.widget<MenuItem>(item('Holds 0')).label;

      count.value = 1;
      await tester.pump();
      final control = tester.widget<HeaderChip>(chip('Count 1')).label;
      await tester.pump();

      expect(before, 'Holds 0');
      expect(control, 'Count 1');
      expect(item('Holds 1'), findsOneWidget);
    },
  );

  testWidgets(
    'Given a new chat on the phone with the sheet of its agents open and a screen reader enabled, '
    'when the screen reader activates Codex, '
    'then its Agent row names Codex in the next frame.',
    (tester) async {
      final semantics = tester.ensureSemantics();
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        seeds: () => 'as56',
      );
      await chooseNewChat(tester);
      await settle(tester);
      await openAgents(tester);

      tester.semantics.tap(find.semantics.byLabel('Codex'));
      await tester.pump();
      final chosen = tester.widget<AgentValue>(agentValue).agent.kind;
      semantics.dispose();

      expect(chosen, AgentKind.codex);
    },
  );

  testWidgets(
    'Given a new chat on the phone with text entered and the agents on its card open as a sheet, '
    'when hardware Ctrl+Enter submits that text and starts the agent, '
    'then the sheet leaves and the same chat screen carries on with the message.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        seeds: () => 'as56',
      );
      await chooseNewChat(tester);
      await settle(tester);
      final screen = tester.element(find.byType(ChatScreen));
      final field = find.descendant(
        of: find.byType(Composer),
        matching: find.byType(EditableText),
      );
      await tester.enterText(field, 'Review the empty state.');
      await openAgents(tester);
      await settle(tester);

      await ctrlEnter(tester);
      // The backend stream and the chat rebuild each need a frame; the sheet
      // goes with the card it floats from, once that has folded away as the
      // agent starts (A262).
      await tester.pump();
      await tester.pump();
      await settle(tester);

      expect(find.text('Review the empty state.'), findsOneWidget);
      expect(floatingMenus, findsNothing);
      expect(find.byType(AnimatedModalBarrier), findsNothing);
      expect(tester.element(find.byType(ChatScreen)), same(screen));
      expect(
        find.text("Your first message starts this chat's agent."),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Given a new chat on the phone with text entered and its project menu open as a sheet, '
    'when hardware Ctrl+Enter submits that text and starts the agent, '
    'then the sheet leaves, and the chat carries on with the message.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        seeds: () => 'as56',
      );
      await chooseNewChat(tester);
      await settle(tester);
      await tester.enterText(
        find.descendant(
          of: find.byType(Composer),
          matching: find.byType(EditableText),
        ),
        'Review the empty state.',
      );
      await tester.tap(chip('pebble_sync'));
      await settle(tester);

      await ctrlEnter(tester);
      await deliver(tester);
      await settle(tester);

      expect(
        (
          menus: floatingMenus.evaluate().length,
          said: find.text('Review the empty state.').evaluate().length,
        ),
        (menus: 0, said: 1),
      );
    },
  );
}
