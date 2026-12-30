import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart' show BoxDraft;
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show YourImage;
import 'package:ruddr_flutter/src/shell/composer_images.dart' show ImageChip;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadView;

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/mention_fixtures.dart';
import '../support/mentions.dart' show chipNamed;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/shortcuts.dart'
    show ShortcutsPage, showCoordinator, writeAfter;
import '../support/system_drops.dart' show GivenDrops;
import 'composer_images_test.dart' show attachImages, openSearch, pressCtrl;
import 'mention_picker_test.dart' show press, writeAndSettle;
import 'page_answers_test.dart' show editBox;
import 'page_note_images_test.dart' show n5Edit, n5Words, showN4;
import 'queue_back_test.dart' show pressUp, waiting;

// The space after a chip is a space like any other (A698): Backspace takes it
// alone, and the chip, whole, with one more; a full stop, a comma or a bracket
// you type next stands right against the chip. A pick, a paste and a drop put
// that one space, and one before the chip where a letter or a digit stands
// right there. What would keep a chip from coming back as itself, as a letter
// after a skill's, never stands against it: a space comes between, which
// Backspace and Delete pass. An arrow passes a chip in one step, and what
// leaves the box, sent or copied, holds what you see in it.

/// The page of [ShortcutsPage], whose server refuses each message.
class Refuses extends FakeBackend {
  Refuses()
    : super(
        clock: drawingClock(ShortcutsPage.drawnAt),
        chats: [ShortcutsPage.coordinator, ShortcutsPage.appReviewer],
        projects: const [ShortcutsPage.ruddr],
      ) {
    shortcuts = {ShortcutsPage.coordinator.id: ShortcutsPage.claudeLists};
  }

  @override
  Future<void> send(
    ChatId chat,
    String text, {
    List<YourImage> images = const [],
    bool keepsDraft = false,
    List<MessageChip> chips = const [],
    String? sendId,
    bool stopsLoop = false,
  }) async => throw const Refused('a dialog is open');
}

/// app-reviewer's chip as it's written out.
const reviewer = '@app-reviewer (chat 92)';

/// Opens Design pages on [backend] in a desktop's window, writes [words], which
/// end in what @ lists app-reviewer first for, and picks it with Enter.
Future<void> pickReviewer(
  WidgetTester tester,
  FakeBackend backend, {
  required String words,
}) async {
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(MentionsPage.drawnAt),
  );
  await showChat(tester, MentionsPage.designPages.id);
  await writeAndSettle(tester, words);
  await press(tester, LogicalKeyboardKey.enter);
}

/// Presses [key] so many [times] in the box with the keys, each past the pause
/// that joins edits for an Undo.
Future<void> pressTimes(
  WidgetTester tester,
  LogicalKeyboardKey key,
  int times,
) async {
  for (var n = 0; n < times; n++) {
    await tester.pump(const Duration(seconds: 1));
    await press(tester, key);
  }
}

/// Presses [key] with Shift held in the box with the keys.
Future<void> pressShift(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await press(tester, key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
}

/// The open composer's words and its caret, as [withCaret] draws them.
String composerDraws(WidgetTester tester) =>
    withCaret(fieldValueOf(tester, composerField));

void main() {
  group(
    "Given 'Ask ' written in Design pages' box and app-reviewer picked after it, one space after its chip,",
    () {
      late FakeBackend backend;

      setUp(() => backend = MentionsPage.backend());

      Future<void> pickIt(WidgetTester tester) =>
          pickReviewer(tester, backend, words: 'Ask @app-r');

      testWidgets('when you go on typing, '
          'then your words stand after that space.', (tester) async {
        await pickIt(tester);

        await typeInComposer(tester, 'first');

        expect(composerDraws(tester), 'Ask <@> first|');
      });

      testWidgets('when Backspace is pressed, '
          'then the space goes alone, the caret right against the chip.', (
        tester,
      ) async {
        await pickIt(tester);

        await press(tester, LogicalKeyboardKey.backspace);

        expect(composerDraws(tester), 'Ask <@>|');
      });

      testWidgets(
        "when Backspace is pressed, '?' typed and the message sent, "
        "then the agent gets the question mark right against app-reviewer's name.",
        (tester) async {
          await pickIt(tester);

          await press(tester, LogicalKeyboardKey.backspace);
          await typeInComposer(tester, '?');
          await press(tester, LogicalKeyboardKey.enter);

          expect(backend.sent, [
            (MentionsPage.designPages.id, 'Ask $reviewer?'),
          ]);
        },
      );

      testWidgets('when Backspace is pressed twice, '
          'then the chip goes whole, and the space before it stays.', (
        tester,
      ) async {
        await pickIt(tester);

        await pressTimes(tester, LogicalKeyboardKey.backspace, 2);

        expect(composerDraws(tester), 'Ask |');
      });

      testWidgets('when Backspace is pressed twice and then Ctrl+Z, '
          'then the chip is back, the caret right against it.', (tester) async {
        await pickIt(tester);

        await pressTimes(tester, LogicalKeyboardKey.backspace, 2);
        await tester.pump(const Duration(seconds: 1));
        await pressCtrl(tester, LogicalKeyboardKey.keyZ);

        expect(composerDraws(tester), 'Ask <@>|');
      });

      testWidgets('when ← is pressed twice, '
          'then the caret passes the space, and the chip in one step.', (
        tester,
      ) async {
        await pickIt(tester);

        await pressTimes(tester, LogicalKeyboardKey.arrowLeft, 2);

        expect(composerDraws(tester), 'Ask |<@> ');
      });

      testWidgets('when ← is pressed twice and then →, '
          'then the caret is back on the far side of the chip.', (
        tester,
      ) async {
        await pickIt(tester);

        await pressTimes(tester, LogicalKeyboardKey.arrowLeft, 2);
        await press(tester, LogicalKeyboardKey.arrowRight);

        expect(composerDraws(tester), 'Ask <@>| ');
      });

      testWidgets('when the caret is taken before the chip and Delete pressed, '
          'then the chip goes whole, and the spaces beside it stay.', (
        tester,
      ) async {
        await pickIt(tester);

        await pressTimes(tester, LogicalKeyboardKey.arrowLeft, 2);
        await press(tester, LogicalKeyboardKey.delete);

        expect(composerDraws(tester), 'Ask | ');
      });

      testWidgets(
        "when the caret is taken right after 'Ask' and Delete pressed, "
        'then the caret passes the space, which the name needs before it.',
        (tester) async {
          await pickIt(tester);

          await pressTimes(tester, LogicalKeyboardKey.arrowLeft, 3);
          await press(tester, LogicalKeyboardKey.delete);

          expect(composerDraws(tester), 'Ask |<@> ');
        },
      );

      testWidgets(
        "when the caret is taken right after 'Ask' and Delete pressed twice, "
        'then the chip goes whole.',
        (tester) async {
          await pickIt(tester);

          await pressTimes(tester, LogicalKeyboardKey.arrowLeft, 3);
          await pressTimes(tester, LogicalKeyboardKey.delete, 2);

          expect(composerDraws(tester), 'Ask | ');
        },
      );

      testWidgets(
        'when the caret is taken before the chip and Backspace pressed, '
        "then the caret passes the space, to stand right after 'Ask'.",
        (tester) async {
          await pickIt(tester);

          await pressTimes(tester, LogicalKeyboardKey.arrowLeft, 2);
          await press(tester, LogicalKeyboardKey.backspace);

          expect(composerDraws(tester), 'Ask| <@> ');
        },
      );

      testWidgets(
        "when the caret is taken before the chip, '@' typed there, Brief opened and Design pages again, "
        "then its box holds the chip still, a space between it and the '@'.",
        (tester) async {
          await pickIt(tester);
          await pressTimes(tester, LogicalKeyboardKey.arrowLeft, 2);
          await typeInComposer(tester, '@');

          await showChat(tester, MentionsPage.brief.id);
          await showChat(tester, MentionsPage.designPages.id);

          expect(composerDraws(tester).replaceAll('|', ''), 'Ask @ <@> ');
        },
      );

      testWidgets(
        'when ← is pressed, then ← with Shift, and Ctrl+C, '
        "then the clipboard holds app-reviewer's name and number, and nothing more.",
        (tester) async {
          final clipboard = fakeClipboard(tester);
          await pickIt(tester);

          await press(tester, LogicalKeyboardKey.arrowLeft);
          await pressShift(tester, LogicalKeyboardKey.arrowLeft);
          await pressCtrl(tester, LogicalKeyboardKey.keyC);

          expect(clipboard.text, reviewer);
        },
      );

      testWidgets(
        "when ← is pressed, then ← with Shift, and 'them' typed over it, "
        'then the words stand where the chip did.',
        (tester) async {
          await pickIt(tester);

          await press(tester, LogicalKeyboardKey.arrowLeft);
          await pressShift(tester, LogicalKeyboardKey.arrowLeft);
          tester.testTextInput.updateEditingValue(
            fieldValueOf(
              tester,
              composerField,
            ).replaced(fieldValueOf(tester, composerField).selection, 'them'),
          );
          await settle(tester);

          expect(composerDraws(tester), 'Ask them| ');
        },
      );

      testWidgets("when the chip's right end is clicked, "
          'then the caret stands right after the chip, before the space.', (
        tester,
      ) async {
        await pickIt(tester);

        final chip = tester.getRect(
          chipNamed('app-reviewer', where: composerField),
        );
        await tester.tapAt(
          chip.centerRight - const Offset(2, 0),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump(kDoubleTapTimeout);

        expect(composerDraws(tester), 'Ask <@>| ');
      });

      testWidgets(
        "when Backspace is pressed, '?' typed, all of it copied, and pasted in Brief's box, "
        "then Brief's box holds the same words and the same chip, and no space more.",
        (tester) async {
          fakeClipboard(tester);
          await pickIt(tester);
          await press(tester, LogicalKeyboardKey.backspace);
          await typeInComposer(tester, '?');

          await pressCtrl(tester, LogicalKeyboardKey.keyA);
          await pressCtrl(tester, LogicalKeyboardKey.keyC);
          await showChat(tester, MentionsPage.brief.id);
          await tester.tap(composerField);
          await tester.pump();
          await pasteWithCtrlV(tester);

          expect(composerDraws(tester), 'Ask <@>?|');
        },
      );

      testWidgets(
        "when Backspace is pressed, '?' typed, Brief opened and Design pages again, "
        'then its box holds what you left, the question mark right against the chip.',
        (tester) async {
          await pickIt(tester);
          await press(tester, LogicalKeyboardKey.backspace);
          await typeInComposer(tester, '?');

          await showChat(tester, MentionsPage.brief.id);
          await showChat(tester, MentionsPage.designPages.id);

          expect(composerDraws(tester).replaceAll('|', ''), 'Ask <@>?');
        },
      );
    },
  );

  testWidgets(
    "Given 'Ask (@app-r' written in Design pages' box, "
    "when app-reviewer is picked, Backspace pressed, ')' typed and the message sent, "
    'then the agent gets its name in brackets, with no space in them.',
    (tester) async {
      final backend = MentionsPage.backend();

      await pickReviewer(tester, backend, words: 'Ask (@app-r');
      await press(tester, LogicalKeyboardKey.backspace);
      await typeInComposer(tester, ')');
      await press(tester, LogicalKeyboardKey.enter);

      expect(backend.sent, [(MentionsPage.designPages.id, 'Ask ($reviewer)')]);
    },
  );

  testWidgets(
    "Given a line and '@app-r' on the next written in Design pages' box, "
    'when app-reviewer is picked, '
    'then its chip begins that line, with no space before it.',
    (tester) async {
      await pickReviewer(
        tester,
        MentionsPage.backend(),
        words: 'Both are up.\n@app-r',
      );

      expect(composerDraws(tester), 'Both are up.\n<@> |');
    },
  );

  testWidgets(
    "Given a draft of Design pages' kept by the version before, which put a space before the chip that begins it, "
    'when Design pages opens, '
    'then its box holds the draft as it was kept, and writes nothing over it.',
    (tester) async {
      final backend = MentionsPage.backend()
        ..writeDraftElsewhere(MentionsPage.designPages.id, ' $reviewer first');
      await pumpApp(
        tester,
        backend: backend,
        frame: FakeFrame(),
        clock: drawingClock(MentionsPage.drawnAt),
      );

      await showChat(tester, MentionsPage.designPages.id);
      await tester.pump(draftPause);
      await deliver(tester);

      expect(
        (
          draws: composerDraws(tester).replaceAll('|', ''),
          kept: backend.draftOf(MentionsPage.designPages.id)?.text,
          written: backend.draftsWritten.length,
        ),
        (draws: ' <@> first', kept: ' $reviewer first', written: 0),
      );
    },
  );

  testWidgets(
    r"Given 'Use $simp' written in Ruddr Coordinator's box, whose agent lists simplify, "
    "when simplify is picked, Backspace pressed, '?' typed and the message sent, "
    'then the agent gets the skill you picked, the question mark right against it.',
    (tester) async {
      final backend = ShortcutsPage.backend();
      await showCoordinator(tester, backend, frame: FakeFrame());
      await writeAndSettle(tester, r'Use $simp');

      await press(tester, LogicalKeyboardKey.enter);
      await press(tester, LogicalKeyboardKey.backspace);
      await typeInComposer(tester, '?');
      await press(tester, LogicalKeyboardKey.enter);

      expect(
        [backend.sent.single.$2, ...backend.chipsSent.single.$2],
        [
          r'Use $simplify?',
          const MessageChip(
            kind: ChipKind.skill,
            start: 4,
            end: 13,
            value: 'simplify',
          ),
        ],
      );
    },
  );

  testWidgets(
    "Given 'See #terminal.m' written in Ruddr Coordinator's box, "
    "when terminal.md is picked, Backspace pressed, ',' typed and the message sent, "
    'then the agent gets the file you picked, by its whole path, the comma right against it.',
    (tester) async {
      const file = '${ShortcutsPage.worktree}/docs/features/terminal.md';
      final backend = ShortcutsPage.backend();
      await showCoordinator(tester, backend, frame: FakeFrame());
      await writeAndSettle(tester, 'See #terminal.m');

      await press(tester, LogicalKeyboardKey.enter);
      await press(tester, LogicalKeyboardKey.backspace);
      await typeInComposer(tester, ',');
      await press(tester, LogicalKeyboardKey.enter);

      final [chip] = backend.chipsSent.single.$2;
      final sent = backend.sent.single.$2;
      expect(
        (sent: sent, chip: sent.substring(chip.start, chip.end)),
        (sent: 'See #$file,', chip: '#$file'),
      );
    },
  );

  group(
    'Given words that end in a hair space pasted in Design pages\' box, and app-reviewer\'s name pasted right after it,',
    () {
      late FakeBackend backend;

      setUp(() => backend = MentionsPage.backend());

      Future<FakeClipboard> pasteBoth(WidgetTester tester) async {
        final clipboard = fakeClipboard(tester);
        await pumpApp(
          tester,
          backend: backend,
          frame: FakeFrame(),
          clock: drawingClock(MentionsPage.drawnAt),
        );
        await showChat(tester, MentionsPage.designPages.id);
        await tester.tap(composerField);
        await tester.pump();
        clipboard.text = 'Ten\u200A';
        await pasteWithCtrlV(tester);
        clipboard.text = reviewer;
        await pasteWithCtrlV(tester);
        return clipboard;
      }

      testWidgets('when its draft is kept, '
          'then it holds your hair space, and none of the chip\'s.', (
        tester,
      ) async {
        await pasteBoth(tester);

        await tester.pump(draftPause);
        await deliver(tester);

        expect(
          backend.draftOf(MentionsPage.designPages.id)?.text,
          'Ten\u200A$reviewer ',
        );
      });

      testWidgets(
        'when all of it is copied, '
        'then the clipboard holds your hair space, and none of the chip\'s.',
        (tester) async {
          final clipboard = await pasteBoth(tester);

          await pressCtrl(tester, LogicalKeyboardKey.keyA);
          await pressCtrl(tester, LogicalKeyboardKey.keyC);

          expect(clipboard.text, 'Ten\u200A$reviewer ');
        },
      );

      testWidgets('when ← is pressed twice, '
          'then the caret passes the space, and the chip whole.', (
        tester,
      ) async {
        await pasteBoth(tester);

        await pressTimes(tester, LogicalKeyboardKey.arrowLeft, 2);

        expect(composerDraws(tester), 'Ten|<@> ');
      });
    },
  );

  group(
    "Given simplify picked in Ruddr Coordinator's box after 'Use ', and the space after its chip deleted,",
    () {
      Future<void> pickIt(WidgetTester tester, {FakeBackend? backend}) async {
        await showCoordinator(
          tester,
          backend ?? ShortcutsPage.backend(),
          frame: FakeFrame(),
        );
        await writeAndSettle(tester, r'Use $simp');
        await press(tester, LogicalKeyboardKey.enter);
        await press(tester, LogicalKeyboardKey.backspace);
      }

      testWidgets("when 'x' is typed, "
          'then a space comes between the chip and your letter.', (
        tester,
      ) async {
        await pickIt(tester);

        await typeInComposer(tester, 'x');

        expect(composerDraws(tester), 'Use <@> x|');
      });

      testWidgets("when ':' is typed, "
          'then it stands right against the chip.', (tester) async {
        await pickIt(tester);

        await typeInComposer(tester, ':');

        expect(composerDraws(tester), 'Use <@>:|');
      });

      testWidgets(
        "when '-' is typed and then 'docs', which would make the name another skill's, "
        'then a space comes between the chip and them.',
        (tester) async {
          await pickIt(tester);

          await typeInComposer(tester, '-');
          await typeInComposer(tester, 'docs');

          expect(composerDraws(tester), 'Use <@> -docs|');
        },
      );

      testWidgets(
        "when 'x' is typed, the caret taken before it and Backspace pressed, "
        'then the space stays, the caret right against the chip.',
        (tester) async {
          await pickIt(tester);
          await typeInComposer(tester, 'x');

          await press(tester, LogicalKeyboardKey.arrowLeft);
          await press(tester, LogicalKeyboardKey.backspace);

          expect(composerDraws(tester), 'Use <@>| x');
        },
      );

      testWidgets(
        "when 'x' is typed, the caret taken before it and Backspace pressed twice, "
        'then the chip goes whole.',
        (tester) async {
          await pickIt(tester);
          await typeInComposer(tester, 'x');

          await press(tester, LogicalKeyboardKey.arrowLeft);
          await pressTimes(tester, LogicalKeyboardKey.backspace, 2);

          expect(composerDraws(tester), 'Use | x');
        },
      );

      testWidgets(
        "when 'x' is typed, app-reviewer opened and Ruddr Coordinator again, "
        'then the skill still stands as its chip, a space before your letter.',
        (tester) async {
          await pickIt(tester);
          await typeInComposer(tester, 'x');

          await showChat(tester, ShortcutsPage.appReviewer.id);
          await showChat(tester, ShortcutsPage.coordinator.id);

          expect(composerDraws(tester).replaceAll('|', ''), 'Use <@> x');
        },
      );

      testWidgets(
        "when 'x' is typed, all of it copied, deleted, and pasted, "
        'then the skill stands as its chip again, a space before your letter.',
        (tester) async {
          fakeClipboard(tester);
          await pickIt(tester);
          await typeInComposer(tester, 'x');

          await pressCtrl(tester, LogicalKeyboardKey.keyA);
          await pressCtrl(tester, LogicalKeyboardKey.keyC);
          await press(tester, LogicalKeyboardKey.backspace);
          await pasteWithCtrlV(tester);

          expect(composerDraws(tester), 'Use <@> x|');
        },
      );

      testWidgets(
        "when 'x' is typed and Enter pressed, and the server refuses the message, "
        'then your words come back with the skill as its chip.',
        (tester) async {
          await pickIt(tester, backend: Refuses());
          await typeInComposer(tester, 'x');

          await press(tester, LogicalKeyboardKey.enter);
          await settle(tester);

          expect(composerDraws(tester).replaceAll('|', ''), 'Use <@> x');
        },
      );
    },
  );

  testWidgets(
    r"Given simplify and test picked one after the other in Ruddr Coordinator's box, "
    'when the caret is taken before the second and Backspace pressed, '
    'then the space between them stays, the caret right after the first.',
    (tester) async {
      await showCoordinator(
        tester,
        ShortcutsPage.backend(),
        frame: FakeFrame(),
      );
      await writeAndSettle(tester, r'Use $simp');
      await press(tester, LogicalKeyboardKey.enter);
      await typeInComposer(tester, r'$tes');
      await press(tester, LogicalKeyboardKey.enter);

      await pressTimes(tester, LogicalKeyboardKey.arrowLeft, 2);
      await press(tester, LogicalKeyboardKey.backspace);

      expect(composerDraws(tester), 'Use <@>| <@> ');
    },
  );

  testWidgets(
    r"Given '$simplifyx' typed in Ruddr Coordinator's box and simplify picked after it, "
    'when app-reviewer is opened and Ruddr Coordinator again, '
    'then only the one you picked is a chip, the other your words.',
    (tester) async {
      await showCoordinator(
        tester,
        ShortcutsPage.backend(),
        frame: FakeFrame(),
      );
      await writeAndSettle(tester, r'Use $simplifyx, or $simp');
      await press(tester, LogicalKeyboardKey.enter);

      await showChat(tester, ShortcutsPage.appReviewer.id);
      await showChat(tester, ShortcutsPage.coordinator.id);

      expect(
        composerDraws(tester).replaceAll('|', ''),
        r'Use $simplifyx, or <@> ',
      );
    },
  );

  testWidgets(
    "Given 'Read #docs/x.md first' in Ruddr Coordinator's open box as another device typed it, "
    'when that device picks the file and keeps the same words, '
    'then the file stands as its chip in the open box too.',
    (tester) async {
      const words = 'Read #docs/x.md first';
      final backend = ShortcutsPage.backend()
        ..writeDraftElsewhere(ShortcutsPage.coordinator.id, words);
      await showCoordinator(tester, backend, frame: FakeFrame());
      final before = composerDraws(tester).replaceAll('|', '');

      backend.writeDraftElsewhere(
        ShortcutsPage.coordinator.id,
        words,
        box: const BoxDraft(
          text: words,
          chips: [
            MessageChip(
              kind: ChipKind.file,
              start: 5,
              end: 15,
              value: 'docs/x.md',
            ),
          ],
        ),
      );
      await deliver(tester);

      expect(
        (before: before, now: composerDraws(tester).replaceAll('|', '')),
        (before: words, now: 'Read <@> first'),
      );
    },
  );

  testWidgets(
    "Given 'See #terminal.m' written in Ruddr Coordinator's box, terminal.md picked and the space after its chip deleted, "
    "when 's page' is typed, app-reviewer opened and Ruddr Coordinator again, "
    'then the file still stands as its chip, a space before your words.',
    (tester) async {
      await showCoordinator(tester, ShortcutsPage.backend());
      await writeAndSettle(tester, 'See #terminal.m');
      await press(tester, LogicalKeyboardKey.enter);
      await press(tester, LogicalKeyboardKey.backspace);

      await typeInComposer(tester, "'s page");
      await showChat(tester, ShortcutsPage.appReviewer.id);
      await showChat(tester, ShortcutsPage.coordinator.id);

      expect(composerDraws(tester).replaceAll('|', ''), "See <@> 's page");
    },
  );

  testWidgets(
    r"Given 'Use $simplify x' waiting in the queue of Ruddr Coordinator's agent while it works, "
    'when Up is pressed in its empty box, '
    'then your words are back with the skill as its chip.',
    (tester) async {
      final backend = ShortcutsPage.backend()
        ..write(ShortcutsPage.coordinator.id, [
          waiting('live:q:1', r'Use $simplify x'),
        ]);
      await showCoordinator(tester, backend, frame: FakeFrame());

      await pressUp(tester);

      expect(composerDraws(tester).replaceAll('|', ''), 'Use <@> x');
    },
  );

  testWidgets(
    "Given the page's n4 open, your write n5 in it waiting for Send notes with README.md picked in it, "
    'when n5 is edited, please. written after its words, and the server refuses the edit, '
    "then the box's draft says the file by its path, and where it's picked.",
    (tester) async {
      const picked = MessageChip(
        kind: ChipKind.file,
        start: n5Words.length + 1,
        end: n5Words.length + 11,
        value: 'README.md',
      );
      final backend = PagesPage.backend(
        row: PagesPage.together,
        view: AgentPageView(
          page: PagesPage.id,
          version: 1,
          file: PagesPage.file,
          thread: [
            PagesPage.note,
            PagesPage.reply,
            PagesPage.addIt,
            PagesPage.n4,
            PageEntry(
              kind: PageEntryKind.write,
              id: 'n5',
              note: 'n4',
              at: PagesPage.n4More.at,
              words: '$n5Words #README.md',
              chips: const [picked],
            ),
          ],
        ),
        questions: [PagesPage.p9],
      )..pageRefusals[PagesPage.id] = 'connection changed';
      await showN4(tester, backend);
      await tester.tap(n5Edit);
      await letPageSettle(tester);

      await writeAfter(tester, editBox, 'please.');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await letPageSettle(tester);
      await tester.pump(draftPause);
      await deliver(tester);

      expect(
        [
          for (final draft in backend.boxDrafts.held.values)
            (words: draft.text, chips: draft.chips.toString()),
        ],
        [
          (words: '$n5Words #README.md please.', chips: '${[picked]}'),
        ],
      );
    },
  );

  testWidgets("Given 'See' written in Search's box, with no space after it, "
      'when notes.txt is dropped on the chat and the message sent, '
      'then the agent gets its path a space apart from the word.', (
    tester,
  ) async {
    final backend = FakeBackend(chats: ChatState.atRest);
    final drops = GivenDrops();
    await pumpApp(
      tester,
      backend: backend,
      frame: FakeFrame(),
      overrides: [drops.given, GivenImages().override],
    );
    await showChat(tester, ChatState.search.id);
    await writeInComposer(tester, 'See');

    await drops.drop(tester, find.byType(ThreadView), ['/home/ana/notes.txt']);
    await press(tester, LogicalKeyboardKey.enter);

    expect(backend.sent, [(ChatState.search.id, 'See #/home/ana/notes.txt ')]);
  });

  testWidgets(
    "Given 'Look at this' written in Search's box, with no space after it, "
    "when a picture is pasted, its space deleted and ← pressed, and Backspace, "
    'then the space put before the chip goes as any of yours does.',
    (tester) async {
      await openSearch(
        tester,
        FakeBackend(chats: ChatState.atRest),
        GivenImages(clipboard: searchScreen()),
        at: DateTime(2026, 11, 6, 14, 32),
      );
      await writeInComposer(tester, 'Look at this');

      await pasteWithCtrlV(tester);
      final pasted = composerDraws(tester);
      await press(tester, LogicalKeyboardKey.backspace);
      await press(tester, LogicalKeyboardKey.arrowLeft);
      await press(tester, LogicalKeyboardKey.backspace);

      expect(
        (pasted: pasted, then: composerDraws(tester)),
        (pasted: 'Look at this <1> |', then: 'Look at this|<1>'),
      );
    },
  );

  testWidgets("Given '()' written in Search's box, the caret between them, "
      'when a picture is pasted, '
      'then it stands right after the opening bracket, one space after it.', (
    tester,
  ) async {
    await openSearch(
      tester,
      FakeBackend(chats: ChatState.atRest),
      GivenImages(clipboard: searchScreen()),
      at: DateTime(2026, 11, 6, 14, 32),
    );
    await writeInComposer(tester, '()');
    await keyboardPutsCaretAfter(tester, composerField, '(');

    await pasteWithCtrlV(tester);

    expect(composerDraws(tester), '(<1> |)');
  });

  group(
    "Given Search open with 'Like this ' written in its box and a picture pasted after it,",
    () {
      late FakeBackend backend;

      setUp(() => backend = FakeBackend(chats: ChatState.atRest));

      Future<void> pasteIt(WidgetTester tester) async {
        await openSearch(
          tester,
          backend,
          GivenImages(clipboard: searchScreen()),
          at: DateTime(2026, 11, 6, 14, 32),
        );
        await writeInComposer(tester, 'Like this ');
        await pasteWithCtrlV(tester);
      }

      testWidgets(
        "when Backspace is pressed, '?' typed and Enter pressed, "
        "then the agent gets the question mark right against the picture's token.",
        (tester) async {
          await pasteIt(tester);

          await press(tester, LogicalKeyboardKey.backspace);
          await typeInComposer(tester, '?');
          await press(tester, LogicalKeyboardKey.enter);

          expect(backend.sent, [(ChatState.search.id, 'Like this [image 1]?')]);
        },
      );

      testWidgets('when Backspace is pressed twice, '
          "then the picture's chip goes whole, and the picture with it.", (
        tester,
      ) async {
        await pasteIt(tester);

        await pressTimes(tester, LogicalKeyboardKey.backspace, 2);

        expect(
          (
            draws: composerDraws(tester),
            pictures: find.byType(ImageChip).evaluate().length,
          ),
          (draws: 'Like this |', pictures: 0),
        );
      });
    },
  );

  testWidgets(
    "Given Search open with '(like )' written in its box, the caret before its closing bracket, and two pictures to pick, "
    'when the clip picks both, '
    'then each stands with one space after it, the caret past the last.',
    (tester) async {
      await openSearch(
        tester,
        FakeBackend(chats: ChatState.atRest),
        GivenImages(
          files: [
            YourImage(name: 'light.png', bytes: searchScreen()),
            YourImage(name: 'dark.png', bytes: searchScreen(dark: true)),
          ],
        ),
        at: DateTime(2026, 11, 6, 14, 32),
      );
      await writeInComposer(tester, '(like )');
      await keyboardPutsCaretAfter(tester, composerField, '(like ');

      await attachImages(tester);

      expect(composerDraws(tester), '(like <1> <2> |)');
    },
  );
}
