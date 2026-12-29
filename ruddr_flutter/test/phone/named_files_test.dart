import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart' show RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/phone/code_screen.dart' show ChatCodeScreen;
import 'package:ruddr_flutter/src/shell/mentions.dart' show FileChip;
import 'package:ruddr_flutter/src/shell/message_text.dart' show MessageText;
import 'package:ruddr_flutter/src/widgets/flash.dart' show FlashFade;

import '../support/app.dart' show showChat;
import '../support/files_fixtures.dart';
import '../support/motion.dart' show framesUntilFound, midMotion, settle;
import '../support/named_files.dart';
import '../support/pages.dart';
import '../support/reviews.dart' show lineTextReading;
import '../support/selection.dart' show longPressAcross, longPressAt;
import '../support/semantics.dart';
import '../support/work_fixtures.dart';
import '../shell/team_lines_test.dart' show clipboardOf;
import 'files_test.dart' show fileScreen, inFileScreen;

// The files an agent names, on the phone (A529; design page 127's
// `#phone`): the same chips, each with room for a finger; a tap opens the
// file on its own screen, at its line, and Back returns to the answer.

/// Opens Design pages on the phone, on [backend].
Future<void> openDesignPages(WidgetTester tester, FakeBackend backend) async {
  await startOnKestrelPhone(tester, backend);
  await showChat(tester, NamedFilesPage.chat);
  await settle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given an answer of Design pages' that names socket_path.dart at its line 9, on the phone,",
    () {
      late FakeBackend backend;

      setUp(() => backend = NamedFilesPage.backend());

      testWidgets(
        'when Design pages shows, '
        "then each file it names is a chip of its icon and its name (small-r6/p1 B), a path's and a link's words giving way to it.",
        (tester) async {
          await openDesignPages(tester, backend);

          expect(chipsShown(tester), [
            (icon: CodeFiles.socketPath, name: 'socket_path.dart:9'),
            (icon: CodeFiles.gateway, name: 'gateway.dart'),
            (icon: NamedFilesPage.report, name: 'mac-start.md'),
            (icon: NamedFilesPage.log, name: 'mac.log'),
          ]);
        },
      );

      testWidgets(
        'when words are selected from those before mac-start.md to those after mac.log and copied, '
        'then they are copied as the agent wrote them.',
        (tester) async {
          await openDesignPages(tester, backend);
          final copied = clipboardOf(tester);

          await longPressAcross(
            tester,
            from: wordsAt(tester, 'printed').center,
            to: wordsAt(tester, 'beside').center,
          );
          await tester.tap(find.text('Copy'));
          await tester.pump();

          expect(copied, [
            'printed is in ${NamedFilesPage.report}, and the full log beside',
          ]);
        },
      );

      testWidgets('when a finger holds mac-start.md and Copy is tapped, '
          'then its path is copied as the agent wrote it, and no file opens.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);
        final copied = clipboardOf(tester);

        final touch = await longPressAt(
          tester,
          wordsAt(tester, 'mac-start.md').center,
        );
        await touch.up();
        await settle(tester);
        await tester.tap(find.text('Copy'));
        await tester.pump();

        expect(copied, [NamedFilesPage.report]);
        expect(fileScreen, findsNothing);
      });

      testWidgets('when socket_path.dart:9 is tapped, '
          'then its file comes on its own screen, its line lit.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);

        await clickFileChip(tester, 'socket_path.dart:9');
        await framesUntilFound(tester, inFileScreen(find.byType(FlashFade)));
        await tester.pump(midMotion);

        expect(
          flashOver(
            tester,
            inFileScreen(lineTextReading('    throw StateError(')),
          ),
          allOf(greaterThan(0), lessThan(1)),
        );
      });

      testWidgets('when socket_path.dart:9 is tapped and Back pressed, '
          'then the answer stands where it was, with no Code under the file.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);
        final stood = wordsAt(tester, 'keeps the error');
        await clickFileChip(tester, 'socket_path.dart:9');
        await letPageSettle(tester);

        await tester.binding.handlePopRoute();
        await letPageSettle(tester);

        expect(
          (
            file: fileScreen.evaluate().length,
            code: find.byType(ChatCodeScreen).evaluate().length,
            answer: wordsAt(tester, 'keeps the error'),
          ),
          (file: 0, code: 0, answer: stood),
        );
      });

      testWidgets(
        'when a finger lands just above socket_path.dart:9, off its words, '
        'then its file opens.',
        (tester) async {
          await openDesignPages(tester, backend);
          final chip = wordsAt(tester, 'socket_path.dart:9');

          await tester.tapAt(chip.topCenter - const Offset(0, 10));
          await letPageSettle(tester);

          expect(fileScreen, findsOneWidget);
        },
      );
    },
  );

  testWidgets(
    "Given an answer of Design pages' that names lines 9 to 12 of socket_path.dart, on the phone, "
    'when socket_path.dart:9-12 is tapped, '
    'then its lines 9, 11 and 12 are lit, and 13 is not.',
    (tester) async {
      await openDesignPages(
        tester,
        NamedFilesPage.backend(
          items: [NamedFilesPage.range],
          named: NamedFilesPage.rangeNamed,
        ),
      );

      await clickFileChip(tester, 'socket_path.dart:9-12');
      await framesUntilFound(tester, inFileScreen(find.byType(FlashFade)));
      await tester.pump(midMotion);

      final lit = allOf(greaterThan(0), lessThan(1));
      expect(
        [
          for (final line in [
            '    throw StateError(',
            "      'set HC_SOCKET',",
            '    );',
            '  }',
          ])
            flashOver(tester, inFileScreen(lineTextReading(line))),
        ],
        [lit, lit, lit, 0],
      );
    },
  );

  testWidgets(
    'Given an answer on the phone that names two files one after the other, the name of each longer than half a line, '
    'when it shows, '
    'then the second chip stands whole on the line under the first.',
    (tester) async {
      final backend = naming(['${'tide_' * 6}a.dart', '${'tide_' * 6}b.dart']);

      await openDesignPages(tester, backend);

      final [first, second] = [
        for (final chip in find.byType(FileChip).evaluate())
          tester.getRect(find.byWidget(chip.widget)),
      ];
      expect(second.center.dy, greaterThan(first.bottom));
      expect(
        (left: second.left, size: second.size),
        (left: first.left, size: first.size),
      );
    },
  );

  testWidgets(
    'Given an answer on the phone that names a file whose name is longer than a line, '
    'when it shows, '
    "then its chip is cut with … at the line's end.",
    (tester) async {
      final backend = naming(['${'tide_' * 16}a.dart']);

      await openDesignPages(tester, backend);

      final name = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.byType(FileChip),
          matching: find.byType(RichText),
        ),
      );
      expect(name.didExceedMaxLines, isTrue);
      expect(
        tester.getRect(find.byType(FileChip)).right,
        lessThan(tester.getRect(find.byType(MessageText)).right + 1),
      );
    },
  );

  /// An answer that names gateway.dart and then socket_path.dart, [apart]
  /// between them.
  FakeBackend two({required String apart}) => NamedFilesPage.backend(
    items: [
      AgentMessage(
        id: 'two',
        at: DateTime(2026, 11, 6, 15, 32),
        messageId: 'two',
        text: '`gateway.dart`$apart`socket_path.dart:9`',
      ),
    ],
  );

  group(
    'Given an answer on the phone that names gateway.dart and socket_path.dart side by side on one line,',
    () {
      testWidgets('when a finger lands over the end of gateway.dart, off it, '
          'then gateway.dart opens.', (tester) async {
        await openDesignPages(tester, two(apart: ' '));
        final chip = tester.getRect(fileChip('gateway.dart'));

        await tester.tapAt(chip.topRight - const Offset(4, 10));
        await letPageSettle(tester);

        expect(inFileScreen(find.textContaining('gateway.dart')), findsWidgets);
      });

      testWidgets(
        'when a finger lands over the start of socket_path.dart, off it, '
        'then socket_path.dart opens.',
        (tester) async {
          await openDesignPages(tester, two(apart: ' '));
          final chip = tester.getRect(fileChip('socket_path.dart:9'));

          await tester.tapAt(chip.topLeft + const Offset(4, -10));
          await letPageSettle(tester);

          expect(
            inFileScreen(find.textContaining('socket_path.dart')),
            findsWidgets,
          );
        },
      );
    },
  );

  testWidgets(
    'Given an answer on the phone that names gateway.dart and socket_path.dart on lines one over the other, '
    'when a finger lands between them, nearer socket_path.dart, '
    'then socket_path.dart opens.',
    (tester) async {
      await openDesignPages(tester, two(apart: '\n'));
      final upper = tester.getRect(fileChip('gateway.dart'));
      final lower = tester.getRect(fileChip('socket_path.dart:9'));

      await tester.tapAt(
        Offset(upper.center.dx, (upper.bottom + lower.top) / 2 + 1),
      );
      await letPageSettle(tester);

      expect(
        inFileScreen(find.textContaining('socket_path.dart')),
        findsWidgets,
      );
    },
  );
}
