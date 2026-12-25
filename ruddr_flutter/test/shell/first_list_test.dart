import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter/widgets.dart' show Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/mac_install.dart';
import 'package:ruddr_flutter/src/shell/rail.dart' show LensTabs, Rail;

import '../support/chat_filter.dart' show listLines;
import '../support/decision_panel.dart' show wordsIn;
import '../support/first_minutes.dart';
import '../support/fixtures.dart' show MadeUp;
import '../support/mac_install.dart' show HeldOffer;
import '../support/server_setup.dart' show FakeServerSetup;
import '../support/wait_faces.dart' show faceRead;
import '../support/wsl_pc.dart';
import 'first_minutes_test.dart' show everyAgentMissing;
import 'server_setup_flow_test.dart' show linuxCarrying;
import 'startup_test.dart' show loseServer;

// The list beside a first start's minutes (startup.md, *The first minutes*;
// L561): before its first server answers there's nothing to read, so it's
// as with no chats, and a later start says it reads them, as ever.

final windows = TargetPlatformVariant.only(TargetPlatform.windows);
final mac = TargetPlatformVariant.only(TargetPlatform.macOS);
final linux = TargetPlatformVariant.only(TargetPlatform.linux);

/// The list with no chats, All and Focus over its words.
const withNone = [
  'All',
  'Focus',
  'No chats yet. The agents you bring in show here, each with the name and '
      'face you gave it.',
];

/// What the rail shows of its chats, from its top: the lenses, its words
/// with none, what Ruddr's face reads in their place, and each chat's row.
List<String> railShows(WidgetTester tester) => [
  ...wordsIn(tester, find.byType(LensTabs)),
  for (final text in tester.widgetList<Text>(
    find.descendant(
      of: find.byType(Rail),
      matching: find.textContaining('No chats yet'),
    ),
  ))
    text.data!,
  ...faceRead(tester, find.byType(Rail)),
  ...listLines(tester),
];

/// What the rail shows in each frame of the next second, a line each time
/// it changes.
Future<List<List<String>>> railThroughASecond(WidgetTester tester) async {
  final shown = [railShows(tester)];
  for (var frame = 0; frame < 60; frame++) {
    await tester.pump(const Duration(microseconds: 16667));
    final now = railShows(tester);
    if (now.join('\n') != shown.last.join('\n')) shown.add(now);
  }
  return shown;
}

void main() {
  group(
    'Given Ruddr opened on a Mac from Downloads, no build of it run here before and no server found,',
    () {
      late FakeBackend backend;

      setUp(() => backend = notAnsweringYet());

      testWidgets('when it offers to install itself for a second, '
          'then the list is as with no chats all along.', (tester) async {
        await startFirst(
          tester,
          backend,
          overrides: [
            noServerFound,
            installOfferProvider.overrideWithValue(HeldOffer()),
          ],
        );
        final shown = await railThroughASecond(tester);

        expect(shown, [withNone]);
      }, variant: mac);
    },
  );

  group(
    'Given Ruddr opened on a Mac from Downloads, a server of its having answered here before and none found,',
    () {
      late FakeBackend backend;

      setUp(() => backend = notAnsweringYet());

      testWidgets(
        'when it offers to install itself for a second, '
        'then the list says it reads your chats, and never that there are none.',
        (tester) async {
          await startFirst(
            tester,
            backend,
            later: true,
            overrides: [
              noServerFound,
              installOfferProvider.overrideWithValue(HeldOffer()),
            ],
          );
          final shown = await railThroughASecond(tester);

          expect(shown, [
            isEmpty,
            ['Reading your chats…'],
          ]);
        },
        variant: mac,
      );
    },
  );

  testWidgets(
    'Given Ruddr opened on a Mac from Downloads, no build of it run here before and a server found, slow to list its chats, '
    'when it offers to install itself for a second, '
    'then the list says it reads your chats, and never that there are none.',
    (tester) async {
      await startFirst(
        tester,
        notAnsweringYet(),
        overrides: [installOfferProvider.overrideWithValue(HeldOffer())],
      );
      final shown = await railThroughASecond(tester);

      expect(shown, [
        isEmpty,
        ['Reading your chats…'],
      ]);
    },
    variant: mac,
  );

  group('Given a PC with no WSL,', () {
    late WslPc pc;

    setUp(() => pc = WslPc(withWsl: false, defaultName: null));

    testWidgets(
      'when Ruddr opens there for the first time and stands a second at Install WSL, '
      'then the list is as with no chats all along.',
      (tester) async {
        await openOn(tester, pc);
        final shown = await railThroughASecond(tester);

        expect(shown, [withNone]);
      },
      variant: windows,
    );

    testWidgets(
      'when Ruddr opens there again, closed the first time at Install WSL, '
      'then the list is as with no chats.',
      (tester) async {
        await openOn(tester, pc);
        await closeOn(tester, pc);

        await openOn(tester, pc, later: true);

        expect(railShows(tester), withNone);
      },
      variant: windows,
    );
  });

  group(
    "Given Linux's first start, no server found, which sets one up that holds no chat,",
    () {
      late FakeBackend backend;
      late FakeServerSetup setup;

      setUp(() {
        backend = notAnsweringYet();
        setup = FakeServerSetup();
      });

      testWidgets('when Setting up Ruddr stands for a second, '
          'then the list is as with no chats all along.', (tester) async {
        await startFirst(
          tester,
          backend,
          overrides: linuxCarrying('b7', setup: setup, found: false),
        );
        final shown = await railThroughASecond(tester);

        expect(shown, [withNone]);
      }, variant: linux);

      testWidgets(
        'when the server answers, hc here and every agent missing, and a second passes, '
        'then the list is as with no chats all along.',
        (tester) async {
          await startFirst(
            tester,
            backend,
            overrides: linuxCarrying('b7', setup: setup, found: false),
          );

          await answerWith(
            tester,
            backend,
            readingWith(missing: everyAgentMissing),
          );
          final shown = await railThroughASecond(tester);

          expect(shown, [withNone]);
        },
        variant: linux,
      );

      testWidgets(
        'when the server reads its machine before it lists its chats, and a second passes, '
        'then the list is as with no chats all along.',
        (tester) async {
          await startFirst(
            tester,
            backend,
            overrides: linuxCarrying('b7', setup: setup, found: false),
          );

          backend.machine = readingWith(missing: everyAgentMissing);
          final shown = await railThroughASecond(tester);

          expect(shown, [withNone]);
        },
        variant: linux,
      );
    },
  );

  testWidgets(
    "Given Linux's first start, no server found, which sets one up that holds Map tiles and Docs pass, "
    'when the server answers, '
    'then the list has both, under the new chat it goes on to, and says no more that there are none.',
    (tester) async {
      final backend = notAnsweringYet(
        chats: [MadeUp.mapTiles, MadeUp.docsPass],
      );
      await startFirst(
        tester,
        backend,
        overrides: linuxCarrying('b7', setup: FakeServerSetup(), found: false),
      );

      await answerWith(tester, backend, readingWith());
      await letItMove(tester);

      expect(railShows(tester), [
        'All',
        'Focus',
        'New chat · atlas',
        'Map tiles · atlas',
        'Docs pass · harbor',
      ]);
    },
    variant: linux,
  );

  group(
    "Given a later start, a server of Ruddr's having answered here before, which holds Map tiles,",
    () {
      late FakeBackend backend;

      setUp(() => backend = notAnsweringYet(chats: [MadeUp.mapTiles]));

      testWidgets(
        'when the server takes a second to answer, '
        'then the list says it reads your chats, and never that there are none.',
        (tester) async {
          await startFirst(tester, backend, later: true);
          final shown = await railThroughASecond(tester);

          expect(shown, [
            isEmpty,
            ['Reading your chats…'],
          ]);
        },
        variant: windows,
      );

      testWidgets(
        "when the server isn't found and stays out of reach for a second, "
        'then the list waits for the server, and never says there are none.',
        (tester) async {
          await startFirst(
            tester,
            backend,
            later: true,
            overrides: [noServerFound],
          );
          await loseServer(tester, backend);
          final shown = await railThroughASecond(tester);

          expect(shown, [
            isEmpty,
            ['Waiting for the server'],
          ]);
        },
        variant: windows,
      );

      testWidgets('when the server answers after a second, '
          'then the list has Map tiles, having never said there are none.', (
        tester,
      ) async {
        await startFirst(tester, backend, later: true);
        final before = await railThroughASecond(tester);

        await answerWith(tester, backend, readingWith());
        final shown = [...before, ...await railThroughASecond(tester)];

        expect(
          (
            saidNone: shown.expand((frame) => frame).contains(withNone.last),
            last: shown.last.join(' · '),
          ),
          (saidNone: false, last: 'All · Focus · Map tiles · atlas'),
        );
      }, variant: windows);
    },
  );
}
