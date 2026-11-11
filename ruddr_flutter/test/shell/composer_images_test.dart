import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/composer_images.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/motion.dart';
import 'composer_test.dart' show FailingSends, written;
import 'queue_back_test.dart' show pressUp;
import 'queue_test.dart' show asked;

/// Opens Search in a desktop window on [backend] at [at], its composer
/// taking the keys, with [images] as the clipboard's and the picker's.
Future<void> openSearch(
  WidgetTester tester,
  FakeBackend backend,
  GivenImages images, {
  required DateTime at,
}) async {
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(at),
    overrides: [images.override],
  );
  await showChat(tester, ChatState.search.id);
  await tester.tap(composerField);
  await tester.pump();
}

/// Takes the clip's images into the open composer.
Future<void> attachImages(WidgetTester tester) async {
  await tester.tap(findGlyph(Glyphs.clip));
  await tester.pump();
}

void main() {
  testWidgets(
    'Given Search open at 14:32 with an image on the clipboard, '
    'when you press Ctrl+V in its composer, '
    'then the image waits there as a chip named pasted-1432.png, with its thumbnail.',
    (tester) async {
      final screen = searchScreen(dark: true);
      await openSearch(
        tester,
        FakeBackend(chats: ChatState.atRest),
        GivenImages(clipboard: screen),
        at: DateTime(2026, 11, 6, 14, 32),
      );

      await pasteWithCtrlV(tester);

      expect(
        imageOf(screen, within: chipOf('pasted-1432.png')),
        findsOneWidget,
      );
    },
  );

  testWidgets('Given Search open with words on the clipboard and no image, '
      'when you press Ctrl+V in its composer, '
      'then the words are pasted where you write.', (tester) async {
    setClipboardText(tester, 'Both widths, please.');
    await openSearch(
      tester,
      FakeBackend(chats: ChatState.atRest),
      GivenImages(),
      at: DateTime(2026, 11, 6, 14, 32),
    );

    await pasteWithCtrlV(tester);

    expect(written(tester), 'Both widths, please.');
  });

  testWidgets('Given Search open and two image files to pick, '
      'when you click Attach an image, '
      'then each waits in its composer as a chip by its own name.', (
    tester,
  ) async {
    await openSearch(
      tester,
      FakeBackend(chats: ChatState.atRest),
      GivenImages(
        files: [
          YourImage(name: 'search-light.png', bytes: searchScreen()),
          YourImage(name: 'search-dark.png', bytes: searchScreen(dark: true)),
        ],
      ),
      at: DateTime(2026, 11, 6, 14, 32),
    );

    await attachImages(tester);

    expect(chipOf('search-light.png'), findsOneWidget);
    expect(chipOf('search-dark.png'), findsOneWidget);
  });

  testWidgets(
    "Given two images waiting in Search's composer, search-light.png and search-dark.png, "
    "when you click search-light.png's ×, "
    'then search-dark.png waits alone.',
    (tester) async {
      await openSearch(
        tester,
        FakeBackend(chats: ChatState.atRest),
        GivenImages(
          files: [
            YourImage(name: 'search-light.png', bytes: searchScreen()),
            YourImage(name: 'search-dark.png', bytes: searchScreen(dark: true)),
          ],
        ),
        at: DateTime(2026, 11, 6, 14, 32),
      );
      await attachImages(tester);

      await tester.tap(
        find.descendant(
          of: chipOf('search-light.png'),
          matching: findGlyph(Glyphs.x),
        ),
      );
      await tester.pump();

      expect(find.byType(ImageChip), findsOneWidget);
      expect(chipOf('search-dark.png'), findsOneWidget);
    },
  );

  testWidgets(
    "Given an image pasted into Search's composer at 14:32 and words written after it, "
    'when you press Enter, '
    'then the agent gets the words with the image.',
    (tester) async {
      final screen = searchScreen(dark: true);
      final backend = FakeBackend(chats: ChatState.atRest);
      await openSearch(
        tester,
        backend,
        GivenImages(clipboard: screen),
        at: DateTime(2026, 11, 6, 14, 32),
      );
      await pasteWithCtrlV(tester);
      await writeInComposer(
        tester,
        'Same screen in dark theme, for comparison.',
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(backend.sent, [
        (ChatState.search.id, 'Same screen in dark theme, for comparison.'),
      ]);
      expect(backend.sentImages, [
        (
          ChatState.search.id,
          YourImage(name: 'pasted-1432.png', bytes: screen),
        ),
      ]);
    },
  );

  testWidgets(
    "Given an image pasted into Search's composer at 14:32 and nothing written, "
    'when you press Enter, '
    'then the agent gets the image alone.',
    (tester) async {
      final screen = searchScreen(dark: true);
      final backend = FakeBackend(chats: ChatState.atRest);
      await openSearch(
        tester,
        backend,
        GivenImages(clipboard: screen),
        at: DateTime(2026, 11, 6, 14, 32),
      );
      await pasteWithCtrlV(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(backend.sent, [(ChatState.search.id, '')]);
      expect(backend.sentImages, [
        (
          ChatState.search.id,
          YourImage(name: 'pasted-1432.png', bytes: screen),
        ),
      ]);
    },
  );

  testWidgets("Given an image pasted into Search's composer, "
      'when you press Enter, '
      'then no image waits there any more.', (tester) async {
    await openSearch(
      tester,
      FakeBackend(chats: ChatState.atRest),
      GivenImages(clipboard: searchScreen(dark: true)),
      at: DateTime(2026, 11, 6, 14, 32),
    );
    await pasteWithCtrlV(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(find.byType(ImageChip), findsNothing);
  });

  testWidgets(
    "Given a server that refuses messages and an image pasted into Search's composer at 14:32, "
    'when you press Enter, '
    'then the image waits there again.',
    (tester) async {
      final screen = searchScreen(dark: true);
      await openSearch(
        tester,
        FailingSends(chats: ChatState.atRest),
        GivenImages(clipboard: screen),
        at: DateTime(2026, 11, 6, 14, 32),
      );
      await pasteWithCtrlV(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      final reported = tester.takeException();

      expect(reported, isA<StateError>());
      expect(
        imageOf(screen, within: chipOf('pasted-1432.png')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given a new chat in Search's project, opened at 14:32, with an image pasted into its composer and its first words written, "
    'when you press Enter, '
    'then its agent starts with the words and the image.',
    (tester) async {
      final screen = searchScreen(dark: true);
      final backend = FakeBackend(chats: ChatState.atRest);
      await openSearch(
        tester,
        backend,
        GivenImages(clipboard: screen),
        at: DateTime(2026, 11, 6, 14, 32),
      );
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();
      await pasteWithCtrlV(tester);
      await writeInComposer(tester, 'Make the empty state match B.');

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(
        [for (final (_, _, task, _, _) in backend.launched) task],
        ['Make the empty state match B.'],
      );
      expect(
        [for (final (_, image) in backend.sentImages) image],
        [YourImage(name: 'pasted-1432.png', bytes: screen)],
      );
    },
  );

  group(
    "Given Design pages open in a desktop's window, with your message and its screenshot search-dark.png queued while its agent works,",
    () {
      late Uint8List screen;
      late FakeBackend backend;

      setUp(() {
        screen = searchScreen(dark: true);
        backend = FakeBackend(
          chats: ChatState.chats,
          threads: {
            ChatState.designPages.id: [
              asked('Draw the Projects view.'),
              YourMessage(
                id: 'live:q:1',
                at: DateTime(2026, 11, 6, 14, 30),
                text: 'And the same in dark theme.',
                images: const ['20261106T143000.000Z-search-dark.png'],
                queued: true,
              ),
            ],
          },
          images: {
            (ChatState.designPages.id, '20261106T143000.000Z-search-dark.png'):
                screen,
          },
        );
      });

      testWidgets(
        'when you press Up in the empty composer, '
        'then search-dark.png waits there as a chip again, with its thumbnail.',
        (tester) async {
          await pumpApp(tester, backend: backend, frame: FakeFrame());
          await showChat(tester, ChatState.designPages.id);

          await pressUp(tester);

          expect(
            imageOf(screen, within: chipOf('search-dark.png')),
            findsOneWidget,
          );
        },
      );

      testWidgets('when you press Up in the empty composer, '
          'then the composer holds its words.', (tester) async {
        await pumpApp(tester, backend: backend, frame: FakeFrame());
        await showChat(tester, ChatState.designPages.id);

        await pressUp(tester);

        expect(written(tester), 'And the same in dark theme.');
      });

      testWidgets('when you press Up in the empty composer and then Enter, '
          'then the agent gets the words with the image again.', (
        tester,
      ) async {
        await pumpApp(tester, backend: backend, frame: FakeFrame());
        await showChat(tester, ChatState.designPages.id);

        await pressUp(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();

        expect(backend.sent, [
          (ChatState.designPages.id, 'And the same in dark theme.'),
        ]);
        expect(backend.sentImages, [
          (
            ChatState.designPages.id,
            YourImage(name: 'search-dark.png', bytes: screen),
          ),
        ]);
      });
    },
  );

  group(
    "Given Design pages open in a desktop's window, with two screenshots queued alone, search-light.png and then search-dark.png, while its agent works,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: ChatState.chats,
          threads: {
            ChatState.designPages.id: [
              asked('Draw the Projects view.'),
              YourMessage(
                id: 'live:q:1',
                at: DateTime(2026, 11, 6, 14, 30),
                text: '',
                images: const ['20261106T143000.000Z-search-light.png'],
                queued: true,
              ),
              YourMessage(
                id: 'live:q:2',
                at: DateTime(2026, 11, 6, 14, 31),
                text: '',
                images: const ['20261106T143100.000Z-search-dark.png'],
                queued: true,
              ),
            ],
          },
          images: {
            (ChatState.designPages.id, '20261106T143000.000Z-search-light.png'):
                searchScreen(),
            (ChatState.designPages.id, '20261106T143100.000Z-search-dark.png'):
                searchScreen(dark: true),
          },
        );
      });

      testWidgets('when you press Up in the empty composer, '
          'then both wait there as chips, in the order you sent them.', (
        tester,
      ) async {
        await pumpApp(tester, backend: backend, frame: FakeFrame());
        await showChat(tester, ChatState.designPages.id);

        await pressUp(tester);

        expect(
          [
            for (final chip in tester.widgetList<ImageChip>(
              find.byType(ImageChip),
            ))
              chip.image.name,
          ],
          ['search-light.png', 'search-dark.png'],
        );
      });

      testWidgets('when you press Up in the empty composer, '
          'then its field stays empty.', (tester) async {
        await pumpApp(tester, backend: backend, frame: FakeFrame());
        await showChat(tester, ChatState.designPages.id);

        await pressUp(tester);

        expect(written(tester), isEmpty);
      });
    },
  );
}
