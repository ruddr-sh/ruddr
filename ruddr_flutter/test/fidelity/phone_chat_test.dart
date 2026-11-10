import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_screen.dart';
import '../support/system.dart';
import '../shell/queue_test.dart' show inThread;

/// Finds the row whose first line reads [line]: a chat's name and project.
Finder rowOf(String line) =>
    find.ancestor(of: find.text(line), matching: find.byType(ChatRow));

/// Pushes Search on its long thread, scrolls it up by [by], and lets
/// [arriving] come in below, as the page draws the phone scrolled up.
Future<void> scrollSearchUp(
  WidgetTester tester,
  FakeBackend backend, {
  required double by,
  required ThreadItem arriving,
}) async {
  await tester.tap(rowOf('Search · Larch'));
  // The working avatar loops; wait only for finite transitions.
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  // The thread moves once the drag wins over the message's tap and the
  // selection's press under it: past the drag's first move, its slop.
  await tester.drag(find.byType(ThreadView), Offset(0, by + kDragSlopDefault));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  backend.write(ChatState.search.id, [arriving]);
  await deliver(tester);
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  testWidgets('Given Search\'s chat pushed on the phone in the light theme, '
      'when the screen is captured, '
      'then the capture is the size of the phone\'s screen.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    setWindowSize(tester, phoneScreen);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.chats,
        threads: {ChatState.search.id: ChatState.searchThread},
      ),
    );
    await tester.tap(rowOf('Search · Larch'));
    // The working avatar loops; wait only for finite transitions.
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();
    await tester.tap(
      find.descendant(
        of: find.byType(ThreadView),
        matching: find.text('Ask the reviewer to compare A and B'),
      ),
    );
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();

    final size = await captureWindow(tester, 'chat.phone.light');

    expect(size, phoneScreen);
  });

  testWidgets('Given Search\'s chat pushed on the phone in the dark theme, '
      'when the screen is captured, '
      'then the capture is the size of the phone\'s screen.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    setWindowSize(tester, phoneScreen);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.chats,
        threads: {ChatState.search.id: ChatState.searchThread},
      ),
    );
    await tester.tap(rowOf('Search · Larch'));
    // The working avatar loops; wait only for finite transitions.
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();
    await tester.tap(
      find.descendant(
        of: find.byType(ThreadView),
        matching: find.text('Ask the reviewer to compare A and B'),
      ),
    );
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();

    final size = await captureWindow(tester, 'chat.phone.dark');

    expect(size, phoneScreen);
  });

  testWidgets(
    'Given Search\'s chat pushed on the phone and scrolled up in the light '
    'theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setWindowSize(tester, phoneScreen);
      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {ChatState.search.id: ChatState.searchLongThread},
      );
      await pumpApp(tester, backend: backend);
      await scrollSearchUp(
        tester,
        backend,
        by: 300,
        arriving: AgentMessage(
          id: 'search-8',
          at: DateTime(2026, 11, 6, 14, 31),
          text: 'B is in, with the recent searches under the thumb.',
        ),
      );

      final size = await captureWindow(tester, 'up.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    'Given Search\'s chat pushed on the phone and scrolled up in the dark '
    'theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      setWindowSize(tester, phoneScreen);
      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {ChatState.search.id: ChatState.searchLongThread},
      );
      await pumpApp(tester, backend: backend);
      await scrollSearchUp(
        tester,
        backend,
        by: 300,
        arriving: AgentMessage(
          id: 'search-8',
          at: DateTime(2026, 11, 6, 14, 31),
          text: 'B is in, with the recent searches under the thumb.',
        ),
      );

      final size = await captureWindow(tester, 'up.dark');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    'Given Search\'s chat pushed on the phone at the end of its long thread, your first questions above the view, as the agent\'s message arrives, in the light theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setWindowSize(tester, phoneScreen);
      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {ChatState.search.id: ChatState.searchLongThread},
      );
      await pumpApp(tester, backend: backend);
      await tester.tap(rowOf('Search · Larch'));
      // The working avatar loops; wait only for finite transitions.
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      backend.write(ChatState.search.id, [
        AgentMessage(
          id: 'search-8',
          at: DateTime(2026, 11, 6, 14, 31),
          text: 'B is in, with the recent searches under the thumb.',
        ),
      ]);
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      final size = await captureWindow(tester, 'phone-long-end.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    'Given Search\'s chat pushed on the phone at the end of its long thread, your first questions above the view, as the agent\'s message arrives, in the dark theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      setWindowSize(tester, phoneScreen);
      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {ChatState.search.id: ChatState.searchLongThread},
      );
      await pumpApp(tester, backend: backend);
      await tester.tap(rowOf('Search · Larch'));
      // The working avatar loops; wait only for finite transitions.
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      backend.write(ChatState.search.id, [
        AgentMessage(
          id: 'search-8',
          at: DateTime(2026, 11, 6, 14, 31),
          text: 'B is in, with the recent searches under the thumb.',
        ),
      ]);
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      final size = await captureWindow(tester, 'phone-long-end.dark');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    'Given Search\'s formatted chat pushed on the phone in the light theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setWindowSize(tester, phoneScreen);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.chats,
          threads: {ChatState.search.id: FormattedState.thread},
        ),
      );
      await tester.tap(rowOf('Search · Larch'));
      // The working avatar loops; wait only for finite transitions.
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      // And what you are writing, its caret after it, as its focus comes.
      await writeInComposer(tester, FormattedState.writing);
      await tester.pump();
      await tester.pump(motionLimit);

      final size = await captureWindow(tester, 'formatted.phone.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    'Given Search\'s formatted chat pushed on the phone in the dark theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      setWindowSize(tester, phoneScreen);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.chats,
          threads: {ChatState.search.id: FormattedState.thread},
        ),
      );
      await tester.tap(rowOf('Search · Larch'));
      // The working avatar loops; wait only for finite transitions.
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      // And what you are writing, its caret after it, as its focus comes.
      await writeInComposer(tester, FormattedState.writing);
      await tester.pump();
      await tester.pump(motionLimit);

      final size = await captureWindow(tester, 'formatted.phone.dark');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    'Given the agent\'s message tapped in Search\'s formatted chat on the '
    'phone in the light theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setWindowSize(tester, phoneScreen);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.chats,
          threads: {ChatState.search.id: FormattedState.thread},
        ),
      );
      await tester.tap(rowOf('Search · Larch'));
      // The working avatar loops; wait only for finite transitions.
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      // The agent's message marked, its Copy beside its time.
      await tester.tap(
        find.text('It does, at both widths. What changed in B:'),
      );
      await tester.pump();
      await tester.pump(motionLimit);

      final size = await captureWindow(tester, 'tap.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    'Given the agent\'s message tapped in Search\'s formatted chat on the '
    'phone in the dark theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      setWindowSize(tester, phoneScreen);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.chats,
          threads: {ChatState.search.id: FormattedState.thread},
        ),
      );
      await tester.tap(rowOf('Search · Larch'));
      // The working avatar loops; wait only for finite transitions.
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      // The agent's message marked, its Copy beside its time.
      await tester.tap(
        find.text('It does, at both widths. What changed in B:'),
      );
      await tester.pump();
      await tester.pump(motionLimit);

      final size = await captureWindow(tester, 'tap.dark');

      expect(size, phoneScreen);
    },
  );

  testWidgets('Given Search\'s coordinator at work, pushed on the phone in '
      'the light theme, '
      'when the screen is captured, '
      'then the capture is the size of the phone\'s screen.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    setWindowSize(tester, phoneScreen);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: TeamState.chats,
        threads: {TeamState.search.id: TeamState.searchThread},
      ),
    );
    await tester.tap(rowOf('Search · Larch'));
    // The working avatars loop; wait only for finite transitions.
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();

    final size = await captureWindow(tester, 'working.light');

    expect(size, phoneScreen);
  });

  testWidgets('Given Search\'s coordinator at work, pushed on the phone in '
      'the dark theme, '
      'when the screen is captured, '
      'then the capture is the size of the phone\'s screen.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    setWindowSize(tester, phoneScreen);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: TeamState.chats,
        threads: {TeamState.search.id: TeamState.searchThread},
      ),
    );
    await tester.tap(rowOf('Search · Larch'));
    // The working avatars loop; wait only for finite transitions.
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();

    final size = await captureWindow(tester, 'working.dark');

    expect(size, phoneScreen);
  });

  testWidgets('Given a new chat pushed on the phone in the light theme, '
      'when the screen is captured, '
      'then the capture is the size of the phone\'s screen.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    setWindowSize(tester, phoneScreen);
    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.chats),
      seeds: () => 'as56',
    );
    await tester.tap(findGlyph(Glyphs.plus));
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();

    final size = await captureWindow(tester, 'new.phone.light');

    expect(size, phoneScreen);
  });

  testWidgets('Given a new chat pushed on the phone in the dark theme, '
      'when the screen is captured, '
      'then the capture is the size of the phone\'s screen.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    setWindowSize(tester, phoneScreen);
    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.chats),
      seeds: () => 'as56',
    );
    await tester.tap(findGlyph(Glyphs.plus));
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();

    final size = await captureWindow(tester, 'new.phone.dark');

    expect(size, phoneScreen);
  });

  testWidgets(
    'Given a new chat\'s role menu open on the phone in the light theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setWindowSize(tester, phoneScreen);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.chats),
        seeds: () => 'as56',
      );
      await tester.tap(findGlyph(Glyphs.plus));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      await tester.tap(find.widgetWithText(HeaderChip, 'Coordinator'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      final size = await captureWindow(tester, 'new-role.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    'Given a new chat\'s role menu open on the phone in the dark theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      setWindowSize(tester, phoneScreen);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.chats),
        seeds: () => 'as56',
      );
      await tester.tap(findGlyph(Glyphs.plus));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      await tester.tap(find.widgetWithText(HeaderChip, 'Coordinator'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      final size = await captureWindow(tester, 'new-role.dark');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    'Given a new chat\'s project menu with more projects than fit, Larch made last, open on the phone in the light theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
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
      setWindowSize(tester, phoneScreen);
      await pumpApp(
        tester,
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
      await tester.tap(findGlyph(Glyphs.plus));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      await tester.tap(find.widgetWithText(HeaderChip, 'Folder 0'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      final size = await captureWindow(tester, 'new-folders.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    'Given a new chat\'s project menu with more projects than fit, Larch made last, open on the phone in the dark theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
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
      setWindowSize(tester, phoneScreen);
      await pumpApp(
        tester,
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
      await tester.tap(findGlyph(Glyphs.plus));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      await tester.tap(find.widgetWithText(HeaderChip, 'Folder 0'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      final size = await captureWindow(tester, 'new-folders.dark');

      expect(size, phoneScreen);
    },
  );

  testWidgets("Given Design pages' file calls open, pushed on the phone in "
      'the light theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's screen.", (tester) async {
    setSystemBrightness(tester, Brightness.light);
    setWindowSize(tester, phoneScreen);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: FileState.chats,
        threads: {FileState.designPages.id: FileState.thread},
      ),
    );
    await tester.tap(rowOf('Design pages · herdr'));
    await settle(tester);
    // The page's B draws the run's five lines.
    await tester.tap(inThread('Write'));
    await settle(tester);
    await tester.tap(inThread('1 more'));
    await settle(tester);

    final size = await captureWindow(tester, 'files.phone.light');

    expect(size, phoneScreen);
  });

  testWidgets("Given Design pages' file calls open, pushed on the phone in "
      'the dark theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's screen.", (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    setWindowSize(tester, phoneScreen);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: FileState.chats,
        threads: {FileState.designPages.id: FileState.thread},
      ),
    );
    await tester.tap(rowOf('Design pages · herdr'));
    await settle(tester);
    // The page's B draws the run's five lines.
    await tester.tap(inThread('Write'));
    await settle(tester);
    await tester.tap(inThread('1 more'));
    await settle(tester);

    final size = await captureWindow(tester, 'files.phone.dark');

    expect(size, phoneScreen);
  });
}
