import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/boxes_on_phone.dart';
import '../support/images.dart';
import '../support/motion.dart';
import '../support/selection.dart';
import '../support/semantics.dart';

// Paste in a box's own menu takes a picture on the phone, as Ctrl+V does on
// the desktop (A644): a screenshot's own Copy is all it takes, in every kind
// of box that takes pictures. The desktop's is in
// shell/paste_from_menu_test.dart.

/// A screenshot of Search's empty state.
final screen = searchScreen();

/// Holds [field] until its menu shows.
Future<void> holdBox(WidgetTester tester, Finder field) async {
  final touch = await longPressAt(tester, tester.getCenter(field));
  await touch.up();
  await settle(tester);
}

/// Holds [field] and taps Paste in its menu.
Future<void> pasteFromMenu(WidgetTester tester, Finder field) async {
  await holdBox(tester, field);
  await tester.tap(inMenu('Paste'));
  await settle(tester);
}

void main() {
  readsSemantics();

  const phones = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.iOS,
  });

  testWidgets('Given a chat open on the phone and a screenshot copied, '
      'when you hold its box, '
      'then its menu offers Paste, and nothing of the screenshot is read.', (
    tester,
  ) async {
    final reads = putOnClipboard(image: screen);
    final box = await openChatBox(tester);

    await holdBox(tester, box.field);

    expect(toolbarLabels(tester), ['Paste']);
    expect(reads, isEmpty);
  }, variant: phones);

  testWidgets('Given a chat open on the phone and nothing copied, '
      'when you hold its box, '
      'then its menu offers no Paste.', (tester) async {
    putOnClipboard();
    final box = await openChatBox(tester);

    await holdBox(tester, box.field);

    expect(inMenu('Paste'), findsNothing);
  }, variant: phones);

  testWidgets("Given a chat open on the phone and a screenshot copied, "
      'when you hold its box and tap Paste, '
      'then the screenshot waits in it.', (tester) async {
    putOnClipboard(image: screen);
    final box = await openChatBox(tester);

    await pasteFromMenu(tester, box.field);

    expect([for (final image in imagesHeld(tester)) image.bytes], [screen]);
  }, variant: phones);

  testWidgets(
    "Given a new chat's box open on the phone and a screenshot copied, "
    'when you hold its box and tap Paste, '
    'then the screenshot waits in it.',
    (tester) async {
      putOnClipboard(image: screen);
      final box = await openNewChatBox(tester);

      await pasteFromMenu(tester, box.field);

      expect([for (final image in imagesHeld(tester)) image.bytes], [screen]);
    },
    variant: phones,
  );

  testWidgets(
    "Given a thread's card open on the phone and a screenshot copied, "
    'when you hold its box and tap Paste, '
    'then the screenshot waits in it.',
    (tester) async {
      putOnClipboard(image: screen);
      final box = await openThreadCard(tester);

      await pasteFromMenu(tester, box.field);

      expect([for (final image in imagesHeld(tester)) image.bytes], [screen]);
    },
    variant: phones,
  );

  testWidgets(
    "Given Start a thread's box open on the phone and a screenshot copied, "
    'when you hold its box and tap Paste, '
    'then the screenshot waits in it.',
    (tester) async {
      putOnClipboard(image: screen);
      final box = await openStartThread(tester);

      await pasteFromMenu(tester, box.field);

      expect([for (final image in imagesHeld(tester)) image.bytes], [screen]);
    },
    variant: phones,
  );

  testWidgets("Given a decision open on the phone and a screenshot copied, "
      'when you hold its box and tap Paste, '
      'then the screenshot waits in it.', (tester) async {
    putOnClipboard(image: screen);
    final box = await openDecision(tester);

    await pasteFromMenu(tester, box.field);

    expect([for (final image in imagesHeld(tester)) image.bytes], [screen]);
  }, variant: phones);

  testWidgets(
    "Given a new note on a page open on the phone and a screenshot copied, "
    'when you hold its box and tap Paste, '
    'then the screenshot waits in it.',
    (tester) async {
      putOnClipboard(image: screen);
      final box = await openPageNote(tester);

      await pasteFromMenu(tester, box.field);

      expect([for (final image in imagesHeld(tester)) image.bytes], [screen]);
    },
    variant: phones,
  );

  testWidgets(
    "Given a page's thread open on the phone and a screenshot copied, "
    'when you hold its box and tap Paste, '
    'then the screenshot waits in it.',
    (tester) async {
      putOnClipboard(image: screen);
      final box = await openPageThread(tester);

      await pasteFromMenu(tester, box.field);

      expect([for (final image in imagesHeld(tester)) image.bytes], [screen]);
    },
    variant: phones,
  );

  testWidgets(
    "Given a file's thread open on the phone and a screenshot copied, "
    'when you hold its box and tap Paste, '
    'then the screenshot waits in it.',
    (tester) async {
      putOnClipboard(image: screen);
      final box = await openFileThread(tester);

      await pasteFromMenu(tester, box.field);

      expect([for (final image in imagesHeld(tester)) image.bytes], [screen]);
    },
    variant: phones,
  );

  testWidgets(
    "Given a review's thread open on the phone and a screenshot copied, "
    'when you hold its box and tap Paste, '
    'then the screenshot waits in it.',
    (tester) async {
      putOnClipboard(image: screen);
      final box = await openReviewThread(tester);

      await pasteFromMenu(tester, box.field);

      expect([for (final image in imagesHeld(tester)) image.bytes], [screen]);
    },
    variant: phones,
  );

  testWidgets(
    "Given a review's new note open on the phone and a screenshot copied, "
    'when you hold its box and tap Paste, '
    'then the screenshot waits in it.',
    (tester) async {
      putOnClipboard(image: screen);
      final box = await openReviewNote(tester);

      await pasteFromMenu(tester, box.field);

      expect([for (final image in imagesHeld(tester)) image.bytes], [screen]);
    },
    variant: phones,
  );

  testWidgets(
    "Given a review's summary open on the phone, whose box takes no pictures, and a screenshot copied, "
    'when you hold its box, '
    'then its menu offers no Paste.',
    (tester) async {
      putOnClipboard(image: screen);
      final box = await openSummary(tester);

      await holdBox(tester, box.field);

      expect(inMenu('Paste'), findsNothing);
    },
    variant: phones,
  );
}
