import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart' show ReviewPill;
import 'package:ruddr_flutter/src/shell/screen_view.dart' show AskCtrlC;
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart' show Glyph;

import '../support/buttons.dart';
import '../support/semantics.dart';
import '../support/templates.dart' show buttonSaying;
import '../support/motion.dart';

// A148: what you do on your own time is ink, as Send (review-code/p4 A;
// shell.md, *What you do on your own time is ink*); its corners a
// control's, its round ends gone (buttons/p1 A; A221).

/// [children] side by side on [theme]'s page, in the app's provider scope,
/// where their tips read whether it runs on the phone.
Widget onPage(ThemeData theme, List<Widget> children) => ProviderScope(
  child: MaterialApp(
    theme: theme,
    home: Scaffold(
      body: Center(
        child: Row(mainAxisSize: MainAxisSize.min, children: children),
      ),
    ),
  ),
);

/// The ground the one [DecoratedBox] under [finder] draws.
Color? groundUnder(WidgetTester tester, Finder finder) =>
    (tester
                .widget<DecoratedBox>(
                  find
                      .descendant(
                        of: finder,
                        matching: find.byType(DecoratedBox),
                      )
                      .first,
                )
                .decoration
            as BoxDecoration)
        .color;

void main() {
  readsSemantics();

  testWidgets(
    'Given Save, an ink button, in the light theme, '
    'when it is drawn, '
    "then it stands on the ink, its words in the page's ground, its ends not round.",
    (tester) async {
      await tester.pumpWidget(
        onPage(AppTheme.light, [
          Button(label: 'Save', look: ButtonLook.ink, onPressed: () {}),
        ]),
      );

      expect(faceOf(tester, buttonSaying('Save')), inkFace(Palette.light));
    },
  );

  testWidgets(
    'Given Save, an ink button, in the dark theme, '
    'when it is drawn, '
    "then it stands on the ink, its words in the page's ground, its ends not round.",
    (tester) async {
      await tester.pumpWidget(
        onPage(AppTheme.dark, [
          Button(label: 'Save', look: ButtonLook.ink, onPressed: () {}),
        ]),
      );

      expect(faceOf(tester, buttonSaying('Save')), inkFace(Palette.dark));
    },
  );

  testWidgets('Given Save, an ink button, small, in the light theme, '
      'when it is drawn, '
      'then its ends are not round.', (tester) async {
    await tester.pumpWidget(
      onPage(AppTheme.light, [
        Button(
          label: 'Save',
          look: ButtonLook.ink,
          small: true,
          onPressed: () {},
        ),
      ]),
    );

    expect(faceOf(tester, buttonSaying('Save')).round, isFalse);
  });

  testWidgets(
    "Given the code's pill, compact, in the light theme, "
    'when it is drawn, '
    "then Mark and go to the next is an ink circle, its check in the page's colour.",
    (tester) async {
      await tester.pumpWidget(
        onPage(AppTheme.light, [
          ReviewPill(
            place: 1,
            left: 2,
            onStep: (_) {},
            onMarkAndGo: () {},
            compact: true,
          ),
        ]),
      );

      final mark = find.descendant(
        of: find.byType(ReviewPill),
        matching: find.bySemanticsLabel('Mark and go to the next'),
      );
      final face =
          tester
                  .widget<DecoratedBox>(
                    find
                        .descendant(
                          of: mark,
                          matching: find.byType(DecoratedBox),
                        )
                        .first,
                  )
                  .decoration
              as BoxDecoration;
      final check = tester.widget<Glyph>(
        find.descendant(of: mark, matching: find.byType(Glyph)),
      );
      expect(
        (ground: face.color, circle: face.shape, check: check.color),
        (
          ground: Palette.light.ink,
          circle: BoxShape.circle,
          check: Palette.light.page,
        ),
      );
    },
  );

  testWidgets(
    "Given the code's pill, its words shown, in the light theme, "
    'when it is drawn, '
    "then its corner is its button's and the room around the button, which stands as far in from the pill's end as from its top (review-r5 v2).",
    (tester) async {
      await tester.pumpWidget(
        onPage(AppTheme.light, [
          ReviewPill(place: 1, left: 2, onStep: (_) {}, onMarkAndGo: () {}),
        ]),
      );

      final pill = find
          .descendant(
            of: find.byType(ReviewPill),
            matching: find.byType(DecoratedBox),
          )
          .first;
      final button = find
          .descendant(
            of: buttonSaying('Mark and go to the next'),
            matching: find.byType(DecoratedBox),
          )
          .first;
      double cornerOf(Finder ground) =>
          (tester.widget<DecoratedBox>(ground).decoration as BoxDecoration)
              .borderRadius!
              .resolve(TextDirection.ltr)
              .topLeft
              .x;
      final around = tester.getRect(pill);
      final inside = tester.getRect(button);
      final room = inside.top - around.top;
      expect(
        [cornerOf(pill), around.right - inside.right],
        [moreOrLessEquals(cornerOf(button) + room), moreOrLessEquals(room)],
      );
    },
  );

  testWidgets(
    "Given Save, an ink button, beside the composer's Send, in the light theme, "
    'when the mouse comes over each in turn, '
    "then Save's hover ground is Send's.",
    (tester) async {
      await tester.pumpWidget(
        onPage(AppTheme.light, [
          SendButton(onPressed: () {}),
          const SizedBox(width: 40),
          Button(label: 'Save', look: ButtonLook.ink, onPressed: () {}),
        ]),
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);

      await mouse.moveTo(tester.getCenter(find.byType(SendButton)));
      await settle(tester);
      final send = groundUnder(tester, find.byType(SendButton));
      await mouse.moveTo(tester.getCenter(buttonSaying('Save')));
      await settle(tester);
      final save = groundUnder(tester, buttonSaying('Save'));

      expect(save, send);
    },
  );

  testWidgets(
    'Given Hold to resume all, an ink button with its count of agents after its words, in the light theme, '
    'when it is drawn, '
    'then its count stands in the tint of its words, fainter.',
    (tester) async {
      await tester.pumpWidget(
        onPage(AppTheme.light, [
          Button(
            label: 'Hold to resume all',
            look: ButtonLook.ink,
            detail: '· 16 agents',
            onPressed: () {},
          ),
        ]),
      );

      final count = tester.widget<Text>(find.text('· 16 agents')).style!.color!;
      final words = Palette.light.page;
      expect(
        (tint: count.withValues(alpha: 1), fainter: count.a < words.a),
        (tint: words.withValues(alpha: 1), fainter: true),
      );
    },
  );

  testWidgets(
    'Given Hold to resume all, an ink button, a third of its hold filled, in the light theme, '
    'when it is drawn, '
    "then its fill reads on the ink in its words' tint, and the rest stays ink.",
    (tester) async {
      await tester.pumpWidget(
        onPage(AppTheme.light, [
          Button(
            label: 'Hold to resume all',
            look: ButtonLook.ink,
            fill: 1 / 3,
            onPressed: () {},
          ),
        ]),
      );

      final palette = Palette.light;
      expect(holdGroundOf(tester, buttonSaying('Hold to resume all')), (
        filled: Color.alphaBlend(
          palette.page.withValues(alpha: .22),
          palette.ink,
        ),
        rest: palette.ink,
      ));
    },
  );

  testWidgets(
    "Given the screen's question before Ctrl+C goes to the agent, in the light theme, "
    'when it is drawn, '
    'then its Send stands on the ink with round ends, as Send.',
    (tester) async {
      await tester.pumpWidget(
        onPage(AppTheme.light, [
          SizedBox(width: 600, child: AskCtrlC(onAnswer: (_) {}, height: 40)),
        ]),
      );

      expect(faceOf(tester, buttonSaying('Send')), inkFace(Palette.light));
    },
  );

  // L329: Delete's words take the negative's own ink (design page 59,
  // *Colours on the buttons*).

  testWidgets(
    'Given Delete, a negative button, in the light theme, '
    'when it is drawn, '
    "then its words read at least 4.5:1 on its ground, WCAG's least for text.",
    (tester) async {
      await tester.pumpWidget(
        onPage(AppTheme.light, [
          Button(label: 'Delete', look: ButtonLook.negative, onPressed: () {}),
        ]),
      );

      final face = faceOf(tester, buttonSaying('Delete'));
      expect(contrastOf(face.words!, face.ground!), greaterThanOrEqualTo(4.5));
    },
  );

  testWidgets(
    'Given Delete, a negative button, in the dark theme, '
    'when it is drawn, '
    "then its words read at least 4.5:1 on its ground, WCAG's least for text.",
    (tester) async {
      await tester.pumpWidget(
        onPage(AppTheme.dark, [
          Button(label: 'Delete', look: ButtonLook.negative, onPressed: () {}),
        ]),
      );

      final face = faceOf(tester, buttonSaying('Delete'));
      expect(contrastOf(face.words!, face.ground!), greaterThanOrEqualTo(4.5));
    },
  );

  testWidgets(
    'Given Delete, a negative button, a third of its hold filled, in the light theme, '
    'when it is drawn, '
    "then its fill reads on the negative in its words' tint, and the rest stays the negative.",
    (tester) async {
      await tester.pumpWidget(
        onPage(AppTheme.light, [
          Button(
            label: 'Delete',
            look: ButtonLook.negative,
            fill: 1 / 3,
            onPressed: () {},
          ),
        ]),
      );

      final palette = Palette.light;
      final words = faceOf(tester, buttonSaying('Delete')).words!;
      expect(holdGroundOf(tester, buttonSaying('Delete')), (
        filled: Color.alphaBlend(
          words.withValues(alpha: .22),
          palette.negative,
        ),
        rest: palette.negative,
      ));
    },
  );
}
