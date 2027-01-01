import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show NoMessage;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/goals.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/widgets/first_click.dart' show Clicks;

import '../support/app.dart';
import '../support/cut_off.dart';
import '../support/fixtures.dart';
import '../support/goals.dart' show aimChip;
import '../support/images.dart';
import '../support/kept_not_sent.dart';
import '../support/motion.dart';
import '../support/shortcuts.dart' show picksIn;
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'composer_test.dart' show written;
import 'on_its_way_test.dart' as way;
import 'queue_test.dart' as queue;

// A message that waited for its agent, which ended first, stands in its chat
// as Not sent, with why, Send again and Edit (S766; A557), by the item it
// waited by, on every device, on the desktop here.

final _search = ChatState.search.id;

/// Opens Search on the desktop on [backend], whose server takes each send's
/// id once.
Future<void> _open(WidgetTester tester, CutOff backend) async {
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    overrides: cutOffStart(backend, sends: SendsOnDevice()),
  );
  await queue.showChat(tester, _search);
}

/// Clicks [act] under a message of yours, and lets what it moves settle.
Future<void> _click(WidgetTester tester, String act) async {
  await tester.tap(find.text(act));
  await deliver(tester);
  await settle(tester);
}

/// What Search's agent answers "Do the header first." with, at 14:45.
final _headerDone = AgentMessage(
  id: 'a:9',
  at: DateTime(2026, 11, 6, 14, 45),
  text: 'Header done.',
);

/// A server where another device took back each of [yours] in Search just
/// before this one asks to: it's gone, and the ask refused.
class _TakenBackElsewhere extends CutOff {
  _TakenBackElsewhere(List<YourMessage> yours)
    : super(
        chats: ChatState.atRest,
        threads: {_search: yours},
        clock: drawingClock(),
      );

  @override
  Future<void> cancel(ChatId chat, String message) async {
    await super.cancel(chat, message);
    throw NoMessage('no message $message waiting in chat ${chat.value}');
  }
}

void main() {
  group(
    'Given Search open on the desktop, your message "And the empty state." waiting in it for its agent,',
    () {
      late CutOff backend;

      setUp(
        () => backend = searchKeeping([keptMessage('And the empty state.')]),
      );

      testWidgets(
        'when its agent ends, '
        'then under it, it says that it was not sent and why, with Send again and Edit.',
        (tester) async {
          await _open(tester, backend);

          backend.leaveNotSent(_search, why: 'its agent ended');
          await deliver(tester);
          await settle(tester);

          expect(linesUnderYours(tester), [
            'Not sent · its agent ended · Send again · Edit',
          ]);
        },
      );

      testWidgets('when its agent ends, '
          'then it stands where it stood in every frame.', (tester) async {
        await _open(tester, backend);
        Rect place() => queue.bubbleRect(tester, 'And the empty state.');
        final stood = place();

        backend.leaveNotSent(_search, why: 'its agent ended');
        final places = await eachFrame(tester, motionLimit, place);

        expect(places, everyElement(stood));
      });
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
        'when Search is opened later, '
        'then under it, it says that it was not sent and why, with Send again and Edit.',
        (tester) async {
          await _open(tester, backend);

          expect(linesUnderYours(tester), [
            'Not sent · its agent ended · Send again · Edit',
          ]);
        },
      );

      testWidgets(
        'when you send "Do the header first." and the server has not answered yet, '
        'then it is on its way under the one Not sent.',
        (tester) async {
          final answer = Completer<void>();
          addTearDown(answer.complete);
          await _open(tester, backend);

          backend.holdsNext = answer;
          await queue.sendFromComposer(tester, 'Do the header first.');
          await deliver(tester);
          await settle(tester);

          expect(
            fromTheTop(tester, [
              'Do the header first.',
              'And the empty state.',
            ]),
            'And the empty state. / Do the header first.',
          );
        },
      );

      testWidgets('when you send "Do the header first." and its line comes, '
          'then it shows once, under the one Not sent, in every frame.', (
        tester,
      ) async {
        final answer = Completer<void>();
        await _open(tester, backend);
        backend.holdsNext = answer;
        await queue.sendFromComposer(tester, 'Do the header first.');
        await deliver(tester);
        await settle(tester);

        answer.complete();
        final shown = await eachFrame(
          tester,
          motionLimit,
          () => fromTheTop(tester, [
            'Do the header first.',
            'And the empty state.',
          ]),
        );

        expect(
          shown.toSet().join(' | '),
          'And the empty state. / Do the header first.',
        );
      });

      testWidgets(
        'when you send "Do the header first." and its agent answers "Header done.", '
        'then both come under the one Not sent.',
        (tester) async {
          await _open(tester, backend);

          await queue.sendFromComposer(tester, 'Do the header first.');
          await deliver(tester);
          await settle(tester);
          backend.write(_search, [_headerDone]);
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

      testWidgets('when Send again is clicked and the server takes it, '
          'then Search has it once, with nothing said under it.', (
        tester,
      ) async {
        await _open(tester, backend);

        await _click(tester, 'Send again');

        expect(
          (
            '${backend.sentAgain}',
            queue.inThread('And the empty state.').evaluate().length,
            '${linesUnderYours(tester)}',
          ),
          ('${[(_search, 'held:3')]}', 1, '[]'),
        );
      });

      testWidgets('when Send again is clicked and its agent starts for it, '
          'then it waits once in Search, with Cancel under it.', (
        tester,
      ) async {
        backend.sendAgainWaits = true;
        await _open(tester, backend);

        await _click(tester, 'Send again');

        expect(
          (
            queue.inThread('And the empty state.').evaluate().length,
            '${linesUnderYours(tester)}',
          ),
          (1, '[Queued · Cancel]'),
        );
      });

      testWidgets(
        'when Send again is clicked, and the start its agent makes for it is refused with "no such folder", '
        'then it stands Not sent once in Search, with that reason.',
        (tester) async {
          backend.sendAgainWaits = true;
          await _open(tester, backend);

          await _click(tester, 'Send again');
          backend.leaveNotSent(_search, why: 'no such folder');
          await deliver(tester);
          await settle(tester);

          expect(
            (
              queue.inThread('And the empty state.').evaluate().length,
              '${linesUnderYours(tester)}',
            ),
            (1, '[Not sent · no such folder · Send again · Edit]'),
          );
        },
      );

      testWidgets(
        'when Send again is clicked, and the start its agent makes for it is refused with "no such folder" before the server answers the click, '
        'then it stands Not sent once in Search, with that reason.',
        (tester) async {
          final answer = Completer<void>();
          backend
            ..sendAgainWaits = true
            ..answersNextAfter = answer;
          await _open(tester, backend);

          await _click(tester, 'Send again');
          backend.leaveNotSent(_search, why: 'no such folder');
          await deliver(tester);
          answer.complete();
          await deliver(tester);
          await settle(tester);

          expect(
            (
              queue.inThread('And the empty state.').evaluate().length,
              '${linesUnderYours(tester)}',
            ),
            (1, '[Not sent · no such folder · Send again · Edit]'),
          );
        },
      );

      testWidgets(
        'when Send again is clicked and the server has not answered yet, '
        'then it says nothing of not being sent, and shows once in every frame.',
        (tester) async {
          holdSendAgain(backend);
          await _open(tester, backend);

          await tester.tap(find.text('Send again'));
          final shown = await eachFrame(
            tester,
            motionLimit,
            () => queue.inThread('And the empty state.').evaluate().length,
          );

          expect(
            (linesUnderYours(tester).join(), shown.toSet().join()),
            ('', '1'),
          );
        },
      );

      testWidgets(
        'when Send again is clicked and the server refuses it as "hc is out of reach", '
        'then it stays Not sent with that reason, and nothing comes to the composer.',
        (tester) async {
          backend.sendAgainRefusal = 'hc is out of reach';
          await _open(tester, backend);

          await _click(tester, 'Send again');

          expect(
            (
              queue.inThread('And the empty state.').evaluate().length,
              '${linesUnderYours(tester)}',
              written(tester),
            ),
            (1, '[Not sent · hc is out of reach · Send again · Edit]', ''),
          );
        },
      );

      testWidgets(
        'when it was refused once, and Send again is clicked again and taken, '
        'then Search has it once, with nothing said under it.',
        (tester) async {
          backend.sendAgainRefusal = 'hc is out of reach';
          await _open(tester, backend);
          await _click(tester, 'Send again');
          // Past what a double click's second would be.
          await tester.pump(Clicks.within);

          backend.sendAgainRefusal = null;
          await _click(tester, 'Send again');

          expect(
            (
              queue.inThread('And the empty state.').evaluate().length,
              '${linesUnderYours(tester)}',
            ),
            (1, '[]'),
          );
        },
      );

      testWidgets(
        'when another device sends it again and its agent starts for it, '
        'then it waits once in Search, with Cancel under it.',
        (tester) async {
          backend.sendAgainWaits = true;
          await _open(tester, backend);

          await backend.sendAgain(_search, 'held:3');
          await deliver(tester);

          expect(
            (
              queue.inThread('And the empty state.').evaluate().length,
              '${linesUnderYours(tester)}',
            ),
            (1, '[Queued · Cancel]'),
          );
        },
      );

      testWidgets(
        'when the same words come to the agent from its own terminal, '
        'then both stand in Search, yours still Not sent.',
        (tester) async {
          await _open(tester, backend);

          backend.write(_search, [
            YourMessage(
              id: 'm:terminal',
              at: DateTime(2026, 11, 6, 14, 41),
              text: 'And the empty state.',
            ),
          ]);
          await deliver(tester);
          await settle(tester);

          expect(
            (
              queue.inThread('And the empty state.').evaluate().length,
              '${linesUnderYours(tester)}',
            ),
            (2, '[Not sent · its agent ended · Send again · Edit]'),
          );
        },
      );

      testWidgets(
        'when Edit is clicked, '
        'then it is in the composer, which has the keys, and gone from Search.',
        (tester) async {
          await _open(tester, backend);

          await _click(tester, 'Edit');

          expect(
            (
              written(tester),
              tester.widget<EditableText>(composerField).focusNode.hasFocus,
              queue.inThread('And the empty state.').evaluate().length,
              '${backend.cancelled}',
            ),
            ('And the empty state.', true, 0, '${[(_search, 'held:3')]}'),
          );
        },
      );

      testWidgets('when Edit is clicked, '
          'then it starts folding away from the frame of the click.', (
        tester,
      ) async {
        await _open(tester, backend);
        final full = queue.shownOf(tester, 'And the empty state.');

        await tester.tap(find.text('Edit'));
        await deliver(tester);
        await tester.pump(midMotion);

        expect(
          queue.shownOf(tester, 'And the empty state.'),
          inExclusiveRange(0, full),
        );
      });

      testWidgets(
        'when Edit is clicked with "Then the tablet." in the composer, '
        'then it comes ahead of it, a blank line between.',
        (tester) async {
          await _open(tester, backend);
          await writeInComposer(tester, 'Then the tablet.');

          await _click(tester, 'Edit');

          expect(written(tester), 'And the empty state.\n\nThen the tablet.');
        },
      );
    },
  );

  group(
    'Given your message "And the empty state." Not sent in Search at 14:30, and "Do the header first." sent at 14:44, which its agent answered "Header done.",',
    () {
      late CutOff backend;

      setUp(
        () => backend =
            searchKeeping([
              keptMessage('And the empty state.', notSent: 'its agent ended'),
            ])..write(_search, [
              YourMessage(
                id: 'm:9',
                at: DateTime(2026, 11, 6, 14, 44),
                text: 'Do the header first.',
              ),
              _headerDone,
            ]),
      );

      testWidgets('when Search is opened, '
          'then both stand under the one Not sent.', (tester) async {
        await _open(tester, backend);

        expect(
          fromTheTop(tester, [
            'Header done.',
            'Do the header first.',
            'And the empty state.',
          ]),
          'And the empty state. / Do the header first. / Header done.',
        );
      });

      testWidgets('when Send again is clicked and its agent starts for it, '
          'then it waits once, under both.', (tester) async {
        backend.sendAgainWaits = true;
        await _open(tester, backend);

        await _click(tester, 'Send again');

        expect(
          (
            fromTheTop(tester, [
              'Header done.',
              'Do the header first.',
              'And the empty state.',
            ]),
            '${linesUnderYours(tester)}',
          ),
          (
            'Do the header first. / Header done. / And the empty state.',
            '[Queued · Cancel]',
          ),
        );
      });

      testWidgets(
        'when another device sends it again and its agent starts for it, '
        'then it waits once, under both.',
        (tester) async {
          backend.sendAgainWaits = true;
          await _open(tester, backend);

          await backend.sendAgain(_search, 'held:3');
          await deliver(tester);
          await settle(tester);

          expect(
            (
              fromTheTop(tester, [
                'Header done.',
                'Do the header first.',
                'And the empty state.',
              ]),
              '${linesUnderYours(tester)}',
            ),
            (
              'Do the header first. / Header done. / And the empty state.',
              '[Queued · Cancel]',
            ),
          );
        },
      );
    },
  );

  group(
    'Given your message "And the empty state." Not sent in Search, open, and going again from another device, the server not done with it,',
    () {
      late CutOff backend;

      setUp(
        () => backend = searchKeeping([
          keptMessage('And the empty state.', notSent: 'its agent ended'),
        ]),
      );

      /// Opens Search, the other device's Send again on its way until [done].
      Future<void> openGoingAgain(
        WidgetTester tester,
        Completer<void> done,
      ) async {
        await _open(tester, backend);
        backend.holdSendAgain = done;
        unawaited(backend.sendAgain(_search, 'held:3'));
      }

      testWidgets(
        'when Edit is clicked, '
        'then it stands in Search as it was, and nothing stays in the composer.',
        (tester) async {
          final done = Completer<void>();
          addTearDown(done.complete);
          await openGoingAgain(tester, done);

          await _click(tester, 'Edit');

          expect(
            ('${linesUnderYours(tester)}', written(tester)),
            ('[Not sent · its agent ended · Send again · Edit]', ''),
          );
        },
      );

      testWidgets(
        'when Edit is clicked, and the server is then done, its agent starting for it, '
        'then it waits once in Search, and nothing stays in the composer.',
        (tester) async {
          final done = Completer<void>();
          backend.sendAgainWaits = true;
          await openGoingAgain(tester, done);

          await _click(tester, 'Edit');
          done.complete();
          await deliver(tester);
          await settle(tester);

          expect(
            (
              queue.inThread('And the empty state.').evaluate().length,
              '${linesUnderYours(tester)}',
              written(tester),
            ),
            (1, '[Queued · Cancel]', ''),
          );
        },
      );
    },
  );

  testWidgets(
    'Given your message "Like this" Not sent in Search with the picture search-dark.png, which is not read yet, '
    'when Edit is clicked, seven other chats are opened, and the picture comes, '
    'then Search opens again without it, its words and its picture in the composer.',
    (tester) async {
      const id = '20261106T143000.000Z-search-dark.png';
      final backend = searchKeeping(
        [
          keptMessage(
            'Like this',
            notSent: 'its agent ended',
            images: const [id],
          ),
        ],
        images: {id: searchScreen(dark: true)},
      )..holdImages();
      await _open(tester, backend);

      await _click(tester, 'Edit');
      await queue.showChat(tester, ChatState.retryFix.id);
      await queue.showChat(tester, ChatState.designPages.id);
      await queue.showChat(tester, ChatState.triage.id);
      await queue.showChat(tester, ChatState.home.id);
      await queue.showChat(tester, ChatState.observacoes.id);
      await queue.showChat(tester, ChatState.contagens.id);
      await queue.showChat(tester, ChatState.cadernos.id);
      while (backend.letImageCome()) {}
      await deliver(tester);
      await settle(tester);
      await queue.showChat(tester, _search);

      expect(
        (
          linesUnderYours(tester).join(),
          drawnInComposer(tester).contains('Like this'),
          [for (final image in imagesHeld(tester)) image.name].join(),
        ),
        ('', true, 'search-dark.png'),
      );
    },
  );

  testWidgets(
    'Given your message "And the empty state." Not sent in Search, open, and taken back on another device as you read it, '
    'when Edit is clicked, '
    'then its words stay in the composer, once, and it is gone from Search.',
    (tester) async {
      await _open(
        tester,
        _TakenBackElsewhere([
          keptMessage('And the empty state.', notSent: 'its agent ended'),
        ]),
      );

      await _click(tester, 'Edit');

      expect(
        (
          written(tester),
          queue.inThread('And the empty state.').evaluate().length,
        ),
        ('And the empty state.', 0),
      );
    },
  );

  group(
    'Given your message "And the empty state." Not sent in Search, open with the server out of reach,',
    () {
      late CutOff backend;

      setUp(
        () => backend = searchKeeping([
          keptMessage('And the empty state.', notSent: 'its agent ended'),
        ]),
      );

      testWidgets('when Send again is clicked, '
          'then it says that it is on its way, with Cancel.', (tester) async {
        await _open(tester, backend);
        backend.goAway();

        await _click(tester, 'Send again');

        expect(linesUnderYours(tester), ['On its way · Cancel']);
      });

      testWidgets('when Send again is clicked and the server is back, '
          'then it goes by itself, once, with nothing said under it.', (
        tester,
      ) async {
        await _open(tester, backend);
        backend.goAway();
        await _click(tester, 'Send again');

        await comeBack(tester, backend);

        expect(
          (
            backend.reached.join(),
            queue.inThread('And the empty state.').evaluate().length,
            '${linesUnderYours(tester)}',
          ),
          ('held:3', 1, '[]'),
        );
      });

      testWidgets(
        'when Send again and then Cancel are clicked, '
        'then it stands Not sent as before, and nothing comes to the composer.',
        (tester) async {
          await _open(tester, backend);
          backend.goAway();
          await _click(tester, 'Send again');

          await _click(tester, 'Cancel');

          expect(
            ('${linesUnderYours(tester)}', written(tester)),
            ('[Not sent · its agent ended · Send again · Edit]', ''),
          );
        },
      );

      testWidgets(
        'when Edit is clicked and the server is back, '
        'then it stands Not sent in Search again, and the composer is empty.',
        (tester) async {
          await _open(tester, backend);
          backend.goAway();
          await _click(tester, 'Edit');
          tester.takeException();

          backend.forgetMarks();
          await comeBack(tester, backend);

          expect(
            ('${linesUnderYours(tester)}', written(tester)),
            ('[Not sent · its agent ended · Send again · Edit]', ''),
          );
        },
      );
    },
  );

  testWidgets(
    'Given your message "Like this \$simplify" Not sent in Search with the picture search-dark.png and the skill simplify you picked on the phone, and Search open on the desktop, '
    'when Edit is clicked, '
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

      await _click(tester, 'Edit');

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

  testWidgets(
    'Given your message "Like this" Not sent in Search with the picture search-dark.png, and Search open, '
    'when Send again is clicked with the server out of reach, '
    'then its picture still shows with it, on its way.',
    (tester) async {
      const id = '20261106T143000.000Z-search-dark.png';
      final backend = searchKeeping(
        [
          keptMessage(
            'Like this',
            notSent: 'its agent ended',
            images: const [id],
          ),
        ],
        images: {id: searchScreen(dark: true)},
      );
      await _open(tester, backend);
      backend.goAway();

      await _click(tester, 'Send again');

      expect(
        (
          numbersOnShots(tester, way.bubblesWith('Like this')).length,
          '${linesUnderYours(tester)}',
        ),
        (1, '[On its way · Cancel]'),
      );
    },
  );

  testWidgets(
    'Given your goal "Ship the empty state" Not sent in Search, and Search open, '
    'when Edit is clicked, '
    'then the composer holds its words, its Goal set.',
    (tester) async {
      await _open(
        tester,
        searchKeeping([
          keptMessage(
            'Ship the empty state',
            notSent: 'its agent ended',
            goal: const GoalLine(step: GoalStep.started),
          ),
        ]),
      );

      await _click(tester, 'Edit');

      expect(
        (written(tester), aimChip('Goal').evaluate().length),
        ('Ship the empty state', 1),
      );
    },
  );

  group(
    'Given your message "And the empty state." Not sent in Search, archived at 14:40, and Search open,',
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

        await _click(tester, 'Reopen');

        expect(linesUnderYours(tester), [
          'Not sent · its chat was archived · Send again · Edit',
        ]);
      });
    },
  );

  group(
    "Given Design pages open on the desktop, A context with no window's card open, "
    'and your reply "And the sheet on the phone?" Not sent in it,',
    () {
      late ThreadedBackend backend;

      setUp(() => backend = Threaded.backend());

      /// Opens the thread's card, your reply Not sent told in it.
      Future<void> openNotSent(WidgetTester tester) async {
        await startThreaded(tester, backend, frame: FakeFrame());
        backend.writeToThread(Threaded.context.id, [
          keptMessage(
            'And the sheet on the phone?',
            notSent: 'its agent ended',
          ),
        ]);
        await deliver(tester);
        await openContextCard(tester);
      }

      testWidgets(
        'when Edit is clicked, '
        "then the thread's box holds it, and has the keys, the composer empty.",
        (tester) async {
          await openNotSent(tester);

          await _click(tester, 'Edit');

          expect(
            (
              textIn(tester, contextBoxField),
              tester.widget<EditableText>(contextBoxField).focusNode.hasFocus,
              textIn(tester, composerField),
            ),
            ('And the sheet on the phone?', true, ''),
          );
        },
      );

      testWidgets('when Send again is clicked and the server takes it, '
          'then the thread has it once, with nothing said under it.', (
        tester,
      ) async {
        await openNotSent(tester);

        await _click(tester, 'Send again');

        expect(
          (
            find
                .descendant(
                  of: cardOf(Threaded.context),
                  matching: find.text('And the sheet on the phone?'),
                )
                .evaluate()
                .length,
            '${linesUnderYours(tester)}',
          ),
          (1, '[]'),
        );
      });

      testWidgets('when its card is closed and opened again, '
          'then it stands Not sent in it once.', (tester) async {
        await openNotSent(tester);

        await openContextCard(tester);
        await openContextCard(tester);

        expect(linesUnderYours(tester), [
          'Not sent · its agent ended · Send again · Edit',
        ]);
      });
    },
  );

  testWidgets(
    'Given Search open on the desktop, and "Both widths, please." sent, no copy of it come in 10 s, and the server holding no record of it, '
    'when Edit is clicked under it, '
    'then it is in the composer, and gone from Search.',
    (tester) async {
      final backend = way.Unwritten(chats: ChatState.atRest);
      await way.open(tester, backend, _search);
      await way.send(tester, 'Both widths, please.');
      await tester.pump(const Duration(seconds: 10));
      await deliver(tester);
      await settle(tester);

      await _click(tester, 'Edit');

      expect(
        (
          written(tester),
          queue.inThread('Both widths, please.').evaluate().length,
        ),
        ('Both widths, please.', 0),
      );
    },
  );
}
