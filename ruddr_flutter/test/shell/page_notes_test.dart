import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/semantics.dart' show SemanticsAction, SemanticsData;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/chat_name.dart' show NameField;
import 'package:ruddr_flutter/src/shell/composer.dart' show SendButton;
import 'package:ruddr_flutter/src/shell/chat_pages.dart';
import 'package:ruddr_flutter/src/shell/decision_thread.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/page_card.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/pending_dim.dart';
import 'package:ruddr_flutter/src/widgets/touch_target.dart';

import '../support/buttons.dart';
import '../support/keys.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/to_send.dart' show inToSend, restOnSends;
import '../support/system.dart';
import 'page_margin_test.dart' show n1Card, n4Card, webWith;
import 'page_pane_test.dart' show pageSend, pageWords, ruleClicked, sendNote;

// A page's notes going together or at once (decisions.md, *A page's notes
// go together or at once*; S81): the notes' switch in the page's bar, Send
// notes with how many wait while any does, gold, and Ctrl+Enter, which
// sends them while no box has the cursor (small/p1 A; A205), inside the
// page's own view too, read from the key itself (page_send_key_test.dart;
// L355), a waiting
// note dimmed in its card, saying so, with Delete, its folded line saying
// Not sent, and the page waiting on you outside it.

/// The notes' switch in the page's bar, by its tip: Together's, and At
/// once's.
Finder get togetherSwitch =>
    inPageBar(findTip('Notes go together, until Send notes'));
Finder get atOnceSwitch => inPageBar(findTip('Notes go at once'));

/// Send notes, in the page's bar or its sheet: the button whose icon is its
/// arrow up, but for a box's own ↑.
Finder get sendNotes => inPageBar(
  find.ancestor(
    of: find.byElementPredicate(
      (element) =>
          (element.widget is Glyph &&
              (element.widget as Glyph).data == Glyphs.send) &&
          element.findAncestorWidgetOfExactType<SendButton>() == null,
    ),
    matching: find.byType(TouchTarget),
  ),
);

/// [text] as Send notes draws it.
Finder inSendNotes(String text) =>
    find.descendant(of: sendNotes, matching: find.text(text));

/// The fold around [finder]'s widget, which opens and folds it.
Finder foldOf(Finder finder) =>
    find.ancestor(of: finder, matching: find.bySubtype<SizeTransition>()).first;

/// The line under your words waiting for Send notes, in the page's pane.
Finder get waitsLine => inPage(find.text('Waits for Send notes'));

/// Your words [words] in the page's pane.
Finder wordsIn(String words) => inPage(find.textContaining(words));

/// Your words [words] in a thread of the page's pane, where they can wait
/// for Send notes.
Finder threadWordsIn(String words) => inPage(
  find.descendant(
    of: find.byType(WaitingToSend),
    matching: find.textContaining(words),
  ),
);

/// How far [finder]'s words are dimmed: the opacity they're drawn at, 1
/// with nothing dimming them. Words that aren't drawn, or are drawn twice,
/// fail it, so that words gone never read as undimmed.
double drawnAt(WidgetTester tester, Finder finder) {
  expect(finder, findsOneWidget);
  final dims = find.ancestor(of: finder, matching: find.byType(Opacity));
  return dims.evaluate().isEmpty
      ? 1
      : tester.widget<Opacity>(dims.first).opacity;
}

/// Rests the mouse on [finder], and waits out what that moves, a card
/// opening once the mouse has rested on it.
Future<void> restOn(WidgetTester tester, Finder finder) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: tester.getCenter(finder));
  addTearDown(mouse.removePointer);
  await tester.pump();
  await tester.pump(Motion.cardRest);
  await tester.pump(motionLimit);
}

/// The Delete beside [words]'s line, where it can be clicked: of the note
/// that holds them alone, and none while it isn't built, at rest (A318).
Finder deleteOf(String words) => find
    .descendant(
      of: waitingNoteOf(words),
      // Its tip on the desktop alone: by the button it is.
      matching: find.byWidgetPredicate(
        (widget) => widget is IconButtonGhost && widget.label == 'Delete',
      ),
    )
    .hitTestable();

/// The note that holds [words], waiting for Send notes, with its Edit and
/// Delete.
Finder waitingNoteOf(String words) =>
    find.ancestor(of: wordsIn(words), matching: find.byType(WaitingToSend));

/// [note]'s action [label] as a screen reader finds it, shown or not.
SemanticsData actionReadIn(WidgetTester tester, Finder note, String label) =>
    tester
        .getSemantics(
          find.descendant(of: note, matching: find.bySemanticsLabel(label)),
        )
        .getSemanticsData();

/// [glyph] where it is drawn.
Finder glyphOf(GlyphData glyph) =>
    find.byWidgetPredicate((widget) => widget is Glyph && widget.data == glyph);

/// Whether the chat's name's field holds the keys, its cursor in it.
bool nameFieldHasKeys(WidgetTester tester) => tester
    .widget<EditableText>(
      find.descendant(
        of: find.byType(NameField),
        matching: find.byType(EditableText),
      ),
    )
    .focusNode
    .hasFocus;

/// Has the page on [web] tell a click on its rule to note it, and waits out
/// the new note's card coming.
Future<void> noteTheRule(WidgetTester tester, FakePageWeb web) async {
  web.shown.tell(ruleClicked());
  await letPageSettle(tester);
}

/// The decisions page going together with two of your words waiting, n4
/// and your write in it, n5, after n1, talked over and sent: P9 open on it
/// too, its notes sent.
FakeBackend waitingBackend() => PagesPage.backend(
  row: PagesPage.together,
  view: PagesPage.v1Waiting,
  questions: [PagesPage.p9],
);

void main() {
  readsSemantics();

  group(
    'Given the decisions page going together, n1 sent and n4 and your write in it, n5, waiting, beside Design pages,',
    () {
      late FakeBackend backend;

      setUp(() => backend = waitingBackend());

      testWidgets('when it opens docked, '
          "then its bar has the notes' switch on Together.", (tester) async {
        await startWithPage(tester, backend, webWith());

        await openPageIn(tester);

        expect(togetherSwitch, findsOneWidget);
      });

      testWidgets('when it opens docked, '
          'then Send notes counts the two waiting, its icon alone.', (
        tester,
      ) async {
        await startWithPage(tester, backend, webWith());

        await openPageIn(tester);

        expect(inSendNotes('2'), findsOneWidget);
        expect(inSendNotes('Send notes'), findsNothing);
      });

      testWidgets('when it opens given the window, '
          'then Send notes says its words, with the count.', (tester) async {
        await startWithPage(tester, backend, webWith());

        await openPageExpanded(tester);

        expect(inSendNotes('Send notes'), findsOneWidget);
        expect(inSendNotes('2'), findsOneWidget);
      });

      testWidgets(
        'when it opens docked, '
        "then Send notes stands on the accent's gold, its icon and its count in the ink drawn on it, the count on the gold itself.",
        (tester) async {
          await startWithPage(tester, backend, webWith());

          await openPageIn(tester);

          final palette = paletteOf(tester, sendNotes);
          expect(
            (
              face: barButtonFaceOf(tester, sendNotes),
              count: tester.widget<Text>(inSendNotes('2')).style?.color,
              countOn: groundUnder(tester, inSendNotes('2')),
            ),
            (
              face: goldFace(palette),
              count: palette.onAccent,
              countOn: palette.accent,
            ),
          );
        },
      );

      testWidgets(
        'when it opens docked and the pointer rests on Send notes, '
        'then the card under it says Send notes, naming Ctrl+Enter, in place of a tip (A710).',
        (tester) async {
          await startWithPage(tester, backend, webWith());
          await openPageIn(tester);

          await restOnSends(tester, sendNotes);

          expect(
            (
              says: inToSend(find.text('Send notes')).evaluate().length,
              keys: inToSend(find.text('Ctrl+Enter')).evaluate().length,
              tips: tipSays(sendNotes, 'Send notes').evaluate().length,
            ),
            (says: 1, keys: 1, tips: 0),
          );
        },
      );

      testWidgets(
        'when it opens docked and Ctrl+Enter is pressed, no box having the cursor, '
        "then the server sends the page's notes.",
        (tester) async {
          await startWithPage(tester, backend, webWith());
          await openPageIn(tester);

          await pressKey(tester, LogicalKeyboardKey.enter, ctrl: true);
          await letPageSettle(tester);

          expect(backend.notesSent, [PagesPage.id]);
        },
      );

      testWidgets(
        "when it opens docked, F2 is pressed and Ctrl+Enter pressed in the chat's name's field, "
        'then the server sends no notes, the field keeping the cursor.',
        (tester) async {
          await startWithPage(tester, backend, webWith());
          await openPageIn(tester);
          await pressKey(tester, LogicalKeyboardKey.f2);
          await letPageSettle(tester);

          await pressKey(tester, LogicalKeyboardKey.enter, ctrl: true);
          await letPageSettle(tester);

          expect(
            (sent: backend.notesSent.length, named: nameFieldHasKeys(tester)),
            (sent: 0, named: true),
          );
        },
      );

      testWidgets(
        'when a note is written on the rule given the window and Ctrl+Enter pressed in its box, '
        "then the box sends it as it sends with Enter, and the server sends none of the page's notes.",
        (tester) async {
          final web = webWith();
          await startWithPage(tester, backend, web);
          await openPageExpanded(tester);
          await noteTheRule(tester, web);
          await tester.enterText(pageWords, 'Shorter?');
          await tester.pump();

          await pressKey(tester, LogicalKeyboardKey.enter, ctrl: true);
          await letPageSettle(tester);

          expect(
            (
              noted: [
                for (final (_, entry) in backend.pageNotes) entry.words,
              ].join(' / '),
              sent: backend.notesSent.length,
            ),
            (noted: 'Shorter?', sent: 0),
          );
        },
      );

      testWidgets('when it shows given the window, n4 whole in the margin, '
          'then n4 and your write in it are dimmed, each saying it waits.', (
        tester,
      ) async {
        await startWithPage(tester, backend, webWith());

        await openPageExpanded(tester, shows: const PageNoteShows('n4'));

        expect(
          [
            drawnAt(tester, wordsIn(PagesPage.n4.words!)),
            drawnAt(tester, wordsIn(PagesPage.n4More.words!)),
          ],
          [PendingDim.dim, PendingDim.dim],
        );
        expect(
          find.descendant(
            of: n4Card,
            matching: find.text('Waits for Send notes'),
          ),
          findsNWidgets(2),
        );
      });

      testWidgets('when n1 shows whole given the window, '
          'then nothing in it is dimmed or says it waits.', (tester) async {
        await startWithPage(tester, backend, webWith());

        await openPageExpanded(tester, shows: const PageNoteShows('n1'));

        expect(drawnAt(tester, wordsIn('Add it')), 1);
        expect(
          find.descendant(
            of: n1Card,
            matching: find.text('Waits for Send notes'),
          ),
          findsNothing,
        );
      });

      testWidgets(
        "when the pointer rests on n4's words, whole given the window, "
        'then its Delete shows, hidden before.',
        (tester) async {
          await startWithPage(tester, backend, webWith());
          await openPageExpanded(tester, shows: const PageNoteShows('n4'));
          final before = deleteOf(PagesPage.n4.words!).evaluate().length;

          await restOn(tester, wordsIn(PagesPage.n4.words!));

          expect(
            [before, deleteOf(PagesPage.n4.words!).evaluate().length],
            [0, 1],
          );
        },
      );

      testWidgets('when n4 shows whole given the window, '
          'then its Edit and Delete build no buttons, '
          'and a screen reader finds them, buttons it can tap (A318).', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        await startWithPage(tester, backend, webWith());

        await openPageExpanded(tester, shows: const PageNoteShows('n4'));
        final note = waitingNoteOf(PagesPage.n4.words!);
        final built = find
            .descendant(of: note, matching: find.byType(IconButtonGhost))
            .evaluate()
            .length;
        final edit = actionReadIn(tester, note, 'Edit');
        final delete = actionReadIn(tester, note, 'Delete');
        semantics.dispose();

        expect(built, 0);
        expect(
          [edit, delete],
          [
            isSemantics(label: 'Edit', isButton: true, hasTapAction: true),
            isSemantics(label: 'Delete', isButton: true, hasTapAction: true),
          ],
        );
      });

      testWidgets("when a screen reader taps n4's Delete, hidden, "
          'then the server deletes n4 (A318).', (tester) async {
        final semantics = tester.ensureSemantics();
        await startWithPage(tester, backend, webWith());
        await openPageExpanded(tester, shows: const PageNoteShows('n4'));
        final delete = tester.getSemantics(
          find.descendant(
            of: waitingNoteOf(PagesPage.n4.words!),
            matching: find.bySemanticsLabel('Delete'),
          ),
        );

        delete.owner!.performAction(delete.id, SemanticsAction.tap);
        await letPageSettle(tester);
        semantics.dispose();

        expect(backend.pageNotesDeleted, [(PagesPage.id, 'n4')]);
      });

      testWidgets("when n4's Delete is clicked given the window, "
          'then the server deletes n4.', (tester) async {
        await startWithPage(tester, backend, webWith());
        await openPageExpanded(tester, shows: const PageNoteShows('n4'));
        await restOn(tester, wordsIn(PagesPage.n4.words!));

        await tester.tap(deleteOf(PagesPage.n4.words!));
        await letPageSettle(tester);

        expect(backend.pageNotesDeleted, [(PagesPage.id, 'n4')]);
      });

      testWidgets("when n4's Delete is clicked given the window, "
          "then n4's card leaves the margin, n1's staying.", (tester) async {
        await startWithPage(tester, backend, webWith());
        await openPageExpanded(tester, shows: const PageNoteShows('n4'));
        await restOn(tester, wordsIn(PagesPage.n4.words!));

        await tester.tap(deleteOf(PagesPage.n4.words!));
        await letPageSettle(tester);

        expect([n4Card, n1Card].map((card) => card.evaluate().length), [0, 1]);
      });

      testWidgets(
        "when n4's Delete is clicked given the window, "
        "then n4's card folds away within the motion limit, shorter halfway.",
        (tester) async {
          await startWithPage(tester, backend, webWith());
          await openPageExpanded(tester, shows: const PageNoteShows('n4'));
          await restOn(tester, wordsIn(PagesPage.n4.words!));
          final whole = tester.getSize(foldOf(n4Card)).height;

          await tester.tap(deleteOf(PagesPage.n4.words!));
          await tester.pump();
          await tester.pump();
          await tester.pump(midMotion);
          final halfway = tester.getSize(foldOf(n4Card)).height;
          await tester.pump(motionLimit);

          expect(halfway, inExclusiveRange(0, whole));
          expect(n4Card, findsNothing);
        },
      );

      testWidgets("when your write's Delete is clicked given the window, "
          'then the server deletes n5, n4 staying.', (tester) async {
        await startWithPage(tester, backend, webWith());
        await openPageExpanded(tester, shows: const PageNoteShows('n4'));
        await restOn(tester, wordsIn(PagesPage.n4More.words!));

        await tester.tap(deleteOf(PagesPage.n4More.words!));
        await letPageSettle(tester);

        expect(backend.pageNotesDeleted, [(PagesPage.id, 'n5')]);
        expect(wordsIn(PagesPage.n4.words!), findsOneWidget);
      });

      testWidgets('when Send notes is clicked, '
          "then the server sends the page's notes.", (tester) async {
        await startWithPage(tester, backend, webWith());
        await openPageIn(tester);

        await tester.tap(sendNotes);
        await letPageSettle(tester);

        expect(backend.notesSent, [PagesPage.id]);
      });

      testWidgets('when Send notes is clicked, '
          'then it leaves the bar, nothing waiting.', (tester) async {
        await startWithPage(tester, backend, webWith());
        await openPageIn(tester);

        await tester.tap(sendNotes);
        await letPageSettle(tester);

        expect(sendNotes, findsNothing);
      });

      testWidgets('when Send notes is clicked, '
          'then it folds away within the motion limit, narrower halfway.', (
        tester,
      ) async {
        await startWithPage(tester, backend, webWith());
        await openPageIn(tester);
        final whole = tester.getSize(foldOf(sendNotes)).width;

        await tester.tap(sendNotes);
        await tester.pump();
        await tester.pump();
        await tester.pump(midMotion);
        final halfway = tester.getSize(foldOf(sendNotes)).width;
        await tester.pump(motionLimit);

        expect(halfway, inExclusiveRange(0, whole));
        expect(sendNotes, findsNothing);
      });

      testWidgets(
        'when Send notes is clicked given the window, '
        'then n4 and your write in it read as sent, undimmed and not waiting.',
        (tester) async {
          await startWithPage(tester, backend, webWith());
          await openPageExpanded(tester, shows: const PageNoteShows('n4'));

          await tester.tap(sendNotes);
          await letPageSettle(tester);

          expect(
            [
              drawnAt(tester, wordsIn(PagesPage.n4.words!)),
              drawnAt(tester, wordsIn(PagesPage.n4More.words!)),
            ],
            [1, 1],
          );
          expect(waitsLine, findsNothing);
        },
      );

      testWidgets(
        'when Send notes is clicked given the window, '
        "then n4's words come up to full within the motion limit, between halfway.",
        (tester) async {
          await startWithPage(tester, backend, webWith());
          await openPageExpanded(tester, shows: const PageNoteShows('n4'));

          await tester.tap(sendNotes);
          await tester.pump();
          await tester.pump();
          await tester.pump(midMotion);
          final halfway = drawnAt(tester, wordsIn(PagesPage.n4.words!));
          await tester.pump(motionLimit);

          expect(halfway, inExclusiveRange(PendingDim.dim, 1));
          expect(drawnAt(tester, wordsIn(PagesPage.n4.words!)), 1);
        },
      );

      testWidgets('when the switch is clicked, '
          'then the server turns its notes at once.', (tester) async {
        await startWithPage(tester, backend, webWith());
        await openPageIn(tester);

        await tester.tap(togetherSwitch);
        await letPageSettle(tester);

        expect(backend.pageNotesSet, [(PagesPage.id, PageNotes.atOnce)]);
      });

      testWidgets(
        'when the switch is clicked, '
        'then it says its notes go at once, Send notes gone with what waited.',
        (tester) async {
          await startWithPage(tester, backend, webWith());
          await openPageIn(tester);

          await tester.tap(togetherSwitch);
          await letPageSettle(tester);

          expect(atOnceSwitch, findsOneWidget);
          expect(sendNotes, findsNothing);
        },
      );

      testWidgets(
        'when the switch is clicked, '
        "then At once's icon fades in as Together's fades out, within the motion limit.",
        (tester) async {
          await startWithPage(tester, backend, webWith());
          await openPageIn(tester);

          await tester.tap(togetherSwitch);
          await tester.pump();
          await tester.pump();
          await tester.pump(midMotion);
          final coming = opacityOf(tester, inPageBar(glyphOf(Glyphs.faster)));
          final going = opacityOf(tester, inPageBar(glyphOf(Glyphs.together)));
          await tester.pump(motionLimit);

          expect([coming, going], everyElement(inExclusiveRange(0, 1)));
          expect(inPageBar(glyphOf(Glyphs.together)), findsNothing);
        },
      );

      testWidgets(
        'when Threads is clicked docked, '
        "then n4's folded card says it waits for Send notes, and n1's says its reply.",
        (tester) async {
          await startWithPage(tester, backend, webWith(), size: wideWindow);
          await openPageIn(tester);

          await openThreads(tester);

          expect(
            find.descendant(
              of: n4Card,
              matching: find.text('Waits for Send notes'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(of: n1Card, matching: find.text('1 reply')),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    'Given the decisions page going together, n1 talked over, sent and resolved, then opened again by your write in it, n4, not sent yet, beside Design pages,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.together,
          view: AgentPageView(
            page: PagesPage.id,
            version: 1,
            file: PagesPage.file,
            thread: [
              PagesPage.note,
              PagesPage.reply,
              PagesPage.addIt,
              PageEntry(
                kind: PageEntryKind.resolve,
                at: DateTime(2026, 11, 6, 14, 8),
                note: 'n1',
                upTo: 3,
                byYou: true,
              ),
              PageEntry(
                kind: PageEntryKind.write,
                at: DateTime(2026, 11, 6, 14, 20),
                id: 'n4',
                note: 'n1',
                words: 'And on the phone?',
              ),
            ],
          ),
        ),
      );

      testWidgets('when Threads is clicked docked, '
          "then n1's folded card says it waits for Send notes.", (
        tester,
      ) async {
        await startWithPage(tester, backend, webWith(), size: wideWindow);
        await openPageIn(tester);

        await openThreads(tester);

        expect(
          find.descendant(
            of: n1Card,
            matching: find.text('Waits for Send notes'),
          ),
          findsOneWidget,
        );
      });

      testWidgets('when Send notes is clicked docked, and Threads then, '
          "then n1's folded card says its reply, as a sent thread's does.", (
        tester,
      ) async {
        await startWithPage(tester, backend, webWith(), size: wideWindow);
        await openPageIn(tester);

        await tester.tap(sendNotes);
        await letPageSettle(tester);
        await openThreads(tester);

        expect(
          find.descendant(of: n1Card, matching: find.text('1 reply')),
          findsOneWidget,
        );
      });
    },
  );

  group(
    'Given the decisions page going together with nothing waiting, your notes all sent,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.together,
          view: PagesPage.v1Talked,
        ),
      );

      testWidgets('when it opens docked, '
          'then its bar has no Send notes.', (tester) async {
        await startWithPage(tester, backend, webWith());

        await openPageIn(tester);

        expect(togetherSwitch, findsOneWidget);
        expect(sendNotes, findsNothing);
      });

      testWidgets('when it opens docked and Ctrl+Enter is pressed, '
          'then the server is asked to send nothing.', (tester) async {
        await startWithPage(tester, backend, webWith());
        await openPageIn(tester);

        await pressKey(tester, LogicalKeyboardKey.enter, ctrl: true);
        await letPageSettle(tester);

        expect(backend.notesSent, isEmpty);
      });

      testWidgets(
        'when a note is written on the rule and sent given the window, '
        'then Send notes counts it.',
        (tester) async {
          final web = webWith();
          await startWithPage(tester, backend, web);
          await openPageExpanded(tester);
          await noteTheRule(tester, web);

          await sendNote(tester, 'Shorter?');

          expect(inSendNotes('1'), findsOneWidget);
        },
      );

      testWidgets(
        'when a note is written on the rule and sent given the window, '
        'then its words are dimmed, saying they wait.',
        (tester) async {
          final web = webWith();
          await startWithPage(tester, backend, web);
          await openPageExpanded(tester);
          await noteTheRule(tester, web);

          await sendNote(tester, 'Shorter?');
          // Its card comes as a line, which says it waits too, and opens.
          await settle(tester);

          expect(drawnAt(tester, threadWordsIn('Shorter?')), PendingDim.dim);
          expect(waitsLine, findsOneWidget);
        },
      );

      testWidgets(
        'when a note is written on the rule and sent given the window, '
        'then Send notes opens in place within the motion limit, narrower halfway.',
        (tester) async {
          final web = webWith();
          await startWithPage(tester, backend, web);
          await openPageExpanded(tester);
          await noteTheRule(tester, web);
          await tester.enterText(pageWords, 'Shorter?');
          await tester.pump();

          await tester.tap(pageSend);
          await tester.pump();
          await tester.pump();
          await tester.pump(midMotion);
          final halfway = tester.getSize(foldOf(sendNotes)).width;
          await tester.pump(motionLimit);
          final whole = tester.getSize(foldOf(sendNotes)).width;

          expect(halfway, inExclusiveRange(0, whole));
        },
      );
    },
  );

  group(
    'Given the decisions page going together and Where things stand going at once,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = KestrelPages.backend();
        backend.agentPages = [
          for (final page in backend.agentPages)
            page.id == KestrelPages.decisions.id
                ? page.copyWith(notes: PageNotes.together)
                : page.copyWith(notes: PageNotes.atOnce),
        ];
      });

      testWidgets('when the decisions page opens, '
          'then its switch says its notes go together.', (tester) async {
        await startWithPage(tester, backend, FakePageWeb());

        await openPageIn(tester);

        expect(
          [togetherSwitch, atOnceSwitch].map((each) => each.evaluate().length),
          [1, 0],
        );
      });

      testWidgets('when Where things stand opens, '
          'then its switch says its notes go at once.', (tester) async {
        await startWithPage(tester, backend, FakePageWeb());

        await openPageIn(tester, id: KestrelPages.state.id);

        expect(
          [togetherSwitch, atOnceSwitch].map((each) => each.evaluate().length),
          [0, 1],
        );
      });
    },
  );

  group(
    'Given the decisions page going together, P9 open on it with your note on its option A waiting, n2, after the note it came from,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PagesPage.backend(
          row: PagesPage.together,
          view: PagesPage.v1Talked,
          questions: [PagesPage.p9],
        )..tellView(PagesPage.p9.id, PagesPage.p9ViewNoted);
      });

      testWidgets('when the page opens docked, '
          "then Send notes counts P9's note.", (tester) async {
        await startWithPage(tester, backend, webWith());

        await openPageIn(tester);

        expect(inSendNotes('1'), findsOneWidget);
      });

      testWidgets('when P9 opens beside the page, '
          'then your note on A is dimmed, saying it waits.', (tester) async {
        await startWithPage(tester, backend, webWith());

        await openPageIn(tester, shows: PageQuestionShows(PagesPage.p9.id));

        expect(
          drawnAt(tester, wordsIn(PagesPage.p9Note.text!)),
          PendingDim.dim,
        );
        expect(waitsLine, findsOneWidget);
      });

      testWidgets(
        "when P9 opens beside the page and your note's Delete is clicked, "
        'then the server deletes n2 on P9.',
        (tester) async {
          await startWithPage(tester, backend, webWith());
          await openPageIn(tester, shows: PageQuestionShows(PagesPage.p9.id));
          // Under the margin's head, in the margin the page leaves it
          // docked (L95), the note stands below the thread's fold.
          await tester.ensureVisible(wordsIn(PagesPage.p9Note.text!));
          await letPageSettle(tester);
          await restOn(tester, wordsIn(PagesPage.p9Note.text!));

          await tester.tap(deleteOf(PagesPage.p9Note.text!));
          await letPageSettle(tester);

          expect(backend.decisionNotesDeleted, [(PagesPage.p9.id, 'n2')]);
        },
      );
    },
  );

  testWidgets(
    'Given the decisions page going together, P9 open on it with your answer A after the note it came from, sent at once, '
    'when P9 opens beside the page, '
    'then your answer is drawn as it is, gone at once, with nothing waiting.',
    (tester) async {
      final backend = PagesPage.backend(
        row: PagesPage.together,
        view: PagesPage.v1Talked,
        // As the server leaves it once an answer went at once: sent up to
        // it (S81).
        questions: [PagesPage.p9.copyWith(sentUpTo: 2)],
      )..tellView(PagesPage.p9.id, PagesPage.p9ViewAnswered);
      await startWithPage(tester, backend, webWith());

      await openPageIn(tester, shows: PageQuestionShows(PagesPage.p9.id));

      expect(drawnAt(tester, inPage(find.text('answered A'))), 1);
      expect(waitsLine, findsNothing);
    },
  );

  group(
    'Given the decisions page going together, nothing asked on it, with n4 and your write in it waiting,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.together,
          view: PagesPage.v1Waiting,
        ),
      );

      testWidgets('when Design pages shows, '
          "then the page's card says 2 notes to send.", (tester) async {
        await startWithPage(tester, backend, webWith());

        await tester.pump();

        expect(
          find.descendant(
            of: find.byType(PageCardView),
            matching: find.text('2 notes to send'),
          ),
          findsOneWidget,
        );
      });

      testWidgets('when Pages is clicked, '
          "then the page's row says 2 notes to send.", (tester) async {
        await startWithPage(tester, backend, webWith());

        await openPages(tester);

        expect(
          find.descendant(
            of: find.byType(ChatPagesList),
            // A row's title and what follows it are one text.
            matching: find.textContaining('2 notes to send'),
          ),
          findsOneWidget,
        );
      });

      testWidgets('when Design pages shows, '
          'then its Pages counts the page, waiting on you.', (tester) async {
        await startWithPage(tester, backend, webWith());

        await tester.pump();

        expect(
          find.descendant(
            of: doorTo(PanelKind.pages),
            matching: find.text('1'),
          ),
          findsOneWidget,
        );
      });
    },
  );

  group(
    'Given the decisions page going at once with n4 and your write in it after the last sent, nothing asked on it,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.atOnce,
          view: PagesPage.v1Waiting,
        ),
      );

      testWidgets('when Design pages shows, '
          "then the page's card has nothing to send.", (tester) async {
        await startWithPage(tester, backend, webWith());

        await tester.pump();

        expect(find.textContaining('to send'), findsNothing);
      });

      testWidgets('when Design pages shows, '
          'then its Pages counts nothing waiting on you.', (tester) async {
        await startWithPage(tester, backend, webWith());

        await tester.pump();

        expect(
          find.descendant(
            of: doorTo(PanelKind.pages),
            matching: find.text('1'),
          ),
          findsNothing,
        );
      });
    },
  );

  testWidgets(
    'Given the decisions page going together with n4 and your write in it waiting, and reduced motion, '
    'when Send notes is clicked, '
    'then one frame takes it away.',
    (tester) async {
      setReducedMotion(tester);
      await startWithPage(tester, waitingBackend(), webWith());
      await openPageIn(tester);

      await tester.tap(sendNotes);
      await tester.pump();
      await tester.pump();

      expect(sendNotes, findsNothing);
    },
  );

  testWidgets(
    'Given the decisions page going together with n4 and your write in it waiting, and reduced motion, '
    "when n4's Delete is clicked given the window, "
    "then two frames take n4's card away, n1's staying.",
    (tester) async {
      setReducedMotion(tester);
      await startWithPage(tester, waitingBackend(), webWith());
      await openPageExpanded(tester, shows: const PageNoteShows('n4'));
      await restOn(tester, wordsIn(PagesPage.n4.words!));

      await tester.tap(deleteOf(PagesPage.n4.words!));
      await tester.pump();
      await tester.pump();

      expect([n4Card, n1Card].map((card) => card.evaluate().length), [0, 1]);
    },
  );

  testWidgets(
    'Given the decisions page going together, n1 at 30 and n4 whole at 90 in a crowded margin, n4 waiting, '
    'when the server deletes n4 as n1 opens whole over it, '
    "then n4's card holds its top as it folds away.",
    (tester) async {
      final backend = PagesPage.backend(
        row: PagesPage.together,
        view: PagesPage.v1Waiting,
      );
      await startWithPage(
        tester,
        backend,
        webWith(
          n1: const Rect.fromLTWH(98, 30, 592, 22),
          n4: const Rect.fromLTWH(98, 90, 592, 22),
        ),
      );
      await openPageExpanded(tester, shows: const PageNoteShows('n4'));
      final before = tester.getTopLeft(n4Card).dy;

      await backend.deletePageNote(PagesPage.id, 'n4');
      await tester.pump();
      await tester.pump();
      await tester.pump(midMotion);
      final halfway = tester.getTopLeft(n4Card).dy;
      await tester.pump(motionLimit);

      expect(halfway, before);
      expect(n4Card, findsNothing);
    },
  );

  group(
    'Given the decisions page going together, P9 on it settled, every note sent,',
    () {
      late FakeBackend backend;
      late Decision settled;

      setUp(() {
        settled = PagesPage.p9.copyWith(state: DecisionState.settled);
        backend = PagesPage.backend(
          row: PagesPage.together,
          view: PagesPage.v1Talked,
          questions: [settled],
        );
      });

      testWidgets(
        'when your note "Keep this shortcut too." on P9 comes and the page opens given the window, '
        'then Send notes counts it.',
        (tester) async {
          await startWithPage(tester, backend, webWith());

          await backend.noteDecision(
            settled.id,
            version: 1,
            pin: 'q',
            text: 'Keep this shortcut too.',
          );
          await openPageExpanded(tester);

          expect(inSendNotes('1'), findsOneWidget);
        },
      );
    },
  );

  group(
    'Given the decisions page given the window, its notes going together, your note sent, a follow-up of yours waiting to go, and its agent\'s reply after it,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.together.copyWith(sentUpTo: 1, watchedUpTo: 1),
          view: AgentPageView(
            page: PagesPage.id,
            version: 1,
            file: PagesPage.file,
            thread: [
              PagesPage.note,
              PageEntry(
                kind: PageEntryKind.write,
                at: DateTime(2026, 11, 6, 14, 2, 30),
                id: 'n2',
                note: 'n1',
                words: 'Would the same work on the phone?',
              ),
              PageEntry(
                kind: PageEntryKind.reply,
                at: PagesPage.reply.at,
                id: 'n3',
                note: 'n1',
                words: PagesPage.reply.words,
              ),
            ],
          ),
        ),
      );

      testWidgets('when it opens expanded, '
          'then Threads counts the 1 thread waiting on you, its reply.', (
        tester,
      ) async {
        await startWithPage(tester, backend, webWith(), size: wideWindow);

        await openPageExpanded(tester);

        expect(
          find
              .descendant(
                of: find
                    .ancestor(
                      of: threadsButton,
                      matching: find.byType(TouchTarget),
                    )
                    .first,
                matching: find.text('1'),
              )
              .evaluate()
              .length,
          1,
        );
      });

      testWidgets(
        'when it opens docked and Threads is clicked, '
        "then n1's folded card says its reply, as a thread waiting on you does, and not that it waits for Send notes.",
        (tester) async {
          await startWithPage(tester, backend, webWith(), size: wideWindow);
          await openPageIn(tester);

          await openThreads(tester);

          int saying(String words) => find
              .descendant(of: n1Card, matching: find.text(words))
              .evaluate()
              .length;
          expect(
            (reply: saying('1 reply'), waits: saying('Waits for Send notes')),
            (reply: 1, waits: 0),
          );
        },
      );

      testWidgets('when it opens expanded, '
          'then Send notes counts the 1 follow-up waiting to go.', (
        tester,
      ) async {
        await startWithPage(tester, backend, webWith(), size: wideWindow);

        await openPageExpanded(tester);

        expect(inSendNotes('1'), findsOneWidget);
      });
    },
  );
}
