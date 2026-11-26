import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/project.dart' show Note;
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/glide_list.dart';

import '../support/app.dart' show notesPlus;
import '../support/captures.dart' show paintWindow;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/notes_fixtures.dart';
import '../support/system.dart';
import 'flags_test.dart' show flagsFold, openFlagsNotes;
import 'note_undo_test.dart' show openHerdrsNotes;
import 'notes_find_test.dart' show inFind, typeInFind;
import 'notes_test.dart'
    show
        cardShown,
        clickAway,
        herdrsNotes,
        noteCard,
        textField,
        titleField,
        titles;

// Notes builds only what shows (A161): its cards stand in a list that builds
// those on screen and a little past it, however many notes and flags it
// holds, and moves them as every list does (motion.md, *Lists*): one that
// changes place glides there, and the selection glides to the note you
// open.

/// A backend with every chat at rest and herdr's [notes] notes and [flags]
/// flags ([notesAndFlags]).
FakeBackend herdrsMany({required int notes, required int flags}) => FakeBackend(
  chats: ChatState.atRest,
  projects: ProjectState.projects,
  notes: {Projects.herdr.id: notesAndFlags(notes: notes, flags: flags)},
);

/// The scroll Notes' cards stand in.
Finder get notesScroll => find.descendant(
  of: find.byType(ProjectNotes),
  matching: find.byType(CustomScrollView),
);

/// Where [notesScroll] stands.
ScrollPosition notesPosition(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(of: notesScroll, matching: find.byType(Scrollable)).first,
    )
    .position;

/// How many note cards Notes has built, and whether each stands on its
/// screen or within the list's cache past it.
({int built, bool nearScreen}) builtCards(WidgetTester tester) {
  final near = tester
      .getRect(notesScroll)
      .inflate(RenderAbstractViewport.defaultCacheExtent);
  final cards = find.byType(NoteCard, skipOffstage: false).evaluate();
  return (
    built: cards.length,
    nearScreen: cards.every((card) {
      final box = card.renderObject! as RenderBox;
      final drawn = MatrixUtils.transformRect(
        box.getTransformTo(null),
        Offset.zero & box.size,
      );
      return near.overlaps(drawn);
    }),
  );
}

/// Takes Notes to its foot, its list learning its height as it builds what
/// it comes to, and waits out what that moves.
Future<void> scrollToFoot(WidgetTester tester) async {
  final position = notesPosition(tester);
  for (
    var jumps = 0;
    jumps < 20 && position.pixels < position.maxScrollExtent;
    jumps++
  ) {
    position.jumpTo(position.maxScrollExtent);
    await tester.pump();
  }
  await settle(tester);
}

/// Whether Notes stands at its top, its first card shown an empty note,
/// and its title has the focus.
({bool atTop, bool empty, bool focused}) newNoteAtTop(WidgetTester tester) {
  final position = notesPosition(tester);
  final first = find.byType(NoteCard).first;
  return (
    atTop: position.pixels == position.minScrollExtent,
    empty: tester.widget<NoteCard>(first).note.isEmpty,
    focused: tester.widget<EditableText>(titleField(first)).focusNode.hasFocus,
  );
}

/// The top of the selection under Notes' open card, as its list draws it,
/// in the list's own paint: the rounded rectangle it draws in the surface's
/// colour, under its cards; null while it draws none.
double? selectionTop(WidgetTester tester) {
  final surface = Palette.of(tester.element(find.byType(ProjectNotes))).surface;
  double? top;
  final drawsIt = paints
    ..something((method, arguments) {
      if (method != #drawRRect) return false;
      if ((arguments[1] as Paint).color.toARGB32() != surface.toARGB32()) {
        return false;
      }
      top = (arguments.first as RRect).top;
      return true;
    });
  (drawsIt as Matcher).matches(tester.renderObject(find.byType(GlideList)), {});
  return top;
}

/// The colour the window is painted at [spot], as the app paints it.
Future<Color> paintedAt(WidgetTester tester, Offset spot) async =>
    (await paintWindow(tester)).at(spot);

/// Whether [colour] lies between [one] and [other], channel by channel,
/// and is neither.
bool between(Color colour, Color one, Color other) {
  bool within(double value, double a, double b) =>
      value >= (a < b ? a : b) && value <= (a < b ? b : a);
  return within(colour.r, one.r, other.r) &&
      within(colour.g, one.g, other.g) &&
      within(colour.b, one.b, other.b) &&
      colour != one &&
      colour != other;
}

/// herdr's three notes on a server that holds each save it's asked for
/// until it [land]s them.
class HeldSaves extends FakeBackend {
  HeldSaves()
    : super(
        chats: ChatState.atRest,
        projects: ProjectState.projects,
        notes: {Projects.herdr.id: NotesState.notes},
      );

  final _held = <Completer<void>>[];

  /// How many saves it holds.
  int get holding => _held.length;

  /// Lands the saves it holds.
  void land() {
    for (final save in _held) {
      save.complete();
    }
    _held.clear();
  }

  @override
  Future<Note> saveNote(Note note) async {
    final held = Completer<void>();
    _held.add(held);
    await held.future;
    return super.saveNote(note);
  }
}

/// Opens herdr's Notes over [backend] halfway down its list, opens the note
/// titled [title] there and writes [text] in it, and returns where its card
/// stands.
Future<Offset> writeHalfway(
  WidgetTester tester,
  FakeBackend backend, {
  required String title,
  required String text,
}) async {
  await openFlagsNotes(tester, backend);
  final position = notesPosition(tester);
  position.jumpTo(position.maxScrollExtent / 2);
  await settle(tester);
  final card = noteCard(title);
  await tester.tap(textField(card));
  await settle(tester);
  await tester.enterText(textField(card), text);
  await tester.pump();
  return tester.getTopLeft(card);
}

void main() {
  group("Given herdr's 23 notes and 144 flags, its flags open,", () {
    late FakeBackend backend;

    setUp(() => backend = herdrsMany(notes: 23, flags: 144));

    testWidgets('when its Notes opens, '
        'then it builds only the cards on screen and a little past it.', (
      tester,
    ) async {
      await openFlagsNotes(tester, backend, open: true);

      final (:built, :nearScreen) = builtCards(tester);
      expect(
        (fewerThanAll: built < 23 + 144, nearScreen: nearScreen),
        (fewerThanAll: true, nearScreen: true),
      );
    });

    testWidgets('when its Notes is taken to its foot, '
        'then the oldest flag shows, last.', (tester) async {
      await openFlagsNotes(tester, backend, open: true);

      await scrollToFoot(tester);

      expect(
        (
          shows: noteCard('Flag 144').hitTestable().evaluate().length,
          last: titles(tester).last,
        ),
        (shows: 1, last: 'Flag 144'),
      );
    });

    testWidgets('when you type Flag 144 in Find, '
        'then only the oldest flag shows, and 1 found.', (tester) async {
      await openFlagsNotes(tester, backend, open: true);

      await typeInFind(tester, 'Flag 144');

      expect(
        (
          titles: titles(tester).join(', '),
          found: inFind(find.text('1 found')).evaluate().length,
        ),
        (titles: 'Flag 144', found: 1),
      );
    });

    testWidgets("when you click Notes' + at its foot, "
        "then once motion.md's limit has passed, an empty note stands at the top, "
        'and its title has the focus.', (tester) async {
      await openFlagsNotes(tester, backend, open: true);
      await scrollToFoot(tester);

      await tester.tap(notesPlus);
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      expect(newNoteAtTop(tester), (atTop: true, empty: true, focused: true));
    });

    testWidgets(
      "when you click Notes' + at its foot, "
      'then midway the list is gliding the rest of the way up from where it jumped to.',
      (tester) async {
        await openFlagsNotes(tester, backend, open: true);
        await scrollToFoot(tester);

        await tester.tap(notesPlus);
        await tester.pump();
        final jumped = notesPosition(tester).pixels;
        await tester.pump(midMotion);
        final midway = notesPosition(tester).pixels;
        await settle(tester);

        expect(midway, inExclusiveRange(notesPosition(tester).pixels, jumped));
      },
    );
  });

  group("Given herdr's three notes and 144 flags, its flags folded,", () {
    late FakeBackend backend;

    setUp(() => backend = herdrsMany(notes: 3, flags: 144));

    testWidgets(
      'when you click Flags, '
      'then from its first frame Notes builds only the cards on screen and a little past it.',
      (tester) async {
        await openFlagsNotes(tester, backend);

        await tester.tap(flagsFold);
        await tester.pump();

        final (:built, :nearScreen) = builtCards(tester);
        expect(
          (fewerThanAll: built < 3 + 144, nearScreen: nearScreen),
          (fewerThanAll: true, nearScreen: true),
        );
      },
    );

    testWidgets('when you click Flags, '
        'then midway the newest flag is opening in under it.', (tester) async {
      await openFlagsNotes(tester, backend);

      await tester.tap(flagsFold);
      await tester.pump();
      await tester.pump(midMotion);
      final opening = cardShown(tester, noteCard('Flag 1'));
      await settle(tester);

      expect(
        opening,
        inExclusiveRange(0, cardShown(tester, noteCard('Flag 1'))),
      );
    });

    testWidgets(
      'when you click Flags and go to the foot once they have opened, '
      'then the oldest flag shows, last.',
      (tester) async {
        await openFlagsNotes(tester, backend);

        await tester.tap(flagsFold);
        await settle(tester);
        await scrollToFoot(tester);

        expect(
          (
            shows: noteCard('Flag 144').hitTestable().evaluate().length,
            last: titles(tester).last,
          ),
          (shows: 1, last: 'Flag 144'),
        );
      },
    );
  });

  group("Given herdr's 23 notes and 144 flags, its flags folded,", () {
    late FakeBackend backend;

    setUp(() => backend = herdrsMany(notes: 23, flags: 144));

    testWidgets('when you write in Note 12 halfway down and press Escape, '
        'then on the frame after, it stands where it stood.', (tester) async {
      final stood = await writeHalfway(
        tester,
        backend,
        title: 'Note 12',
        text: 'A new update from the middle.',
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();

      expect(
        (
          shows: noteCard('Note 12').hitTestable().evaluate().length,
          at: tester.getTopLeft(noteCard('Note 12')),
        ),
        (shows: 1, at: stood),
      );
    });

    testWidgets('when you write in Note 12 halfway down and press Escape, '
        'then midway it is gliding up from where it stood.', (tester) async {
      final stood = await writeHalfway(
        tester,
        backend,
        title: 'Note 12',
        text: 'A new update from the middle.',
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(midMotion);
      final midway = tester.getTopLeft(noteCard('Note 12')).dy;
      await settle(tester);

      expect(midway, lessThan(stood.dy));
    });

    testWidgets('when you write in Note 12 halfway down, press Escape, '
        'and go to the top once it has moved, '
        'then it is the first of the notes.', (tester) async {
      await writeHalfway(
        tester,
        backend,
        title: 'Note 12',
        text: 'A new update from the middle.',
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      notesPosition(tester).jumpTo(0);
      await settle(tester);

      expect(titles(tester).first, 'Note 12');
    });
  });

  group("Given herdr's three notes, open on its Notes,", () {
    testWidgets("when you change the second note's text and click away, "
        'then midway it is gliding to the top, over the first.', (
      tester,
    ) async {
      await openHerdrsNotes(tester, herdrsNotes());
      final note = noteCard('Where the reviews page goes');
      final first = tester.getTopLeft(
        noteCard('Native fidelity through the emulator'),
      );
      await tester.tap(textField(note));
      await settle(tester);
      final second = tester.getTopLeft(note);

      await tester.enterText(textField(note), 'Decided: no page.');
      await tester.tap(find.text('Recently updated'));
      await tester.pump();
      await tester.pump(midMotion);
      final midway = tester.getTopLeft(note);
      await settle(tester);

      expect(
        (
          midway: first.dy < midway.dy && midway.dy < second.dy,
          settled: tester.getTopLeft(note),
        ),
        (midway: true, settled: first),
      );
    });

    testWidgets("when you change the second note's text and click away, "
        "then it reaches the top within motion.md's limit.", (tester) async {
      await openHerdrsNotes(tester, herdrsNotes());
      final note = noteCard('Where the reviews page goes');
      await tester.tap(textField(note));
      await settle(tester);

      await tester.enterText(textField(note), 'Decided: no page.');
      await tester.tap(find.text('Recently updated'));
      await tester.pump();
      final moved = await settle(tester);

      expect(
        (top: titles(tester).first, withinLimit: moved <= motionLimit),
        (top: 'Where the reviews page goes', withinLimit: true),
      );
    });

    testWidgets(
      "when you change the second note's text, open the first, write in it while the second's save waits, and the save lands, "
      'then the first stands where it stood, taking what you write.',
      (tester) async {
        final backend = HeldSaves();
        await openHerdrsNotes(tester, backend);
        final second = noteCard('Where the reviews page goes');
        final first = noteCard('Native fidelity through the emulator');
        await tester.tap(textField(second));
        await settle(tester);
        final stood = tester.getTopLeft(first);

        await tester.enterText(textField(second), 'Decided: no page.');
        await tester.tap(textField(first));
        await settle(tester);
        tester.testTextInput.enterText('Still on the emulator.');
        await tester.pump();
        final waiting = backend.holding;
        backend.land();
        await settle(tester);

        final field = tester.widget<EditableText>(textField(first));
        expect(
          (
            waiting: waiting,
            landed: backend.savedNotes.map((note) => note.text).join(' | '),
            at: tester.getTopLeft(first),
            focused: field.focusNode.hasFocus,
            text: field.controller.text,
          ),
          (
            waiting: 1,
            landed: 'Decided: no page.',
            at: stood,
            focused: true,
            text: 'Still on the emulator.',
          ),
        );
      },
    );

    testWidgets('when you open the first note, and then the third, '
        'then midway the selection is gliding down to the third.', (
      tester,
    ) async {
      await openHerdrsNotes(tester, herdrsNotes());
      final third = noteCard('Threads that fork and fold back');
      await tester.tap(
        textField(noteCard('Native fidelity through the emulator')),
      );
      await settle(tester);
      final under = selectionTop(tester)!;

      await tester.tap(textField(third));
      await tester.pump();
      await tester.pump(midMotion);
      final midway = selectionTop(tester)!;
      await settle(tester);
      final settled = selectionTop(tester)!;

      expect(under < midway && midway < settled, isTrue);
    });
  });

  testWidgets(
    "Given herdr's 23 notes and 144 flags, its flags open, "
    'and Find holding a phrase no card holds, '
    'when you clear Find, '
    'then from its first frame Notes builds some of the cards, only those on screen and a little past it.',
    (tester) async {
      await openFlagsNotes(
        tester,
        herdrsMany(notes: 23, flags: 144),
        open: true,
      );
      await typeInFind(tester, 'a phrase no card holds');

      await tester.tap(inFind(find.byTooltip('Clear')));
      await tester.pump();

      final (:built, :nearScreen) = builtCards(tester);
      expect(
        (
          some: built > 0,
          fewerThanAll: built < 23 + 144,
          nearScreen: nearScreen,
        ),
        (some: true, fewerThanAll: true, nearScreen: true),
      );
    },
  );

  testWidgets(
    "Given herdr's 23 notes and 144 flags, its flags open, "
    'and the first note long, Find showing only it, '
    'when you clear Find, '
    "then once motion.md's limit has passed, the notes under it stand whole.",
    (tester) async {
      final [first, ...rest] = notesAndFlags(notes: 23, flags: 144);
      final long = first.copyWith(
        title: 'The only long note',
        text: [
          for (var line = 1; line <= 14; line++) 'Item $line in the meeting.',
        ].join('\n'),
      );
      await openFlagsNotes(
        tester,
        FakeBackend(
          chats: ChatState.atRest,
          projects: ProjectState.projects,
          notes: {
            Projects.herdr.id: [long, ...rest],
          },
        ),
        open: true,
      );
      await typeInFind(tester, 'The only long note');

      await tester.tap(inFind(find.byTooltip('Clear')));
      await tester.pump();
      await tester.pump(motionLimit);
      final atLimit = cardShown(tester, noteCard('Note 7'));
      await settle(tester);

      expect(atLimit, cardShown(tester, noteCard('Note 7')));
    },
  );

  testWidgets("Given herdr's 23 notes and 144 flags, its flags open, "
      'and the system asking for no animations, '
      "when you click Notes' + at its foot, "
      'then one frame after, an empty note stands at the top, '
      'and its title has the focus.', (tester) async {
    setReducedMotion(tester);
    await openFlagsNotes(tester, herdrsMany(notes: 23, flags: 144), open: true);
    await scrollToFoot(tester);

    await tester.tap(notesPlus);
    await tester.pump();

    expect(newNoteAtTop(tester), (atTop: true, empty: true, focused: true));
  });

  testWidgets("Given herdr's three notes, open on its Notes, "
      'and the system asking for no animations, '
      "when you change the second note's text and click away, "
      'then one frame after, it stands at the top, and nothing moves.', (
    tester,
  ) async {
    setReducedMotion(tester);
    await openHerdrsNotes(tester, herdrsNotes());
    final note = noteCard('Where the reviews page goes');
    final first = tester.getTopLeft(
      noteCard('Native fidelity through the emulator'),
    );
    await tester.tap(textField(note));
    await tester.pump();

    await tester.enterText(textField(note), 'Decided: no page.');
    await tester.tap(find.text('Recently updated'));
    await tester.pump();

    expect(
      (at: tester.getTopLeft(note), moving: moving(tester)),
      (at: first, moving: false),
    );
  });

  testWidgets("Given herdr's three notes, open on its Notes, the first open, "
      'when you click away from it, '
      'then midway the selection under it is fading out.', (tester) async {
    await openHerdrsNotes(tester, herdrsNotes());
    final card = noteCard('Native fidelity through the emulator');
    await tester.tap(textField(card));
    await settle(tester);
    // Inside the card's corner, where nothing of it is drawn over the
    // selection.
    final spot = tester.getTopLeft(card) + const Offset(4, 4);
    final selected = await paintedAt(tester, spot);

    await tester.tap(find.text('Recently updated'));
    await tester.pump();
    await tester.pump(midMotion);
    final midway = await paintedAt(tester, spot);
    await settle(tester);
    final none = await paintedAt(tester, spot);

    expect(between(midway, selected, none), isTrue);
  });

  testWidgets("Given herdr's three notes, open on its Notes, the first open, "
      'when you click away from it, '
      'then the selection fades out from under it, leaving none.', (
    tester,
  ) async {
    await openHerdrsNotes(tester, herdrsNotes());
    await tester.tap(
      textField(noteCard('Native fidelity through the emulator')),
    );
    await settle(tester);

    await clickAway(tester);

    expect(selectionTop(tester), isNull);
  });
}
