import 'dart:ui' as ui show Image;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/back_swipe.dart';
import '../support/builds.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/way_back.dart';

// On Android, a swipe back keeps up with your finger (A789): from when it takes
// a screen until that has gone or is back in its place, the screen is one
// picture of itself, and nothing in it is drawn again; at rest it's live. How
// it moves is in ./back_swipe_android_test.dart (A587).

/// The chat's screen, kept out of sight once it has gone.
final _chat = find.byType(ChatScreen, skipOffstage: false);

/// What its agent answers while the finger has the chat.
final _answer = AgentMessage(
  id: 'quay',
  at: DateTime(2026, 11, 6, 14, 31),
  text: 'Quay 4 is free.',
);

/// The window as it's drawn, its pixels one after the other.
Future<Uint8List> _drawn(WidgetTester tester) async {
  final view = tester.binding.renderViews.single;
  final pixels = await tester.runAsync(() async {
    final ui.Image image = await (view.debugLayer! as OffsetLayer).toImage(
      Offset.zero & tester.view.physicalSize,
    );
    final bytes = await image.toByteData();
    image.dispose();
    return bytes!.buffer.asUint8List();
  });
  return pixels!;
}

/// How many views that no picture of a screen can hold are drawn as they are,
/// by the layers the window is drawn in: those that say so themselves, not for
/// one they hold.
int _live(WidgetTester tester) {
  bool holdsOne(Layer layer) {
    if (layer is! ContainerLayer) return false;
    for (var each = layer.firstChild; each != null; each = each.nextSibling) {
      if (!each.supportsRasterization()) return true;
    }
    return false;
  }

  return tester.layers
      .where((layer) => !layer.supportsRasterization() && !holdsOne(layer))
      .length;
}

void main() {
  readsSemantics();

  testWidgets('Given Search open from Home on an Android phone, '
      'when a finger takes it at the edge and has yet to move, '
      'then its picture looks as it did, to the pixel.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.chats));
    await showChat(tester, ChatState.search.id);
    final before = await _drawn(tester);

    await holdBack(tester, left: true, across: 0);

    final after = await _drawn(tester);
    expect(listEquals(after, before), isTrue);
    await letGoToStay(tester);
    await settle(tester);
  });

  group(
    'Given Design pages open from Home on an Android phone, its agent at work,',
    () {
      late FakeBackend backend;

      setUp(() => backend = FakeBackend(chats: ChatState.chats));

      Future<void> start(WidgetTester tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);
      }

      testWidgets(
        'when a finger swipes it on across the screen, its agent answering meanwhile, '
        'then nothing in it is built, laid out or painted again.',
        (tester) async {
          await start(tester);
          await holdBack(tester, left: true, across: .1);

          final work = await workUnder(_chat, () async {
            backend.write(ChatState.designPages.id, [_answer]);
            await goOnBack(tester, left: true, from: .1, to: .33);
          });

          expect(work, (built: 0, made: 0, laidOut: 0, painted: 0));
          await letGoToStay(tester);
          await settle(tester);
        },
      );

      testWidgets('when a finger swipes it back and lets go, '
          'then nothing in it is laid out or painted again as it leaves.', (
        tester,
      ) async {
        await start(tester);
        await holdBack(tester, left: true, across: .33);

        final work = await workUnder(_chat, () async {
          await letGoBack(tester);
          await eachFrame(tester, Motion.full.medium, () => null);
        });

        expect(
          (laidOut: work.laidOut, painted: work.painted),
          (laidOut: 0, painted: 0),
        );
        await settle(tester);
      });

      testWidgets(
        'when its agent answers under the finger, which then goes back to the edge and lets go, '
        "then the answer shows once it's back, and not before.",
        (tester) async {
          await start(tester);
          await holdBack(tester, left: true, across: .33);
          backend.write(ChatState.designPages.id, [_answer]);
          await goOnBack(tester, left: true, from: .33, to: .2);
          final under = find.text(_answer.text).evaluate().length;

          await goOnBack(tester, left: true, from: .2, to: 0);
          await letGoToStay(tester);
          await settle(tester);

          expect(
            (under: under, back: find.text(_answer.text).evaluate().length),
            (under: 0, back: 1),
          );
        },
      );

      testWidgets(
        'when a finger swipes it, goes back to the edge and lets go there, and ← is tapped at once, '
        'then Home shows.',
        (tester) async {
          await start(tester);
          await holdBack(tester, left: true, across: .33);
          await goOnBack(tester, left: true, from: .33, to: 0);

          await letGoToStay(tester);
          await tester.tap(
            find.descendant(of: _chat, matching: findGlyph(Glyphs.back)),
          );
          await letPageSettle(tester);

          expect(phoneShows(tester), 'Home');
        },
      );
    },
  );

  testWidgets(
    "Given a page open in its web view from Design pages' chat on an Android phone, "
    'when a finger swipes it from the edge, '
    'then its web view goes with the finger, live, as no picture can hold it.',
    (tester) async {
      final web = FakePageWeb();
      await startPhoneWithPage(tester, PagesPage.backend(), web);
      await showChat(tester, PagesPage.chat.id);
      await tester.tap(find.text('Open page'));
      await letPageSettle(tester);
      final before = tester.getSize(viewOf(web.shown));

      await holdBack(tester, left: true, across: .33);

      final view = tester.getRect(viewOf(web.shown));
      expect(
        (live: _live(tester), smaller: view.width < before.width),
        (live: 1, smaller: true),
      );
      await letGoToStay(tester);
      await letPageSettle(tester);
    },
  );

  testWidgets(
    "Given a Markdown page, which the app draws itself, open from Design pages' chat on an Android phone, "
    'when a finger swipes it from the edge, '
    'then nothing in it has to stay live.',
    (tester) async {
      await startPhoneWithPage(tester, MarkdownPage.backend(), FakePageWeb());
      await showChat(tester, PagesPage.chat.id);
      await tester.tap(find.text('Open page'));
      await letPageSettle(tester);
      final shows = find
          .textContaining('The card opens the decision', findRichText: true)
          .evaluate()
          .length;

      await holdBack(tester, left: true, across: .33);

      expect((shows: shows, live: _live(tester)), (shows: 1, live: 0));
      await letGoToStay(tester);
      await letPageSettle(tester);
    },
  );
}
