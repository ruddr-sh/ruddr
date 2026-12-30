import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../phone/box_grows_test.dart' show openN4;
import '../phone/page_notes_test.dart' show inSheet;
import '../phone/thread_words_test.dart' show longPressWords;
import '../shell/page_one_margin_test.dart' show marginBackend;
import '../shell/thread_words_test.dart' show levels, onItMessage;
import 'captures.dart';
import 'app.dart';
import 'motion.dart';
import 'page_fixtures.dart';
import 'selection.dart';
import 'thread_fixtures.dart';
import 'threads.dart';

// The menu over the words you hold on the phone, over what they stand on
// (L744).

/// Holds words of an agent's message in Design pages' chat on the phone.
Future<void> holdInMessage(WidgetTester tester) async {
  await startThreadedPhone(tester, Threaded.backend());
  await longPressWords(tester, onItMessage, levels);
}

/// Holds the first word of your note n4 in its page's sheet on the phone.
Future<void> holdInSheet(WidgetTester tester) async {
  await openN4(tester, marginBackend());
  final words = inSheet(
    find.text(PagesPage.n4.words!, findRichText: true),
  ).first;
  final touch = await longPressAt(
    tester,
    tester.getRect(words).topLeft + const Offset(8, 8),
  );
  await touch.up();
  await settle(tester);
}

/// Writes in Design pages' box on the phone, and holds a word of it.
Future<void> holdInBox(WidgetTester tester) async {
  await startThreadedPhone(tester, Threaded.backend());
  await writeInComposer(tester, 'Compare the sketch');
  await longPressWordIn(tester, composerField, 'sketch');
}

/// The colour the menu over the words held is drawn on, beside its first
/// item: Copy or Cut, or Paste where an iPhone holds a place in a box.
Future<Color> menuGround(WidgetTester tester) async {
  final item = tester.getRect(
    find.descendant(of: heldMenu, matching: find.byType(Text)).first,
  );
  final window = await paintWindow(tester);
  return window.at(item.centerLeft - const Offset(4, 0));
}
