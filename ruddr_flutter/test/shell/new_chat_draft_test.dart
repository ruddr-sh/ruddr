import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/composer_images.dart' show AttachButton;
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/app.dart';
import '../support/chat_filter.dart' show openFilter, tickInFilter;
import '../support/chat_menu.dart' show rightClick;
import '../support/fixtures.dart';
import '../support/focus.dart';
import '../support/images.dart';
import '../support/motion.dart';
import 'composer_images_test.dart' show pressCtrl, selectIn;

// A new chat you leave with words in its box keeps its row until they're
// gone (shell.md, *A new chat's draft keeps its row*; A206).

/// Starts the app on [backend], the shell page's chats at rest unless it's
/// given, in a desktop window, with Search open, and what [overrides] give,
/// as the images the clipboard holds.
Future<void> startOnSearch(
  WidgetTester tester, {
  FakeBackend? backend,
  List<Override> overrides = const [],
}) async {
  await pumpApp(
    tester,
    backend: backend ?? FakeBackend(chats: ChatState.atRest),
    frame: FakeFrame(),
    seeds: () => 'as56',
    overrides: overrides,
  );
  await showChatIn(tester, ChatState.search.id);
}

/// Opens [chat] in the window and lets it fade in.
Future<void> showChatIn(WidgetTester tester, ChatId chat) async {
  openChat(tester, chat);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Opens a new chat with +, and writes [words] in its box.
Future<void> newChatWith(WidgetTester tester, String words) async {
  await tapPlus(tester);
  await tester.pump(motionLimit);
  await writeInComposer(tester, words);
}

/// Opens a new chat with +, writes [words] in its box, and leaves it for
/// Search, letting the rows glide to their places.
Future<void> leaveNewChatWith(WidgetTester tester, String words) async {
  await newChatWith(tester, words);
  await showChatIn(tester, ChatState.search.id);
}

/// Leaves a new chat with [words] in its box for Search, and opens it again
/// from its row [later].
Future<void> reopenedLater(
  WidgetTester tester,
  String words,
  Duration later,
) async {
  await leaveNewChatWith(tester, words);
  await tester.pump(later);
  await reopenDraft(tester, words);
}

/// Clicks the row reading Draft: before [words], and lets its new chat
/// open.
Future<void> reopenDraft(WidgetTester tester, String words) async {
  await tester.tap(draftRow(words));
  await tester.pump();
  await tester.pump(motionLimit);
}

/// What [row] reads under its name.
String lineOn(WidgetTester tester, ChatRow row) {
  final text = tester
      .widgetList<Text>(
        find.descendant(of: find.byWidget(row), matching: find.byType(Text)),
      )
      .last;
  return text.data ?? text.textSpan!.toPlainText();
}

/// The lines of the rows reading Draft:, from the list's top.
List<String> draftLines(WidgetTester tester) {
  final rows = [
    for (final element in find.byType(ChatRow).evaluate())
      if ((element.widget as ChatRow).left != null)
        (
          tester.getTopLeft(find.byWidget(element.widget)).dy,
          lineOn(tester, element.widget as ChatRow),
        ),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return [
    for (final (_, line) in rows)
      if (line.startsWith('Draft: ')) line,
  ];
}

/// The row reading Draft: before [words].
Finder draftRow(String words) => find.ancestor(
  of: find.text('Draft: $words'),
  matching: find.byType(ChatRow),
);

/// The rows of the shell page's chats at rest, from the list's top, with
/// Search open: no new chat's among them.
const restingRows = [
  'Retry fix',
  'Search',
  'Design pages',
  'Observações',
  'Contagens',
  'Triage',
  'Cadernos',
  'Home',
];

/// What the menu that shows holds, each item's words in its order.
List<String> menuItems(WidgetTester tester) => [
  for (final item in tester.widgetList<MenuItem>(
    find.descendant(
      of: find.byType(MenuPanel),
      matching: find.byType(MenuItem),
    ),
  ))
    item.label,
];

/// The words in the open chat's box.
String boxWords(WidgetTester tester) =>
    tester.widget<EditableText>(composerField).controller.text;

/// A backend whose agents start once the test lets them, or fail to, as a
/// slow server's do, then one that is down.
class HeldStarts extends FakeBackend {
  HeldStarts({super.chats});

  final _gate = Completer<void>();

  @override
  Future<ChatId> launch({
    required AgentKind kind,
    required String folder,
    required String task,
    required String seed,
    String? role,
    String? model,
    String? effort,
    List<YourImage> images = const [],
    String? name,
    List<MessageChip> chips = const [],
    String? sendId,
  }) async {
    await _gate.future;
    return super.launch(
      kind: kind,
      folder: folder,
      task: task,
      seed: seed,
      role: role,
      model: model,
      effort: effort,
      images: images,
      name: name,
      chips: chips,
      sendId: sendId,
    );
  }

  /// Lets the start fail, as a server that can't start it refuses to.
  void fail() => _gate.completeError(const Refused("couldn't start the agent"));
}

void main() {
  testWidgets(
    'Given a new chat you wrote "Next: the empty state for Search." in, '
    'when you leave it for Search, '
    'then its row reads Draft: before your words.',
    (tester) async {
      await startOnSearch(tester);
      await newChatWith(tester, 'Next: the empty state for Search.');

      await showChatIn(tester, ChatState.search.id);

      expect(
        rowReads(tester, 'New chat').line,
        'Draft: Next: the empty state for Search.',
      );
    },
  );

  testWidgets(
    'Given a new chat you wrote "Follow up in chat 2." in, '
    'when you leave it for Search, '
    'then its row reads Draft: Follow up in @Search., naming chat 2 as its chip does.',
    (tester) async {
      await startOnSearch(tester);
      await newChatWith(tester, 'Follow up in chat 2.');

      await showChatIn(tester, ChatState.search.id);

      expect(rowReads(tester, 'New chat').line, 'Draft: Follow up in @Search.');
    },
  );

  testWidgets(
    'Given a new chat you left with "Next: the empty state for Search.", '
    'when the desktop lists Focus, '
    'then its row stands under Working and new.',
    (tester) async {
      await startOnSearch(tester);
      await leaveNewChatWith(tester, 'Next: the empty state for Search.');

      await lookThrough(tester, 'Focus');

      final lines = focusLines(tester);
      expect(
        lines.sublist(lines.indexOf('Working and new')),
        contains('New chat'),
      );
    },
  );

  testWidgets('Given a new chat left with "The empty state.", '
      'when another new chat is left with "The filters." two minutes later, '
      'then each keeps its own row, the one written last above.', (
    tester,
  ) async {
    await startOnSearch(tester);
    await leaveNewChatWith(tester, 'The empty state.');

    await tester.pump(const Duration(minutes: 2));
    await leaveNewChatWith(tester, 'The filters.');

    expect(draftLines(tester), [
      'Draft: The filters.',
      'Draft: The empty state.',
    ]);
  });

  testWidgets(
    'Given "The empty state." left two minutes before "The filters.", '
    'when the first is opened from its row, written in again a minute later, and left for Search, '
    'then its row stands above the other.',
    (tester) async {
      await startOnSearch(tester);
      await leaveNewChatWith(tester, 'The empty state.');
      await tester.pump(const Duration(minutes: 2));
      await leaveNewChatWith(tester, 'The filters.');

      await reopenDraft(tester, 'The empty state.');
      await tester.pump(const Duration(minutes: 1));
      await writeInComposer(tester, 'The empty state, and its picture.');
      await showChatIn(tester, ChatState.search.id);

      expect(draftLines(tester), [
        'Draft: The empty state, and its picture.',
        'Draft: The filters.',
      ]);
    },
  );

  testWidgets('Given a new chat left with "Next: the empty state for Search.", '
      'when its row is clicked, '
      'then the new chat opens with your words, the cursor at their end.', (
    tester,
  ) async {
    await startOnSearch(tester);
    await leaveNewChatWith(tester, 'Next: the empty state for Search.');

    await tester.tap(draftRow('Next: the empty state for Search.'));
    await tester.pump();
    await tester.pump(motionLimit);

    final value = tester.widget<EditableText>(composerField).controller.value;
    expect(
      (text: value.text, cursor: value.selection),
      (
        text: 'Next: the empty state for Search.',
        cursor: TextSelection.collapsed(
          offset: 'Next: the empty state for Search.'.length,
        ),
      ),
    );
  });

  testWidgets(
    'Given Search open and a new chat left with "Next: the empty state for Search.", its row over Search\'s, '
    'when its row is clicked, '
    'then it stays where it stood, second, over Search\'s.',
    (tester) async {
      await startOnSearch(tester);
      await leaveNewChatWith(tester, 'Next: the empty state for Search.');

      await tester.tap(draftRow('Next: the empty state for Search.'));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(focusLines(tester).sublist(0, 3), [
        'Retry fix',
        'New chat',
        'Search',
      ]);
    },
  );

  testWidgets(
    'Given a new chat left with "Next: the empty state for Search.", opened from its row, '
    'when its box is emptied, '
    "then its Draft: row goes, the new chat's row on top reading Not started.",
    (tester) async {
      await startOnSearch(tester);
      await leaveNewChatWith(tester, 'Next: the empty state for Search.');
      await reopenDraft(tester, 'Next: the empty state for Search.');

      await writeInComposer(tester, '');
      await tester.pump();
      await tester.pump(motionLimit);

      expect(
        (
          top: focusLines(tester).first,
          line: rowReads(tester, 'New chat').line,
        ),
        (top: 'New chat', line: 'Not started'),
      );
    },
  );

  testWidgets(
    'Given a new chat left with "Next: the empty state for Search.", opened from its row, '
    'when its box is emptied and Search opened, '
    "then the list holds the chats' rows alone.",
    (tester) async {
      await startOnSearch(tester);
      await leaveNewChatWith(tester, 'Next: the empty state for Search.');
      await reopenDraft(tester, 'Next: the empty state for Search.');

      await writeInComposer(tester, '');
      await showChatIn(tester, ChatState.search.id);

      expect(focusLines(tester), unorderedEquals(restingRows));
    },
  );

  testWidgets(
    'Given a new chat left with "Next: the empty state for Search." in Larch, '
    "when Larch is unticked in Chats' filter, "
    'then no row reads Draft:, as no row of Larch shows.',
    (tester) async {
      await startOnSearch(tester);
      await leaveNewChatWith(tester, 'Next: the empty state for Search.');

      await openFilter(tester);
      await tickInFilter(tester, 'Larch');

      expect(draftLines(tester), isEmpty);
    },
  );

  testWidgets('Given a new chat left with "Next: the empty state for Search.", '
      'when its row is right-clicked, '
      'then its menu holds Discard the draft alone.', (tester) async {
    await startOnSearch(tester);
    await leaveNewChatWith(tester, 'Next: the empty state for Search.');

    await rightClick(tester, draftRow('Next: the empty state for Search.'));
    await tester.pump(motionLimit);

    expect(menuItems(tester), ['Discard the draft']);
  });

  testWidgets('Given a new chat left with "Next: the empty state for Search.", '
      "when its row's menu is asked with a right click and Discard the draft chosen, "
      "then the list holds the chats' rows alone.", (tester) async {
    await startOnSearch(tester);
    await leaveNewChatWith(tester, 'Next: the empty state for Search.');

    await rightClick(tester, draftRow('Next: the empty state for Search.'));
    await tester.pump(motionLimit);
    await tester.tap(find.widgetWithText(MenuItem, 'Discard the draft'));
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump(motionLimit);

    expect(focusLines(tester), unorderedEquals(restingRows));
  });

  testWidgets(
    'Given a new chat left with "Next: the empty state for Search.", opened from its row, '
    "when its row's menu is asked with a right click and Discard the draft chosen, "
    "then its box empties, and the new chat's row stands on top reading Not started.",
    (tester) async {
      await startOnSearch(tester);
      await leaveNewChatWith(tester, 'Next: the empty state for Search.');
      await reopenDraft(tester, 'Next: the empty state for Search.');

      await rightClick(tester, draftRow('Next: the empty state for Search.'));
      await tester.pump(motionLimit);
      await tester.tap(find.widgetWithText(MenuItem, 'Discard the draft'));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(
        (
          box: boxWords(tester),
          top: focusLines(tester).first,
          line: rowReads(tester, 'New chat').line,
        ),
        (box: '', top: 'New chat', line: 'Not started'),
      );
    },
  );

  testWidgets(
    'Given Focus listing a new chat left with "Next: the empty state for Search." under Working and new, opened from its row, '
    "when its row's menu is asked with a right click and Discard the draft chosen, "
    "then Focus lists the new chat's row on top, then Needs you alone, Working and new gone with it.",
    (tester) async {
      await startOnSearch(tester);
      await leaveNewChatWith(tester, 'Next: the empty state for Search.');
      await lookThrough(tester, 'Focus');
      await reopenDraft(tester, 'Next: the empty state for Search.');

      await rightClick(tester, draftRow('Next: the empty state for Search.'));
      await tester.pump(motionLimit);
      await tester.tap(find.widgetWithText(MenuItem, 'Discard the draft'));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(focusLines(tester), ['New chat', 'Needs you', 'Retry fix']);
    },
  );

  testWidgets(
    'Given a new chat left with "Next: the empty state for Search.", opened from its row, '
    'when its first message is sent, '
    "then the row becomes the new chat's, reading Draft: no more.",
    (tester) async {
      await startOnSearch(tester);
      await leaveNewChatWith(tester, 'Next: the empty state for Search.');
      await reopenDraft(tester, 'Next: the empty state for Search.');

      await ctrlEnter(tester);
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump(motionLimit);

      final row = tester.widget<ChatRow>(chatRowOf('New chat'));
      expect(
        (draft: row.left, started: row.chat.id.value > 0),
        (draft: null, started: true),
      );
    },
  );

  testWidgets(
    'Given a new chat left with "Next: the empty state for Search." at 14:31, opened from its row at 14:36, its first message sent, and its start held, '
    'when you open Search and its start fails, '
    'then its row reads Draft: before your words again, at 14:31, when you wrote them.',
    (tester) async {
      final backend = HeldStarts(chats: ChatState.atRest);
      await startOnSearch(tester, backend: backend);
      await leaveNewChatWith(tester, 'Next: the empty state for Search.');
      await tester.pump(const Duration(minutes: 5));
      await reopenDraft(tester, 'Next: the empty state for Search.');
      await ctrlEnter(tester);
      await tester.pump();

      await showChatIn(tester, ChatState.search.id);
      backend.fail();
      await tester.pump();
      await tester.pump(motionLimit);

      expect(rowReads(tester, 'New chat'), (
        line: 'Draft: Next: the empty state for Search.',
        time: '14:31',
      ));
    },
  );

  testWidgets(
    'Given a new chat opened at 14:31 and "Next" written in its box at 14:34, '
    'when you leave it for Search at 14:39, '
    'then the time on its row is 14:34, when you last wrote in it.',
    (tester) async {
      await startOnSearch(tester);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump(const Duration(minutes: 3));
      await writeInComposer(tester, 'Next');

      await tester.pump(const Duration(minutes: 5));
      await showChatIn(tester, ChatState.search.id);

      expect(rowReads(tester, 'New chat').time, '14:34');
    },
  );

  group(
    'Given a new chat left with "Next: the empty state for Search." at 14:31, opened from its row at 14:36,',
    () {
      testWidgets(
        'when you open Search, '
        'then its row reads 14:31, its words coming back in its box being no edit of yours.',
        (tester) async {
          await startOnSearch(tester);
          await reopenedLater(
            tester,
            'Next: the empty state for Search.',
            const Duration(minutes: 5),
          );

          await showChatIn(tester, ChatState.search.id);

          expect(rowReads(tester, 'New chat').time, '14:31');
        },
      );

      testWidgets(
        'when its first message is sent, its start held, and the start fails while it is open, its words put back in its box, and you open Search, '
        'then its row reads Draft: before your words, at 14:31.',
        (tester) async {
          final backend = HeldStarts(chats: ChatState.atRest);
          await startOnSearch(tester, backend: backend);
          await reopenedLater(
            tester,
            'Next: the empty state for Search.',
            const Duration(minutes: 5),
          );

          await ctrlEnter(tester);
          await tester.pump();
          backend.fail();
          await tester.pump();
          await settle(tester);
          final putBack = boxWords(tester);
          final notSent = find
              .text("Not sent · couldn't start the agent")
              .evaluate()
              .length;
          await showChatIn(tester, ChatState.search.id);

          expect(
            (notSent: notSent, putBack: putBack),
            (notSent: 1, putBack: 'Next: the empty state for Search.'),
          );
          expect(rowReads(tester, 'New chat'), (
            line: 'Draft: Next: the empty state for Search.',
            time: '14:31',
          ));
        },
      );

      testWidgets(
        'when you paste " Then the filters." after its words with Ctrl+V, and open Search three minutes later, '
        'then its row reads 14:36.',
        (tester) async {
          setClipboardText(tester, ' Then the filters.');
          await startOnSearch(tester);
          await reopenedLater(
            tester,
            'Next: the empty state for Search.',
            const Duration(minutes: 5),
          );

          await pasteWithCtrlV(tester);
          await tester.pump(const Duration(minutes: 3));
          await showChatIn(tester, ChatState.search.id);

          expect(rowReads(tester, 'New chat'), (
            line: 'Draft: Next: the empty state for Search. Then the filters.',
            time: '14:36',
          ));
        },
      );

      testWidgets(
        'when you select " for Search" and cut it with Ctrl+X, and open Search three minutes later, '
        'then its row reads 14:36.',
        (tester) async {
          await startOnSearch(tester);
          await reopenedLater(
            tester,
            'Next: the empty state for Search.',
            const Duration(minutes: 5),
          );

          selectIn(
            tester,
            'Next: the empty state'.length,
            'Next: the empty state for Search'.length,
          );
          await pressCtrl(tester, LogicalKeyboardKey.keyX);
          await tester.pump(const Duration(minutes: 3));
          await showChatIn(tester, ChatState.search.id);

          expect(rowReads(tester, 'New chat'), (
            line: 'Draft: Next: the empty state.',
            time: '14:36',
          ));
        },
      );

      testWidgets(
        'when you paste an image after its words with Ctrl+V, and open Search three minutes later, '
        'then its row reads 14:36.',
        (tester) async {
          await startOnSearch(
            tester,
            overrides: [GivenImages(clipboard: searchScreen()).override],
          );
          await reopenedLater(
            tester,
            'Next: the empty state for Search.',
            const Duration(minutes: 5),
          );

          await pasteWithCtrlV(tester);
          await tester.pump(const Duration(minutes: 3));
          await showChatIn(tester, ChatState.search.id);

          expect(rowReads(tester, 'New chat').time, '14:36');
        },
      );

      testWidgets(
        'when you type " @Sea" after its words, a minute later press Enter on Search in the list that opens, and open Search three minutes later, '
        'then its row reads 14:37.',
        (tester) async {
          await startOnSearch(tester);
          await reopenedLater(
            tester,
            'Next: the empty state for Search.',
            const Duration(minutes: 5),
          );

          await typeInComposer(tester, ' @Sea');
          await tester.pump(motionLimit);
          await tester.pump(const Duration(minutes: 1));
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pump();
          await tester.pump(const Duration(minutes: 3));
          await showChatIn(tester, ChatState.search.id);

          expect(rowReads(tester, 'New chat'), (
            line: 'Draft: Next: the empty state for Search. @Search',
            time: '14:37',
          ));
        },
      );
    },
  );

  group('Given Search open and harbor.png to attach,', () {
    /// Opens a new chat with + and attaches harbor.png with its clip.
    Future<void> newChatWithPicture(WidgetTester tester) async {
      await startOnSearch(
        tester,
        overrides: [
          GivenImages(
            files: [YourImage(name: 'harbor.png', bytes: searchScreen())],
          ).override,
        ],
      );
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.tap(find.byType(AttachButton));
      await tester.pump();
      await tester.pump();
    }

    testWidgets('when a new chat is left with it and no words, '
        'then its row reads Draft: Picture (L682).', (tester) async {
      await newChatWithPicture(tester);

      await showChatIn(tester, ChatState.search.id);

      expect(draftLines(tester), ['Draft: Picture']);
    });

    testWidgets(
      'when a new chat is left with it and no words, and opened from its row, '
      'then its box holds harbor.png again (L682).',
      (tester) async {
        await newChatWithPicture(tester);
        await showChatIn(tester, ChatState.search.id);

        await reopenDraft(tester, 'Picture');

        expect(
          [for (final image in imagesHeld(tester)) image.name],
          ['harbor.png'],
        );
      },
    );

    testWidgets(
      'when a new chat is left with it and no words, opened from its row, its × clicked, and Search opened, '
      "then the list holds the chats' rows alone (L682).",
      (tester) async {
        await newChatWithPicture(tester);
        await showChatIn(tester, ChatState.search.id);
        await reopenDraft(tester, 'Picture');

        await tester.tap(
          find.descendant(
            of: chipOf('harbor.png'),
            matching: findGlyph(Glyphs.x),
          ),
        );
        await tester.pump();
        await showChatIn(tester, ChatState.search.id);

        expect(focusLines(tester), unorderedEquals(restingRows));
      },
    );

    testWidgets('when a new chat is left with it and "Compare the two.", '
        'then its row reads Draft: Compare the two. (L682).', (tester) async {
      await newChatWithPicture(tester);
      await typeInComposer(tester, 'Compare the two.');

      await showChatIn(tester, ChatState.search.id);

      expect(draftLines(tester), ['Draft: Compare the two.']);
    });

    testWidgets(
      "when a new chat is left with it and no words, its row's menu asked with a right click and Discard the draft chosen, "
      "then the list holds the chats' rows alone (L682).",
      (tester) async {
        await newChatWithPicture(tester);
        await showChatIn(tester, ChatState.search.id);

        await rightClick(tester, draftRow('Picture'));
        await tester.pump(motionLimit);
        await tester.tap(find.widgetWithText(MenuItem, 'Discard the draft'));
        await tester.pump();
        await tester.pump(motionLimit);
        await tester.pump(motionLimit);

        expect(focusLines(tester), unorderedEquals(restingRows));
      },
    );
  });

  testWidgets(
    'Given a new chat with harbor.png in its box and no words, and its start held, '
    'when its first message is sent and you open Search, '
    'then its row reads Picture (L682).',
    (tester) async {
      await startOnSearch(
        tester,
        backend: HeldStarts(chats: ChatState.atRest),
        overrides: [
          GivenImages(
            files: [YourImage(name: 'harbor.png', bytes: searchScreen())],
          ).override,
        ],
      );
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.tap(find.byType(AttachButton));
      await tester.pump();
      await tester.pump();

      await ctrlEnter(tester);
      await tester.pump();
      await showChatIn(tester, ChatState.search.id);

      expect(rowReads(tester, 'New chat').line, 'Picture');
    },
  );

  testWidgets('Given Search open and harbor.png and tide.png to attach, '
      'when a new chat is left with both and no words, '
      'then its row reads Draft: 2 pictures (L682).', (tester) async {
    await startOnSearch(
      tester,
      overrides: [
        GivenImages(
          files: [
            YourImage(name: 'harbor.png', bytes: searchScreen()),
            YourImage(name: 'tide.png', bytes: searchScreen(dark: true)),
          ],
        ).override,
      ],
    );
    await tapPlus(tester);
    await tester.pump(motionLimit);
    await tester.tap(find.byType(AttachButton));
    await tester.pump();
    await tester.pump();

    await showChatIn(tester, ChatState.search.id);

    expect(draftLines(tester), ['Draft: 2 pictures']);
  });

  testWidgets(
    'Given a new chat left with "Compare the two." and an image pasted after it at 14:31, opened from its row at 14:36, '
    "when you click the image's × and open Search three minutes later, "
    'then its row reads 14:36.',
    (tester) async {
      await startOnSearch(
        tester,
        overrides: [GivenImages(clipboard: searchScreen()).override],
      );
      await newChatWith(tester, 'Compare the two.');
      await pasteWithCtrlV(tester);
      await showChatIn(tester, ChatState.search.id);
      await tester.pump(const Duration(minutes: 5));
      await reopenDraft(tester, 'Compare the two.');

      await tester.tap(
        find.descendant(
          of: chipOf('pasted-1431.png'),
          matching: findGlyph(Glyphs.x),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(minutes: 3));
      await showChatIn(tester, ChatState.search.id);

      expect(rowReads(tester, 'New chat').time, '14:36');
    },
  );
}
