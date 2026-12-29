import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/pictures.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/shell/composer_images.dart' show ImageChip;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/kept_sends.dart' show keptAfter;
import 'package:ruddr_flutter/src/shell/message_images.dart';
import 'package:ruddr_flutter/src/shell/not_sent_line.dart' show OnItsWayLine;
import 'package:ruddr_flutter/src/shell/sent_once.dart' show sendsAgainProvider;

import '../support/app.dart';
import '../support/begun.dart';
import '../support/cut_off.dart';
import '../support/handed_view.dart' show closeRuddr;
import '../support/images.dart';
import '../support/motion.dart';
import '../support/picture_server.dart';
import 'begun_with_no_connection_test.dart' show atRest, openSearchOn;
import 'brought_in_history_test.dart' show openRetryFix, transcriptLine;
import 'your_turns_test.dart' show bubbleOf;

// A picture crosses your connection once (A585), as the window shows it: one
// the server never takes stands dimmed in its box, its clip saying why, one
// sent before it's all up stands on its way, those after it waiting behind
// it, and one you open whole grows from the small one in its bubble.

/// The belt's photo, and as the server draws it for a bubble.
final belt = searchScreen(width: 1200, height: 900);
final beltDrawn = searchScreen(width: 600, height: 450);

/// The pictures waiting in the composer, and whether its clip says [words].
({int pictures, bool says}) inTheBox(String words) => (
  pictures: find.byType(ImageChip).evaluate().length,
  says: find.text(words).evaluate().isNotEmpty,
);

/// What the clip says of the picture that isn't one.
const noPicture = "The image couldn't be attached: it isn't a picture";

/// How opaque the picture waiting in the composer is drawn.
double chipShows(WidgetTester tester) =>
    drawnOpacityOf(tester, imageOf(belt, within: find.byType(ImageChip)));

/// Cancel under your message on its way that carries a photo.
final cancelOfThePhoto = find.descendant(
  of: find.byWidgetPredicate(
    (widget) =>
        widget is OnItsWayLine &&
        (widget.message.ownImages?.isNotEmpty ?? false),
  ),
  matching: find.text('Cancel'),
);

/// How opaque the picture opened whole draws [bytes]; null where it doesn't.
double? wholeDraws(WidgetTester tester, Uint8List bytes) {
  final drawn = imageOf(bytes, within: find.byType(WholeImage));
  return drawn.evaluate().isEmpty ? null : opacityOf(tester, drawn);
}

void main() {
  group(
    "Given Search over a server that never takes the picture on the clipboard, since it isn't one,",
    () {
      late CutOff backend;
      late Device desktop;

      setUp(() {
        backend = atRest()..boxDrafts.neverTakes = "it isn't a picture";
        desktop = Device();
      });

      Future<void> open(WidgetTester tester) => openSearchOn(
        tester,
        backend,
        desktop,
        given: GivenImages(clipboard: belt),
      );

      testWidgets('when you paste it, '
          'then it stands in the box, whose clip says why it does not go.', (
        tester,
      ) async {
        await open(tester);

        await tester.tap(composerField);
        await pasteWithCtrlV(tester);
        await settle(tester);

        expect(inTheBox(noPicture), (pictures: 1, says: true));
      });

      testWidgets('when you paste it, the server refuses it and its dim plays, '
          'then its picture is dimming midway, and stands dimmed at the end.', (
        tester,
      ) async {
        final said = Completer<void>();
        backend.boxDrafts.putUpsWait.add(said.future);
        await open(tester);
        await tester.tap(composerField);
        await pasteWithCtrlV(tester);
        await settle(tester);
        final before = chipShows(tester);

        said.complete();
        await tester.pump();
        await tester.pump();
        await tester.pump(midMotion);
        final midway = chipShows(tester);
        await settle(tester);
        final after = chipShows(tester);

        expect(
          (
            before: before,
            dimming: midway < before && midway > after,
            dimmed: after < before,
          ),
          (before: 1.0, dimming: true, dimmed: true),
        );
      });

      testWidgets('when you paste it and take it out, '
          'then nothing says why any more.', (tester) async {
        final semantics = tester.ensureSemantics();
        await open(tester);

        await tester.tap(composerField);
        await pasteWithCtrlV(tester);
        await settle(tester);
        await tester.tap(find.bySemanticsLabel('Remove image 1'));
        await settle(tester);

        expect(inTheBox(noPicture), (pictures: 0, says: false));
        semantics.dispose();
      });

      testWidgets(
        'when you paste it, write after it, quit Ruddr and open Search again, '
        'then it stands there with why, and was asked for once.',
        (tester) async {
          await open(tester);

          await tester.tap(composerField);
          await pasteWithCtrlV(tester);
          await tester.pump(draftPause);
          await tester.pump(keptAfter);
          await typeInComposer(tester, 'The belt.');
          await tester.pump(draftPause);
          await tester.pump(keptAfter);
          await closeRuddr(tester);
          await open(tester);
          await settle(tester);

          expect(
            (inTheBox(noPicture), backend.boxDrafts.askedToTake),
            ((pictures: 1, says: true), 1),
          );
        },
      );
    },
  );

  testWidgets(
    "Given the belt's photo on its way up from Retry fix's box, "
    'when you send it, '
    'then your bubble shows it, and its agent gets it only once it is all up.',
    (tester) async {
      final there = Completer<void>();
      final server = PictureServer()..upsWait.add(there.future);
      await openRetryFix(
        tester,
        server,
        createdAt: DateTime.utc(2026, 11, 6, 13),
        overrides: [GivenImages(clipboard: belt).override],
      );
      await tester.tap(composerField);
      await pasteWithCtrlV(tester);
      await tester.pump(draftPause);

      await ctrlEnter(tester);
      await settle(tester);
      final onItsWay = (
        shown: imageOf(
          belt,
          within: find.byType(MessageShot),
        ).evaluate().length,
        got: server.got.length,
      );
      there.complete();
      await deliver(tester);
      await settle(tester);

      expect(
        [onItsWay, server.got.single.pictures, server.up],
        [
          (shown: 1, got: 0),
          [belt],
          belt.length,
        ],
      );
    },
  );

  testWidgets("Given the belt's photo sent in Retry fix, still on its way up, "
      'when you send And the dial. after it, and the photo gets there, '
      'then its agent gets them in the order you wrote them.', (tester) async {
    final there = Completer<void>();
    final server = PictureServer()..upsWait.add(there.future);
    await openRetryFix(
      tester,
      server,
      createdAt: DateTime.utc(2026, 11, 6, 13),
      overrides: [GivenImages(clipboard: belt).override],
    );
    await tester.tap(composerField);
    await pasteWithCtrlV(tester);
    await ctrlEnter(tester);
    await tester.pump();

    await sendFromComposer(tester, 'And the dial.');
    await settle(tester);
    there.complete();
    await deliver(tester);
    await settle(tester);

    expect(
      [for (final each in server.got) (each.text, each.pictures.length)],
      // A picture alone goes with no words.
      [('', 1), ('And the dial.', 0)],
    );
  });

  group(
    "Given the belt's photo sent in Retry fix, still on its way up, and And the dial. sent after it,",
    () {
      late Completer<void> there;
      late PictureServer server;

      setUp(() {
        there = Completer<void>();
        server = PictureServer()..upsWait.add(there.future);
      });

      Future<void> sendBoth(WidgetTester tester) async {
        await openRetryFix(
          tester,
          server,
          createdAt: DateTime.utc(2026, 11, 6, 13),
          overrides: [
            GivenImages(clipboard: belt).override,
            sendsAgainProvider.overrideWithValue(true),
          ],
        );
        await tester.tap(composerField);
        await pasteWithCtrlV(tester);
        await ctrlEnter(tester);
        await tester.pump();
        await sendFromComposer(tester, 'And the dial.');
        await settle(tester);
      }

      testWidgets('when a second passes, '
          'then both say that they are on their way.', (tester) async {
        await sendBoth(tester);

        await tester.pump(keptAfter);
        await settle(tester);

        expect(linesSaying('On its way · '), 2);
      });

      testWidgets('when you cancel the photo, and it gets there all the same, '
          'then the dial alone went, and the photo is back in the box.', (
        tester,
      ) async {
        await sendBoth(tester);
        await tester.pump(keptAfter);
        await settle(tester);

        await tester.tap(cancelOfThePhoto);
        await settle(tester);
        there.complete();
        await deliver(tester);
        await settle(tester);

        expect(
          [
            [for (final each in server.got) each.text],
            find.byType(ImageChip).evaluate().length,
          ],
          [
            ['And the dial.'],
            1,
          ],
        );
      });
    },
  );

  group(
    "Given Retry fix with your message The belt., sent from your phone with its photo,",
    () {
      late PictureServer server;

      setUp(() {
        final key = pictureKey(belt);
        server = PictureServer()
          ..drawn = beltDrawn
          ..kept[key] = belt
          ..pages[(1, null)] = wire.ChatPage(
            items: [
              transcriptLine(
                'belt',
                wire.ChatItemKind.userText,
                DateTime.utc(2026, 11, 6, 14),
                'The belt.',
              ).copyWith(images: ['20261106T140000.000Z-k$key-belt.png']),
            ],
          );
      });

      testWidgets(
        'when the chat opens, '
        'then its bubble shows the small one, and nothing larger came down.',
        (tester) async {
          await openRetryFix(
            tester,
            server,
            createdAt: DateTime.utc(2026, 11, 6, 13),
          );

          expect(
            (
              imageOf(
                beltDrawn,
                within: bubbleOf('The belt.'),
              ).evaluate().length,
              server.down,
            ),
            (1, beltDrawn.length),
          );
        },
      );

      testWidgets('when you open the picture whole and half a fade passes, '
          'then the whole one is fading in over the small one, which stands.', (
        tester,
      ) async {
        await openRetryFix(
          tester,
          server,
          createdAt: DateTime.utc(2026, 11, 6, 13),
        );

        await tester.tap(imageOf(beltDrawn));
        await tester.pump();
        await tester.pump();
        await tester.pump();
        await tester.pump(midMotion);
        final small = wholeDraws(tester, beltDrawn);
        final midway = wholeDraws(tester, belt) ?? 0;
        await tester.pump(motionLimit);

        expect(
          (
            small: small,
            fading: midway > 0 && midway < 1,
            whole: wholeDraws(tester, belt),
          ),
          (small: 1.0, fading: true, whole: 1.0),
        );
      });
    },
  );
}
