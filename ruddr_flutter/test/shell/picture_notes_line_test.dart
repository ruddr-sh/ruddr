import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadCard;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show NoteFold;
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;

import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/chat_menu.dart' show chooseInChatMenu;
import '../support/decision_panel.dart' show wordsIn;
import '../support/fixtures.dart';
import '../support/go_to.dart';
import '../support/images.dart';
import '../support/keys.dart' show findTip;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/reviews.dart';
import '../support/same_threads.dart' show anySheet, linesSaid;
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'note_undo_test.dart' show deleteNote, toastWords;
import 'notes_test.dart' show noteCard;
import 'page_margin_test.dart' show webWith;
import 'quick_note_test.dart' show inCorner, keepNote, keptIn, openNoteDialog;
import 'review_go_to_test.dart' show openInCode;

// One line that stands for a note of pictures alone says Picture, or how many
// (L684), as a chat's row does (L682): in a page's list of threads and a
// review's, in Go to, in a project's notes' toasts, and as the title of a
// thread you start with one.

/// The ids two pictures of yours are kept by.
const _one = '20261106T140200.000Z-search-today.png';
const _other = '20261106T140200.000Z-search-dark.png';

/// The decisions page with your note on its rule, no words in it, which
/// carries the pictures of [ids].
FakeBackend _pageNoted({required List<String> ids}) => PagesPage.backend(
  row: PagesPage.page.copyWith(seenVersion: 1),
  view: AgentPageView(
    page: PagesPage.id,
    version: 1,
    file: PagesPage.file,
    thread: [
      PageEntry(
        kind: PageEntryKind.note,
        at: PagesPage.note.at,
        id: 'n1',
        note: 'n1',
        words: '',
        images: ids,
        version: 1,
        path: PagesPage.rulePath,
        text: PagesPage.ruleText,
        address: '#d-card',
      ),
    ],
  ),
);

/// The review with your note on the picker's lines 42 to 43, no words in it,
/// which carries the pictures of [ids], then [after] it.
FakeBackend _reviewNoted({
  required List<String> ids,
  List<PageEntry> after = const [],
}) => ReviewPage.backend(
  view: ReviewPage.viewOf([
    PageEntry(
      kind: PageEntryKind.note,
      at: ReviewPage.note.at,
      id: 'n1',
      note: 'n1',
      words: '',
      images: ids,
      path: ReviewPage.note.path,
      text: ReviewPage.note.text,
      address: ReviewPage.note.address,
    ),
    ...after,
  ]),
);

/// What each thread listed in [place] says first.
List<String> _listed(WidgetTester tester, Finder place) => [
  for (final line in linesSaid(tester, place)) line.split(' / ').first,
];

void main() {
  readsSemantics();

  testWidgets('Given a note of yours on a page, a picture alone, '
      "when the page's margin lists its threads, "
      'then it is listed as Picture.', (tester) async {
    await startWithPage(tester, _pageNoted(ids: [_one]), webWith());
    await openPageExpanded(tester);

    await openThreads(tester);

    expect(_listed(tester, theMargin), ['Picture']);
  });

  testWidgets(
    'Given a note of yours on a page, two pictures and no words, open on the phone, '
    "when the page's sheet lists its threads, "
    'then it is listed as 2 pictures.',
    (tester) async {
      await startPhoneWithPage(
        tester,
        _pageNoted(ids: [_one, _other]),
        webWith(),
      );
      await showChat(tester, PagesPage.chat.id);
      await tester.tap(find.text('Open page'));
      await letPageSettle(tester);

      await openThreads(tester);

      expect(_listed(tester, anySheet), ['2 pictures']);
    },
  );

  group("Given a note of yours on a review's lines, a picture alone,", () {
    late FakeBackend backend;

    setUp(() => backend = _reviewNoted(ids: [_one]));

    testWidgets("when Threads is clicked in the review's list, "
        'then its row says Picture under its lines.', (tester) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await tester.tap(threadsKey);
      await letPageSettle(tester);

      expect(listRowOf(tester, 'Picture'), contains('Picture'));
    });

    testWidgets('when Ctrl K is pressed and picture typed, '
        'then Go to lists it under Threads as Picture.', (tester) async {
      await openInCode(tester, backend);

      await pressCtrlK(tester);
      await typeInGoTo(tester, 'picture');

      expect(goToShown(tester), [
        'THREADS',
        '> Lines 42–43 · picker.dart | [Picture]',
      ]);
    });
  });

  testWidgets(
    "Given a note of yours on a review's lines, a picture alone, resolved, "
    'when the review opens, '
    'then its folded line in the code says Picture.',
    (tester) async {
      final backend = _reviewNoted(
        ids: [_one],
        after: [
          PageEntry(
            kind: PageEntryKind.resolve,
            at: DateTime(2026, 11, 6, 14, 5),
            note: 'n1',
            upTo: 1,
            byYou: true,
          ),
        ],
      );
      await startWithReview(tester, backend);

      await openReviewExpanded(tester);

      expect(
        wordsIn(tester, inReviewCode(find.byType(NoteFold))),
        contains('Picture'),
      );
    },
  );

  testWidgets(
    'Given the note dialog open with nothing in it but a picture you attached, '
    'when Keep is clicked, '
    'then its notification says Picture.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          projects: ProjectState.projects,
        ),
        frame: FakeFrame(),
        overrides: [
          GivenImages(
            files: [YourImage(name: 'alone.png', bytes: searchScreen())],
          ).override,
        ],
      );
      await deliver(tester);
      await showChat(tester, ChatState.retryFix.id);
      await openNoteDialog(tester);
      await tester.tap(inCorner(findTip('Attach an image')));
      await tester.pump();
      await tester.pump();

      await keepNote(tester);

      expect(
        (
          kept: keptIn(Projects.pebbleSync).evaluate().length,
          says: inCorner(
            find.text('Picture', findRichText: true),
          ).evaluate().length,
        ),
        (kept: 1, says: 1),
      );
    },
  );

  testWidgets('Given a note of kestrel with no title, a picture alone, '
      'when it is deleted, '
      'then its toast says Picture.', (tester) async {
    final note = Note(
      id: 'e1a2b3c4-5d6e-4f70-8a9b-0c1d2e3f4a11',
      project: Projects.kestrel.id,
      text: '[image 1]',
      images: const [NoteImage.kept(_one)],
      updatedAt: DateTime(2026, 11, 6, 14, 40),
    );
    setDesktopDrawingSize(tester);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.atRest,
        projects: ProjectState.projects,
        notes: {
          Projects.kestrel.id: [note],
        },
        noteImages: {(note.id, _one): searchScreen()},
      ),
    );
    await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);

    await deleteNote(tester, noteCard(''));

    expect(toastWords(tester), ['Note deleted', 'Picture', 'Undo']);
  });

  group(
    'Given a new thread begun in the panel, a picture pasted in it alone,',
    () {
      late ThreadedBackend backend;

      setUp(() => backend = Threaded.backend());

      /// Begins it.
      Future<void> begin(WidgetTester tester) async {
        await startThreaded(
          tester,
          backend,
          frame: FakeFrame(),
          overrides: [GivenImages(clipboard: searchScreen()).override],
        );
        await chooseInChatMenu(tester, 'New thread');
        await tester.showKeyboard(
          find
              .descendant(of: newThreadBox, matching: find.byType(EditableText))
              .last,
        );
        await pasteWithCtrlV(tester);
      }

      /// How many of the panel's cards are titled Picture.
      int titled() => find
          .descendant(
            of: find.byType(ThreadCard),
            matching: find.text('Picture'),
          )
          .evaluate()
          .length;

      testWidgets('when it is sent, the server holding it, '
          'then its card is titled Picture in that frame.', (tester) async {
        holdThreadActs(backend);
        await begin(tester);

        await ctrlEnter(tester);
        await tester.pump();

        expect(titled(), 1);
      });

      testWidgets('when it is sent and the server takes it, '
          'then its card is titled Picture still.', (tester) async {
        await begin(tester);

        await ctrlEnter(tester);
        await letPageSettle(tester);

        expect(titled(), 1);
      });
    },
  );
}
