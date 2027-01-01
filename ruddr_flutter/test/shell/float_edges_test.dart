import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/mentions.dart' show MentionList;
import 'package:ruddr_flutter/src/shell/needs_you.dart' show NeedCard;
import 'package:ruddr_flutter/src/shell/rest_card.dart'
    show RestCard, RestCardRow;
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart';
import 'package:ruddr_flutter/src/widgets/whole_pixels.dart' show PixelBorder;

import '../support/corners.dart' show cornerIn;
import '../support/mention_fixtures.dart';
import '../support/mentions.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/system.dart';
import '../support/to_send.dart';
import 'mention_picker_test.dart' show showDesignPages, writeAndSettle;
import 'need_card_test.dart' show designPagesRow, restOn;
import 'page_margin_test.dart' show webWith;
import 'page_notes_test.dart' show sendNotes;

// What floats has a line at its edge, as every menu does (look.md, *Corners*;
// the owner, 2026-12-30; L771): the card that opens as you rest, on a chat's
// row and on Send notes, and the @ list, the line within the room their rows
// stand in.

/// The box [card] floats on, which draws its edge.
Finder _floatIn(Finder card) => find
    .descendant(
      of: card,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).borderRadius ==
                BorderRadius.circular(Radii.float),
      ),
    )
    .first;

/// The line [card] draws at its edge.
BoxBorder? _edgeOf(WidgetTester tester, Finder card) =>
    (tester.widget<DecoratedBox>(_floatIn(card)).decoration as BoxDecoration)
        .border;

/// A menu's line in [palette], drawn where [card] is.
BoxBorder _menuLine(WidgetTester tester, Finder card, Palette palette) =>
    PixelBorder.allOf(tester.element(card), color: palette.line);

/// How far in from [card]'s edge its first row, one of [rows], stands.
double _rowsIn(WidgetTester tester, Finder card, Finder rows) => cornerIn(
  tester,
  find.descendant(of: rows.first, matching: find.byType(DecoratedBox)).first,
  _floatIn(card),
).inset;

void main() {
  group(
    "Given Design pages waiting on you with the decisions page's P9 and P10, on the desktop,",
    () {
      final card = find.byType(NeedCard);

      Future<void> given(WidgetTester tester, Brightness brightness) async {
        setSystemBrightness(tester, brightness);
        await startWithPage(
          tester,
          PagesPage.backend(questions: [PagesPage.p10, PagesPage.p9]),
          FakePageWeb(),
        );
      }

      testWidgets('when the mouse rests on its row in the light theme, '
          "then its card has a menu's line at its edge.", (tester) async {
        await given(tester, Brightness.light);

        await restOn(tester, designPagesRow);
        await settle(tester);

        expect(_edgeOf(tester, card), _menuLine(tester, card, Palette.light));
      });

      testWidgets('when the mouse rests on its row in the dark theme, '
          "then its card has a menu's line at its edge.", (tester) async {
        await given(tester, Brightness.dark);

        await restOn(tester, designPagesRow);
        await settle(tester);

        expect(_edgeOf(tester, card), _menuLine(tester, card, Palette.dark));
      });

      testWidgets('when the mouse rests on its row, '
          "then the line takes nothing from its rows' room.", (tester) async {
        await given(tester, Brightness.light);

        await restOn(tester, designPagesRow);
        await settle(tester);

        expect(
          _rowsIn(
            tester,
            card,
            find.descendant(
              of: card,
              matching: find.byWidgetPredicate(
                (widget) => widget is RestCardRow && !widget.under,
              ),
            ),
          ),
          RestCard.side,
        );
      });
    },
  );

  group(
    'Given your note n4, your reply in it and your answer A to P9 waiting on the decisions page, docked,',
    () {
      Future<void> given(WidgetTester tester, Brightness brightness) async {
        setSystemBrightness(tester, brightness);
        await startWithPage(tester, threeWait(), webWith());
        await openPageIn(tester);
      }

      testWidgets('when the pointer rests on Send notes in the light theme, '
          "then its card has a menu's line at its edge.", (tester) async {
        await given(tester, Brightness.light);

        await restOnSends(tester, sendNotes);

        expect(
          _edgeOf(tester, toSendCard),
          _menuLine(tester, toSendCard, Palette.light),
        );
      });

      testWidgets('when the pointer rests on Send notes in the dark theme, '
          "then its card has a menu's line at its edge.", (tester) async {
        await given(tester, Brightness.dark);

        await restOnSends(tester, sendNotes);

        expect(
          _edgeOf(tester, toSendCard),
          _menuLine(tester, toSendCard, Palette.dark),
        );
      });

      testWidgets('when the pointer rests on Send notes, '
          "then the line takes nothing from its rows' room.", (tester) async {
        await given(tester, Brightness.light);

        await restOnSends(tester, sendNotes);

        expect(_rowsIn(tester, toSendCard, toSendEach), RestCard.side);
      });
    },
  );

  group(
    'Given Design pages open on the desktop, its team app-implementer, app-reviewer and light-implementer,',
    () {
      Future<void> given(WidgetTester tester, Brightness brightness) async {
        setSystemBrightness(tester, brightness);
        await showDesignPages(tester, MentionsPage.backend());
      }

      testWidgets('when you type @ in its composer in the light theme, '
          "then the list has a menu's line at its edge.", (tester) async {
        await given(tester, Brightness.light);

        await writeAndSettle(tester, '@');

        expect(
          _edgeOf(tester, mentionList),
          _menuLine(tester, mentionList, Palette.light),
        );
      });

      testWidgets('when you type @ in its composer in the dark theme, '
          "then the list has a menu's line at its edge.", (tester) async {
        await given(tester, Brightness.dark);

        await writeAndSettle(tester, '@');

        expect(
          _edgeOf(tester, mentionList),
          _menuLine(tester, mentionList, Palette.dark),
        );
      });

      testWidgets('when you type @ in its composer, '
          "then the line takes nothing from its rows' room.", (tester) async {
        await given(tester, Brightness.light);

        await writeAndSettle(tester, '@');

        expect(_rowsIn(tester, mentionList, mentionRows), MentionList.room);
      });
    },
  );
}
