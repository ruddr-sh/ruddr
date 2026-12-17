import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/new_chat_face.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import 'new_chat_name_test.dart' show onChat;

// Another face for a new chat on the phone (polish.md, *6*; design page
// 70, section 1; A262): with no pointer to rest, its face shows whole while
// it's new, ↻ a badge at its corner (the owner, 2026-12-16; L432), and a
// tap on the avatar draws another face, and only that: its card stands in
// its chat area.

/// The new chat's avatar in its app bar.
final appBarFace = onChat(find.byType(NewChatFace));

/// The face in the new chat's app bar.
final faceInAppBar = find.descendant(
  of: appBarFace,
  matching: find.byType(Avatar),
);

/// Opens a new chat from Home with +, on the phone, drawing new faces from
/// [seeds] in turn.
Future<void> openNewChatDrawing(
  WidgetTester tester, {
  required List<String> seeds,
}) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: FakeBackend(), seeds: seedsInTurn(seeds));
  await chooseNewChat(tester);
  await settle(tester);
}

void main() {
  group(
    'Given Home on the phone, faces drawn from the seed "as56", then "b7k2",',
    () {
      testWidgets(
        'when + opens a new chat, '
        'then its face shows whole, ↻ at its corner, clear of its middle (L432).',
        (tester) async {
          await openNewChatDrawing(tester, seeds: ['as56', 'b7k2']);

          final face = tester.getRect(faceInAppBar);
          final spin = tester.getRect(
            find.descendant(of: appBarFace, matching: findGlyph(Glyphs.spin)),
          );
          expect(
            (
              atCorner: (spin.center - face.bottomRight).distance < spin.width,
              overMiddle: spin.contains(face.center),
            ),
            (atCorner: true, overMiddle: false),
          );
        },
      );

      testWidgets('when + opens a new chat and its avatar is tapped, '
          'then its face is drawn from the seed "b7k2", and no sheet rises.', (
        tester,
      ) async {
        await openNewChatDrawing(tester, seeds: ['as56', 'b7k2']);

        await tester.tap(faceInAppBar);
        await settle(tester);

        expect(
          (
            seed: tester.widget<Avatar>(faceInAppBar).seed,
            sheets: find
                .byType(MenuPanel)
                .evaluate()
                .where(Popover.inSheet)
                .length,
          ),
          (seed: 'b7k2', sheets: 0),
        );
      });
    },
  );
}
