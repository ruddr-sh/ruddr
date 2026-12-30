import 'dart:async';
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadBox;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;

import '../support/app.dart';
import '../support/captures.dart' show desktopDrawing;
import '../support/cut_off.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/motion.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart' show pillOf, startThreaded, threadsTime;
import 'composer_test.dart' show notSentUnderBox, written;
import 'on_its_way_test.dart' show lineShown, send;
import 'queue_test.dart' as queue;
import 'staged_test.dart' show pressCtrlS;

// A message sent while the server can't be reached, or whose answer was
// lost, goes again by itself, as everything you send does (A515; chat.md,
// *Your message shows as you send it*): under its id, which the server types
// once, in the order you wrote them, saying On its way meanwhile, with
// Cancel. The window closed on it, the next start sends it.

final _search = ChatState.search.id;

/// Search at rest, on a server whose connection can go, telling the time by
/// [clock], or the page's.
CutOff _atRest({Clock? clock}) => CutOff(
  chats: ChatState.atRest,
  threads: {_search: ChatState.searchThread},
  clock: clock ?? drawingClock(),
);

/// Search paused at 14:30, on a server whose connection can go.
CutOff _paused() => CutOff(
  chats: [
    for (final chat in ChatState.atRest)
      chat.id == _search
          ? chat.copyWith(pausedAt: DateTime(2026, 11, 6, 14, 30))
          : chat,
  ],
  threads: {_search: ChatState.searchThread},
  clock: drawingClock(),
);

/// Opens Search on [backend] in a desktop's window, with [sends] the
/// device's file, the app's build numbered 7 and the server's [server].
Future<void> _open(
  WidgetTester tester,
  CutOff backend, {
  required SendsOnDevice sends,
  int server = 7,
  Clock? clock,
}) async {
  setWindowSize(tester, desktopDrawing);
  await pumpApp(
    tester,
    backend: backend,
    clock: clock,
    overrides: cutOffStart(backend, sends: sends, server: server),
  );
  await queue.showChat(tester, _search);
}

/// A PNG, one pixel of it.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

/// Your messages in Search as the thread shows them now that hold [words].
int _shown(String words) => queue.inThread(words).evaluate().length;

void main() {
  readsSemantics();

  group(
    'Given Search open at rest, and "B it is." sent from its composer with the server out of reach,',
    () {
      late CutOff backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = _atRest();
        sends = SendsOnDevice();
      });

      Future<void> sendOutOfReach(WidgetTester tester) async {
        await _open(tester, backend, sends: sends);
        backend.goAway();
        await send(tester, 'B it is.');
      }

      testWidgets(
        'when a minute passes with the server still away, '
        "then it's in the thread, on its way, with Cancel, and the composer is empty.",
        (tester) async {
          await sendOutOfReach(tester);

          await tester.pump(const Duration(minutes: 1));

          expect(
            (
              shown: _shown('B it is.'),
              onItsWay: linesSaying('On its way · '),
              cancel: find.text('Cancel').evaluate().length,
              notSent: linesSaying('Not sent'),
              box: written(tester),
            ),
            (shown: 1, onItsWay: 1, cancel: 1, notSent: 0, box: ''),
          );
        },
      );

      testWidgets(
        'when the server is back, '
        'then Search has it once, under the id it first went with, and nothing is said under it.',
        (tester) async {
          await sendOutOfReach(tester);

          await comeBack(tester, backend);

          expect(
            (
              sent: '${backend.sent}',
              ids: backend.ids.toSet().length,
              shown: _shown('B it is.'),
              onItsWay: linesSaying('On its way'),
            ),
            (sent: '${[(_search, 'B it is.')]}', ids: 1, shown: 1, onItsWay: 0),
          );
        },
      );

      testWidgets(
        'when Cancel is pressed and the server is back, '
        'then its words are in the composer, out of the thread, and never reached the server.',
        (tester) async {
          await sendOutOfReach(tester);

          await tester.tap(find.text('Cancel'));
          await settle(tester);
          await comeBack(tester, backend);

          expect(
            (
              box: written(tester),
              shown: _shown('B it is.'),
              reached: backend.reached.length,
              kept: sends.holds,
            ),
            (box: 'B it is.', shown: 0, reached: 0, kept: null),
          );
        },
      );

      testWidgets(
        'when the server is back and refuses it, as "Search\'s agent stopped", '
        'then its words are in the composer, with why under the box.',
        (tester) async {
          await sendOutOfReach(tester);

          backend.answers = const Refused("Search's agent stopped");
          await comeBack(tester, backend);

          expect(
            (
              box: written(tester),
              why: notSentUnderBox("Search's agent stopped").evaluate().length,
              shown: _shown('B it is.'),
              reached: backend.reached.length,
            ),
            (box: 'B it is.', why: 1, shown: 0, reached: 1),
          );
        },
      );

      testWidgets(
        "when the server is back and hc doesn't answer it, twice, "
        "then its words are in the composer, with hc's reason under the box.",
        (tester) async {
          await sendOutOfReach(tester);

          backend.answers = const Unconfirmed(Refused("hc isn't answering"));
          await comeBack(tester, backend);

          expect(
            (
              box: written(tester),
              why: notSentUnderBox("hc isn't answering").evaluate().length,
              reached: backend.reached.length,
            ),
            (box: 'B it is.', why: 1, reached: 2),
          );
        },
      );

      testWidgets(
        'when "Then the dark theme." is sent too, and the server is back, holding its answer to the first, '
        'then the second waits for the first, on its way.',
        (tester) async {
          await sendOutOfReach(tester);
          await send(tester, 'Then the dark theme.');

          final held = backend.holdsNext = Completer<void>();
          await comeBack(tester, backend);
          final meanwhile = (
            reached: backend.reached.join(' / '),
            onItsWay: linesSaying('On its way · '),
          );
          held.complete();
          await deliver(tester);
          await settle(tester);

          expect(
            (meanwhile: meanwhile, then: backend.reached.join(' / ')),
            (
              meanwhile: (reached: 'B it is.', onItsWay: 2),
              then: 'B it is. / Then the dark theme.',
            ),
          );
        },
      );

      testWidgets('when "Also the" is written since, and the server is back, '
          'then the composer and the server both keep "Also the".', (
        tester,
      ) async {
        await sendOutOfReach(tester);

        await tester.enterText(find.byType(EditableText).last, 'Also the');
        await tester.pump(const Duration(seconds: 2));
        await comeBack(tester, backend);
        await tester.pump(const Duration(seconds: 2));

        expect(
          (
            sent: backend.sent.length,
            box: written(tester),
            draft: backend.draftOf(_search)?.text,
          ),
          (sent: 1, box: 'Also the', draft: 'Also the'),
        );
      });

      testWidgets(
        'when "From the laptop" is written in Search\'s box on another device since, and the server is back, '
        'then the server keeps "From the laptop".',
        (tester) async {
          await sendOutOfReach(tester);

          backend.writeDraftElsewhere(_search, 'From the laptop');
          await comeBack(tester, backend);

          expect(
            (sent: backend.sent.length, draft: backend.draftOf(_search)?.text),
            (sent: 1, draft: 'From the laptop'),
          );
        },
      );

      testWidgets(
        'when it was canceled on another device meanwhile, and the server is back, '
        'then it leaves the thread and goes no more.',
        (tester) async {
          await sendOutOfReach(tester);

          backend.fates[backend.ids.first!] = const SendCanceled();
          await comeBack(tester, backend);

          expect(
            (
              shown: _shown('B it is.'),
              reached: backend.reached.length,
              box: written(tester),
            ),
            (shown: 0, reached: 0, box: ''),
          );
        },
      );

      testWidgets(
        'when the window closes, and starts again with the server back, '
        'then Search has it once, under the id it first went with, and the device keeps nothing of it.',
        (tester) async {
          await sendOutOfReach(tester);
          final first = backend.ids.first;

          await closeWindow(tester);
          final kept = sends.holds != null;
          backend.comeBack();
          await _open(tester, backend, sends: sends);
          await settle(tester);

          expect(
            (
              kept: kept,
              sent: '${backend.sent}',
              id: backend.ids.last == first,
              shown: _shown('B it is.'),
              left: sends.holds,
            ),
            (
              kept: true,
              sent: '${[(_search, 'B it is.')]}',
              id: true,
              shown: 1,
              left: null,
            ),
          );
        },
      );

      testWidgets(
        'when the window closes, and starts again paired with another computer, '
        'then nothing goes to it, and the device keeps nothing of it.',
        (tester) async {
          await sendOutOfReach(tester);

          await closeWindow(tester);
          final other = _atRest()..pairedToken = 'token-of-another-computer';
          await _open(tester, other, sends: sends);
          await settle(tester);

          expect(
            (reached: other.reached.length, left: sends.holds),
            (reached: 0, left: null),
          );
        },
      );
    },
  );

  testWidgets(
    'Given Search open at rest, and "B it is." sent from its composer, its call hanging as the connection goes, '
    'when the server is back, '
    'then Search has it once, under the id it first went with, though its first call never got there (A568).',
    (tester) async {
      final backend = _atRest()..holdsNext = Completer<void>();
      await _open(tester, backend, sends: SendsOnDevice());
      await send(tester, 'B it is.');
      backend.goAway();
      await deliver(tester);

      await comeBack(tester, backend);

      expect(
        (sent: '${backend.sent}', ids: backend.ids.toSet().length),
        (sent: '${[(_search, 'B it is.')]}', ids: 1),
      );
    },
  );

  testWidgets(
    'Given "First." sent in Search, its call hanging as the connection went and came back, '
    'when "Second." is typed, kept as its draft, and sent, '
    'then Search has them both, in that order, though the first call of the first never got there (A568).',
    (tester) async {
      final backend = _atRest()..holdsNext = Completer<void>();
      await _open(tester, backend, sends: SendsOnDevice());
      await send(tester, 'First.');
      backend.goAway();
      await deliver(tester);
      await comeBack(tester, backend);

      await writeInComposer(tester, 'Second.');
      await tester.pump(draftPause);
      await deliver(tester);
      await send(tester, 'Second.');
      await deliver(tester);

      expect(
        '${backend.sent}',
        '${[(_search, 'First.'), (_search, 'Second.')]}',
      );
    },
  );

  group(
    'Given "Both widths" written in Search\'s composer, which the server keeps as its draft, and sent with the server out of reach,',
    () {
      late CutOff backend;
      late SendsOnDevice sends;
      late Clock clock;

      setUp(() {
        clock = drawingClock();
        backend = _atRest(clock: clock);
        sends = SendsOnDevice();
      });

      Future<void> sendDraftOutOfReach(WidgetTester tester) async {
        await _open(tester, backend, sends: sends, clock: clock);
        await tester.enterText(find.byType(EditableText).last, 'Both widths');
        await tester.pump(const Duration(seconds: 2));
        backend.goAway();
        await ctrlEnter(tester);
        await settle(tester);
      }

      testWidgets('when the server is back, '
          'then Search has it, and the server keeps it as a draft no more.', (
        tester,
      ) async {
        await sendDraftOutOfReach(tester);
        final drafted = backend.draftOf(_search)?.text;

        await comeBack(tester, backend);

        expect(
          (
            drafted: drafted,
            sent: '${backend.sent}',
            draft: backend.draftOf(_search)?.text,
            box: written(tester),
          ),
          (
            drafted: 'Both widths',
            sent: '${[(_search, 'Both widths')]}',
            draft: '',
            box: '',
          ),
        );
      });

      testWidgets(
        'when the server is back, and tells its line before it answers it, '
        'then Search has it once, and the server keeps it as a draft no more.',
        (tester) async {
          await sendDraftOutOfReach(tester);
          final drafted = backend.draftOf(_search)?.text;
          final answer = backend.answersNextAfter = Completer<void>();

          await comeBack(tester, backend);
          final shown = queue.inThread('Both widths').evaluate().length;
          answer.complete();
          await deliver(tester);
          await settle(tester);

          expect(
            (
              drafted: drafted,
              shown: shown,
              sent: '${backend.sent}',
              draft: backend.draftOf(_search)?.text,
            ),
            (
              drafted: 'Both widths',
              shown: 1,
              sent: '${[(_search, 'Both widths')]}',
              draft: '',
            ),
          );
        },
      );

      testWidgets(
        'when the window closes, and starts again with the server back, '
        'then Search has it, the composer is empty, and the server keeps it as a draft no more.',
        (tester) async {
          await sendDraftOutOfReach(tester);

          await closeWindow(tester);
          await tester.pump(const Duration(minutes: 1));
          final clear = backend.holdNextDraft();
          backend.comeBack();
          await _open(tester, backend, sends: sends, clock: clock);
          await settle(tester);
          final beforeClear = backend.draftOf(_search)?.text;
          final clearReached = clear.reached.isCompleted;
          clear.release.complete();
          await settle(tester);

          expect((clearReached, beforeClear), (true, 'Both widths'));
          expect(
            (
              sent: '${backend.sent}',
              draft: backend.draftOf(_search)?.text,
              box: written(tester),
            ),
            (sent: '${[(_search, 'Both widths')]}', draft: '', box: ''),
          );
        },
      );

      testWidgets(
        'when the window restarts with the server back and the desktop saves "Check the footer." before the sent message clears its draft, '
        'then Search has the message and keeps "Check the footer." in the draft.',
        (tester) async {
          await sendDraftOutOfReach(tester);

          await closeWindow(tester);
          await tester.pump(const Duration(minutes: 1));
          final clear = backend.holdNextDraft();
          backend.comeBack();
          await _open(tester, backend, sends: sends, clock: clock);
          await settle(tester);
          final clearReached = clear.reached.isCompleted;
          backend.writeDraftElsewhere(_search, 'Check the footer.');
          clear.release.complete();
          await settle(tester);

          expect(clearReached, isTrue);
          expect(backend.sent, [(_search, 'Both widths')]);
          expect(
            (written(tester), backend.draftOf(_search)?.text),
            ('Check the footer.', 'Check the footer.'),
          );
        },
      );
    },
  );

  group(
    'Given "Both, please." kept as the draft of "A context with no window" and sent as a reply with the server out of reach,',
    () {
      late CutOff backend;
      late SendsOnDevice sends;
      late Clock clock;
      final place = DraftPlace(
        DraftPlaceKind.thread,
        Threaded.context.id.value,
      );
      final field = find.descendant(
        of: find.byType(ThreadBox),
        matching: find.byType(EditableText),
      );

      setUp(() {
        clock = drawingClock(threadsTime);
        backend = CutOff(
          chats: [Threaded.chat],
          projects: Projects.all,
          threads: {Threaded.chat.id: Threaded.items},
          chatThreads: {Threaded.chat.id: Threaded.threads},
          threadItems: Threaded.threadItems,
          clock: clock,
        );
        sends = SendsOnDevice();
      });

      Future<void> openReply(WidgetTester tester) async {
        await startThreaded(
          tester,
          backend,
          overrides: cutOffStart(backend, sends: sends),
          clock: clock,
        );
        await tester.tap(pillOf(Threaded.context));
        await settle(tester);
      }

      Future<void> holdReply(WidgetTester tester, String words) async {
        await openReply(tester);
        await tester.enterText(field, words);
        await tester.pump(draftPause);
        await deliver(tester);
        backend.goAway();
        await ctrlEnter(tester);
        await settle(tester);
      }

      testWidgets(
        'when the window restarts with the server back and no newer draft was written, '
        'then the reply goes and its box empties.',
        (tester) async {
          await holdReply(tester, 'Both, please.');

          await closeWindow(tester);
          await tester.pump(const Duration(minutes: 1));
          final clear = backend.holdNextDraft();
          backend.comeBack();
          await openReply(tester);
          final beforeClear = backend.boxDrafts.heldAt(place)?.text;
          final clearReached = clear.reached.isCompleted;
          clear.release.complete();
          await settle(tester);

          expect((clearReached, beforeClear), (true, 'Both, please.'));
          expect(backend.threadWrites.map((write) => write.$2), [
            'Both, please.',
          ]);
          expect(backend.boxDrafts.heldAt(place), isNull);
          expect(tester.widget<EditableText>(field).controller.text, '');
        },
      );

      testWidgets(
        'when the window restarts with the server back and the desktop saves "And the footer." before the reply clears its draft, '
        'then the reply goes and its box keeps "And the footer.".',
        (tester) async {
          await holdReply(tester, 'Both, please.');

          await closeWindow(tester);
          await tester.pump(const Duration(minutes: 1));
          final clear = backend.holdNextDraft();
          backend.comeBack();
          await openReply(tester);
          final clearReached = clear.reached.isCompleted;
          backend.boxDrafts.write(
            place,
            const BoxDraft(text: 'And the footer.'),
          );
          clear.release.complete();
          await settle(tester);

          expect(clearReached, isTrue);
          expect(backend.threadWrites.map((write) => write.$2), [
            'Both, please.',
          ]);
          expect(backend.boxDrafts.heldAt(place)?.text, 'And the footer.');
          expect(
            tester.widget<EditableText>(field).controller.text,
            'And the footer.',
          );
        },
      );
    },
  );

  testWidgets(
    'Given Search open at rest, its connection dropping as "B it is." is sent, '
    "when Cancel's line opens in under it, "
    'then midway it stands part open.',
    (tester) async {
      final backend = _atRest();
      await _open(tester, backend, sends: SendsOnDevice());
      final held = backend.holdsNext = Completer<void>();
      addTearDown(held.complete);
      await send(tester, 'B it is.');

      backend.goAway();
      await tester.pump();
      await tester.pump(midMotion);
      final midway = lineShown(tester, 'Cancel');
      await tester.pump(motionLimit);

      expect(midway, inExclusiveRange(0, lineShown(tester, 'Cancel')));
    },
  );

  testWidgets('Given Search open at rest, its server in reach, '
      'when "B it is." is sent, the server takes it and its answer is lost, '
      'then Search has it once, it shows once, and nothing is said under it.', (
    tester,
  ) async {
    final backend = _atRest()..losesNextAnswer = true;
    await _open(tester, backend, sends: SendsOnDevice());

    await send(tester, 'B it is.');
    await deliver(tester);
    await settle(tester);

    expect(
      (
        sent: backend.sent.length,
        reached: backend.reached.length,
        shown: _shown('B it is.'),
        said: linesSaying('On its way') + linesSaying('Not sent'),
      ),
      (sent: 1, reached: 2, shown: 1, said: 0),
    );
  });

  testWidgets('Given Search open at rest, its server in reach, '
      'when "B it is." is sent and answered, '
      'then nothing of it was ever kept on the device.', (tester) async {
    final backend = _atRest();
    final sends = SendsOnDevice();
    await _open(tester, backend, sends: sends);

    await send(tester, 'B it is.');
    await tester.pump(const Duration(seconds: 2));

    expect((backend.sent.length, sends.held), (1, null));
  });

  testWidgets(
    'Given "B it is." sent from Search at rest with the server out of reach, '
    'when its agent has written "Meanwhile, I checked the tests." an hour later and is at work again, and the server is back, '
    'then it stands under those words, queued behind the turn.',
    (tester) async {
      var now = ChatState.drawnAt;
      final clock = Clock(() => now);
      final backend = _atRest(clock: clock);
      await _open(tester, backend, sends: SendsOnDevice(), clock: clock);
      backend.goAway();
      await send(tester, 'B it is.');

      now = now.add(const Duration(hours: 1));
      backend
        ..chats = [
          for (final chat in ChatState.atRest)
            chat.id == _search
                ? chat.copyWith(state: AgentState.working)
                : chat,
        ]
        ..write(_search, [
          AgentMessage(
            id: 'later',
            at: now,
            text: 'Meanwhile, I checked the tests.',
          ),
        ]);
      await backend.dropModels();
      await deliver(tester);
      await comeBack(tester, backend);

      expect(
        (
          sent: backend.sent.length,
          queued: linesSaying('Queued'),
          under:
              queue.bubbleRect(tester, 'B it is.').top >
              tester
                  .getRect(queue.inThread('Meanwhile, I checked the tests.'))
                  .bottom,
        ),
        (sent: 1, queued: 1, under: true),
      );
    },
  );

  testWidgets(
    'Given "B it is." sent from Search, paused, with the server out of reach, '
    'when the server is back, '
    'then the server keeps it for its agent, and its line says so, with its own Cancel.',
    (tester) async {
      final backend = _paused();
      await _open(tester, backend, sends: SendsOnDevice());
      backend.goAway();
      await send(tester, 'B it is.');

      await comeBack(tester, backend);

      expect(
        (
          sent: backend.sent.length,
          onItsWay: linesSaying('On its way'),
          cancel: find.text('Cancel').evaluate().length,
        ),
        (sent: 1, onItsWay: 0, cancel: 1),
      );
    },
  );

  testWidgets(
    'Given Search paused, "Both widths" written in its composer, which the server keeps as its draft, and sent with the server out of reach, '
    'when the server is back, and tells that it keeps the message for its agent before it answers it, '
    'then the server keeps it as a draft no more.',
    (tester) async {
      final backend = _paused();
      await _open(tester, backend, sends: SendsOnDevice());
      await tester.enterText(find.byType(EditableText).last, 'Both widths');
      await tester.pump(const Duration(seconds: 2));
      final drafted = backend.draftOf(_search)?.text;
      backend.goAway();
      await ctrlEnter(tester);
      await settle(tester);
      final answer = backend.answersNextAfter = Completer<void>();

      await comeBack(tester, backend);
      answer.complete();
      await deliver(tester);
      await settle(tester);

      expect(
        (drafted: drafted, draft: backend.draftOf(_search)?.text),
        (drafted: 'Both widths', draft: ''),
      );
    },
  );

  testWidgets(
    'Given "Look at this" with pasted-1432.png sent from Search with the server out of reach, and the window closed on it, '
    'when it starts again with the server back, '
    'then Search has the message and its image, once.',
    (tester) async {
      final backend = _atRest();
      final sends = SendsOnDevice();
      await _open(tester, backend, sends: sends);
      backend.goAway();
      await tester.enterText(find.byType(EditableText).last, 'Look at this ');
      final image = YourImage(name: 'pasted-1432.png', bytes: _png);
      waitInComposer(tester, _search, image);
      await tester.pump();
      await ctrlEnter(tester);
      await tester.pump(motionLimit);

      await closeWindow(tester);
      backend.comeBack();
      await _open(tester, backend, sends: sends);
      await settle(tester);

      expect(
        (
          sent: backend.sent.length,
          images: '${backend.sentImages}',
          left: sends.holds,
        ),
        (sent: 1, images: '${[(_search, image)]}', left: null),
      );
    },
  );

  group(
    'Given "B it is." sent from Search with the server out of reach, and 25 hours gone by since,',
    () {
      late DateTime now;
      late Clock clock;
      late CutOff backend;
      late SendsOnDevice sends;

      setUp(() {
        now = ChatState.drawnAt;
        clock = Clock(() => now);
        backend = _atRest(clock: clock);
        sends = SendsOnDevice();
      });

      Future<void> sendADayAgo(WidgetTester tester) async {
        await _open(tester, backend, sends: sends, clock: clock);
        backend.goAway();
        await send(tester, 'B it is.');
        now = now.add(const Duration(hours: 25));
      }

      testWidgets(
        'when the server is back, '
        'then its words are in the composer, with why under the box, and it never went.',
        (tester) async {
          await sendADayAgo(tester);

          await comeBack(tester, backend);

          expect(
            (
              box: written(tester),
              why: notSentUnderBox('It waited over a day.').evaluate().length,
              reached: backend.reached.length,
            ),
            (box: 'B it is.', why: 1, reached: 0),
          );
        },
      );

      testWidgets(
        'when the window closes, and starts again with the server back, '
        'then its words are in the composer, with why under the box, and it never went.',
        (tester) async {
          await sendADayAgo(tester);

          await closeWindow(tester);
          backend.comeBack();
          await _open(tester, backend, sends: sends, clock: clock);
          await settle(tester);

          expect(
            (
              box: written(tester),
              why: notSentUnderBox('It waited over a day.').evaluate().length,
              reached: backend.reached.length,
              left: (await sends.read()).sends.length,
            ),
            (box: 'B it is.', why: 1, reached: 0, left: 0),
          );
        },
      );
    },
  );

  group(
    'Given "B it is.", "Then the dark theme." and "And the footer." sent from Search with the server out of reach, then "Also the" begun in its composer,',
    () {
      late CutOff backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = _atRest();
        sends = SendsOnDevice();
      });

      Future<void> sendThree(WidgetTester tester) async {
        await _open(tester, backend, sends: sends);
        backend.goAway();
        await send(tester, 'B it is.');
        await send(tester, 'Then the dark theme.');
        await send(tester, 'And the footer.');
        await writeInComposer(tester, 'Also the');
        await tester.pump(const Duration(seconds: 1));
      }

      testWidgets(
        'when the window closes, and starts again over a day later with the server back, '
        'then the composer holds the three in the order they were written, above what was begun.',
        (tester) async {
          await sendThree(tester);

          await closeWindow(tester);
          sends.waitADay();
          backend.comeBack();
          await _open(tester, backend, sends: sends);
          await settle(tester);

          expect(
            written(tester),
            'B it is.\n\nThen the dark theme.\n\nAnd the footer.\n\nAlso the',
          );
        },
      );
    },
  );

  testWidgets(
    'Given Search open at rest, and "B it is." lost on its way twice with the server reached all along, then "Then the dark theme." sent, '
    'when a minute passes, '
    'then Search has both, once each, in the order they were sent.',
    (tester) async {
      final backend = _atRest();
      await _open(tester, backend, sends: SendsOnDevice());
      backend.losesNext = 2;
      await send(tester, 'B it is.');
      await send(tester, 'Then the dark theme.');
      final before = backend.reached.length;

      await tester.pump(const Duration(minutes: 1));
      await settle(tester);

      expect(
        (before: before, reached: backend.reached.join(' / ')),
        (before: 0, reached: 'B it is. / Then the dark theme.'),
      );
    },
  );

  testWidgets(
    "Given Search open on a server older than the app, which may type one send twice, and \"B it is.\" sent with it out of reach, "
    'when the server is back and 10 s pass, '
    'then its line says Not sent, with Send again, it never went by itself, and the device keeps it (A592).',
    (tester) async {
      final backend = _atRest();
      final sends = SendsOnDevice();
      await _open(tester, backend, sends: sends, server: 6);
      backend.goAway();
      await send(tester, 'B it is.');

      await comeBack(tester, backend);
      await tester.pump(const Duration(seconds: 10));
      await deliver(tester);
      await settle(tester);

      expect(
        (
          notSent: linesSaying('Not sent · '),
          again: find.text('Send again').evaluate().length,
          reached: backend.reached.length,
          kept: sends.holds?.contains('B it is.'),
        ),
        (notSent: 1, again: 1, reached: 0, kept: true),
      );
    },
  );

  group('Given Search open at rest, on a connection that hangs, then goes,', () {
    late CutOffBoxes backend;

    setUp(() {
      backend = CutOffBoxes(
        chats: ChatState.atRest,
        threads: {_search: ChatState.searchThread},
        clock: drawingClock(),
      );
    });

    /// Opens Search, whose connection hangs from then on.
    Future<void> openHanging(WidgetTester tester) async {
      await _open(tester, backend, sends: SendsOnDevice());
      backend.holdsBoxes = Completer<void>();
    }

    /// The connection is back, and answers what hung.
    Future<void> answersAll(WidgetTester tester) async {
      backend.holdsBoxes!.complete();
      backend.holdsBoxes = null;
      await comeBack(tester, backend);
    }

    testWidgets(
      'when "B it is." is sent as its draft is still on its way, canceled, and the server is back, '
      'then it never reached the server, and its words are in the composer.',
      (tester) async {
        await openHanging(tester);
        await writeInComposer(tester, 'B it');
        await tester.pump(const Duration(seconds: 2));

        await send(tester, 'B it is.');
        backend.goAway();
        await settle(tester);
        await tester.tap(find.text('Cancel'));
        await settle(tester);
        await answersAll(tester);

        expect(
          (reached: backend.reached.join(), box: written(tester)),
          (reached: '', box: 'B it is.'),
        );
      },
    );

    testWidgets(
      'when "B it is." is sent after a message staged that is still on its way, canceled, and the server is back, '
      'then it never reached the server, and its words are in the composer.',
      (tester) async {
        await openHanging(tester);
        await writeInComposer(tester, 'Then the docs.');
        await pressCtrlS(tester);

        await send(tester, 'B it is.');
        backend.goAway();
        await settle(tester);
        await tester.tap(find.text('Cancel'));
        await settle(tester);
        await answersAll(tester);

        expect(
          (reached: backend.reached.join(), box: written(tester)),
          (reached: '', box: 'B it is.'),
        );
      },
    );
  });

  group(
    'Given Design pages\' thread "A context with no window" open in its panel, and "Both, please." sent in it with the server out of reach,',
    () {
      late CutOff backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = CutOff(
          chats: [Threaded.chat],
          projects: Projects.all,
          threads: {Threaded.chat.id: Threaded.items},
          chatThreads: {Threaded.chat.id: Threaded.threads},
          threadItems: Threaded.threadItems,
          clock: drawingClock(threadsTime),
        );
        sends = SendsOnDevice();
      });

      Future<void> replyOutOfReach(WidgetTester tester) async {
        await startThreaded(
          tester,
          backend,
          overrides: cutOffStart(backend, sends: sends),
        );
        await tester.tap(pillOf(Threaded.context));
        await settle(tester);
        backend.goAway();
        await tester.enterText(
          find.descendant(
            of: find.byType(ThreadBox),
            matching: find.byType(EditableText),
          ),
          'Both, please.',
        );
        await ctrlEnter(tester);
        await settle(tester);
      }

      testWidgets('when the server is back, '
          'then the thread has it once, under the id it first went with.', (
        tester,
      ) async {
        await replyOutOfReach(tester);
        final onItsWay = find.textContaining('On its way · ').evaluate();
        final said = onItsWay.length;

        await comeBack(tester, backend);

        expect(
          (
            said: said,
            writes: backend.threadWrites.map((write) => write.$2).join(' / '),
            ids: backend.ids.toSet().length,
          ),
          (said: 1, writes: 'Both, please.', ids: 1),
        );
      });

      testWidgets(
        'when Cancel is pressed under it and the server is back, '
        "then its words are in the thread's box, and never reached the server.",
        (tester) async {
          await replyOutOfReach(tester);

          await tester.tap(find.text('Cancel'));
          await settle(tester);
          await comeBack(tester, backend);

          expect(
            (
              box: tester
                  .widget<EditableText>(
                    find.descendant(
                      of: find.byType(ThreadBox),
                      matching: find.byType(EditableText),
                    ),
                  )
                  .controller
                  .text,
              reached: backend.reached.length,
            ),
            (box: 'Both, please.', reached: 0),
          );
        },
      );

      testWidgets(
        'when the server is back, "Both, now." is sent as its draft hangs on its way, canceled as the server is lost again, and the server is back, '
        "then it never reached the server, and its words are in the thread's box.",
        (tester) async {
          await replyOutOfReach(tester);
          await comeBack(tester, backend);
          final before = backend.reached.length;
          final box = find.descendant(
            of: find.byType(ThreadBox),
            matching: find.byType(EditableText),
          );
          final held = backend.holdsBoxes = Completer<void>();
          await tester.enterText(box, 'Both, now');
          await tester.pump(const Duration(seconds: 2));

          await tester.enterText(box, 'Both, now.');
          await ctrlEnter(tester);
          await settle(tester);
          backend.goAway();
          await settle(tester);
          await tester.tap(find.text('Cancel'));
          await settle(tester);
          held.complete();
          backend.holdsBoxes = null;
          await comeBack(tester, backend);

          expect(
            (
              reached: backend.reached.length - before,
              box: tester.widget<EditableText>(box).controller.text,
            ),
            (reached: 0, box: 'Both, now.'),
          );
        },
      );

      testWidgets(
        'when the window closes, and starts again with the server back, '
        'then the thread has it once, and the device keeps nothing of it.',
        (tester) async {
          await replyOutOfReach(tester);

          await closeWindow(tester);
          backend.comeBack();
          await startThreaded(
            tester,
            backend,
            overrides: cutOffStart(backend, sends: sends),
          );
          await settle(tester);

          expect(
            (
              writes: backend.threadWrites.map((write) => write.$2).join(' / '),
              left: sends.holds,
            ),
            (writes: 'Both, please.', left: null),
          );
        },
      );
    },
  );
}
