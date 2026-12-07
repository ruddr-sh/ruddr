import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart' show RunsOnCard;
import 'package:ruddr_flutter/src/shell/new_chat_face.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import 'new_chat_name_test.dart' show onChat;

// Another face for a new chat on the phone (design page 40, the polish
// page's 6, phone; A177; A140's ruling): with no pointer to rest, a small ↻
// sits on its avatar's corner while it's new, and a tap on it draws
// another; a tap on the avatar itself opens its card as a sheet, as a
// running chat's does.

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
      testWidgets('when + opens a new chat, '
          'then ↻ sits on the bottom right corner of its avatar.', (
        tester,
      ) async {
        await openNewChatDrawing(tester, seeds: ['as56', 'b7k2']);

        final face = tester.getRect(faceInAppBar);
        final spin = tester.getRect(
          find.descendant(of: appBarFace, matching: findGlyph(Glyphs.spin)),
        );
        expect(
          [
            face.overlaps(spin),
            spin.center.dx > face.center.dx,
            spin.center.dy > face.center.dy,
          ],
          [true, true, true],
        );
      });

      testWidgets(
        "when + opens a new chat and ↻ on its avatar's corner is tapped, "
        'then its face is drawn from the seed "b7k2".',
        (tester) async {
          await openNewChatDrawing(tester, seeds: ['as56', 'b7k2']);

          await tester.tap(
            find.descendant(of: appBarFace, matching: findGlyph(Glyphs.spin)),
          );
          await settle(tester);

          expect(tester.widget<Avatar>(faceInAppBar).seed, 'b7k2');
        },
      );

      testWidgets(
        'when + opens a new chat and its avatar is tapped, '
        'then its card rises as a sheet, its face still drawn from the seed "as56".',
        (tester) async {
          await openNewChatDrawing(tester, seeds: ['as56', 'b7k2']);

          await tester.tap(faceInAppBar);
          await settle(tester);

          expect(
            (
              sheet: Popover.inSheet(tester.element(find.byType(RunsOnCard))),
              seed: tester.widget<Avatar>(faceInAppBar).seed,
            ),
            (sheet: true, seed: 'as56'),
          );
        },
      );

      testWidgets(
        'when + opens a new chat and its avatar is tapped, '
        "then its card's sheet spans the screen from edge to edge, as every sheet does.",
        (tester) async {
          await openNewChatDrawing(tester, seeds: ['as56', 'b7k2']);

          await tester.tap(faceInAppBar);
          await settle(tester);

          final sheet = tester.getRect(
            find.descendant(
              of: find.byType(RunsOnCard),
              matching: find.byType(MenuPanel),
            ),
          );
          final screen =
              tester.view.physicalSize / tester.view.devicePixelRatio;
          expect(
            (left: sheet.left, right: sheet.right),
            (left: 0.0, right: screen.width),
          );
        },
      );
    },
  );
}
