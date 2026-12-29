import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart' show desktopDrawing;
import '../support/note_to_cut_off_chat.dart';

// A note's picture that comes back to a chat's box, as you cancel the note or
// it waited over a day, is that box's own from then on: the chat's draft has it
// on every device (A635). The phone's:
// `test/phone/note_picture_back_test.dart`.

void main() {
  group(
    "Given a note saying Like this: with a picture, sent to Search with no connection,",
    () {
      late NoteToSearch ruddr;

      setUp(() => ruddr = NoteToSearch(desktopDrawing));

      testWidgets(
        'when you cancel it, and the connection is back, '
        "then Search's draft has the words and the picture on every device.",
        (tester) async {
          await ruddr.opens(tester);
          await ruddr.sendsNote(tester, 'Like this:');

          await ruddr.cancels(tester);
          await ruddr.isBack(tester);

          expect(ruddr.server.searchHolds('Like this:'), (true, 1));
        },
      );

      testWidgets(
        'when you quit Ruddr, and open it over a day later, the connection back, '
        "then Search's draft has the words and the picture on every device.",
        (tester) async {
          await ruddr.opens(tester);
          await ruddr.sendsNote(tester, 'Like this:');

          await ruddr.opensADayLater(tester);

          expect(ruddr.server.searchHolds('Like this:'), (true, 1));
        },
      );
    },
  );
}
