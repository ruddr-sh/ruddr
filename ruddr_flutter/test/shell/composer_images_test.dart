import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/composer_images.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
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
    "then the agent gets the words, the image's token before them, with the image.",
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
      await typeInComposer(
        tester,
        'Same screen in dark theme, for comparison.',
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(backend.sent, [
        (
          ChatState.search.id,
          '[image 1] Same screen in dark theme, for comparison.',
        ),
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

      expect(
        imageOf(screen, within: chipOf('pasted-1432.png')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given a new chat in Search's project, opened at 14:32, with an image pasted into its composer and its first words written, "
    'when you press Enter, '
    "then its agent starts with the words, the image's token before them, and the image.",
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
      await typeInComposer(tester, 'Make the empty state match B.');

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(
        [for (final (_, _, task, _, _) in backend.launched) task],
        ['[image 1] Make the empty state match B.'],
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
          "then the composer holds its words, the image's marker after them.", (
        tester,
      ) async {
        await pumpApp(tester, backend: backend, frame: FakeFrame());
        await showChat(tester, ChatState.designPages.id);

        await pressUp(tester);

        expect(drawnInComposer(tester), 'And the same in dark theme. <1>');
      });

      testWidgets(
        'when you press Up in the empty composer and then Enter, '
        "then the agent gets the words with the image again, its token after them.",
        (tester) async {
          await pumpApp(tester, backend: backend, frame: FakeFrame());
          await showChat(tester, ChatState.designPages.id);

          await pressUp(tester);
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pump();

          expect(backend.sent, [
            (ChatState.designPages.id, 'And the same in dark theme. [image 1]'),
          ]);
          expect(backend.sentImages, [
            (
              ChatState.designPages.id,
              YourImage(name: 'search-dark.png', bytes: screen),
            ),
          ]);
        },
      );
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
          'then its field holds their markers alone, in that order.', (
        tester,
      ) async {
        await pumpApp(tester, backend: backend, frame: FakeFrame());
        await showChat(tester, ChatState.designPages.id);

        await pressUp(tester);

        expect(drawnInComposer(tester), '<1> <2>');
      });
    },
  );

  group(
    "Given Search open at 14:32 with 'Compare this with B.' written in its composer, the caret after 'Compare this ', and an image on the clipboard,",
    () {
      testWidgets(
        'when you press Ctrl+V, '
        "then the field draws the image's marker, numbered 1, where the caret was.",
        (tester) async {
          await openWithCaret(tester, GivenImages(clipboard: searchScreen()));

          await pasteWithCtrlV(tester);

          expect(drawnInComposer(tester), 'Compare this <1> with B.');
        },
      );

      testWidgets('when you press Ctrl+V, '
          "then the image's chip shows the number 1.", (tester) async {
        await openWithCaret(tester, GivenImages(clipboard: searchScreen()));

        await pasteWithCtrlV(tester);

        expect(numberOf(tester, 'pasted-1432.png'), 1);
      });

      testWidgets("when you press Ctrl+V and then click the image's ×, "
          'then the field draws the words alone.', (tester) async {
        await openWithCaret(tester, GivenImages(clipboard: searchScreen()));

        await pasteWithCtrlV(tester);
        await tester.tap(
          find.descendant(
            of: chipOf('pasted-1432.png'),
            matching: findGlyph(Glyphs.x),
          ),
        );
        await tester.pump();

        expect(drawnInComposer(tester), 'Compare this with B.');
      });

      testWidgets('when you press Ctrl+V and then Backspace twice, '
          'then no image waits there.', (tester) async {
        await openWithCaret(tester, GivenImages(clipboard: searchScreen()));

        await pasteWithCtrlV(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await tester.pump();

        expect(find.byType(ImageChip), findsNothing);
      });
    },
  );

  group(
    "Given Search open at 14:32 with 'Compare this with B.' written in its composer, an image pasted after 'Compare this ', and the draft saved,",
    () {
      /// Opens Search with its composer as the group's Given has it.
      Future<FakeBackend> openPastedAndSaved(WidgetTester tester) async {
        final backend = await openWithCaret(
          tester,
          GivenImages(clipboard: searchScreen()),
        );
        await pasteWithCtrlV(tester);
        await tester.pump(draftPause);
        await deliver(tester);
        return backend;
      }

      testWidgets(
        "when another device writes Search's draft, 'Compare this  with A.', "
        "then the image's chip stays, numbered 1.",
        (tester) async {
          final backend = await openPastedAndSaved(tester);

          backend.writeDraftElsewhere(
            ChatState.search.id,
            'Compare this  with A.',
          );
          await deliver(tester);

          expect(numberOf(tester, 'pasted-1432.png'), 1);
        },
      );

      testWidgets(
        "when another device writes Search's draft, 'Compare this  with A.', "
        "then the field draws its words, the image's marker where it stood (S748).",
        (tester) async {
          final backend = await openPastedAndSaved(tester);

          backend.writeDraftElsewhere(
            ChatState.search.id,
            'Compare this  with A.',
          );
          await deliver(tester);

          expect(drawnInComposer(tester), 'Compare this <1> with A.');
        },
      );

      testWidgets(
        "when another device writes Search's draft, 'Against A instead.', "
        'then the field draws its words, with no marker.',
        (tester) async {
          final backend = await openPastedAndSaved(tester);

          backend.writeDraftElsewhere(
            ChatState.search.id,
            'Against A instead.',
          );
          await deliver(tester);

          expect(drawnInComposer(tester), 'Against A instead.');
        },
      );

      testWidgets(
        "when another device writes Search's draft, 'Against A instead.', and you press Enter, "
        'then the agent gets its words, with no token, and the image.',
        (tester) async {
          final backend = await openPastedAndSaved(tester);
          backend.writeDraftElsewhere(
            ChatState.search.id,
            'Against A instead.',
          );
          await deliver(tester);

          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pump();

          expect(backend.sent, [(ChatState.search.id, 'Against A instead.')]);
          expect(
            [for (final (_, image) in backend.sentImages) image.name],
            ['pasted-1432.png'],
          );
        },
      );

      testWidgets(
        "when another device writes Search's draft, 'Compare this  with A.', and you click the image's ×, "
        'then no image waits there.',
        (tester) async {
          final backend = await openPastedAndSaved(tester);
          backend.writeDraftElsewhere(
            ChatState.search.id,
            'Compare this  with A.',
          );
          await deliver(tester);

          await tester.tap(
            find.descendant(
              of: chipOf('pasted-1432.png'),
              matching: findGlyph(Glyphs.x),
            ),
          );
          await tester.pump();

          expect(find.byType(ImageChip), findsNothing);
        },
      );

      testWidgets(
        "when another device writes Search's draft, 'Compare this  with A.', you press Ctrl+Z to bring the marker back and Backspace after it, "
        'then no image waits there.',
        (tester) async {
          final backend = await openPastedAndSaved(tester);
          backend.writeDraftElsewhere(
            ChatState.search.id,
            'Compare this  with A.',
          );
          await deliver(tester);
          // Past the field's undo history's pause, which joins edits.
          await tester.pump(const Duration(seconds: 1));

          await pressCtrl(tester, LogicalKeyboardKey.keyZ);
          caretAt(tester, 'Compare this '.length + 1);
          await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
          await tester.pump();

          expect(find.byType(ImageChip), findsNothing);
        },
      );
    },
  );

  group(
    "Given Search open at 14:32 with 'Compare this with B.' written in its composer and an image pasted after 'Compare this ',",
    () {
      /// Opens Search with its composer as the group's Given has it, on a
      /// clipboard of its own, which answers the clipboard's own text once
      /// the image is pasted.
      Future<FakeClipboard> openPasted(WidgetTester tester) async {
        final clipboard = fakeClipboard(tester);
        final images = GivenImages(clipboard: searchScreen());
        await openWithCaret(tester, images);
        await pasteWithCtrlV(tester);
        images.clipboard = null;
        return clipboard;
      }

      testWidgets(
        'when you select it all and press Ctrl+C, '
        "then the clipboard holds its words, the image's token where its marker stands.",
        (tester) async {
          final clipboard = await openPasted(tester);

          selectIn(tester, 0, 'Compare this '.length + 1 + ' with B.'.length);
          await pressCtrl(tester, LogicalKeyboardKey.keyC);

          expect(clipboard.text, 'Compare this [image 1] with B.');
        },
      );

      testWidgets(
        'when you select its marker, press Ctrl+X, put the caret after the words and press Ctrl+V, '
        'then the field draws the marker there.',
        (tester) async {
          await openPasted(tester);

          selectIn(tester, 'Compare this '.length, 'Compare this '.length + 1);
          await pressCtrl(tester, LogicalKeyboardKey.keyX);
          caretAt(tester, 'Compare this  with B.'.length);
          await pasteWithCtrlV(tester);

          expect(drawnInComposer(tester), 'Compare this  with B.<1> ');
        },
      );

      testWidgets(
        'when you select its marker, press Ctrl+X, put the caret after the words and press Ctrl+V, '
        "then the image's chip shows, numbered 1.",
        (tester) async {
          await openPasted(tester);

          selectIn(tester, 'Compare this '.length, 'Compare this '.length + 1);
          await pressCtrl(tester, LogicalKeyboardKey.keyX);
          caretAt(tester, 'Compare this  with B.'.length);
          await pasteWithCtrlV(tester);

          expect(numberOf(tester, 'pasted-1432.png'), 1);
        },
      );

      testWidgets(
        "when you select it all, press Ctrl+C, open Design pages and press Ctrl+V in its composer, "
        "then Design pages' field holds the words with the image's token as written.",
        (tester) async {
          await openPasted(tester);

          selectIn(tester, 0, 'Compare this '.length + 1 + ' with B.'.length);
          await pressCtrl(tester, LogicalKeyboardKey.keyC);
          await showChat(tester, ChatState.designPages.id);
          await tester.tap(composerField);
          await tester.pump();
          await pasteWithCtrlV(tester);

          expect(drawnInComposer(tester), 'Compare this [image 1] with B.');
        },
      );

      testWidgets(
        'when you select it all, press Ctrl+C and press Ctrl+V over it, '
        'then the field draws its words with the marker where it stood.',
        (tester) async {
          await openPasted(tester);

          selectIn(tester, 0, 'Compare this '.length + 1 + ' with B.'.length);
          await pressCtrl(tester, LogicalKeyboardKey.keyC);
          await pasteWithCtrlV(tester);

          expect(drawnInComposer(tester), 'Compare this <1> with B.');
        },
      );

      testWidgets(
        'when you select it all, press Ctrl+C and press Ctrl+V over it, '
        "then the image's chip still shows, numbered 1.",
        (tester) async {
          await openPasted(tester);

          selectIn(tester, 0, 'Compare this '.length + 1 + ' with B.'.length);
          await pressCtrl(tester, LogicalKeyboardKey.keyC);
          await pasteWithCtrlV(tester);

          expect(numberOf(tester, 'pasted-1432.png'), 1);
        },
      );

      testWidgets('when you select it all, press Ctrl+X and then Ctrl+V, '
          'then the field draws its words with the marker where it stood.', (
        tester,
      ) async {
        await openPasted(tester);

        selectIn(tester, 0, 'Compare this '.length + 1 + ' with B.'.length);
        await pressCtrl(tester, LogicalKeyboardKey.keyX);
        await pasteWithCtrlV(tester);

        expect(drawnInComposer(tester), 'Compare this <1> with B.');
      });

      testWidgets(
        'when you select it all, press Ctrl+X, then Ctrl+V, and then Ctrl+Z, '
        'then the field is empty and no image waits there.',
        (tester) async {
          await openPasted(tester);
          // Each edit past the field's undo history's pause, which joins
          // edits.
          await tester.pump(const Duration(seconds: 1));

          selectIn(tester, 0, 'Compare this '.length + 1 + ' with B.'.length);
          await pressCtrl(tester, LogicalKeyboardKey.keyX);
          await tester.pump(const Duration(seconds: 1));
          await pasteWithCtrlV(tester);
          await tester.pump(const Duration(seconds: 1));
          await pressCtrl(tester, LogicalKeyboardKey.keyZ);

          expect(
            (drawnInComposer(tester), find.byType(ImageChip).evaluate().length),
            ('', 0),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Search open at 14:32 with 'Before Middle After' written in its composer, an image pasted after 'Before' and another after 'Middle', all of it copied with Ctrl+C, "
    "when you select 'Before' with the first marker and press Ctrl+V over it, "
    "then the first image's token comes back as its marker, and the second's, whose marker stays in the words, as written.",
    (tester) async {
      fakeClipboard(tester);
      final images = GivenImages(clipboard: searchScreen());
      await openSearch(
        tester,
        FakeBackend(chats: ChatState.atRest),
        images,
        at: DateTime(2026, 11, 6, 14, 32),
      );
      await writeInComposer(tester, 'Before Middle After');
      caretAt(tester, 'Before '.length);
      await pasteWithCtrlV(tester);
      caretAt(tester, 'Before  Middle '.length + 1);
      await pasteWithCtrlV(tester);
      images.clipboard = null;
      selectIn(tester, 0, 'Before  Middle  After'.length + 2);
      await pressCtrl(tester, LogicalKeyboardKey.keyC);

      selectIn(tester, 0, 'Before '.length + 1);
      await pasteWithCtrlV(tester);

      expect(
        drawnInComposer(tester),
        'Before <1> Middle [image 2] After Middle <2> After',
      );
    },
  );

  testWidgets(
    "Given Search open with 'Compare this with B.' written in its composer and search-light.png picked after it, "
    'when you put the caret before the words and pick search-dark.png, '
    'then search-dark.png is number 1 and search-light.png number 2, as their markers stand in the words.',
    (tester) async {
      final given = GivenImages(
        files: [YourImage(name: 'search-light.png', bytes: searchScreen())],
      );
      await openSearch(
        tester,
        FakeBackend(chats: ChatState.atRest),
        given,
        at: DateTime(2026, 11, 6, 14, 32),
      );
      await writeInComposer(tester, 'Compare this with B.');
      await attachImages(tester);

      caretAt(tester, 0);
      given.files = [
        YourImage(name: 'search-dark.png', bytes: searchScreen(dark: true)),
      ];
      await attachImages(tester);

      expect(
        [
          numberOf(tester, 'search-dark.png'),
          numberOf(tester, 'search-light.png'),
        ],
        [1, 2],
      );
    },
  );

  group(
    "Given Search open with 'Compare this with B.' written in its composer, search-dark.png waiting before the words and search-light.png after them,",
    () {
      /// Opens Search with its composer as the group's Given has it.
      Future<FakeBackend> openPlaced(WidgetTester tester) async {
        final backend = FakeBackend(chats: ChatState.atRest);
        await openSearch(
          tester,
          backend,
          GivenImages(),
          at: DateTime(2026, 11, 6, 14, 32),
        );
        await writeInComposer(tester, 'Compare this with B.');
        waitInComposer(
          tester,
          ChatState.search.id,
          YourImage(name: 'search-dark.png', bytes: searchScreen(dark: true)),
          at: 0,
        );
        waitInComposer(
          tester,
          ChatState.search.id,
          YourImage(name: 'search-light.png', bytes: searchScreen()),
        );
        await tester.pump();
        return backend;
      }

      testWidgets(
        'when you press Enter, '
        "then the agent gets the words with each image's token where its marker stood.",
        (tester) async {
          final backend = await openPlaced(tester);

          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pump();

          expect(backend.sent, [
            (ChatState.search.id, '[image 1]Compare this with B.[image 2]'),
          ]);
        },
      );

      testWidgets('when you press Enter, '
          "then the images go with them in their numbers' order.", (
        tester,
      ) async {
        final backend = await openPlaced(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();

        expect(
          [for (final (_, image) in backend.sentImages) image.name],
          ['search-dark.png', 'search-light.png'],
        );
      });

      testWidgets('when you pause, '
          'then the draft the server keeps holds the words alone.', (
        tester,
      ) async {
        final backend = await openPlaced(tester);

        await tester.pump(draftPause);

        expect(backend.draftsWritten.last, (
          ChatState.search.id,
          'Compare this with B.',
        ));
      });
    },
  );

  group(
    "Given Design pages open in a desktop's window, with your message queued while its agent works, 'Compare [image 1] with [image 2].', and its screenshots search-light.png and search-dark.png,",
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
                text: 'Compare [image 1] with [image 2].',
                images: const [
                  '20261106T143000.000Z-search-light.png',
                  '20261106T143000.001Z-search-dark.png',
                ],
                queued: true,
              ),
            ],
          },
          images: {
            (ChatState.designPages.id, '20261106T143000.000Z-search-light.png'):
                searchScreen(),
            (ChatState.designPages.id, '20261106T143000.001Z-search-dark.png'):
                searchScreen(dark: true),
          },
        );
      });

      testWidgets('when you press Up in the empty composer, '
          "then the field draws each image's marker where its token stood.", (
        tester,
      ) async {
        await pumpApp(tester, backend: backend, frame: FakeFrame());
        await showChat(tester, ChatState.designPages.id);

        await pressUp(tester);

        expect(drawnInComposer(tester), 'Compare <1> with <2>.');
      });

      testWidgets('when you press Up in the empty composer, '
          'then search-light.png is number 1 and search-dark.png number 2.', (
        tester,
      ) async {
        await pumpApp(tester, backend: backend, frame: FakeFrame());
        await showChat(tester, ChatState.designPages.id);

        await pressUp(tester);

        expect(
          [
            numberOf(tester, 'search-light.png'),
            numberOf(tester, 'search-dark.png'),
          ],
          [1, 2],
        );
      });
    },
  );
}

/// Opens Search at 14:32 with [images] as the clipboard's and the
/// picker's, 'Compare this with B.' written in its composer, and the caret
/// after 'Compare this '; answers its backend.
Future<FakeBackend> openWithCaret(
  WidgetTester tester,
  GivenImages images,
) async {
  final backend = FakeBackend(chats: ChatState.atRest);
  await openSearch(tester, backend, images, at: DateTime(2026, 11, 6, 14, 32));
  await writeInComposer(tester, 'Compare this with B.');
  caretAt(tester, 'Compare this '.length);
  await tester.pump();
  return backend;
}

/// Selects the open composer's characters from [start] to [end], each chip
/// one of them ([offsetAfter]).
void selectIn(WidgetTester tester, int start, int end) {
  final field = tester.widget<EditableText>(composerField).controller;
  field.selection = TextSelection(
    baseOffset: offsetAfter(field.text, start),
    extentOffset: offsetAfter(field.text, end),
  );
}

/// Presses [key] with Ctrl held in the composer that has the keys.
Future<void> pressCtrl(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
  await tester.pump();
}

/// Puts the open composer's caret after its first [drawn] characters, each
/// chip one of them ([offsetAfter]).
void caretAt(WidgetTester tester, int drawn) {
  final field = tester.widget<EditableText>(composerField).controller;
  field.selection = TextSelection.collapsed(
    offset: offsetAfter(field.text, drawn),
  );
}
