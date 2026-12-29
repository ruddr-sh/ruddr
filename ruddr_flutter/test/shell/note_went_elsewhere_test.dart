import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/kept_sends.dart' show keptAfter;
import 'package:ruddr_flutter/src/shell/menu_toast.dart' show menuToastProvider;
import 'package:ruddr_flutter/src/shell/notes_state.dart' show notesProvider;

import '../support/captures.dart' show desktopDrawing;
import '../support/fixtures.dart';
import '../support/notes.dart' show writeWordsIn;
import '../support/notes_apart.dart';
import 'note_on_two_devices_test.dart' show belt, reviews;

// What you wrote with no connection in a note that was deleted meanwhile, or
// posted as an issue, on another of your devices comes back as a new note of
// its project's, whole, and a toast says so (A635; shell.md, *Notes stay
// plain*). One you deleted on this device stays gone.

const _deleted = 'The note was deleted. What you wrote is in a new one.';
const _posted = 'The note is an issue now. What you wrote is in a new note.';

void main() {
  late NotesApart server;
  late Phone phone;

  setUp(() {
    server = NotesApart();
    phone = Phone(server);
  });

  group(
    'Given Measure the belt first. written in Where the reviews page goes on your phone, its connection gone,',
    () {
      Future<void> written(WidgetTester tester) async {
        await phone.opens(tester);
        await goAway(tester, server);
        phone.writes(reviews, 'Measure the belt first.');
        await tester.pump(draftPause);
      }

      testWidgets('when you delete the note on the PC, and the phone is back, '
          'then kestrel has a new note with its title and what you wrote.', (
        tester,
      ) async {
        await written(tester);

        await server.deletesOnThePc(reviews);
        await comesBack(tester, server);

        expect(await server.newOnes(), [
          (reviews.title, 'Measure the belt first.'),
        ]);
      });

      testWidgets('when you delete the note on the PC, and the phone is back, '
          'then the phone shows the new note, and the old one no more.', (
        tester,
      ) async {
        await written(tester);

        await server.deletesOnThePc(reviews);
        await comesBack(tester, server);

        final shown = phone.app.read(notesProvider(Projects.kestrel.id));
        expect(
          [
            for (final note in shown.notes)
              if (note.title == reviews.title) note.text,
          ],
          ['Measure the belt first.'],
        );
      });

      testWidgets('when you delete the note on the PC, and the phone is back, '
          'then a toast on the phone says that it was deleted.', (
        tester,
      ) async {
        await written(tester);

        await server.deletesOnThePc(reviews);
        await comesBack(tester, server);

        expect(phone.app.read(menuToastProvider)?.head, _deleted);
      });

      testWidgets(
        'when you post the note as an issue on the PC, and the phone is back, '
        'then a toast on the phone says that it is an issue now.',
        (tester) async {
          await written(tester);

          await server.postsOnThePc(reviews);
          await comesBack(tester, server);

          expect(phone.app.read(menuToastProvider)?.head, _posted);
        },
      );

      testWidgets(
        'when you quit Ruddr on the phone, delete the note on the PC, and open Ruddr once the phone is back, '
        'then kestrel has a new note with what you wrote.',
        (tester) async {
          await written(tester);

          await tester.pump(keptAfter);
          await phone.quits(tester);
          await server.deletesOnThePc(reviews);
          server.comeBack();
          await phone.opens(tester);

          expect(
            [for (final (_, text) in await server.newOnes()) text],
            ['Measure the belt first.'],
          );
        },
      );

      testWidgets(
        'when you delete the note on the phone, then on the PC, and the phone is back, '
        'then it stays gone, with no new note.',
        (tester) async {
          await written(tester);

          phone.notesOf(Projects.kestrel).delete(reviews.id);
          await server.deletesOnThePc(reviews);
          await comesBack(tester, server);
          phone.notesOf(Projects.kestrel).forgetDeleted(reviews.id);
          await goes(tester);

          expect(
            (await server.newOnes(), await server.has(reviews)).toString(),
            (const <(String, String)>[], null).toString(),
          );
        },
      );
    },
  );

  group(
    'Given a photo you pasted in Where the reviews page goes on your phone, its connection gone,',
    () {
      Future<void> pasted(WidgetTester tester) async {
        await phone.opens(tester);
        await goAway(tester, server);
        phone.pastes(reviews, belt);
        await tester.pump(keptAfter);
      }

      testWidgets('when you delete the note on the PC, and the phone is back, '
          'then kestrel has a new note with its words and the photo.', (
        tester,
      ) async {
        await pasted(tester);

        await server.deletesOnThePc(reviews);
        await comesBack(tester, server);

        expect(await server.newOnes(), [
          (reviews.title, '${reviews.text}[image 1]'),
        ]);
      });

      testWidgets(
        'when you quit Ruddr on the phone, delete the note on the PC, and open Ruddr once the phone is back, '
        'then kestrel has a new note with the photo.',
        (tester) async {
          await pasted(tester);

          await phone.quits(tester);
          await server.deletesOnThePc(reviews);
          server.comeBack();
          await phone.opens(tester);

          final made = (await server.notesIn(Projects.kestrel)).singleWhere(
            (note) => !NotesState.notes.any((each) => each.id == note.id),
          );
          expect(
            await server.sizeOf(made, made.images.single.id!),
            belt.bytes.length,
          );
        },
      );
    },
  );

  testWidgets(
    'Given Where the reviews page goes on your phone, with nothing of yours to send, '
    'when you delete the note on the PC, '
    'then it goes from the phone with no new note, and nothing says so.',
    (tester) async {
      await phone.opens(tester);

      await server.deletesOnThePc(reviews);
      await goes(tester);

      expect(
        [
          ...await server.newOnes(),
          phone.reads(reviews),
          phone.app.read(menuToastProvider),
        ],
        [null, null],
      );
    },
  );

  testWidgets(
    'Given Measure the belt first. written in Where the reviews page goes in a desktop window, its connection gone, '
    'when you delete the note on your phone, and the window is back, '
    'then a toast at its foot says that it was deleted.',
    (tester) async {
      final app = await opensOnKestrelsNotes(
        tester,
        server,
        window: desktopDrawing,
      );
      await goAway(tester, server);
      writeWordsIn(app, reviews, 'Measure the belt first.');
      await tester.pump(draftPause);

      await server.deletesOnThePc(reviews);
      await comesBack(tester, server);

      expect(find.text(_deleted), findsOneWidget);
    },
  );
}
