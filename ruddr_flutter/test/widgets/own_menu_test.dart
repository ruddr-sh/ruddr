import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../phone/page_notes_test.dart' show inSheet, n1OnPhone, n4OnPhone;
import '../phone/read_selection_test.dart' show longPressFirstWord;
import '../phone/thread_words_test.dart' show longPressWords;
import '../shell/page_docked_test.dart' show n4Row;
import '../shell/page_margin_test.dart' show webWith;
import '../shell/page_notes_test.dart' show waitingBackend;
import '../shell/thread_words_test.dart' show levels, onItMessage;
import '../support/app.dart' show composerField, showChat, writeInComposer;
import '../support/chat_menu.dart' show chooseInChatMenu;
import '../support/images.dart' show fakeClipboard;
import '../support/page_fixtures.dart';
import '../support/pages.dart'
    show backToTheList, letPageSettle, startPhoneWithPage;
import '../support/selection.dart';
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';

// A selection's menu on the phone holds the app's own actions alone, Start
// a thread first, never the text actions Android brings from every
// installed app (A372; docs.md, *In a chat*; the owner, 2026-12-20: "Can
// we opt-out from this madness?"): a chat's message's, the box's, and any
// other field's. The desktop's menus stay as they were.

/// Two other apps' text actions, by their ids, as Android offers an
/// installed translator's and assistant's.
const otherApps = {
  'com.example.translate/.Translate': 'Translate',
  'com.example.quill/.Ask': 'Ask Quill',
};

/// The new thread's title field, in the Threads screen's box.
Finder get newThreadTitle => find
    .descendant(of: newThreadBox, matching: find.byType(EditableText))
    .first;

void main() {
  readsSemantics();

  group(
    "Given Design pages with its threads on the phone, Android offering two other apps' text actions, Translate and Ask Quill,",
    () {
      late FakeBackend backend;

      setUp(() => backend = Threaded.backend());

      testWidgets(
        'when "$levels" in the coordinator\'s "On it" is long-pressed across, '
        'then its toolbar holds Start a thread first in its row, then Copy, Select all and Search, and nothing else (A372).',
        (tester) async {
          offerTextActions(tester, otherApps);
          await startThreadedPhone(tester, backend);

          await longPressWords(tester, onItMessage, levels);
          final menu = toolbarItems(tester);

          expect(
            (first: menu.row.firstOrNull, all: menu.all.join(', ')),
            (
              first: 'Start a thread',
              all: 'Start a thread, Copy, Select all, Search',
            ),
          );
        },
      );

      testWidgets(
        'and words on the clipboard, '
        'when "Ship the notes" is written in its box and "notes" long-pressed, '
        'then its toolbar holds Cut, Copy, Paste, Select all and Search, in that order, and nothing else (A372).',
        (tester) async {
          offerTextActions(tester, otherApps);
          fakeClipboard(tester).text = 'round 4';
          await startThreadedPhone(tester, backend);

          await writeInComposer(tester, 'Ship the notes');
          await longPressWordIn(tester, composerField, 'notes');
          final menu = toolbarItems(tester);

          expect(menu.all.join(', '), 'Cut, Copy, Paste, Select all, Search');
        },
      );

      testWidgets(
        'and words on the clipboard, '
        'when New thread is chosen in its ⋮, "Release notes" written in the new thread\'s title and "notes" long-pressed, '
        'then its toolbar holds Cut, Copy, Paste and Select all, in that order, and nothing else (A372).',
        (tester) async {
          offerTextActions(tester, otherApps);
          fakeClipboard(tester).text = 'round 4';
          await startThreadedPhone(tester, backend);

          await chooseInChatMenu(tester, 'New thread');
          await tester.enterText(newThreadTitle, 'Release notes');
          await longPressWordIn(tester, newThreadTitle, 'notes');
          final menu = toolbarItems(tester);

          expect(menu.all.join(', '), 'Cut, Copy, Paste, Select all');
        },
      );
    },
  );

  group(
    "Given Design pages with its threads on the phone's platform in a window as wide as a desktop's, as a tablet's, Android offering two other apps' text actions, Translate and Ask Quill,",
    () {
      late FakeBackend backend;

      setUp(() => backend = Threaded.backend());

      testWidgets(
        'when "$levels" in the coordinator\'s "On it" is long-pressed across, '
        'then its toolbar holds Start a thread first in its row, then Copy, Select all and Search, and nothing else (A372).',
        (tester) async {
          offerTextActions(tester, otherApps);
          await startThreaded(tester, backend, onPhone: true);

          await longPressWords(tester, onItMessage, levels);
          final menu = toolbarItems(tester);

          expect(
            (first: menu.row.firstOrNull, all: menu.all.join(', ')),
            (
              first: 'Start a thread',
              all: 'Start a thread, Copy, Select all, Search',
            ),
          );
        },
      );
    },
  );

  group(
    "Given Design pages open on the phone, the decisions page going together with n4 and your write in it waiting, P9 open on it, Android offering two other apps' text actions, Translate and Ask Quill,",
    () {
      late FakeBackend backend;

      setUp(() => backend = waitingBackend());

      testWidgets(
        "when its card's Open page, ‹ Threads and n4's row are tapped and n4's first word long-pressed in the page's sheet, "
        'then its toolbar holds Copy, Select all and Search, and nothing else (A372).',
        (tester) async {
          offerTextActions(tester, otherApps);
          await startPhoneWithPage(
            tester,
            backend,
            webWith(n4: n4OnPhone, n1: n1OnPhone),
          );
          await showChat(tester, PagesPage.chat.id);
          await tester.tap(find.text('Open page'));
          await letPageSettle(tester);
          await backToTheList(tester);
          await tester.tap(n4Row);
          await letPageSettle(tester);

          await longPressFirstWord(
            tester,
            inSheet(find.textContaining(PagesPage.n4.words!)),
          );
          final menu = toolbarItems(tester);

          expect(menu.all.join(', '), 'Copy, Select all, Search');
        },
      );
    },
  );

  group(
    'Given Design pages with its threads on the desktop, words on the clipboard,',
    () {
      late FakeBackend backend;

      setUp(() => backend = Threaded.backend());

      testWidgets(
        'when "Ship the notes" is written in its box, "notes" double-clicked and right-clicked, '
        'then its menu holds Cut, Search, Copy, Paste and Select all, Search beside Copy as before (A372).',
        (tester) async {
          fakeClipboard(tester).text = 'round 4';
          await startThreaded(tester, backend);

          await writeInComposer(tester, 'Ship the notes');
          await doubleClickThenRightClickWordIn(tester, composerField, 'notes');

          expect(
            toolbarLabels(tester).join(', '),
            'Cut, Search, Copy, Paste, Select all',
          );
        },
        variant: TargetPlatformVariant.only(TargetPlatform.windows),
      );
    },
  );
}
