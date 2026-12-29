import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/kept_sends.dart' show keptAfter;

import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/notes.dart';
import '../support/notes_apart.dart';
import 'notes_test.dart' show reportedWhile;

// A note edited on two devices, or while its photo goes up, loses nothing
// (A608; shell.md, *Notes stay plain*): its title, its words and each picture
// go by themselves, each says when it was typed, and what waited for the server
// goes on over a quit.

/// The note both devices know, Where the reviews page goes.
final reviews = NotesState.reviews;

/// The belt's photo, as you paste it, and the dial's.
final belt = YourImage(
  name: 'belt.png',
  bytes: searchScreen(width: 320, height: 160),
);
final dial = YourImage(
  name: 'dial.png',
  bytes: searchScreen(width: 200, height: 100),
);

const _minute = Duration(minutes: 1);

BoxDraft _words(String text) => BoxDraft(text: text);

void main() {
  late NotesApart server;
  late Phone phone;

  setUp(() {
    server = NotesApart();
    phone = Phone(server);
  });

  group('Given Where the reviews page goes on your phone, its connection gone,', () {
    testWidgets(
      'when you type its title on the phone and its words on the PC, and the phone is back, '
      'then both stand on the server and on the phone.',
      (tester) async {
        await phone.opens(tester);
        await goAway(tester, server);

        phone.titles(reviews, 'The reviews page');
        await tester.pump(_minute);
        await server.onThePc(
          (pc) =>
              pc.setNoteWords(reviews.id, reviews.project, _words('No page.')),
        );
        await comesBack(tester, server);

        const both = ('The reviews page', 'No page.');
        expect([await server.has(reviews), phone.reads(reviews)], [both, both]);
      },
    );

    testWidgets(
      'when you type its title on the phone, both on the PC a minute later and its words on the phone a minute after that, and the phone is back, '
      "then the PC's title stands with the phone's words.",
      (tester) async {
        await phone.opens(tester);
        await goAway(tester, server);

        phone.titles(reviews, 'Phone title');
        await tester.pump(_minute);
        await server.onThePc(
          (pc) => pc.setNoteTitle(reviews.id, reviews.project, 'PC title'),
        );
        await server.onThePc(
          (pc) =>
              pc.setNoteWords(reviews.id, reviews.project, _words('PC words.')),
        );
        await tester.pump(_minute);
        phone.writes(reviews, 'Phone words.');
        await comesBack(tester, server);

        const last = ('PC title', 'Phone words.');
        expect([await server.has(reviews), phone.reads(reviews)], [last, last]);
      },
    );

    testWidgets(
      'when you type its words on the phone, quit Ruddr there, and open it once the phone is back, '
      'then the server has them.',
      (tester) async {
        await phone.opens(tester);
        await goAway(tester, server);

        phone.writes(reviews, 'Typed on the train.');
        await tester.pump(draftPause);
        await phone.quits(tester);
        server.comeBack();
        await phone.opens(tester);

        expect(await server.has(reviews), (
          reviews.title,
          'Typed on the train.',
        ));
        expect(phone.keeps, isFalse);
      },
    );

    testWidgets(
      'when you paste a photo after its words on the phone, write others on the PC, and the phone is back, '
      "then the PC's words stand with the photo after them, on the server and on the phone.",
      (tester) async {
        await phone.opens(tester);
        await goAway(tester, server);

        phone.pastes(reviews, belt);
        await tester.pump(_minute);
        await server.onThePc(
          (pc) =>
              pc.setNoteWords(reviews.id, reviews.project, _words('No page.')),
        );
        await comesBack(tester, server);

        final both = (reviews.title, 'No page.[image 1]');
        expect([await server.has(reviews), phone.reads(reviews)], [both, both]);
      },
    );

    testWidgets(
      'when you paste a photo on the phone, quit Ruddr there, and open it once the phone is back, '
      'then the note has the photo where you put it.',
      (tester) async {
        await phone.opens(tester);
        await goAway(tester, server);

        phone.pastes(reviews, belt);
        await tester.pump(keptAfter);
        await phone.quits(tester);
        server.comeBack();
        await phone.opens(tester);

        final whole = (reviews.title, '${reviews.text}[image 1]');
        expect(
          [await server.has(reviews), phone.reads(reviews)],
          [whole, whole],
        );
        expect(phone.keeps, isFalse);
      },
    );
  });

  group("Given kestrel's Notes open on your phone,", () {
    testWidgets(
      'when you change the words of one on the PC, and then add a line to them on the phone, '
      'then both stand on the server and on the phone.',
      (tester) async {
        await phone.opens(tester);

        await server.onThePc(
          (pc) =>
              pc.setNoteWords(reviews.id, reviews.project, _words('No page.')),
        );
        await goes(tester);
        final (_, heard) = phone.reads(reviews)!;
        phone.writes(reviews, '$heard\nA list does.');
        await goes(tester);

        final both = (reviews.title, 'No page.\nA list does.');
        expect([await server.has(reviews), phone.reads(reviews)], [both, both]);
      },
    );

    testWidgets(
      'when you change the words of one on the PC as you type others on the phone, '
      "then the phone's, typed last, stand on both.",
      (tester) async {
        await phone.opens(tester);

        await server.onThePc(
          (pc) =>
              pc.setNoteWords(reviews.id, reviews.project, _words('No page.')),
        );
        phone.writes(reviews, 'A page after all.');
        await goes(tester);

        final last = (reviews.title, 'A page after all.');
        expect([await server.has(reviews), phone.reads(reviews)], [last, last]);
      },
    );

    testWidgets('when you delete one on the PC, '
        'then the phone shows it no more.', (tester) async {
      await phone.opens(tester);

      await server.deleteNote(reviews.id);
      await goes(tester);

      expect(phone.reads(reviews), isNull);
    });

    testWidgets(
      "when you change the words of one on the PC, the phone's connection goes as it reads them, and is back, "
      'then the phone shows them.',
      (tester) async {
        await phone.opens(tester);
        final read = server.holdsRead = Completer<void>();

        await server.onThePc(
          (pc) =>
              pc.setNoteWords(reviews.id, reviews.project, _words('No page.')),
        );
        await goes(tester);
        await goAway(tester, server);
        read.complete();
        await comesBack(tester, server);

        expect(phone.reads(reviews), (reviews.title, 'No page.'));
      },
    );

    testWidgets(
      "when you delete one on the phone, its connection gone as the toast goes, and change the note's words on the PC once it's back, "
      "then the phone shows it with the PC's words.",
      (tester) async {
        await phone.opens(tester);
        await goAway(tester, server);
        final reported = await reportedWhile(() async {
          phone.notesOf(Projects.kestrel)
            ..delete(reviews.id)
            ..forgetDeleted(reviews.id);
          await goes(tester);
        });
        await comesBack(tester, server);

        await server.onThePc(
          (pc) =>
              pc.setNoteWords(reviews.id, reviews.project, _words('No page.')),
        );
        await goes(tester);

        expect(reported, [isA<StateError>()]);
        expect(phone.reads(reviews), (reviews.title, 'No page.'));
      },
    );
  });

  group(
    'Given a photo you pasted in Where the reviews page goes on your phone, on its way up,',
    () {
      late Completer<void> up;

      Future<void> pasted(WidgetTester tester) async {
        // Of the test's own time, as what waits for it is.
        server.holdsPicture = up = Completer<void>();
        await phone.opens(tester);
        phone.pastes(reviews, belt);
        await goes(tester);
      }

      testWidgets('when you write on after it, and it gets there, '
          'then the words went before it, and it stands among them.', (
        tester,
      ) async {
        await pasted(tester);

        phone.writes(reviews, '${wordsIn(phone.app, reviews)} Soon.');
        await goes(tester);
        final before = await server.has(reviews);
        up.complete();
        await goes(tester);

        expect(
          [before, await server.has(reviews)],
          [
            (reviews.title, '${reviews.text} Soon.'),
            (reviews.title, '${reviews.text}[image 1] Soon.'),
          ],
        );
      });

      testWidgets(
        'when you move the note to Basalt upkeep on the PC, and it gets there, '
        'then the note has it there.',
        (tester) async {
          await pasted(tester);

          await server.onThePc(
            (pc) => pc.moveNote(reviews.id, Projects.basalt.id),
          );
          await goes(tester);
          up.complete();
          await goes(tester);

          expect(await server.has(reviews, project: Projects.basalt), (
            reviews.title,
            '${reviews.text}[image 1]',
          ));
        },
      );

      testWidgets('when you delete the note on the PC, and it gets there, '
          'then the phone shows no note, and keeps nothing of it.', (
        tester,
      ) async {
        await pasted(tester);

        await server.deleteNote(reviews.id);
        up.complete();
        await goes(tester);

        expect((phone.reads(reviews), phone.keeps), (null, false));
      });

      testWidgets('when you take it out before it gets there, and it does, '
          'then the note has none.', (tester) async {
        await pasted(tester);

        phone.writes(reviews, reviews.text);
        await goes(tester);
        up.complete();
        await goes(tester);

        expect(await server.has(reviews), (reviews.title, reviews.text));
        expect(server.noteImagesOf(reviews.id), isEmpty);
      });
    },
  );

  testWidgets(
    "Given a photo pasted in Where the reviews page goes on your phone, the server's answer to it lost, "
    'when it goes again, '
    'then the note has it once.',
    (tester) async {
      await phone.opens(tester);
      server.losesNextNote = true;

      phone.pastes(reviews, belt);
      await goes(tester);

      expect(await server.has(reviews), (
        reviews.title,
        '${reviews.text}[image 1]',
      ));
    },
  );

  group(
    'Given one photo pasted twice in Where the reviews page goes, before and after Then again:,',
    () {
      Future<(String, String)> pastedTwice(WidgetTester tester) async {
        await phone.opens(tester);
        phone.writes(reviews, '');
        final first = phone.pastes(reviews, belt);
        phone.writes(reviews, '$first Then again: ');
        final second = phone.pastes(reviews, belt);
        await goes(tester);
        return (first, second);
      }

      testWidgets('when you take the first out, '
          'then the second stands where it was.', (tester) async {
        final (_, second) = await pastedTwice(tester);

        phone.writes(reviews, 'Then again: $second');
        await goes(tester);

        expect(await server.has(reviews), (
          reviews.title,
          'Then again: [image 1]',
        ));
      });

      testWidgets(
        'when you take the first out on the PC, and open Notes again on the phone, '
        'then it shows the second alone.',
        (tester) async {
          await pastedTwice(tester);
          final there = (await server.notesIn(
            Projects.kestrel,
          )).singleWhere((note) => note.id == reviews.id);

          await server.onThePc(
            (pc) =>
                pc.takeNotePicture(reviews.id, there.images.first.placement!),
          );
          phone.notesOf(Projects.kestrel).reread();
          await goes(tester);

          expect(phone.reads(reviews), (
            reviews.title,
            ' Then again: [image 1]',
          ));
        },
      );

      testWidgets('when you put the first back a moment after you took it out, '
          'then the note has both, each where it was.', (tester) async {
        final (first, second) = await pastedTwice(tester);

        phone.writes(reviews, ' Then again: $second');
        await goes(tester);
        phone.writes(reviews, '$first Then again: $second');
        await goes(tester);

        expect(await server.has(reviews), (
          reviews.title,
          '[image 1] Then again: [image 2]',
        ));
      });
    },
  );

  testWidgets(
    'Given Where the reviews page goes with the belt\'s photo after its words, '
    "when you paste the dial's right before it, "
    "then the note has the dial's first.",
    (tester) async {
      await phone.opens(tester);
      final after = phone.pastes(reviews, belt);
      await goes(tester);

      final before = pasteIn(phone.app, reviews, dial);
      phone.writes(reviews, '${reviews.text}$before$after');
      await goes(tester);

      final kept = (await server.notesIn(
        Projects.kestrel,
      )).singleWhere((note) => note.id == reviews.id);
      expect(
        [
          for (final image in kept.images)
            await server.sizeOf(reviews, image.id!),
        ],
        [dial.bytes.length, belt.bytes.length],
      );
    },
  );

  testWidgets(
    'Given Where the reviews page goes deleted on your phone, its toast showing, '
    'when you write in it on the PC, and click Undo on the phone, '
    "then the PC's words stand on the server.",
    (tester) async {
      await phone.opens(tester);
      final notes = phone.notesOf(Projects.kestrel)..delete(reviews.id);

      await server.onThePc(
        (pc) =>
            pc.setNoteWords(reviews.id, reviews.project, _words('No page.')),
      );
      notes.undoDelete(reviews.id);
      await goes(tester);

      expect(await server.has(reviews), (reviews.title, 'No page.'));
    },
  );

  group('Given a new note on your phone, its connection gone,', () {
    late Note mine;

    Future<void> begun(WidgetTester tester) async {
      await phone.opens(tester);
      await goAway(tester, server);
      final id = phone.notesOf(Projects.kestrel).add();
      mine = Note(id: id, project: Projects.kestrel.id);
    }

    testWidgets(
      'when you paste a photo alone in it, quit Ruddr, and open it once the phone is back, '
      'then kestrel has the note with the photo.',
      (tester) async {
        await begun(tester);

        phone.pastes(mine, belt);
        await tester.pump(keptAfter);
        await phone.quits(tester);
        server.comeBack();
        await phone.opens(tester);

        expect(
          [await server.has(mine), phone.reads(mine)],
          [('', '[image 1]'), ('', '[image 1]')],
        );
      },
    );

    testWidgets(
      'when you write Belt with a photo in it, move it to Basalt upkeep, and the phone is back, '
      'then Basalt upkeep has it with both, and kestrel none.',
      (tester) async {
        await begun(tester);

        phone.titles(mine, 'Belt');
        phone.pastes(mine, belt);
        await tester.pump(draftPause);
        phone.notesOf(Projects.kestrel).moveTo(mine.id, Projects.basalt.id);
        await tester.pump(draftPause);
        await comesBack(tester, server);

        expect(
          [
            await server.has(mine, project: Projects.basalt),
            await server.has(mine),
          ],
          [('Belt', '[image 1]'), null],
        );
      },
    );

    testWidgets(
      'when you write Belt with a photo in it, move it to Basalt upkeep, quit Ruddr, and open it once the phone is back, '
      'then Basalt upkeep has it with both, and kestrel none.',
      (tester) async {
        await begun(tester);

        phone.titles(mine, 'Belt');
        phone.pastes(mine, belt);
        await tester.pump(draftPause);
        phone.notesOf(Projects.kestrel).moveTo(mine.id, Projects.basalt.id);
        await tester.pump(keptAfter);
        await phone.quits(tester);
        server.comeBack();
        await phone.opens(tester);

        expect(
          [
            await server.has(mine, project: Projects.basalt),
            await server.has(mine),
          ],
          [('Belt', '[image 1]'), null],
        );
      },
    );
  });
}
