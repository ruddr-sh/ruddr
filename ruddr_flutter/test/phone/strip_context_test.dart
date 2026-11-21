import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/team.dart';

import '../support/fixtures.dart';
import '../support/phone.dart';
import 'team_test.dart' show fitsIn, openTeamSheet;

// Each member's context in the phone's team sheet, at its row's end, as
// the desktop's strip and the Overview's rows say it (design page 1's
// `.ctxv`), where the sheet has room for it: on a phone too narrow, it
// gives way after the step, so the names stay whole (L203).

/// [text] in the sheet's row of the member named [member].
Finder inSheetRow(String member, String text) => find.descendant(
  of: find.widgetWithText(StripRow, member),
  matching: find.text(text),
);

/// How wide [member]'s context is drawn at its sheet's row's end: as wide
/// as its column, or nothing once it gives way.
double figureWidth(WidgetTester tester, String member, String figure) =>
    tester.getSize(inSheetRow(member, figure)).width;

/// Whether [member]'s name in its sheet's row reads whole, uncut.
bool nameWhole(WidgetTester tester, String member) => !tester
    .renderObject<RenderParagraph>(inSheetRow(member, member))
    .didExceedMaxLines;

void main() {
  group(
    "Given field_notebook's chats and their teams, Contagens's implementer holding 96,000 tokens of its context,",
    () {
      testWidgets("when Contagens's team sheet opens on a phone 560 wide, "
          "then the implementer's row reads 96k.", (tester) async {
        setWindowSize(tester, const Size(560, 900));

        await openTeamSheet(
          tester,
          row: 'Contagens · field_notebook',
          chats: ProjectState.chats,
        );

        expect(figureWidth(tester, 'implementer', '96k'), greaterThan(0));
      });

      testWidgets(
        "when Contagens's team sheet opens on the phone's drawing, 412 wide, "
        "then the implementer's name reads whole, its 96k giving way.",
        (tester) async {
          setPhoneDrawingSize(tester);

          await openTeamSheet(
            tester,
            row: 'Contagens · field_notebook',
            chats: ProjectState.chats,
          );

          expect(
            (
              whole: nameWhole(tester, 'implementer'),
              figure: figureWidth(tester, 'implementer', '96k'),
            ),
            (whole: true, figure: 0),
          );
        },
      );

      testWidgets("when Contagens's team sheet opens on a phone 320 wide, "
          "then the implementer's row keeps its columns inside it.", (
        tester,
      ) async {
        setWindowSize(tester, const Size(320, 700));

        await openTeamSheet(
          tester,
          row: 'Contagens · field_notebook',
          chats: ProjectState.chats,
        );

        expect(
          fitsIn(tester, find.widgetWithText(StripRow, 'implementer')),
          isTrue,
        );
      });
    },
  );
}
