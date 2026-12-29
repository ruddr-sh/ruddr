import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/pause.dart' show WaitLine;

import '../shell/composer_test.dart' show written;
import '../shell/queue_test.dart' as queue;
import '../support/app.dart';
import '../support/cut_off.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/kept_not_sent.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/shortcuts.dart' show picksIn;
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'thread_queue_back_test.dart'
    show heldIn, openThreadsOnPhone, replyInCard;

// A message that waited for its agent, which ended first, stands in its chat
// as Not sent, with why, Send again and Edit (S766; A557), on the phone.

final _search = ChatState.search.id;

/// Opens Search on the phone, [size] big, on [backend], whose server takes
/// each send's id once.
Future<void> _open(
  WidgetTester tester,
  CutOff backend, {
  Size size = phoneDrawing,
}) async {
  setWindowSize(tester, size);
  await pumpApp(
    tester,
    backend: backend,
    overrides: cutOffStart(backend, sends: SendsOnDevice()),
  );
  await queue.showChat(tester, _search);
}

/// Taps [act] under a message of yours, and lets what it moves settle.
Future<void> _tap(WidgetTester tester, String act) async {
  await tester.tap(find.text(act));
  await deliver(tester);
  await settle(tester);
}

void main() {
  testWidgets(
    'Given Search open on the phone, your message "And the empty state." waiting in it for its agent, '
    'when its agent ends, '
    'then under it, it says that it was not sent and why, with Send again and Edit.',
    (tester) async {
      final backend = searchKeeping([keptMessage('And the empty state.')]);
      await _open(tester, backend);

      backend.leaveNotSent(_search, why: 'its agent ended');
      await deliver(tester);
      await settle(tester);

      expect(linesUnderYours(tester), [
        'Not sent · its agent ended · Send again · Edit',
      ]);
    },
  );

  group(
    'Given your message "And the empty state." left Not sent in Search, as its agent ended with the app closed,',
    () {
      late CutOff backend;

      setUp(
        () => backend = searchKeeping([
          keptMessage('And the empty state.', notSent: 'its agent ended'),
        ]),
      );

      testWidgets(
        'when Search is opened on the phone later, '
        'then under it, it says that it was not sent and why, with Send again and Edit.',
        (tester) async {
          await _open(tester, backend);

          expect(linesUnderYours(tester), [
            'Not sent · its agent ended · Send again · Edit',
          ]);
        },
      );

      testWidgets(
        'when you send "Do the header first." and its agent answers "Header done.", '
        'then both come under the one Not sent.',
        (tester) async {
          await _open(tester, backend);

          await queue.sendFromComposer(tester, 'Do the header first.');
          await deliver(tester);
          await settle(tester);
          backend.write(_search, [
            AgentMessage(
              id: 'a:9',
              at: DateTime(2026, 11, 6, 14, 45),
              text: 'Header done.',
            ),
          ]);
          await deliver(tester);
          await settle(tester);

          expect(
            fromTheTop(tester, [
              'Header done.',
              'Do the header first.',
              'And the empty state.',
            ]),
            'And the empty state. / Do the header first. / Header done.',
          );
        },
      );

      testWidgets('when Send again is tapped and the server takes it, '
          'then Search has it once, with nothing said under it.', (
        tester,
      ) async {
        await _open(tester, backend);

        await _tap(tester, 'Send again');

        expect(
          (
            '${backend.sentAgain}',
            queue.inThread('And the empty state.').evaluate().length,
            '${linesUnderYours(tester)}',
          ),
          ('${[(_search, 'held:3')]}', 1, '[]'),
        );
      });

      testWidgets(
        'when Send again is tapped and the server refuses it as "hc is out of reach", '
        'then it stays Not sent with that reason.',
        (tester) async {
          backend.sendAgainRefusal = 'hc is out of reach';
          await _open(tester, backend);

          await _tap(tester, 'Send again');

          expect(linesUnderYours(tester), [
            'Not sent · hc is out of reach · Send again · Edit',
          ]);
        },
      );

      testWidgets(
        'when Edit is tapped, '
        'then it is in the composer, which has the keys, and gone from Search.',
        (tester) async {
          await _open(tester, backend);

          await _tap(tester, 'Edit');

          expect(
            (
              written(tester),
              tester.widget<EditableText>(composerField).focusNode.hasFocus,
              queue.inThread('And the empty state.').evaluate().length,
            ),
            ('And the empty state.', true, 0),
          );
        },
      );

      testWidgets(
        'when Edit is tapped with "Then the tablet." in the composer, '
        'then it comes ahead of it, a blank line between.',
        (tester) async {
          await _open(tester, backend);
          await writeInComposer(tester, 'Then the tablet.');

          await _tap(tester, 'Edit');

          expect(written(tester), 'And the empty state.\n\nThen the tablet.');
        },
      );
    },
  );

  testWidgets(
    'Given your message "Like this \$simplify" Not sent in Search with the picture search-dark.png and the skill simplify you picked on the desktop, and Search open on the phone, '
    'when Edit is tapped, '
    'then the composer holds its words, its picture and its pick.',
    (tester) async {
      const id = '20261106T143000.000Z-search-dark.png';
      await _open(
        tester,
        searchKeeping(
          [
            keptMessage(
              r'Like this $simplify',
              notSent: 'its agent ended',
              images: const [id],
              chips: const [
                MessageChip(
                  kind: ChipKind.skill,
                  start: 10,
                  end: 19,
                  value: 'simplify',
                ),
              ],
            ),
          ],
          images: {id: searchScreen(dark: true)},
        ),
      );

      await _tap(tester, 'Edit');

      expect(
        (
          drawnInComposer(tester).contains('Like this '),
          [for (final image in imagesHeld(tester)) image.name].join(),
          picksIn(tester, composerField).join(),
        ),
        (true, 'search-dark.png', r'$simplify'),
      );
    },
  );

  group(
    'Given your message "And the empty state." Not sent in Search, archived at 14:40, and Search open on the phone,',
    () {
      late CutOff backend;

      setUp(
        () => backend = searchKeeping([
          keptMessage('And the empty state.', notSent: 'its chat was archived'),
        ], chats: searchArchived),
      );

      testWidgets('when nothing is done, '
          'then under it, it says why alone.', (tester) async {
        await _open(tester, backend);

        expect(linesUnderYours(tester), ['Not sent · its chat was archived']);
      });

      testWidgets('when Search is reopened, '
          'then Send again and Edit are there.', (tester) async {
        await _open(tester, backend);

        await _tap(tester, 'Reopen');

        expect(linesUnderYours(tester), [
          'Not sent · its chat was archived · Send again · Edit',
        ]);
      });
    },
  );

  group(
    'Given Design pages on the phone, its Threads open on A context with no window, '
    'and your reply "And the sheet on the phone?" Not sent in it,',
    () {
      late FakeBackend backend;

      setUp(() => backend = Threaded.backend());

      /// Opens the thread in Threads, your reply Not sent told in it.
      Future<void> openNotSent(WidgetTester tester) async {
        await openThreadsOnPhone(tester, backend);
        backend.writeToThread(Threaded.context.id, [
          keptMessage(
            'And the sheet on the phone?',
            notSent: 'its agent ended',
          ),
        ]);
        await deliver(tester);
        await settle(tester);
      }

      testWidgets(
        'when it is drawn, '
        'then under it, it says that it was not sent and why, with Send again and Edit.',
        (tester) async {
          await openNotSent(tester);

          expect(linesUnderYours(tester), [
            'Not sent · its agent ended · Send again · Edit',
          ]);
        },
      );

      testWidgets('when Send again is tapped and the server takes it, '
          'then the thread has it once, with nothing said under it.', (
        tester,
      ) async {
        await openNotSent(tester);

        await _tap(tester, 'Send again');

        expect(
          (replyInCard.evaluate().length, '${linesUnderYours(tester)}'),
          (1, '[]'),
        );
      });

      testWidgets('when Edit is tapped, '
          "then the thread's box holds it, and has the keys.", (tester) async {
        await openNotSent(tester);

        await _tap(tester, 'Edit');

        expect(heldIn(tester, contextBoxField), (
          text: 'And the sheet on the phone?',
          keys: true,
        ));
      });
    },
  );

  group(
    "Given Search open on a phone 360 wide, your message Not sent in it for a reason longer than its line, as its worktree is on a branch it doesn't have,",
    () {
      const why =
          "its worktree is on search-empty-state, a branch it doesn't have";

      testWidgets('when it is drawn, '
          'then its line is as tall as one whose reason fits.', (tester) async {
        await _open(
          tester,
          searchKeeping([
            keptMessage('Back to it.', id: 'held:3', notSent: why),
            keptMessage(
              'And this.',
              id: 'held:4',
              sendId: 'send-4',
              notSent: 'its agent ended',
            ),
          ]),
          size: narrowPhone,
        );

        final [long, short] = [
          for (final line in find.byType(WaitLine).evaluate())
            line.size!.height,
        ];

        expect(long, short);
      });

      testWidgets('when it is drawn, '
          'then Send again and Edit show whole, inside the screen.', (
        tester,
      ) async {
        await _open(
          tester,
          searchKeeping([keptMessage('Back to it.', notSent: why)]),
          size: narrowPhone,
        );

        final acts = [
          for (final act in ['Send again', 'Edit'])
            (
              inside:
                  tester.getRect(find.text(act)).left >= 0 &&
                  tester.getRect(find.text(act)).right <= narrowPhone.width,
              cut: tester
                  .renderObject<RenderParagraph>(
                    find.descendant(
                      of: find.text(act),
                      matching: find.byType(RichText),
                    ),
                  )
                  .didExceedMaxLines,
            ),
        ];

        expect(acts, everyElement((inside: true, cut: false)));
      });

      testWidgets('when its reason is tapped, '
          'then a tip says it whole.', (tester) async {
        await _open(
          tester,
          searchKeeping([keptMessage('Back to it.', notSent: why)]),
          size: narrowPhone,
        );

        await tester.tap(find.text('Not sent · $why'));
        await tester.pump();
        await tester.pump(motionLimit);

        expect(find.text('Not sent · $why'), findsNWidgets(2));
      });
    },
  );
}
