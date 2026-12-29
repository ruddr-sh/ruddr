import 'dart:async';

import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show YourImage;
import 'package:ruddr_flutter/src/shell/composer_images.dart'
    show AttachButton, ImageChip;
import 'package:ruddr_flutter/src/shell/composer.dart' show SendButton;
import 'package:ruddr_flutter/src/shell/image_marks.dart'
    show withoutImageMarks;
import 'package:ruddr_flutter/src/shell/staged_tab.dart';

import '../support/semantics.dart';
import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/motion.dart';
import '../support/pictured_fixtures.dart' show decodePictures;
import '../support/picks.dart';
import '../support/shortcuts.dart';
import '../support/system.dart';
import 'composer_test.dart' show written;
import 'notes_test.dart' show reportedWhile;
import 'staged_test.dart'
    show
        efforts,
        listed,
        onRoundTwo,
        openSearch,
        pressCtrlS,
        restOnTheTab,
        stack;

// A box that holds only a picture stages as one with words does (L664;
// chat.md, *Stage a message, send another, bring it back*): what can be sent
// can be staged. The list shows the picture small in its frame, with its
// name.

/// The pictures the clip picks, told apart by their sizes.
final gauge = YourImage(
  name: 'gauge.png',
  bytes: searchScreen(width: 320, height: 160),
);
final belt = YourImage(
  name: 'belt.png',
  bytes: searchScreen(width: 240, height: 160),
);

/// Attaches with the clip what its picker picks.
Future<void> attach(WidgetTester tester) async {
  await tester.tap(find.byType(AttachButton));
  await deliver(tester);
  await settle(tester);
}

/// The names of the pictures waiting in the open chat's box, in order.
List<String> waitingInBox(WidgetTester tester) => [
  for (final chip in tester.widgetList<ImageChip>(find.byType(ImageChip)))
    chip.image.name,
];

/// What Search's server stages, the newest first, as each of your devices is
/// told it: each message's words, and its pictures' names.
List<(String, String)> stagedOnServer(FakeBackend backend) => [
  for (final staged in backend.draftOf(ChatState.search.id)!.staged)
    (
      staged.text.trim(),
      [for (final image in staged.images) image.name].join(' '),
    ),
];

/// The names the staged list shows its pictures by.
Finder nameInList(String name) =>
    find.descendant(of: find.byType(StagedList), matching: find.text(name));

/// Stages [picture] in Search from your phone, with no words.
Future<void> stageFromThePhone(FakeBackend backend, YourImage picture) async {
  final id = await backend.boxDrafts.putUp(picture);
  backend.stageElsewhere(
    ChatState.search.id,
    '',
    images: [DraftImage(id: id, name: picture.name, at: 0)],
  );
}

/// What a screen reader says of a row that [words] are a line of, its time
/// another.
RegExp _reads(String words) => RegExp('^$words\$', multiLine: true);

void main() {
  readsSemantics();

  group(
    'Given Search open on the desktop, its box holding gauge.png and no words,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = onRoundTwo();
      });

      Future<void> open(WidgetTester tester) async {
        await openSearch(
          tester,
          backend,
          overrides: [
            GivenImages(files: [gauge]).override,
          ],
        );
        await attach(tester);
      }

      testWidgets('when you press Ctrl+S, '
          'then the server stages it, and the box is empty.', (tester) async {
        await open(tester);

        await pressCtrlS(tester);
        await deliver(tester);
        await settle(tester);

        expect(stagedOnServer(backend), [('', 'gauge.png')]);
        expect(waitingInBox(tester), isEmpty);
      });

      testWidgets('when you right-click Send, '
          'then the server stages it, and the box is empty.', (tester) async {
        await open(tester);

        await tester.tap(find.byType(SendButton), buttons: kSecondaryButton);
        await deliver(tester);
        await settle(tester);

        expect(stagedOnServer(backend), [('', 'gauge.png')]);
        expect(waitingInBox(tester), isEmpty);
      });

      testWidgets(
        'when you press Ctrl+S, click the tab, and press Enter, '
        'then the picture goes to the agent as your message, and nothing is staged.',
        (tester) async {
          await open(tester);

          await pressCtrlS(tester);
          await deliver(tester);
          await settle(tester);
          await tester.tap(stack);
          await deliver(tester);
          await settle(tester);
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await deliver(tester);
          await settle(tester);

          expect(backend.sent, [(ChatState.search.id, '')]);
          expect(
            [for (final (_, image) in backend.sentImages) image.name],
            ['gauge.png'],
          );
          expect(stagedOnServer(backend), isEmpty);
        },
      );
    },
  );

  testWidgets(
    'Given Search open on the desktop, its box holding gauge.png, still on its way up, and no words, '
    'when you press Ctrl+S and rest the pointer on the tab, '
    'then the list shows the picture by its name.',
    (tester) async {
      final up = Completer<void>();
      final backend = onRoundTwo()..boxDrafts.putUpsWait.add(up.future);
      await openSearch(
        tester,
        backend,
        overrides: [
          GivenImages(files: [gauge]).override,
        ],
      );
      await attach(tester);

      await pressCtrlS(tester);
      await settle(tester);
      await restOnTheTab(tester);

      expect(nameInList('gauge.png'), findsOneWidget);
      expect(
        imageOf(gauge.bytes, within: find.byType(StagedList)),
        findsOneWidget,
      );
      up.complete();
      await deliver(tester);
    },
  );

  testWidgets(
    'Given Search open on the desktop, its box holding gauge.png and belt.png and no words, '
    'when you press Ctrl+S and rest the pointer on the tab, '
    'then one row shows both pictures by their names.',
    (tester) async {
      await openSearch(
        tester,
        onRoundTwo(),
        overrides: [
          GivenImages(files: [gauge, belt]).override,
        ],
      );
      await attach(tester);

      await pressCtrlS(tester);
      await deliver(tester);
      await settle(tester);
      await restOnTheTab(tester);

      expect(listed(tester), hasLength(1));
      expect(nameInList('gauge.png'), findsOneWidget);
      expect(nameInList('belt.png'), findsOneWidget);
    },
  );

  group(
    "Given Search open on the desktop, whose agent lists simplify and whose folder holds lib/greeting.dart, its box empty,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = onRoundTwo()
          ..shortcuts = {ChatState.search.id: ShortcutsPage.claudeLists};
        holdFile(backend, Projects.larch, 'lib/greeting.dart');
      });

      testWidgets('when you pick simplify alone and press Ctrl+S, '
          'then the server stages it as your pick.', (tester) async {
        await openSearch(tester, backend);

        await pickIn(tester, composerField, r'$simp');
        await pressCtrlS(tester);
        await deliver(tester);

        final staged = backend.draftOf(ChatState.search.id)!.staged.single;
        expect(sentAs(staged.text, staged.chips).trim(), '{skill simplify}');
      });

      testWidgets('when you pick the file alone and press Ctrl+S, '
          'then the server stages it as your pick.', (tester) async {
        await openSearch(tester, backend);

        await pickIn(tester, composerField, '#greet');
        await pressCtrlS(tester);
        await deliver(tester);

        final staged = backend.draftOf(ChatState.search.id)!.staged.single;
        expect(staged.chips.single.kind, ChipKind.file);
        expect(staged.chips.single.value, endsWith('/lib/greeting.dart'));
      });
    },
  );

  group(
    'Given Search open on the desktop, gauge.png staged from your phone with no words,',
    () {
      late FakeBackend backend;

      setUp(() async {
        backend = onRoundTwo();
        await stageFromThePhone(backend, gauge);
      });

      testWidgets('when you rest the pointer on the tab, '
          'then the list shows the picture, small, and its name.', (
        tester,
      ) async {
        await openSearch(tester, backend);

        await restOnTheTab(tester);

        expect(
          imageOf(gauge.bytes, within: find.byType(StagedList)),
          findsOneWidget,
        );
        expect(nameInList('gauge.png'), findsOneWidget);
      });

      testWidgets('when you press Ctrl+S in the empty box, '
          'then the picture waits in the box, and nothing is staged.', (
        tester,
      ) async {
        await openSearch(tester, backend);

        await pressCtrlS(tester);
        await deliver(tester);
        await settle(tester);

        expect(waitingInBox(tester), ['gauge.png']);
        expect(stagedOnServer(backend), isEmpty);
      });

      testWidgets(
        'when you write Not now in the box and click the tab, '
        'then the picture alone waits in the box, and Not now is staged in its place.',
        (tester) async {
          await openSearch(tester, backend, words: 'Not now');

          await tester.tap(stack);
          await deliver(tester);
          await settle(tester);

          expect(
            (
              withoutImageMarks(written(tester)).trim(),
              waitingInBox(tester).join(' '),
            ),
            ('', 'gauge.png'),
          );
          expect(stagedOnServer(backend), [('Not now', '')]);
        },
      );
    },
  );

  group(
    "Given Search open on the desktop, On the picker's card, keep the efforts on one row. staged, its box holding gauge.png, still on its way up, and no words,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = onRoundTwo([efforts]);
      });

      /// Opens Search with gauge.png on its way up, which gets there, or
      /// doesn't, as what it gives is completed: made in the test, whose
      /// clock then tells the app.
      Future<Completer<void>> open(WidgetTester tester) async {
        final up = Completer<void>();
        backend.boxDrafts.putUpsWait.add(up.future);
        await openSearch(
          tester,
          backend,
          overrides: [
            GivenImages(files: [gauge]).override,
          ],
        );
        await attach(tester);
        return up;
      }

      testWidgets(
        'when you click the tab, then the picture gets there, '
        'then the box holds the words alone, and the picture is staged in their place.',
        (tester) async {
          final up = await open(tester);

          await tester.tap(stack);
          await deliver(tester);
          up.complete();
          await deliver(tester);
          await settle(tester);

          expect(written(tester), efforts);
          expect(waitingInBox(tester), isEmpty);
          expect(stagedOnServer(backend), [('', 'gauge.png')]);
        },
      );

      testWidgets(
        "when you click the tab and the picture doesn't make it up, "
        'then the picture stays alone in the box and the message stays staged.',
        (tester) async {
          final up = await open(tester);

          await reportedWhile(() async {
            await tester.tap(stack);
            await deliver(tester);
            up.completeError(Exception('the picture was cut off'));
            await deliver(tester);
          });
          await settle(tester);

          expect(withoutImageMarks(written(tester)).trim(), isEmpty);
          expect(waitingInBox(tester), ['gauge.png']);
          expect(stagedOnServer(backend), [(efforts, '')]);
          expect(stack, findsOneWidget);
        },
      );
    },
  );

  group(
    "Given Search open on the desktop, its thread on the picker's round 2, On the picker's card, keep the efforts on one row. staged, then gauge.png and belt.png together, then gauge.png alone, the pointer resting on the tab,",
    () {
      late FakeBackend backend;

      setUp(() async {
        backend = onRoundTwo([efforts]);
        final ids = [
          for (final picture in [gauge, belt])
            await backend.boxDrafts.putUp(picture),
        ];
        final both = [
          DraftImage(id: ids.first, name: 'gauge.png', at: 0),
          DraftImage(id: ids.last, name: 'belt.png', at: 0),
        ];
        backend
          ..stageElsewhere(ChatState.search.id, '', images: both)
          ..stageElsewhere(ChatState.search.id, '', images: [both.first]);
      });

      testWidgets(
        'when it opens, '
        'then a screen reader says 2 pictures and Picture for the two with no words (L682).',
        (tester) async {
          await openSearch(tester, backend);

          await restOnTheTab(tester);

          expect(
            (
              both: find
                  .descendant(
                    of: find.byType(StagedList),
                    matching: find.bySemanticsLabel(_reads('2 pictures')),
                  )
                  .evaluate()
                  .length,
              one: find
                  .descendant(
                    of: find.byType(StagedList),
                    matching: find.bySemanticsLabel(_reads('Picture')),
                  )
                  .evaluate()
                  .length,
            ),
            (both: 1, one: 1),
          );
        },
      );

      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await openSearch(tester, backend);
        await restOnTheTab(tester);
        await decodePictures(tester);

        expect(
          await captureWindow(tester, 'l664/pictures.light'),
          desktopDrawing,
        );
      });

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await openSearch(tester, backend);
        await restOnTheTab(tester);
        await decodePictures(tester);

        expect(
          await captureWindow(tester, 'l664/pictures.dark'),
          desktopDrawing,
        );
      });
    },
  );
}
