import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/held_words.dart';
import '../support/semantics.dart' show readsSemantics;
import '../support/system.dart';

// The menu over the words you hold on the phone wears what the app's own
// menus wear, and is never drawn on the colour that it stands on (L744): in
// dark its shadow doesn't show. An iPhone's is in held_menu_iphone_test.dart,
// since the app's theme takes its platform once a run.

void main() {
  // The way to the note's sheet reads its list's nodes.
  readsSemantics();

  testWidgets(
    "Given an agent's message in a chat on the phone, in the dark theme, "
    'when you hold words in it, '
    "then their menu stands on a menu's own ground, never the page's.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);

      await holdInMessage(tester);

      final ground = await menuGround(tester);
      expect(
        (ground: ground, page: ground == Palette.dark.page),
        (ground: Palette.dark.surface, page: false),
      );
    },
  );

  testWidgets(
    "Given your note open in its page's sheet on the phone, in the dark theme, "
    'when you hold a word in it, '
    "then its menu stands on the raised ground, never the sheet's.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);

      await holdInSheet(tester);

      final ground = await menuGround(tester);
      expect(
        (ground: ground, sheet: ground == Palette.dark.surface),
        (ground: Palette.dark.hoverRaised, sheet: false),
      );
    },
  );

  testWidgets(
    "Given a chat's box with words in it on the phone, in the dark theme, "
    'when you hold one of them, '
    "then its menu stands on a menu's own ground, never the box's nor the page's.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);

      await holdInBox(tester);

      final ground = await menuGround(tester);
      expect(
        (
          ground: ground,
          box: ground == Palette.dark.well,
          page: ground == Palette.dark.page,
        ),
        (ground: Palette.dark.surface, box: false, page: false),
      );
    },
  );

  testWidgets(
    "Given an agent's message in a chat on the phone, in the light theme, "
    'when you hold words in it, '
    "then their menu stands on a menu's own ground, as the app's own menus do.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);

      await holdInMessage(tester);

      expect(await menuGround(tester), Palette.light.surface);
    },
  );
}
