import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/copy_button.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../shell/flags_test.dart' show busy, foldWords, herdrsFlags, unfold;
import '../shell/notes_test.dart' show textField;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import 'projects_test.dart' show tapAndSettle;

// A project's flags on the phone (A130; flags.md): the same fold under your
// notes as on the desktop, and a tap on a flag shows its four icons in a
// row at its foot, at the phone's size.

/// Starts the app on the phone over [backend] and shows herdr's Notes.
Future<void> openFlagsOnPhone(WidgetTester tester, FakeBackend backend) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await showProject(tester, Projects.herdr.id, page: ProjectPage.notes);
  await settle(tester);
}

/// The labels of [card]'s actions, Copy and the icons beside it in its
/// row, from its start to its end, joined; whether they stand in one row,
/// each at the same size; and whether that row lies in the card's lower
/// half, at its foot.
({String labels, bool inRow, bool atFoot}) footActions(
  WidgetTester tester,
  Finder card,
) {
  final row = find
      .ancestor(
        of: find.descendant(of: card, matching: find.byType(CopyButton)),
        matching: find.byType(Row),
      )
      .first;
  final actions = [
    for (final element
        in find
            .descendant(
              of: row,
              matching: find.byWidgetPredicate(
                (widget) => widget is CopyButton || widget is IconButtonGhost,
              ),
            )
            .evaluate())
      (
        switch (element.widget) {
          final CopyButton copy => copy.label,
          final IconButtonGhost icon => icon.label,
          _ => '',
        },
        tester.getRect(find.byWidget(element.widget)),
      ),
  ]..sort((a, b) => a.$2.left.compareTo(b.$2.left));
  final drawn = tester.getRect(card);
  return (
    labels: [for (final (label, _) in actions) label].join(', '),
    inRow: actions.every(
      (action) =>
          (action.$2.center.dy - actions.first.$2.center.dy).abs() < .5 &&
          action.$2.size == actions.first.$2.size,
    ),
    atFoot: tester.getRect(row).top > drawn.center.dy,
  );
}

void main() {
  group(
    "Given herdr's three notes and Design pages' three flags, on the phone, "
    'two of them since you last looked,',
    () {
      testWidgets('when its Notes opens, '
          'then the fold reads Flags, 3, and 2 new.', (tester) async {
        await openFlagsOnPhone(tester, herdrsFlags());

        expect(foldWords(tester), ['FLAGS', '3', '· 2 new']);
      });

      testWidgets('when you tap the fold and then the newest flag, '
          'then Copy, Send to an agent, Post as an issue and Delete stand in '
          'a row at its foot.', (tester) async {
        await openFlagsOnPhone(tester, herdrsFlags());
        await unfold(tester);

        await tapAndSettle(tester, textField(busy));

        expect(footActions(tester, busy), (
          labels: 'Copy, Send to an agent, Post as an issue, Delete',
          inRow: true,
          atFoot: true,
        ));
      });
    },
  );
}
