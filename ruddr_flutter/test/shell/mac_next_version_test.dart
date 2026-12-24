import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/handed_view.dart';
import 'package:ruddr_flutter/src/shell/mac_next_version.dart';
import 'package:ruddr_flutter/src/shell/reopen.dart';
import 'package:ruddr_flutter/src/shell/whats_new.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/fixtures.dart';
import '../support/handed_view.dart' show FakeHandedView, letItRest;
import '../support/motion.dart';
import '../support/sparkle.dart';
import '../support/threads.dart' show restOn;

// Ruddr's next versions on a Mac (A409; platform.md, *How people get it*):
// "Each downloads by itself, then Reopen turns gold, as on Windows today. On
// a Mac, Sparkle does the work behind it."

/// A Mac's window.
final mac = TargetPlatformVariant.only(TargetPlatform.macOS);

/// Finds Reopen, which shows only while it's gold.
final reopen = find.byType(ReopenButton);

/// Ruddr 1.1.0, down and checked, whose release says it brings [lines].
WaitingVersion ruddr110({List<String> lines = const []}) => (
  number: '2480',
  version: '1.1.0',
  brings: jsonEncode({
    'version': '1.1.0',
    'build': 'b2480',
    'buildNumber': 2480,
    'changes': [
      for (final (index, line) in lines.indexed)
        {
          'file': '1.1.0-$index.md',
          'type': 'feat',
          'text': line,
          'version': '1.1.0',
        },
    ],
  }),
);

/// Starts the window of a build in a Mac's Applications folder, which has
/// Sparkle look from now on, and lets it rest.
Future<void> startInApplications(
  WidgetTester tester, {
  FakeFrame? frame,
  FakeHandedView? handed,
}) async {
  final install = SparkleInstall();
  await install.lookFromNow();
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: FakeBackend(chats: ChatState.atRest),
    frame: frame ?? FakeFrame(),
    overrides: [
      ownBuildProvider.overrideWithValue('b2431'),
      handedViewProvider.overrideWithValue(handed),
      installProvider.overrideWithValue(install),
    ],
  );
  await settle(tester);
}

void main() {
  group('Given Ruddr in Applications, with no newer version out,', () {
    late FakeSparkle sparkle;

    setUp(() {
      sparkle = FakeSparkle(
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger,
      );
    });

    testWidgets('when it starts, '
        'then Sparkle is asked to look once, and no Reopen shows.', (
      tester,
    ) async {
      await startInApplications(tester);

      expect(sparkle.looks, 1);
      expect(reopen, findsNothing);
    }, variant: mac);

    testWidgets('and its window open, '
        'when 1.1.0 is down and checked, '
        'then Reopen is gold.', (tester) async {
      await startInApplications(tester);

      await sparkle.has(ruddr110());
      await settle(tester);

      expect(reopen, findsOneWidget);
    }, variant: mac);
  });

  group('Given 1.1.0 waiting for Reopen,', () {
    late FakeSparkle sparkle;

    setUp(() {
      sparkle = FakeSparkle(
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger,
      );
    });

    testWidgets(
      "and its entry in the feed saying it brings \"Adds a chat's own colour.\", "
      'when the pointer rests on Reopen, '
      'then its tip lists that.',
      (tester) async {
        await startInApplications(tester);
        await sparkle.has(ruddr110(lines: ["Adds a chat's own colour."]));
        await settle(tester);

        await restOn(tester, reopen);
        await tester.pump(Motion.hoverDelay);
        await settle(tester);

        expect(
          find.descendant(
            of: find.byType(ReopenBrings),
            matching: find.textContaining(
              "Adds a chat's own colour.",
              findRichText: true,
            ),
          ),
          findsOneWidget,
        );
      },
      variant: mac,
    );

    testWidgets(
      'and Search open, '
      'when Reopen is clicked, '
      'then macOS replaces the app with 1.1.0, and Search waits for the next start.',
      (tester) async {
        final frame = FakeFrame();
        final handed = FakeHandedView();
        await startInApplications(tester, frame: frame, handed: handed);
        await sparkle.has(ruddr110());
        await settle(tester);
        await showChat(tester, ChatState.search.id);
        await settle(tester);

        await tester.tap(reopen);
        await tester.pump();

        expect(sparkle.replacedBy, ruddr110());
        expect(handed.kept, contains('--chat=${ChatState.search.id.value}'));
        // Closed by itself, the app would come back only as you open it.
        expect(frame.calls, isNot(contains(FrameCall.close)));
      },
      variant: mac,
    );

    testWidgets("when Reopen is clicked and 1.1.0 can't go in, "
        'then the window stays with no Reopen.', (tester) async {
      sparkle.goesIn = false;
      final frame = FakeFrame();
      await startInApplications(tester, frame: frame);
      await sparkle.has(ruddr110());
      await settle(tester);

      await tester.tap(reopen);
      await settle(tester);

      expect(frame.calls, isNot(contains(FrameCall.close)));
      expect(reopen, findsNothing);
    }, variant: mac);

    testWidgets("and clicked for once, when it couldn't go in, "
        'when Search is opened and rests, '
        'then Search is kept for the next start.', (tester) async {
      sparkle.goesIn = false;
      final handed = FakeHandedView();
      await startInApplications(tester, handed: handed);
      await sparkle.has(ruddr110());
      await settle(tester);
      await tester.tap(reopen);
      await settle(tester);

      await showChat(tester, ChatState.search.id);
      await letItRest(tester);

      expect(handed.kept, ['--chat=${ChatState.search.id.value}']);
    }, variant: mac);

    testWidgets("and clicked for once, when it couldn't go in, "
        'when the next look has it down again and Reopen is clicked, '
        'then macOS replaces the app with it.', (tester) async {
      sparkle.goesIn = false;
      await startInApplications(tester);
      await sparkle.has(ruddr110());
      await settle(tester);
      await tester.tap(reopen);
      await settle(tester);

      sparkle.goesIn = true;
      await sparkle.has(ruddr110());
      await settle(tester);
      await tester.tap(reopen);
      await tester.pump();

      expect(sparkle.replacedBy, ruddr110());
    }, variant: mac);
  });

  testWidgets("Given Ruddr in Applications, where Sparkle can't look, "
      'when it starts, '
      'then its window opens with nothing said.', (tester) async {
    FakeSparkle(tester.binding.defaultBinaryMessenger, starts: false);

    await startInApplications(tester);

    expect(find.byType(ChatArea), findsOneWidget);
    expect(reopen, findsNothing);
  }, variant: mac);

  test("Given a version whose entry in the feed says nothing it can read, "
      'when Reopen asks what it brings, '
      'then it brings no lines, and still names its version.', () async {
    final sparkle = FakeSparkle(
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger,
    );
    final install = SparkleInstall();
    await install.lookFromNow();

    await sparkle.has((number: '2480', version: '1.1.0', brings: '<html>'));

    expect(await install.changes(), isEmpty);
    expect(await install.version(), '1.1.0');
  });
}
