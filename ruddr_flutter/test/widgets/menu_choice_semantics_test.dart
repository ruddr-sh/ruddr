import 'dart:ui' show Tristate;

import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/new_chat.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart' show runsOnChip;
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';

/// What a screen reader is told of the open menu's item that reads [label].
SemanticsNode readItem(WidgetTester tester, String label) =>
    tester.getSemantics(
      find.descendant(of: find.byType(MenuPanel), matching: find.text(label)),
    );

void main() {
  group('Given a new chat opened from Search on the phone,', () {
    testWidgets(
      'when a screen reader reads its project sheet, '
      'then only Larch reads as selected and all folder actions stay reachable.',
      (tester) async {
        final semantics = tester.ensureSemantics();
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

        await tester.tap(find.widgetWithText(HeaderChip, 'Larch'));
        await settle(tester);
        final chosen = readItem(tester, 'Larch');
        final other = readItem(tester, 'herdr');
        final another = readItem(tester, 'Another folder…');
        final reachable = tester.semantics
            .simulatedAccessibilityTraversal()
            .map((node) => node.id)
            .toList();
        semantics.dispose();

        expect(
          chosen,
          isSemantics(
            label: 'Larch',
            isSelected: true,
            hasSelectedState: true,
            hasTapAction: true,
            isButton: false,
          ),
        );
        expect(
          other,
          isSemantics(
            label: 'herdr',
            isSelected: false,
            hasSelectedState: false,
            hasTapAction: true,
            isButton: false,
          ),
        );
        expect(
          another,
          isSemantics(
            label: 'Another folder…',
            isSelected: false,
            hasSelectedState: false,
            hasTapAction: true,
            isButton: false,
          ),
        );
        expect(reachable, containsAll([chosen.id, other.id, another.id]));
      },
    );

    testWidgets('when a screen reader reads its role sheet, '
        'then Coordinator reads as selected.', (tester) async {
      final semantics = tester.ensureSemantics();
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

      await tester.tap(find.widgetWithText(HeaderChip, 'Coordinator'));
      await settle(tester);
      final chosen = readItem(tester, 'Coordinator');
      final reachable = tester.semantics
          .simulatedAccessibilityTraversal()
          .map((node) => node.id)
          .toList();
      semantics.dispose();

      expect(
        chosen,
        isSemantics(
          label: 'Coordinator',
          isSelected: true,
          hasSelectedState: true,
          hasTapAction: true,
          isButton: false,
        ),
      );
      expect(reachable, contains(chosen.id));
    });

    testWidgets('when a screen reader reads its third chip\'s sheet, '
        'then the Runs on choices keep their own states and actions.', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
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

      await tester.tap(runsOnChip);
      await settle(tester);
      final runsOn = readItem(tester, 'Runs on');
      final claude = readItem(tester, 'Claude');
      final codex = readItem(tester, 'Codex');
      final reachable = tester.semantics
          .simulatedAccessibilityTraversal()
          .map((node) => node.id)
          .toList();
      semantics.dispose();

      expect(
        runsOn,
        isSemantics(
          label: 'Runs on',
          isSelected: false,
          hasSelectedState: false,
          hasTapAction: false,
          isButton: false,
        ),
      );
      expect(
        claude,
        isSemantics(
          label: 'Claude',
          isSelected: true,
          hasSelectedState: true,
          hasTapAction: true,
          isButton: true,
        ),
      );
      expect(
        codex,
        isSemantics(
          label: 'Codex',
          isSelected: false,
          hasSelectedState: true,
          hasTapAction: true,
          isButton: true,
        ),
      );
      expect(reachable, containsAll([runsOn.id, claude.id, codex.id]));
    });
  });

  group('Given a new chat opened from Search on the desktop,', () {
    testWidgets(
      'when a screen reader reads its project menu, '
      'then only Larch reads as selected and all folder actions stay reachable.',
      (tester) async {
        final semantics = tester.ensureSemantics();
        setDesktopDrawingSize(tester);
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

        await tester.tap(find.widgetWithText(HeaderChip, 'Larch'));
        await settle(tester);
        final chosen = readItem(tester, 'Larch');
        final other = readItem(tester, 'herdr');
        final another = readItem(tester, 'Another folder…');
        final reachable = tester.semantics
            .simulatedAccessibilityTraversal()
            .map((node) => node.id)
            .toList();
        semantics.dispose();

        expect(
          chosen,
          isSemantics(
            label: 'Larch',
            isSelected: true,
            hasSelectedState: true,
            hasTapAction: true,
            isButton: false,
          ),
        );
        expect(
          other,
          isSemantics(
            label: 'herdr',
            isSelected: false,
            hasSelectedState: false,
            hasTapAction: true,
            isButton: false,
          ),
        );
        expect(
          another,
          isSemantics(
            label: 'Another folder…',
            isSelected: false,
            hasSelectedState: false,
            hasTapAction: true,
            isButton: false,
          ),
        );
        expect(reachable, containsAll([chosen.id, other.id, another.id]));
      },
    );

    testWidgets('when a screen reader reads its role menu, '
        'then Coordinator reads as selected.', (tester) async {
      final semantics = tester.ensureSemantics();
      setDesktopDrawingSize(tester);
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

      await tester.tap(find.widgetWithText(HeaderChip, 'Coordinator'));
      await settle(tester);
      final chosen = readItem(tester, 'Coordinator');
      final reachable = tester.semantics
          .simulatedAccessibilityTraversal()
          .map((node) => node.id)
          .toList();
      semantics.dispose();

      expect(
        chosen,
        isSemantics(
          label: 'Coordinator',
          isSelected: true,
          hasSelectedState: true,
          hasTapAction: true,
          isButton: false,
        ),
      );
      expect(reachable, contains(chosen.id));
    });

    testWidgets('when a screen reader reads its third chip\'s menu, '
        'then the Runs on choices keep their own states and actions.', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      setDesktopDrawingSize(tester);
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

      await tester.tap(runsOnChip);
      await settle(tester);
      final runsOn = readItem(tester, 'Runs on');
      final claude = readItem(tester, 'Claude');
      final codex = readItem(tester, 'Codex');
      final reachable = tester.semantics
          .simulatedAccessibilityTraversal()
          .map((node) => node.id)
          .toList();
      semantics.dispose();

      expect(
        runsOn,
        isSemantics(
          label: 'Runs on',
          isSelected: false,
          hasSelectedState: false,
          hasTapAction: false,
          isButton: false,
        ),
      );
      expect(
        claude,
        isSemantics(
          label: 'Claude',
          isSelected: true,
          hasSelectedState: true,
          hasTapAction: true,
          isButton: true,
        ),
      );
      expect(
        codex,
        isSemantics(
          label: 'Codex',
          isSelected: false,
          hasSelectedState: true,
          hasTapAction: true,
          isButton: true,
        ),
      );
      expect(reachable, containsAll([runsOn.id, claude.id, codex.id]));
    });
  });

  testWidgets(
    'Given a new chat opened from Search on the phone with its project menu open, '
    'when a screen reader chooses herdr and reopens the menu, '
    'then herdr replaces Larch as the selected folder.',
    (tester) async {
      final semantics = tester.ensureSemantics();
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
      await tester.tap(find.widgetWithText(HeaderChip, 'Larch'));
      await settle(tester);

      tester.semantics.tap(find.semantics.byLabel('herdr'));
      await tester.pump();
      final chosenWhileClosing = readItem(tester, 'herdr').getSemanticsData();
      final previousWhileClosing = readItem(tester, 'Larch').getSemanticsData();
      await settle(tester);
      final closed = find.byType(MenuPanel).evaluate().isEmpty;
      await tester.tap(find.widgetWithText(HeaderChip, 'herdr'));
      await settle(tester);
      final chosen = readItem(tester, 'herdr');
      final previous = readItem(tester, 'Larch');
      semantics.dispose();

      expect(closed, isTrue);
      expect(chosenWhileClosing.flagsCollection.isSelected, Tristate.isTrue);
      expect(previousWhileClosing.flagsCollection.isSelected, Tristate.none);
      expect(
        chosen,
        isSemantics(
          label: 'herdr',
          isSelected: true,
          hasSelectedState: true,
          hasTapAction: true,
        ),
      );
      expect(
        previous,
        isSemantics(
          label: 'Larch',
          isSelected: false,
          hasSelectedState: false,
          hasTapAction: true,
        ),
      );
    },
  );

  testWidgets(
    "Given a new chat opened from Search on the phone with its third chip's card open, "
    'when a screen reader activates Codex, '
    'then Codex becomes selected in place of Claude.',
    (tester) async {
      final semantics = tester.ensureSemantics();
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
      await tester.tap(runsOnChip);
      await settle(tester);

      tester.semantics.tap(find.semantics.byLabel('Codex'));
      await tester.pump();
      final claude = readItem(tester, 'Claude');
      final codex = readItem(tester, 'Codex');
      semantics.dispose();

      expect(find.byType(MenuPanel), findsOneWidget);
      expect(
        claude,
        isSemantics(
          label: 'Claude',
          isSelected: false,
          hasSelectedState: true,
          hasTapAction: true,
          isButton: true,
        ),
      );
      expect(
        codex,
        isSemantics(
          label: 'Codex',
          isSelected: true,
          hasSelectedState: true,
          hasTapAction: true,
          isButton: true,
        ),
      );
    },
  );

  testWidgets(
    'Given a new chat opened from Search on the desktop with its project menu open, '
    'when a screen reader chooses herdr and reopens the menu, '
    'then herdr replaces Larch as the selected folder.',
    (tester) async {
      final semantics = tester.ensureSemantics();
      setDesktopDrawingSize(tester);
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
      await tester.tap(find.widgetWithText(HeaderChip, 'Larch'));
      await settle(tester);

      tester.semantics.tap(find.semantics.byLabel('herdr'));
      await tester.pump();
      final chosenWhileClosing = readItem(tester, 'herdr').getSemanticsData();
      final previousWhileClosing = readItem(tester, 'Larch').getSemanticsData();
      await settle(tester);
      final closed = find.byType(MenuPanel).evaluate().isEmpty;
      await tester.tap(find.widgetWithText(HeaderChip, 'herdr'));
      await settle(tester);
      final chosen = readItem(tester, 'herdr');
      final previous = readItem(tester, 'Larch');
      semantics.dispose();

      expect(closed, isTrue);
      expect(chosenWhileClosing.flagsCollection.isSelected, Tristate.isTrue);
      expect(previousWhileClosing.flagsCollection.isSelected, Tristate.none);
      expect(
        chosen,
        isSemantics(
          label: 'herdr',
          isSelected: true,
          hasSelectedState: true,
          hasTapAction: true,
        ),
      );
      expect(
        previous,
        isSemantics(
          label: 'Larch',
          isSelected: false,
          hasSelectedState: false,
          hasTapAction: true,
        ),
      );
    },
  );

  testWidgets(
    "Given a new chat opened from Search on the desktop with its third chip's card open, "
    'when a screen reader activates Codex, '
    'then Codex becomes selected in place of Claude.',
    (tester) async {
      final semantics = tester.ensureSemantics();
      setDesktopDrawingSize(tester);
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
      await tester.tap(runsOnChip);
      await settle(tester);

      tester.semantics.tap(find.semantics.byLabel('Codex'));
      await tester.pump();
      final claude = readItem(tester, 'Claude');
      final codex = readItem(tester, 'Codex');
      semantics.dispose();

      expect(find.byType(MenuPanel), findsOneWidget);
      expect(
        claude,
        isSemantics(
          label: 'Claude',
          isSelected: false,
          hasSelectedState: true,
          hasTapAction: true,
          isButton: true,
        ),
      );
      expect(
        codex,
        isSemantics(
          label: 'Codex',
          isSelected: true,
          hasSelectedState: true,
          hasTapAction: true,
          isButton: true,
        ),
      );
    },
  );
}
