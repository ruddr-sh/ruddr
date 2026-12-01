import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart'
    show AgentAvatar, NewChatCard;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/new_chat_face.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/captures.dart' show paintWindow;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import '../support/threads.dart' show restOn;
import 'new_chat_test.dart' show SlowStarts, rowOf;

// Another face for a new chat (design page 40, the polish page's 6;
// polish.md, *6*; A177; A140's ruling): until its first message goes, ↻ on
// its avatar's corner, which shows as the pointer rests on the avatar,
// draws it another face; the avatar itself opens its card, as a running
// chat's does (picker.md, *It lives with the agent*).

/// The new chat's avatar in its header.
final headerFace = find.descendant(
  of: find.byType(ChatArea),
  matching: find.byType(NewChatFace),
);

/// The faces [finder] draws, by their seeds, in order.
List<String> seedsIn(WidgetTester tester, Finder finder) => [
  for (final avatar in tester.widgetList<Avatar>(
    find.descendant(of: finder, matching: find.byType(Avatar)),
  ))
    avatar.seed,
];

/// The started chat's avatar in its header.
final startedFace = find.descendant(
  of: find.byType(ChatArea),
  matching: find.byType(AgentAvatar),
);

/// The ↻ on the new chat's avatar in its header.
final spinOnFace = find.descendant(
  of: headerFace,
  matching: findGlyph(Glyphs.spin),
);

/// How much of the ↻ on the new chat's avatar shows, from 0 to 1.
double spinShown(WidgetTester tester) => tester
    .widget<Opacity>(
      find.ancestor(of: spinOnFace, matching: find.byType(Opacity)).first,
    )
    .opacity;

/// Rests the mouse on the new chat's avatar until ↻ shows on its corner,
/// then clicks ↻ with it.
Future<void> clickAnotherFace(WidgetTester tester) async {
  await settle(tester);
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: tester.getCenter(headerFace));
  await tester.pump();
  await tester.pump(motionLimit);
  final spin = tester.getCenter(spinOnFace);
  await mouse.moveTo(spin);
  await tester.pump();
  await mouse.down(spin);
  await mouse.up();
  await mouse.removePointer();
}

/// Opens Search, then a new chat with +, on [backend], drawing new faces
/// from [seeds] in turn.
Future<void> openNewChat(
  WidgetTester tester,
  FakeBackend backend, {
  required List<String> seeds,
}) async {
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    seeds: seedsInTurn(seeds),
  );
  await showChat(tester, ChatState.search.id);
  await tapPlus(tester);
  await settle(tester);
}

void main() {
  group(
    'Given Search open, and a new chat opened with +, its face drawn from the seed "as56", then "b7k2" and "c3m9" drawn next,',
    () {
      late FakeBackend backend;

      setUp(() => backend = FakeBackend(chats: ChatState.atRest));

      testWidgets('when the pointer rests on its avatar, '
          'then ↻ shows whole on its corner.', (tester) async {
        await openNewChat(tester, backend, seeds: ['as56', 'b7k2', 'c3m9']);

        await restOn(tester, headerFace);

        expect(spinShown(tester), 1);
      });

      testWidgets('when the pointer rests on ↻ on its avatar\'s corner, '
          'then its tip says "Another face".', (tester) async {
        await openNewChat(tester, backend, seeds: ['as56', 'b7k2', 'c3m9']);
        final mouse = await restOn(tester, headerFace);

        await mouse.moveTo(tester.getCenter(spinOnFace));
        await tester.pump();
        await tester.pump(Motion.cardRest);
        await tester.pump(motionLimit);

        expect(find.text('Another face'), findsOneWidget);
      });

      testWidgets('when its avatar is clicked, '
          'then its card opens, its face still drawn from the seed "as56".', (
        tester,
      ) async {
        await openNewChat(tester, backend, seeds: ['as56', 'b7k2', 'c3m9']);

        await tester.tap(headerFace);
        await settle(tester);

        expect(find.byType(NewChatCard), findsOneWidget);
        expect(seedsIn(tester, headerFace), ['as56']);
      });

      testWidgets('when the pointer comes onto its avatar, '
          'then ↻ fades in on its corner.', (tester) async {
        await openNewChat(tester, backend, seeds: ['as56', 'b7k2', 'c3m9']);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(location: Offset.zero);

        await mouse.moveTo(tester.getCenter(headerFace));
        await tester.pump();
        await tester.pump(midMotion);

        expect(spinShown(tester), inExclusiveRange(0, 1));
      });

      testWidgets('when ↻ on its avatar\'s corner is clicked, '
          'then its face is drawn from the seed "b7k2".', (tester) async {
        await openNewChat(tester, backend, seeds: ['as56', 'b7k2', 'c3m9']);

        await clickAnotherFace(tester);
        await settle(tester);

        expect(seedsIn(tester, headerFace), ['b7k2']);
      });

      testWidgets(
        "when ↻ on its avatar's corner is clicked, "
        'then its face from the seed "as56" fades out as the one from "b7k2" fades in.',
        (tester) async {
          await openNewChat(tester, backend, seeds: ['as56', 'b7k2', 'c3m9']);

          await clickAnotherFace(tester);
          await tester.pump();
          await tester.pump(midMotion);

          final faces = find.descendant(
            of: headerFace,
            matching: find.byType(Avatar),
          );
          expect(
            [
              seedsIn(tester, headerFace),
              opacityOf(tester, faces.first),
              opacityOf(tester, faces.last),
            ],
            [
              ['as56', 'b7k2'],
              inExclusiveRange(0, 1),
              inExclusiveRange(0, 1),
            ],
          );
        },
      );

      testWidgets('when ↻ on its avatar\'s corner is clicked twice, '
          'then its face is drawn from the seed "c3m9".', (tester) async {
        await openNewChat(tester, backend, seeds: ['as56', 'b7k2', 'c3m9']);

        await clickAnotherFace(tester);
        await settle(tester);
        await clickAnotherFace(tester);
        await settle(tester);

        expect(seedsIn(tester, headerFace), ['c3m9']);
      });

      testWidgets(
        "when ↻ on its avatar's corner is clicked, "
        'then in the next frame its row in the list fades from its face from the seed "as56" to the one from "b7k2".',
        (tester) async {
          await openNewChat(tester, backend, seeds: ['as56', 'b7k2', 'c3m9']);

          await clickAnotherFace(tester);
          await tester.pump();

          expect(seedsIn(tester, rowOf('New chat · Larch')), ['as56', 'b7k2']);
        },
      );

      testWidgets(
        "when ↻ on its avatar's corner is clicked and its first message sent, "
        'then its agent starts with the seed "b7k2".',
        (tester) async {
          await openNewChat(tester, backend, seeds: ['as56', 'b7k2', 'c3m9']);
          await clickAnotherFace(tester);
          await settle(tester);

          await sendFromComposer(tester, 'Next: the empty state for Search.');
          await tester.pump();

          expect(backend.launched.single.$4, 'b7k2');
        },
      );
    },
  );

  group(
    'Given Search open, and a new chat opened with +, its face drawn from the seed "as56", then "b7k2" and "c3m9" drawn next, its first message sent while its agent starts slowly,',
    () {
      testWidgets('when the pointer rests on its avatar, '
          'then no ↻ shows on its corner.', (tester) async {
        final backend = SlowStarts(chats: ChatState.atRest);
        await openNewChat(tester, backend, seeds: ['as56', 'b7k2', 'c3m9']);
        await sendFromComposer(tester, 'Next: the empty state for Search.');
        await tester.pump();

        await restOn(tester, headerFace);

        expect(spinOnFace, findsNothing);
      });

      testWidgets('when its avatar is clicked, '
          'then its face is still drawn from the seed "as56".', (tester) async {
        final backend = SlowStarts(chats: ChatState.atRest);
        await openNewChat(tester, backend, seeds: ['as56', 'b7k2', 'c3m9']);
        await sendFromComposer(tester, 'Next: the empty state for Search.');
        await tester.pump();

        await tester.tap(headerFace);
        await settle(tester);

        expect(seedsIn(tester, headerFace), ['as56']);
      });

      testWidgets(
        'when its avatar is clicked, and then its agent starts, '
        'then its agent started with the seed "as56", and its face is drawn from it.',
        (tester) async {
          final backend = SlowStarts(chats: ChatState.atRest);
          await openNewChat(tester, backend, seeds: ['as56', 'b7k2', 'c3m9']);
          await sendFromComposer(tester, 'Next: the empty state for Search.');
          await tester.pump();

          await tester.tap(headerFace);
          await settle(tester);
          backend.letThrough();
          await settle(tester);

          expect(
            [backend.launched.single.$4, seedsIn(tester, startedFace)],
            [
              'as56',
              ['as56'],
            ],
          );
        },
      );

      testWidgets('when its agent starts, and the pointer rests on its avatar, '
          "then no ↻ shows in the chat's header.", (tester) async {
        final backend = SlowStarts(chats: ChatState.atRest);
        await openNewChat(tester, backend, seeds: ['as56', 'b7k2', 'c3m9']);
        await sendFromComposer(tester, 'Next: the empty state for Search.');
        await tester.pump();

        backend.letThrough();
        await settle(tester);
        await restOn(tester, startedFace);

        expect(
          find.descendant(
            of: find.byType(ChatArea),
            matching: findGlyph(Glyphs.spin),
          ),
          findsNothing,
        );
      });
    },
  );

  testWidgets(
    'Given the dark theme, Search open, and a new chat opened with +, its face drawn from the seed "as56", '
    'when the pointer rests on its avatar, '
    'then its face stays as bright, with no ↻ over it.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openNewChat(
        tester,
        FakeBackend(chats: ChatState.atRest),
        seeds: ['as56', 'b7k2'],
      );
      final avatar = tester.getRect(headerFace);
      // On its face, clear of ↻ on its corner.
      final cheek = Offset(avatar.center.dx, avatar.top + avatar.height / 6);
      final atRest = (await paintWindow(tester)).at(cheek);

      await restOn(tester, headerFace);
      final onHover = (await paintWindow(tester)).at(cheek);

      expect(onHover, atRest);
    },
  );

  testWidgets(
    'Given reduced motion, Search open, and a new chat opened with +, its face drawn from the seed "as56", then "b7k2" drawn next, and then motion turned back on, '
    "when ↻ on its avatar's corner is clicked, "
    'then midway its face from "as56" fades out as the one from "b7k2" fades in, in its header and in its row in the list.',
    (tester) async {
      setReducedMotion(tester);
      await openNewChat(
        tester,
        FakeBackend(chats: ChatState.atRest),
        seeds: ['as56', 'b7k2'],
      );
      setMotionBackOn(tester);
      await settle(tester);

      await clickAnotherFace(tester);
      await tester.pump();
      await tester.pump(midMotion);

      final header = find.descendant(
        of: headerFace,
        matching: find.byType(Avatar),
      );
      final row = find.descendant(
        of: rowOf('New chat · Larch'),
        matching: find.byType(Avatar),
      );
      expect(
        [
          seedsIn(tester, headerFace),
          opacityOf(tester, header.first),
          seedsIn(tester, rowOf('New chat · Larch')),
          opacityOf(tester, row.first),
        ],
        [
          ['as56', 'b7k2'],
          inExclusiveRange(0, 1),
          ['as56', 'b7k2'],
          inExclusiveRange(0, 1),
        ],
      );
    },
  );

  testWidgets(
    'Given Search open, and a new chat opened with +, its face drawn from the seed "as56", then "b7k2" drawn next, and then reduced motion turned on, '
    "when ↻ on its avatar's corner is clicked, "
    'then in the next frame only its face from "b7k2" shows, in its header and in its row in the list.',
    (tester) async {
      await openNewChat(
        tester,
        FakeBackend(chats: ChatState.atRest),
        seeds: ['as56', 'b7k2'],
      );
      setReducedMotion(tester);
      await settle(tester);

      await clickAnotherFace(tester);
      await tester.pump();

      expect(
        [
          seedsIn(tester, headerFace),
          seedsIn(tester, rowOf('New chat · Larch')),
        ],
        [
          ['b7k2'],
          ['b7k2'],
        ],
      );
    },
  );
}
