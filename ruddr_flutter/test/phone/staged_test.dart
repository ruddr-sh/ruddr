import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/staged_tab.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../shell/composer_test.dart' show written;
import '../shell/staged_picture_test.dart'
    show attach, gauge, stageFromThePhone, stagedOnServer, waitingInBox;
import '../shell/staged_test.dart'
    show
        codex,
        efforts,
        listIcon,
        listed,
        rowOf,
        searchStaging,
        serverStages,
        stack,
        tabCount;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/images.dart' show GivenImages;
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/pictured_fixtures.dart' show decodePictures;
import '../support/system.dart';

// Staged messages on the phone (design page 22, 6 and 7): a long press on
// Send stages what the box holds, with the phone's short tick, and the same
// tab stands over the box; a tap on it brings the newest back, and a long
// press lists what's staged as the phone's sheet, each row's icons there.

/// The haptic feedback the phone gave, by its kind, as the platform hears
/// it, until the test ends.
List<String> hapticsHeard(WidgetTester tester) {
  final heard = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'HapticFeedback.vibrate') {
      heard.add('${call.arguments}');
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return heard;
}

/// Opens Search on the phone on [backend], its box holding [words].
Future<void> openSearchOnThePhone(
  WidgetTester tester,
  FakeBackend backend, {
  String words = '',
  List<Override> overrides = const [],
}) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend, overrides: overrides);
  await showChat(tester, ChatState.search.id);
  if (words.isNotEmpty) await writeInComposer(tester, words);
  await settle(tester);
}

void main() {
  testWidgets(
    "Given Search open on the phone, its box holding On the picker's card, keep the efforts on one row., "
    'when you long-press Send, '
    "then its words go onto Search's staged list with the phone's short tick, and the box empties.",
    (tester) async {
      final haptics = hapticsHeard(tester);
      final backend = searchStaging();
      await openSearchOnThePhone(tester, backend, words: efforts);

      await tester.longPress(find.byType(SendButton));
      await deliver(tester);

      expect(serverStages(backend), [efforts]);
      expect(haptics, ['HapticFeedbackType.selectionClick']);
      expect(written(tester), '');
    },
  );

  testWidgets(
    'Given Search open on the phone, its box holding gauge.png and no words, '
    'when you long-press Send, '
    "then the server stages it with the phone's short tick, and the box is empty.",
    (tester) async {
      final haptics = hapticsHeard(tester);
      final backend = searchStaging();
      await openSearchOnThePhone(
        tester,
        backend,
        overrides: [
          GivenImages(files: [gauge]).override,
        ],
      );
      await attach(tester);

      await tester.longPress(find.byType(SendButton));
      await deliver(tester);
      await settle(tester);

      expect(stagedOnServer(backend), [('', 'gauge.png')]);
      expect(haptics, ['HapticFeedbackType.selectionClick']);
      expect(waitingInBox(tester), isEmpty);
    },
  );

  group(
    'Given Search open on the phone, gauge.png staged with no words, its box empty, the tab long-pressed,',
    () {
      testWidgets('when it is captured in the light theme, '
          "then the capture is the phone's drawing's size.", (tester) async {
        setSystemBrightness(tester, Brightness.light);
        final backend = searchStaging([efforts]);
        await stageFromThePhone(backend, gauge);
        await openSearchOnThePhone(tester, backend);
        await tester.longPress(stack);
        await settle(tester);
        await decodePictures(tester);

        expect(await captureWindow(tester, 'l664/phone.light'), phoneDrawing);
      });

      testWidgets('when it is captured in the dark theme, '
          "then the capture is the phone's drawing's size.", (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        final backend = searchStaging([efforts]);
        await stageFromThePhone(backend, gauge);
        await openSearchOnThePhone(tester, backend);
        await tester.longPress(stack);
        await settle(tester);
        await decodePictures(tester);

        expect(await captureWindow(tester, 'l664/phone.dark'), phoneDrawing);
      });
    },
  );

  group(
    "Given Search open on the phone, Check that a Codex chat's card shows terra's efforts. staged, then On the picker's card, keep the efforts on one row., its box empty,",
    () {
      testWidgets('when it opens, '
          'then the tab shows 2 over the box.', (tester) async {
        await openSearchOnThePhone(tester, searchStaging([efforts, codex]));

        expect(tabCount(2), findsOneWidget);
      });

      testWidgets('when you tap the tab, '
          'then the newest comes back into the box.', (tester) async {
        await openSearchOnThePhone(tester, searchStaging([efforts, codex]));

        await tester.tap(stack);
        await tester.pump();

        expect(written(tester), efforts);
      });

      testWidgets(
        'when you long-press the tab, '
        "then the phone's sheet lists both, the newest first, each row with its icons.",
        (tester) async {
          await openSearchOnThePhone(tester, searchStaging([efforts, codex]));

          await tester.longPress(stack);
          await settle(tester);

          expect(
            Popover.inSheet(tester.element(find.byType(StagedList))),
            isTrue,
          );
          expect(listed(tester), [efforts, codex]);
          expect(listIcon('Bring it back'), findsNWidgets(2));
          expect(listIcon('Discard it'), findsNWidgets(2));
        },
      );

      testWidgets(
        "when you long-press the tab and tap the second row's discard icon, "
        'then it leaves the sheet and the server.',
        (tester) async {
          final backend = searchStaging([efforts, codex]);
          await openSearchOnThePhone(tester, backend);
          await tester.longPress(stack);
          await settle(tester);

          await tester.tap(listIcon('Discard it').last);
          await deliver(tester);
          await settle(tester);

          expect(listed(tester), [efforts]);
          expect(serverStages(backend), [efforts]);
        },
      );

      testWidgets('when you long-press the tab and tap the second row, '
          'then its words come back into the box, and the sheet goes.', (
        tester,
      ) async {
        await openSearchOnThePhone(tester, searchStaging([efforts, codex]));
        await tester.longPress(stack);
        await settle(tester);

        await tester.tap(rowOf(codex));
        await settle(tester);

        expect(written(tester), codex);
        expect(find.byType(StagedList), findsNothing);
      });
    },
  );

  group(
    "Given Search open on the phone, Check that a Codex chat's card shows terra's efforts. staged, then On the picker's card, keep the efforts on one row., Not now: the picker's notes first in its box,",
    () {
      testWidgets('when it is captured in the light theme, '
          "then the capture is the phone's drawing's size.", (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await openSearchOnThePhone(
          tester,
          searchStaging([efforts, codex]),
          words: "Not now: the picker's notes first",
        );

        expect(
          await captureWindow(tester, 'a104/phone.staged.light'),
          phoneDrawing,
        );
      });

      testWidgets('when it is captured in the dark theme, '
          "then the capture is the phone's drawing's size.", (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await openSearchOnThePhone(
          tester,
          searchStaging([efforts, codex]),
          words: "Not now: the picker's notes first",
        );

        expect(
          await captureWindow(tester, 'a104/phone.staged.dark'),
          phoneDrawing,
        );
      });
    },
  );

  group(
    "Given Search open on the phone, Check that a Codex chat's card shows terra's efforts. staged, then On the picker's card, keep the efforts on one row., the tab long-pressed,",
    () {
      testWidgets('when it is captured in the light theme, '
          "then the capture is the phone's drawing's size.", (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await openSearchOnThePhone(tester, searchStaging([efforts, codex]));
        await tester.longPress(stack);
        await settle(tester);

        expect(
          await captureWindow(tester, 'a104/phone.list.light'),
          phoneDrawing,
        );
      });

      testWidgets('when it is captured in the dark theme, '
          "then the capture is the phone's drawing's size.", (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await openSearchOnThePhone(tester, searchStaging([efforts, codex]));
        await tester.longPress(stack);
        await settle(tester);

        expect(
          await captureWindow(tester, 'a104/phone.list.dark'),
          phoneDrawing,
        );
      });
    },
  );
}
