import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;

import '../shell/note_on_two_devices_test.dart' show reviews;
import '../support/notes.dart' show writeWordsIn;
import '../support/notes_apart.dart';
import '../support/phone.dart' show phoneDrawing;

// What the phone says as what you wrote in a note that went elsewhere comes
// back as a new one (A635). What comes back, on any device:
// `test/shell/note_went_elsewhere_test.dart`.

void main() {
  late NotesApart server;

  setUp(() => server = NotesApart());

  testWidgets(
    'Given Measure the belt first. written in Where the reviews page goes on the phone, its connection gone, '
    'when you delete the note on the PC, and the phone is back, '
    'then a toast says that it was deleted.',
    (tester) async {
      final app = await opensOnKestrelsNotes(
        tester,
        server,
        window: phoneDrawing,
      );
      await goAway(tester, server);
      writeWordsIn(app, reviews, 'Measure the belt first.');
      await tester.pump(draftPause);

      await server.deletesOnThePc(reviews);
      await comesBack(tester, server);

      expect(
        find.text('The note was deleted. What you wrote is in a new one.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given Measure the belt first. written in Where the reviews page goes on the phone, its connection gone, '
    'when you post the note as an issue on the PC, and the phone is back, '
    'then a toast says that it is an issue now.',
    (tester) async {
      final app = await opensOnKestrelsNotes(
        tester,
        server,
        window: phoneDrawing,
      );
      await goAway(tester, server);
      writeWordsIn(app, reviews, 'Measure the belt first.');
      await tester.pump(draftPause);

      await server.postsOnThePc(reviews);
      await comesBack(tester, server);

      expect(
        find.text('The note is an issue now. What you wrote is in a new note.'),
        findsOneWidget,
      );
    },
  );
}
