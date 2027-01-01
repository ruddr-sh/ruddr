import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/file_place.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/middle_cut.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/widgets/tip.dart' show Tip;

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import 'queue_test.dart' as queue;
import 'team_lines_test.dart'
    show clipboardOf, groundOf, groundUnder, openThread, wordsOf;
import 'from_agents_test.dart' show lineOf;

/// What you asked Design pages, before the call its thread ends in.
final asked = YourMessage(
  id: 'asked',
  at: DateTime(2026, 11, 6, 14, 11),
  text: "Draw a file's line three ways.",
);

/// Design pages' call of [tool] on the file at [path], which the server
/// marks as its file (L272).
ToolCall callOn(String tool, String path) => ToolCall(
  id: 'call',
  at: DateTime(2026, 11, 6, 14, 12),
  name: tool,
  summary: path,
  files: [path],
);

/// Pushes Design pages on the phone, its thread [thread].
Future<void> pushOnPhone(WidgetTester tester, List<ThreadItem> thread) async {
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: FakeBackend(
      chats: FileState.chats,
      threads: {FileState.designPages.id: thread},
    ),
  );
  await tester.tap(find.text('Design pages · kestrel'));
  await settle(tester);
}

void main() {
  group("Given Design pages' folder, /home/you/code/kestrel,", () {
    const chat = '/home/you/code/kestrel';

    test('when a file under it is placed, '
        'then its line shows the name, then the folder from the chat\'s.', () {
      expect(
        filePlaceOf(
          '$chat/ruddr_flutter/lib/src/shell/thread_view.dart',
          chatFolder: chat,
        ),
        (name: 'thread_view.dart', folder: 'ruddr_flutter/lib/src/shell'),
      );
    });

    test('when a file right in it is placed, '
        'then its line shows the name alone.', () {
      expect(filePlaceOf('$chat/AGENTS.md', chatFolder: chat), (
        name: 'AGENTS.md',
        folder: null,
      ));
    });

    test("when a file in its agent's scratchpad is placed, "
        'then its line shows the name, then scratchpad.', () {
      expect(
        filePlaceOf(
          '/tmp/claude-1000/-home-you-code-kestrel/'
          '5e2b9c7a-3d41-4f86-b0a9-c8e1d7f42a63/scratchpad/chat_p4.py',
          chatFolder: chat,
        ),
        (name: 'chat_p4.py', folder: 'scratchpad'),
      );
    });

    test("when a file in a folder of its agent's scratchpad is placed, "
        'then its line shows the name, then the folder from scratchpad.', () {
      expect(
        filePlaceOf(
          '/tmp/claude-1000/-home-you-code-kestrel/'
          '5e2b9c7a-3d41-4f86-b0a9-c8e1d7f42a63/scratchpad/l12/shot.png',
          chatFolder: chat,
        ),
        (name: 'shot.png', folder: 'scratchpad/l12'),
      );
    });

    test('when a file elsewhere under its home is placed, '
        'then its line shows the name, then the folder from ~.', () {
      expect(filePlaceOf('/home/you/Downloads/brief.pdf', chatFolder: chat), (
        name: 'brief.pdf',
        folder: '~/Downloads',
      ));
    });

    test('when a file right in its home is placed, '
        'then its line shows the name, then ~.', () {
      expect(filePlaceOf('/home/you/.bashrc', chatFolder: chat), (
        name: '.bashrc',
        folder: '~',
      ));
    });

    test('when a file outside its home is placed, '
        'then its line shows the name, then the whole folder.', () {
      expect(filePlaceOf('/etc/hosts', chatFolder: chat), (
        name: 'hosts',
        folder: '/etc',
      ));
    });

    test('when a relative path is placed, '
        'then its line shows the name, then the folder as written.', () {
      expect(filePlaceOf('lib/src/app.dart', chatFolder: chat), (
        name: 'app.dart',
        folder: 'lib/src',
      ));
    });
  });

  test('Given a chat in /srv/command, under no home, '
      'when a file under /home/you is placed, '
      'then its line shows the name, then the whole folder.', () {
    expect(
      filePlaceOf('/home/you/Downloads/brief.pdf', chatFolder: '/srv/command'),
      (name: 'brief.pdf', folder: '/home/you/Downloads'),
    );
  });

  test('Given ruddr_flutter/lib/src/shell with room for 14 characters, '
      'when it is cut, '
      'then it keeps 7 of its start and 6 of its end around …', () {
    expect(
      middleCut('ruddr_flutter/lib/src/shell', (text) => text.length <= 14),
      'ruddr_f…/shell',
    );
  });

  test('Given ruddr_flutter/lib/src/shell with room for all of it, '
      'when it is cut, '
      'then it stays whole.', () {
    expect(
      middleCut('ruddr_flutter/lib/src/shell', (text) => text.length <= 27),
      'ruddr_flutter/lib/src/shell',
    );
  });

  group("Given Design pages' thread ending in its Read of "
      'ruddr_flutter/lib/src/shell/thread_view.dart,', () {
    const path =
        '${FileState.folder}/ruddr_flutter/lib/src/shell/thread_view.dart';

    testWidgets('when the chat opens, '
        'then the line reads Read, thread_view.dart and '
        'ruddr_flutter/lib/src/shell.', (tester) async {
      await openThread(tester, FileState.designPages.id, [
        asked,
        callOn('Read', path),
      ], chats: FileState.chats);

      expect(wordsOf(tester, 'Read'), [
        'Read',
        'thread_view.dart',
        'ruddr_flutter/lib/src/shell',
      ]);
    });

    testWidgets('when its line is clicked, '
        'then the whole path is copied.', (tester) async {
      await openThread(tester, FileState.designPages.id, [
        asked,
        callOn('Read', path),
      ], chats: FileState.chats);
      final copied = clipboardOf(tester);

      await tester.tap(queue.inThread('thread_view.dart'));
      await settle(tester);

      expect(copied, [path]);
    });

    testWidgets('when the pointer rests on its line on the desktop, '
        'then its tip shows the whole path and Click to copy.', (tester) async {
      await openThread(tester, FileState.designPages.id, [
        asked,
        callOn('Read', path),
      ], chats: FileState.chats);

      final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(pointer.removePointer);
      await pointer.addPointer(location: Offset.zero);
      await pointer.moveTo(
        tester.getCenter(queue.inThread('thread_view.dart')),
      );
      await settle(tester);

      expect(
        find.text('$path\nClick to copy', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('when the chat opens on the desktop, '
        'then its line has no ground.', (tester) async {
      await openThread(tester, FileState.designPages.id, [
        asked,
        callOn('Read', path),
      ], chats: FileState.chats);

      expect(groundUnder(tester, 'thread_view.dart'), 0);
    });

    testWidgets('when the pointer rests on its line on the desktop, '
        'then its ground starts fading in.', (tester) async {
      await openThread(tester, FileState.designPages.id, [
        asked,
        callOn('Read', path),
      ], chats: FileState.chats);

      final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(pointer.removePointer);
      await pointer.addPointer(location: Offset.zero);
      await pointer.moveTo(
        tester.getCenter(queue.inThread('thread_view.dart')),
      );
      await tester.pump();
      await tester.pump(midMotion);

      expect(groundUnder(tester, 'thread_view.dart'), inExclusiveRange(0, 1));
    });

    testWidgets('when the pointer rests on its line on the desktop, '
        "then its ground is in full within motion.md's limit.", (tester) async {
      await openThread(tester, FileState.designPages.id, [
        asked,
        callOn('Read', path),
      ], chats: FileState.chats);

      final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(pointer.removePointer);
      await pointer.addPointer(location: Offset.zero);
      await pointer.moveTo(
        tester.getCenter(queue.inThread('thread_view.dart')),
      );
      await tester.pump();
      await tester.pump(motionLimit);

      expect(groundUnder(tester, 'thread_view.dart'), 1);
    });

    testWidgets('when the pointer rests on its line on the desktop, '
        'then nothing cuts its ground.', (tester) async {
      await openThread(tester, FileState.designPages.id, [
        asked,
        callOn('Read', path),
      ], chats: FileState.chats);

      final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(pointer.removePointer);
      await pointer.addPointer(location: Offset.zero);
      await pointer.moveTo(
        tester.getCenter(queue.inThread('thread_view.dart')),
      );
      await settle(tester);

      final ground = tester.getRect(groundOf('thread_view.dart'));
      expect(
        uncutOf(tester, groundOf('thread_view.dart')).intersect(ground),
        ground,
      );
    });

    testWidgets('when a mouse rests on its line on the phone, '
        'then its line has no ground.', (tester) async {
      await pushOnPhone(tester, [asked, callOn('Read', path)]);

      final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(pointer.removePointer);
      await pointer.addPointer(location: Offset.zero);
      await pointer.moveTo(
        tester.getCenter(queue.inThread('thread_view.dart')),
      );
      await settle(tester);

      expect(
        find.ancestor(
          of: queue.inThread('thread_view.dart'),
          matching: find.byType(InfoLineGround),
        ),
        findsNothing,
      );
    });

    testWidgets('when its line is tapped on the phone, '
        'then the whole path is copied.', (tester) async {
      await pushOnPhone(tester, [asked, callOn('Read', path)]);
      final copied = clipboardOf(tester);

      await tester.tap(queue.inThread('thread_view.dart'));
      await settle(tester);

      expect(copied, [path]);
    });

    testWidgets('when the chat opens on the phone, '
        'then its line has no tip.', (tester) async {
      await pushOnPhone(tester, [asked, callOn('Read', path)]);

      expect(
        find.ancestor(
          of: queue.inThread('thread_view.dart'),
          matching: find.byType(Tip),
        ),
        findsNothing,
      );
    });
  });

  group(
    "Given Design pages' thread ending in its Artifact call on .ruddr/scratch/reports/weekly.html, which the server marks as its file,",
    () {
      const path = '${FileState.folder}/.ruddr/scratch/reports/weekly.html';

      testWidgets(
        'when the chat opens, '
        'then the line reads Artifact, weekly.html and .ruddr/scratch/reports.',
        (tester) async {
          await openThread(tester, FileState.designPages.id, [
            asked,
            callOn('Artifact', path),
          ], chats: FileState.chats);

          expect(wordsOf(tester, 'Artifact'), [
            'Artifact',
            'weekly.html',
            '.ruddr/scratch/reports',
          ]);
        },
      );

      testWidgets('when the chat opens, '
          "then its folder is in the page's faintest ink.", (tester) async {
        await openThread(tester, FileState.designPages.id, [
          asked,
          callOn('Artifact', path),
        ], chats: FileState.chats);

        expect(
          tester
              .widget<MiddleCut>(
                find.descendant(
                  of: lineOf('Artifact'),
                  matching: find.byWidgetPredicate(
                    (widget) =>
                        widget is MiddleCut &&
                        widget.text == '.ruddr/scratch/reports',
                  ),
                ),
              )
              .style
              ?.color,
          Palette.light.ink4,
        );
      });

      testWidgets('when the pointer rests on its line on the desktop, '
          'then its tip shows the whole path and Click to copy.', (
        tester,
      ) async {
        await openThread(tester, FileState.designPages.id, [
          asked,
          callOn('Artifact', path),
        ], chats: FileState.chats);

        final pointer = await tester.createGesture(
          kind: PointerDeviceKind.mouse,
        );
        addTearDown(pointer.removePointer);
        await pointer.addPointer(location: Offset.zero);
        await pointer.moveTo(tester.getCenter(queue.inThread('weekly.html')));
        await settle(tester);

        expect(
          find.text('$path\nClick to copy', findRichText: true),
          findsOneWidget,
        );
      });
    },
  );

  testWidgets(
    "Given Design pages' thread ending in its Read of a capture five folders "
    'deep, .ruddr/scratch/light/captures/l12/desktop/files.light.png, '
    'when the chat opens on the phone, '
    'then the name shows whole, and the folder keeps its start and its end '
    'around …',
    (tester) async {
      const folder = '.ruddr/scratch/light/captures/l12/desktop';

      await pushOnPhone(tester, [
        asked,
        callOn('Read', '${FileState.folder}/$folder/files.light.png'),
      ]);

      final name = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: queue.inThread('files.light.png'),
          matching: find.byType(RichText),
        ),
      );
      final shown = wordsOf(tester, 'Read').last!;
      final [head, tail] = shown.split('…');
      expect(name.didExceedMaxLines, isFalse);
      expect(head, isNotEmpty);
      expect(tail, isNotEmpty);
      expect(folder, startsWith(head));
      expect(folder, endsWith(tail));
    },
  );

  testWidgets("Given Design pages' thread ending in a run of its Bash call "
      'and its Read of ruddr_flutter/lib/src/shell/thread_view.dart, '
      "when the pointer rests on the run's line on the desktop, "
      'then the line has no ground, as a click opens the run.', (tester) async {
    await openThread(tester, FileState.designPages.id, [
      asked,
      ToolCall(
        id: 'status',
        at: DateTime(2026, 11, 6, 14, 12),
        name: 'Bash',
        summary: "Show kestrel's working tree status",
      ),
      callOn(
        'Read',
        '${FileState.folder}/ruddr_flutter/lib/src/shell/thread_view.dart',
      ),
    ], chats: FileState.chats);

    final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(pointer.removePointer);
    await pointer.addPointer(location: Offset.zero);
    await pointer.moveTo(tester.getCenter(queue.inThread('thread_view.dart')));
    await tester.pump();
    await tester.pump(motionLimit);

    expect(groundUnder(tester, 'thread_view.dart'), 0);
  });

  testWidgets("Given Design pages' thread ending in its Bash call, "
      'when the chat opens, '
      'then the line keeps the call whole, as no file.', (tester) async {
    await openThread(tester, FileState.designPages.id, [
      asked,
      ToolCall(
        id: 'call',
        at: DateTime(2026, 11, 6, 14, 12),
        name: 'Bash',
        summary: "Show kestrel's working tree status",
      ),
    ], chats: FileState.chats);

    expect(wordsOf(tester, 'Bash'), [
      'Bash',
      "Show kestrel's working tree status",
    ]);
  });
}
