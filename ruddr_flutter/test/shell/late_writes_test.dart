import 'dart:async';

import 'package:clock/clock.dart' show Clock;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewBox;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/kept_sends.dart' show keptAfter;

import '../support/app.dart';
import '../support/begun.dart';
import '../support/cut_off.dart' hide closeWindow;
import '../support/fixtures.dart';
import '../support/handed_view.dart' show closeRuddr;
import '../support/images.dart';
import '../support/issue_threads.dart';
import '../support/notes_apart.dart' show NotesApart, Phone;
import '../support/threads.dart';
import 'begun_with_no_connection_test.dart'
    show atRest, designPages, newThreadBoxOfDesign, openSearchOn;
import 'composer_test.dart' show written;
import 'not_sent_in_every_box_test.dart' show newThreadFields;
import 'note_on_two_devices_test.dart' show reviews;

// Of two writes this device makes of a box, the one it made later stands,
// whichever reaches the server last (S832; chat.md, *Your draft follows you*):
// a network that goes silent can hold one until Ruddr opened again.

final _search = ChatState.search.id;

const _minute = Duration(minutes: 1);

/// Lets what the device writes go, and the server take it.
Future<void> _goes(WidgetTester tester) async {
  await tester.pump(draftPause);
  await deliver(tester);
}

void main() {
  group(
    'Given a picture pasted in Search, its save held by a network that went silent, "the belt" typed after it, and Ruddr quit,',
    () {
      late CutOff backend;
      late Device desktop;
      late Clock clock;
      late ({Completer<void> reached, Completer<void> release}) first;

      setUp(() {
        backend = atRest();
        desktop = Device();
        clock = drawingClock();
      });

      Future<void> open(WidgetTester tester) => openSearchOn(
        tester,
        backend,
        desktop,
        clock: clock,
        given: GivenImages(clipboard: searchScreen()),
      );

      Future<void> writeAndQuit(WidgetTester tester) async {
        await open(tester);
        first = backend.holdNextDraft();
        await tester.tap(composerField);
        await pasteWithCtrlV(tester);
        await _goes(tester);
        await type(tester, composerField, '${written(tester)} the belt');
        await closeRuddr(tester);
        await tester.pump(_minute);
      }

      /// The words and how many pictures Search's box holds on the server.
      (String?, int?) there() {
        final draft = backend.draftOf(_search);
        return (draft?.text.trim(), draft?.images.length);
      }

      testWidgets('when the picture\'s save lands and Ruddr opens again, '
          'then the server\'s box holds the picture and "the belt".', (
        tester,
      ) async {
        await writeAndQuit(tester);

        first.release.complete();
        await deliver(tester);
        final landed = there();
        await open(tester);
        await _goes(tester);

        expect((landed, there()), (('', 1), ('the belt', 1)));
      });

      testWidgets(
        'when Ruddr opens again and the picture\'s save lands after that, '
        'then the server\'s box holds the picture and "the belt".',
        (tester) async {
          await writeAndQuit(tester);

          await open(tester);
          await _goes(tester);
          first.release.complete();
          await _goes(tester);

          expect(there(), ('the belt', 1));
        },
      );
    },
  );

  testWidgets(
    'Given "Look at" in Search held by a network that went silent, "Look at the belt." saved after it and held too, and Ruddr quit and opened again, '
    'when the last lands, and then the first, '
    'then the box holds "Look at the belt." here and on the server.',
    (tester) async {
      final backend = atRest();
      final desktop = Device();
      final clock = drawingClock();
      await openSearchOn(tester, backend, desktop, clock: clock);
      final first = backend.holdNextDraft();
      await type(tester, composerField, 'Look at');
      await _goes(tester);
      dropsBriefly(backend);
      await tester.pump(const Duration(milliseconds: 500));
      hearsAtItsFirstTry(backend);
      await deliver(tester);
      final last = backend.holdNextDraft();
      await type(tester, composerField, 'Look at the belt.');
      await _goes(tester);
      await closeRuddr(tester);
      await tester.pump(_minute);
      await openSearchOn(tester, backend, desktop, clock: clock);
      await _goes(tester);

      last.release.complete();
      await _goes(tester);
      first.release.complete();
      await _goes(tester);

      expect(
        (
          held: (first.reached.isCompleted, last.reached.isCompleted),
          here: written(tester),
          there: backend.draftOf(_search)?.text,
        ),
        (
          held: (true, true),
          here: 'Look at the belt.',
          there: 'Look at the belt.',
        ),
      );
    },
  );

  group(
    'Given "Look at" in Search held by a network that went silent, and "Look at the belt." sent from the box since,',
    () {
      late CutOff backend;
      late Device desktop;
      late Clock clock;
      late ({Completer<void> reached, Completer<void> release}) first;

      setUp(() {
        backend = atRest();
        desktop = Device();
        clock = drawingClock();
      });

      Future<void> writeAndSend(WidgetTester tester) async {
        await openSearchOn(tester, backend, desktop, clock: clock);
        first = backend.holdNextDraft();
        await type(tester, composerField, 'Look at');
        await _goes(tester);
        dropsBriefly(backend);
        await tester.pump(const Duration(milliseconds: 500));
        hearsAtItsFirstTry(backend);
        await deliver(tester);
        await type(tester, composerField, 'Look at the belt.');
        await ctrlEnter(tester);
        await _goes(tester);
      }

      testWidgets('when Ruddr is quit, the first lands, and Ruddr opens again, '
          'then the box is empty here and on the server.', (tester) async {
        await writeAndSend(tester);

        await closeRuddr(tester);
        first.release.complete();
        await tester.pump(_minute);
        await openSearchOn(tester, backend, desktop, clock: clock);
        await _goes(tester);

        expect(
          ('${backend.sent}', written(tester), backend.draftOf(_search)?.text),
          ('${[(_search, 'Look at the belt.')]}', '', ''),
        );
      });

      testWidgets(
        'when your phone begins "And the pulley?" there and the first lands, '
        'then the box holds "And the pulley?" here and on the server.',
        (tester) async {
          await writeAndSend(tester);

          backend.writeDraftElsewhere(_search, 'And the pulley?');
          first.release.complete();
          await _goes(tester);

          expect(
            (written(tester), backend.draftOf(_search)?.text),
            ('And the pulley?', 'And the pulley?'),
          );
        },
      );

      testWidgets(
        "when a server older than Ruddr has the first after all, and doesn't say whose it is, "
        'then the box is empty here and on the server.',
        (tester) async {
          await writeAndSend(tester);

          await backend.setDraft(_search, 'Look at');
          await _goes(tester);

          expect((written(tester), backend.draftOf(_search)?.text), ('', ''));
        },
      );
    },
  );

  testWidgets(
    'Given "Look at" in Search held by a network that went silent, "Look at the belt." typed on there, Ruddr quit, and "Search first." written on your phone a minute later, '
    'when Ruddr opens again and the first lands after that, '
    'then the box holds "Search first." here and on the server.',
    (tester) async {
      final backend = atRest();
      final desktop = Device();
      final clock = drawingClock();
      await openSearchOn(tester, backend, desktop, clock: clock);
      final first = backend.holdNextDraft();
      await type(tester, composerField, 'Look at');
      await _goes(tester);
      await type(tester, composerField, 'Look at the belt.');
      await closeRuddr(tester);
      await tester.pump(_minute);
      backend.writeDraftElsewhere(_search, 'Search first.');
      await tester.pump(_minute);

      await openSearchOn(tester, backend, desktop, clock: clock);
      await _goes(tester);
      first.release.complete();
      await _goes(tester);

      expect(
        (written(tester), backend.draftOf(_search)?.text),
        ('Search first.', 'Search first.'),
      );
    },
  );

  testWidgets(
    'Given "Look at the belt." typed in Search with the connection gone, in a Ruddr that counted none of its writes, and that Ruddr updated, '
    'when it opens with the connection back, '
    'then the box holds "Look at the belt." here and on the server.',
    (tester) async {
      final backend = atRest();
      final desktop = Device();
      final clock = drawingClock();
      await openSearchOn(tester, backend, desktop, clock: clock);
      backend.goAway();
      await deliver(tester);
      await type(tester, composerField, 'Look at the belt.');
      await tester.pump(draftPause);
      await tester.pump(keptAfter);
      await closeRuddr(tester);
      desktop.file.counts = null;

      backend.comeBack();
      await openSearchOn(tester, backend, desktop, clock: clock);
      await _goes(tester);

      expect(
        (written(tester), backend.draftOf(_search)?.text),
        ('Look at the belt.', 'Look at the belt.'),
      );
    },
  );

  testWidgets(
    "Given a new thread begun in Design pages, \"What\" in its box held by a network that went silent, \"What waits for it?\" typed on there, and Ruddr quit, "
    'when the first lands and Ruddr opens again, '
    'then the server\'s box holds "What waits for it?".',
    (tester) async {
      final backend = designPages()
        ..boxDrafts.write(
          newThreadBoxOfDesign,
          const BoxDraft(title: 'Round 5'),
        );
      final desktop = Device();
      await showThreads(
        tester,
        backend,
        overrides: cutOffStart(backend, sends: desktop.file),
      );
      final first = backend.holdNextDraft();
      await type(tester, newThreadFields.last, 'What');
      await _goes(tester);
      await type(tester, newThreadFields.last, 'What waits for it?');
      await closeRuddr(tester);
      await tester.pump(_minute);

      first.release.complete();
      await deliver(tester);
      final landed = backend.boxDrafts.heldAt(newThreadBoxOfDesign)?.text;
      await showThreads(
        tester,
        backend,
        overrides: cutOffStart(backend, sends: desktop.file),
      );
      await _goes(tester);

      expect(
        (landed, backend.boxDrafts.heldAt(newThreadBoxOfDesign)?.text),
        ('What', 'What waits for it?'),
      );
    },
  );

  testWidgets(
    "Given harbor's #6150, \"On\" in its box held by a network that went silent, \"On it.\" typed on there, and Ruddr quit, "
    'when the first lands and Ruddr opens it again, '
    'then its box holds "On it.".',
    (tester) async {
      final backend = cutOffHarbor();
      final sends = SendsOnDevice();
      Future<void> open() => openLocalDatabase(
        tester,
        backend,
        overrides: cutOffStart(backend, sends: sends),
      );
      await open();
      final first = backend.holdNextDraft();
      await writeInBox(tester, 'On');
      await _goes(tester);
      await writeInBox(tester, 'On it.');
      await closeRuddr(tester);
      await tester.pump(_minute);

      first.release.complete();
      await deliver(tester);
      await open();
      await _goes(tester);

      expect(
        (first.reached.isCompleted, boxShows(tester)),
        (true, (on: ReviewBox.comment, words: 'On it.')),
      );
    },
  );

  testWidgets(
    'Given Where the reviews page goes on your phone, "It" as its words held by a network that went silent, "It goes last." typed on there, and Ruddr quit, '
    'when the first lands and Ruddr opens again, '
    'then the note says "It goes last." on the server.',
    (tester) async {
      final server = NotesApart();
      final phone = Phone(server);
      await phone.opens(tester);
      final holds = server.holdsNextNote = Completer<void>();
      phone.writes(reviews, 'It');
      await _goes(tester);
      phone.writes(reviews, 'It goes last.');
      await phone.quits(tester);
      await tester.pump(_minute);

      holds.complete();
      await deliver(tester);
      final landed = await server.has(reviews);
      await phone.opens(tester);

      expect(
        (landed, await server.has(reviews)),
        ((reviews.title, 'It'), (reviews.title, 'It goes last.')),
      );
    },
  );
}
