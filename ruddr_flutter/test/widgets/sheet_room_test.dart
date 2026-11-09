import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/new_chat.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/phone.dart';
import '../support/motion.dart';
import '../support/system.dart';
import 'popover_sheet_test.dart' as sheet;

void main() {
  testWidgets(
    'Given a new chat on the phone, with more projects than fit, its keyboard up and a 24 px status bar, '
    'when you open its project menu, '
    'then the menu stands on the keyboard, 72 px of scrim under the status bar.',
    (tester) async {
      setPhoneDrawingSize(tester);
      tester.view.padding = const FakeViewPadding(top: 24);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      final chats = [
        ChatState.search,
        for (var index = 0; index < 30; index++)
          Chat(
            id: ChatId(100 + index),
            name: 'Task $index',
            project: 'Folder $index',
            projectId: ProjectId(100 + index),
            folder: '/scratch/Folder $index',
            latestAt: DateTime(2026, 11, 7).subtract(Duration(minutes: index)),
          ),
      ];
      await pumpFrame(
        tester,
        const Ground(child: ChatArea()),
        backend: FakeBackend(chats: chats),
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

      await sheet.openMenu(tester, 'Larch');

      final menu = tester.getRect(sheet.menu);
      expect(menu.top, 24 + 72);
      expect(menu.bottom, phoneDrawing.height - 300);
    },
  );

  testWidgets(
    'Given a new chat\'s project menu with more projects than fit, Larch made last, open on the phone with its keyboard up and a 24 px status bar, in the light theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setPhoneDrawingSize(tester);
      tester.view.padding = const FakeViewPadding(top: 24);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      final chats = [
        ChatState.search,
        for (var index = 0; index < 30; index++)
          Chat(
            id: ChatId(100 + index),
            name: 'Task $index',
            project: 'Folder $index',
            projectId: ProjectId(100 + index),
            folder: '/scratch/Folder $index',
            latestAt: DateTime(2026, 11, 7).subtract(Duration(minutes: index)),
          ),
      ];
      await pumpFrame(
        tester,
        const Ground(child: ChatArea()),
        backend: FakeBackend(
          chats: chats,
          projects: [
            for (var index = 0; index < 30; index++)
              Project(
                id: ProjectId(100 + index),
                name: 'Folder $index',
                folder: '/scratch/Folder $index',
                palette: ProjectPalette.teal,
              ),
            Projects.larch,
          ],
        ),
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
      await sheet.openMenu(tester, 'Larch');

      final size = await captureWindow(tester, 'phone-sheet-tall.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given a new chat\'s project menu with more projects than fit, Larch made last, open on the phone with its keyboard up and a 24 px status bar, in the dark theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      setPhoneDrawingSize(tester);
      tester.view.padding = const FakeViewPadding(top: 24);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      final chats = [
        ChatState.search,
        for (var index = 0; index < 30; index++)
          Chat(
            id: ChatId(100 + index),
            name: 'Task $index',
            project: 'Folder $index',
            projectId: ProjectId(100 + index),
            folder: '/scratch/Folder $index',
            latestAt: DateTime(2026, 11, 7).subtract(Duration(minutes: index)),
          ),
      ];
      await pumpFrame(
        tester,
        const Ground(child: ChatArea()),
        backend: FakeBackend(
          chats: chats,
          projects: [
            for (var index = 0; index < 30; index++)
              Project(
                id: ProjectId(100 + index),
                name: 'Folder $index',
                folder: '/scratch/Folder $index',
                palette: ProjectPalette.teal,
              ),
            Projects.larch,
          ],
        ),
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
      await sheet.openMenu(tester, 'Larch');

      final size = await captureWindow(tester, 'phone-sheet-tall.dark');

      expect(size, phoneDrawing);
    },
  );
}
