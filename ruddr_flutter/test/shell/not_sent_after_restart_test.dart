import 'dart:async';
import 'dart:convert' show jsonEncode;

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart'
    show BoxDraft, DraftPlace;
import 'package:ruddr_flutter/src/model/machine.dart' show Machine;
import 'package:ruddr_flutter/src/model/review.dart' show CodeSide;
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadBox;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/kept_boxes.dart' show PlaceBox, noteOn;
import 'package:ruddr_flutter/src/shell/review_state.dart' show ReviewNoteBox;
import 'package:ruddr_flutter/src/shell/thread_state.dart' show threadDraft;

import '../support/app.dart';
import '../support/captures.dart' show desktopDrawing;
import '../support/chat_menu.dart' show inDeleteSheet;
import '../support/cut_off.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart' show pillOf, startThreaded, threadsTime;
import 'answer_on_its_way_test.dart' show boxOfP8;
import 'answer_unreached_test.dart' show alone, showBesideItsCard;
import 'chat_acts_test.dart' show chooseInOpenChat;
import 'composer_test.dart' show field, written;
import 'new_chat_acts_test.dart' show openNewChat, sendFirst, words;
import 'new_chat_draft_test.dart' show reopenDraft;
import 'on_its_way_test.dart' show send;
import 'page_margin_test.dart' show newNoteCard;
import 'page_pane_test.dart' show pageSend, pageWords, ruleClicked;
import 'queue_test.dart' as queue;
import 'review_note_card_test.dart' show clickInNewNote, newNoteBox;
import 'single_comment_once_test.dart'
    show addSingle, leftOf, openPicker, writeComment;

// Words you wrote are never lost (A592; chat.md, *Your message shows as you
// send it*): what a server older than the app never got, which goes no more by
// itself, stands Not sent after a restart of the app too, with Send again and
// Edit, until you press one; and what you wrote elsewhere is back in its box.
// Nor do a message's words come back into its box beside it, where the server
// got the box's draft with no answer heard (A607).

final _search = ChatState.search.id;

/// The numbers of the server's build: one older than the app's, 7, which may
/// take one send twice, and the app's own.
const _older = 6;
const _same = 7;

/// Search at rest, on a server whose connection can go.
CutOff _atRest({Clock? clock}) => CutOff(
  chats: ChatState.atRest,
  threads: {_search: ChatState.searchThread},
  clock: clock ?? drawingClock(),
);

/// Starts Ruddr on [backend], its server's build numbered [server], with
/// [sends] the device's file, and opens Search if it's there.
Future<void> _start(
  WidgetTester tester,
  FakeBackend backend, {
  required SendsOnDevice sends,
  required int server,
  Clock? clock,
}) async {
  setWindowSize(tester, desktopDrawing);
  await pumpApp(
    tester,
    backend: backend,
    clock: clock,
    overrides: cutOffStart(backend, sends: sends, server: server),
  );
  if (backend.chats.any((chat) => chat.id == _search)) {
    await queue.showChat(tester, _search);
  }
  await deliver(tester);
  await settle(tester);
}

/// Presses Send on [words], typed in [box] a second before the connection
/// drops, so that the write of its draft still hangs in it, and closes Ruddr
/// two seconds later.
Future<void> _sendWithDraftOnItsWay(
  WidgetTester tester,
  CutOff backend, {
  required Finder box,
  required String words,
}) async {
  backend.holdsBoxes = Completer<void>();
  await tester.enterText(box, words);
  await tester.pump(draftPause);
  backend.goAway();
  await ctrlEnter(tester);
  await tester.pump(const Duration(seconds: 2));
  await closeWindow(tester);
  backend
    ..holdsBoxes = null
    ..comeBack();
}

/// Lets the 10 s pass in which a send's message can still come, and the
/// server say what became of it.
Future<void> _waitForItsFate(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 10));
  await deliver(tester);
  await settle(tester);
}

/// How many of your messages in Search read [words].
int _shown(String words) => queue.inThread(words).evaluate().length;

void main() {
  readsSemantics();

  group(
    'Given "B it is." standing Not sent in Search, sent to a server older than Ruddr as its connection dropped, and Ruddr closed,',
    () {
      late CutOff backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = _atRest();
        sends = SendsOnDevice();
      });

      Future<void> standNotSentAndClose(WidgetTester tester) async {
        await _start(tester, backend, sends: sends, server: _older);
        backend.goAway();
        await send(tester, 'B it is.');
        await comeBack(tester, backend);
        await _waitForItsFate(tester);
        await closeWindow(tester);
      }

      testWidgets(
        'when it starts again with that server, '
        "then it stands in Search, Not sent, with Send again and Edit, its box empty, and it didn't go.",
        (tester) async {
          await standNotSentAndClose(tester);

          await _start(tester, backend, sends: sends, server: _older);

          expect(
            (
              shown: _shown('B it is.'),
              says: linesSaying('Not sent · '),
              again: find.text('Send again').evaluate().length,
              edit: find.text('Edit').evaluate().length,
              box: written(tester),
              reached: backend.reached.length,
            ),
            (shown: 1, says: 1, again: 1, edit: 1, box: '', reached: 0),
          );
        },
      );

      testWidgets(
        'when it starts again with a server as new as Ruddr, and a minute passes, '
        "then it stands Not sent still, and didn't go by itself.",
        (tester) async {
          await standNotSentAndClose(tester);

          await _start(tester, backend, sends: sends, server: _same);
          await tester.pump(const Duration(minutes: 1));
          await settle(tester);

          expect(
            (says: linesSaying('Not sent · '), reached: backend.reached.length),
            (says: 1, reached: 0),
          );
        },
      );

      testWidgets('when it starts again twice, '
          'then it stands there once.', (tester) async {
        await standNotSentAndClose(tester);

        await _start(tester, backend, sends: sends, server: _older);
        await closeWindow(tester);
        await _start(tester, backend, sends: sends, server: _older);

        expect(_shown('B it is.'), 1);
      });

      testWidgets(
        'when it starts again and Send again is pressed, '
        'then Search has it once, nothing is said under it, and the device keeps nothing of it.',
        (tester) async {
          await standNotSentAndClose(tester);
          await _start(tester, backend, sends: sends, server: _older);

          await tester.tap(find.text('Send again'));
          await deliver(tester);
          await settle(tester);

          expect(
            (
              reached: backend.reached.join(' / '),
              shown: _shown('B it is.'),
              says: linesSaying('Not sent'),
              kept: sends.holds,
            ),
            (reached: 'B it is.', shown: 1, says: 0, kept: null),
          );
        },
      );

      testWidgets('when it starts again a day later and Send again is pressed, '
          'then Search has it.', (tester) async {
        await standNotSentAndClose(tester);
        sends.waitADay();
        await _start(tester, backend, sends: sends, server: _older);

        await tester.tap(find.text('Send again'));
        await deliver(tester);
        await settle(tester);

        expect(backend.reached, ['B it is.']);
      });

      testWidgets(
        'when it starts again, Send again is pressed with the connection gone, and Ruddr closed and started again, '
        'then it stands in Search, Not sent.',
        (tester) async {
          await standNotSentAndClose(tester);
          await _start(tester, backend, sends: sends, server: _older);
          backend.goAway();
          await tester.tap(find.text('Send again'));
          await settle(tester);

          await closeWindow(tester);
          backend.comeBack();
          await _start(tester, backend, sends: sends, server: _older);

          expect(
            (shown: _shown('B it is.'), says: linesSaying('Not sent · ')),
            (shown: 1, says: 1),
          );
        },
      );

      testWidgets('when it starts again and Edit is pressed, '
          'then its words are in the box, out of the thread.', (tester) async {
        await standNotSentAndClose(tester);
        await _start(tester, backend, sends: sends, server: _older);

        await tester.tap(find.text('Edit'));
        await settle(tester);

        expect(
          (box: written(tester), says: linesSaying('Not sent')),
          (box: 'B it is.', says: 0),
        );
      });

      testWidgets(
        'when it starts again with a server as new as Ruddr, Send again is pressed with the connection gone, then Cancel, and the server is back, '
        'then its words are in the box, out of the thread, and Search never got them.',
        (tester) async {
          await standNotSentAndClose(tester);
          await _start(tester, backend, sends: sends, server: _same);
          backend.goAway();
          await tester.tap(find.text('Send again'));
          await settle(tester);

          await tester.tap(find.text('Cancel'));
          await settle(tester);
          await comeBack(tester, backend);

          expect(
            (
              box: written(tester),
              shown: _shown('B it is.'),
              reached: backend.reached.length,
            ),
            (box: 'B it is.', shown: 0, reached: 0),
          );
        },
      );

      testWidgets(
        'when it starts again, Search is deleted, which the server refuses 2 seconds later, and Ruddr is closed and started again, '
        'then it stands in Search, Not sent.',
        (tester) async {
          await standNotSentAndClose(tester);
          await _start(tester, backend, sends: sends, server: _older);
          final held = holdChatActs(backend);
          backend.chatMenuRefusal = const Refused('its folder is in use');
          await chooseInOpenChat(tester, 'Delete…');
          await settle(tester);
          await tester.tap(inDeleteSheet(find.text('Delete')));
          await tester.pump(const Duration(seconds: 2));
          held.complete();
          await settle(tester);
          // The refusal, which the app reports.
          tester.takeException();

          await closeWindow(tester);
          await _start(tester, backend, sends: sends, server: _older);

          expect(
            (
              deletes: backend.deletes.length,
              shown: _shown('B it is.'),
              says: linesSaying('Not sent · '),
            ),
            (deletes: 1, shown: 1, says: 1),
          );
        },
      );

      testWidgets(
        'when Search is deleted on another device, and it starts again, '
        'then the device keeps nothing of it.',
        (tester) async {
          await standNotSentAndClose(tester);
          final before = sends.holds != null;
          await backend.deleteChat(_search);

          await _start(tester, backend, sends: sends, server: _older);

          expect(
            (before: before, after: sends.holds),
            (before: true, after: null),
          );
        },
      );
    },
  );

  testWidgets(
    'Given "B it is.", then "Then the dark theme." standing Not sent in Search, and Ruddr closed, '
    'when it starts again, '
    'then both stand there, in the order they were sent.',
    (tester) async {
      final backend = _atRest();
      final sends = SendsOnDevice();
      await _start(tester, backend, sends: sends, server: _older);
      backend.goAway();
      await send(tester, 'B it is.');
      await tester.pump(const Duration(seconds: 1));
      await send(tester, 'Then the dark theme.');
      await comeBack(tester, backend);
      await _waitForItsFate(tester);
      await closeWindow(tester);

      await _start(tester, backend, sends: sends, server: _older);

      final (first, second) = (
        queue.inThread('B it is.'),
        queue.inThread('Then the dark theme.'),
      );
      expect(
        (
          says: linesSaying('Not sent · '),
          inOrder: tester.getTopLeft(first).dy < tester.getTopLeft(second).dy,
        ),
        (says: 2, inOrder: true),
      );
    },
  );

  testWidgets(
    'Given "B it is." on its way from Search to a server older than Ruddr, its connection gone, and Ruddr closed on it, '
    'when it starts again with that server, '
    "then it stands in Search, Not sent, its box empty, and it didn't go.",
    (tester) async {
      final backend = _atRest();
      final sends = SendsOnDevice();
      await _start(tester, backend, sends: sends, server: _older);
      backend.goAway();
      await send(tester, 'B it is.');
      await tester.pump(const Duration(seconds: 2));
      await closeWindow(tester);
      backend.comeBack();

      await _start(tester, backend, sends: sends, server: _older);

      expect(
        (
          shown: _shown('B it is.'),
          says: linesSaying('Not sent · '),
          box: written(tester),
          reached: backend.reached.length,
        ),
        (shown: 1, says: 1, box: '', reached: 0),
      );
    },
  );

  testWidgets(
    'Given "B it is." sent from Search to a server older than Ruddr, which took it, its answer lost, and Ruddr closed on it, '
    'when it starts again with that server, '
    'then Search has it once, nothing is said under it, and the device keeps nothing of it.',
    (tester) async {
      final backend = _atRest();
      final sends = SendsOnDevice();
      await _start(tester, backend, sends: sends, server: _older);
      backend.losesNextAnswer = true;
      await send(tester, 'B it is.');
      await closeWindow(tester);

      await _start(tester, backend, sends: sends, server: _older);

      expect(
        (
          reached: backend.reached.length,
          shown: _shown('B it is.'),
          says: linesSaying('Not sent'),
          kept: sends.holds,
        ),
        (reached: 1, shown: 1, says: 0, kept: null),
      );
    },
  );

  testWidgets(
    'Given "B it is." waiting for the server in Search as Ruddr closed, Ruddr then newer than its server, '
    'when it starts again, '
    "then it stands in Search, Not sent, and it didn't go.",
    (tester) async {
      final backend = _atRest();
      final sends = SendsOnDevice();
      await _start(tester, backend, sends: sends, server: _same);
      backend.goAway();
      await send(tester, 'B it is.');
      await closeWindow(tester);
      backend.comeBack();

      await _start(tester, backend, sends: sends, server: _older);

      expect(
        (says: linesSaying('Not sent · '), reached: backend.reached.length),
        (says: 1, reached: 0),
      );
    },
  );

  testWidgets(
    'Given "Both, please." standing Not sent in Design pages\' thread "A context with no window", its server older than Ruddr, and Ruddr closed, '
    'when it starts again and the thread is opened, '
    "then it stands there, Not sent, the thread's box empty.",
    (tester) async {
      final backend = CutOff(
        chats: [Threaded.chat],
        projects: Projects.all,
        threads: {Threaded.chat.id: Threaded.items},
        chatThreads: {Threaded.chat.id: Threaded.threads},
        threadItems: Threaded.threadItems,
        clock: drawingClock(threadsTime),
      );
      final sends = SendsOnDevice();
      final box = find.descendant(
        of: find.byType(ThreadBox),
        matching: find.byType(EditableText),
      );
      await startThreaded(
        tester,
        backend,
        overrides: cutOffStart(backend, sends: sends, server: _older),
      );
      await tester.tap(pillOf(Threaded.context));
      await settle(tester);
      backend.goAway();
      await tester.enterText(box, 'Both, please.');
      await ctrlEnter(tester);
      await settle(tester);
      await comeBack(tester, backend);
      await _waitForItsFate(tester);
      await closeWindow(tester);

      await startThreaded(
        tester,
        backend,
        overrides: cutOffStart(backend, sends: sends, server: _older),
      );
      await tester.tap(pillOf(Threaded.context));
      await deliver(tester);
      await settle(tester);

      expect(
        (
          box: tester.widget<EditableText>(box).controller.text,
          says: find.textContaining('Not sent · ').evaluate().length,
          reached: backend.reached.length,
        ),
        (box: '', says: 1, reached: 0),
      );
    },
  );

  testWidgets(
    'Given "Check the margins." noted on P8, on its way to a server older than Ruddr as Ruddr closed, '
    'when it starts again with that server, '
    "then the words are in P8's box, which says why, and the server has no note.",
    (tester) async {
      final backend = alone(DecisionsPage.p8, DecisionsPage.p8Card)
        ..machine = const Machine(host: 'Studio-PC', name: 'Studio-PC');
      final sends = SendsOnDevice();
      Future<void> show() => showBesideItsCard(
        tester,
        backend,
        DecisionsPage.p8,
        overrides: cutOffStart(backend, sends: sends, server: _older),
      );
      await show();
      backend.sendsWait.add(Completer<void>().future);
      await writeInDecision(tester, 'Check the margins.');
      await tester.tap(footSend);
      await tester.pump(const Duration(seconds: 2));
      await closeWindow(tester);

      await show();
      await deliver(tester);
      await settle(tester);

      expect(
        (
          box: boxOfP8(tester),
          why: find
              .textContaining(
                "Not sent · Studio-PC hadn't answered before Ruddr closed, so it may have it",
              )
              .evaluate()
              .length,
          noted: backend.decided.length,
        ),
        (box: 'Check the margins.', why: 1, noted: 0),
      );
    },
  );

  testWidgets(
    'Given a new chat sent its first message, on its way to a server older than Ruddr as Ruddr closed, '
    'when it starts again with that server and the new chat is opened, '
    'then the message is in its box, and the server started no chat.',
    (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      final sends = SendsOnDevice();
      setWindowSize(tester, desktopDrawing);
      await openNewChat(
        tester,
        backend,
        overrides: cutOffStart(backend, sends: sends, server: _older),
      );
      holdLaunches(backend);
      await sendFirst(tester);
      await tester.pump(const Duration(seconds: 2));
      await closeWindow(tester);
      backend.launchesAfter = null;
      await _start(tester, backend, sends: sends, server: _older);

      await reopenDraft(tester, words);

      expect(
        (box: written(tester), chats: backend.chats.length),
        (box: words, chats: ChatState.atRest.length),
      );
    },
  );

  testWidgets(
    'Given "Keep it once." added on line 44 as a single comment, which GitHub took, its answer lost on the way, and Ruddr closed two seconds later, '
    'when Ruddr starts again, '
    "then the new note's card is open on its words, saying that it may have been posted.",
    (tester) async {
      final backend = PullReview.backend()
        ..machine = const Machine(host: 'Studio-PC', name: 'Studio-PC');
      final sends = SendsOnDevice();
      await openPicker(tester, backend, sends);
      await writeComment(tester, 'Keep it once.');
      backend.answersLost.add(Future.value());
      await addSingle(tester);
      await tester.pump(const Duration(seconds: 2));
      await closeWindow(tester);

      await openPicker(tester, backend, sends);
      await settle(tester);

      expect(leftOf(tester, backend), (
        posted: 1,
        box: 'Keep it once.',
        why: "Not sent · Studio-PC didn't answer, so it may have posted it.",
      ));
    },
  );

  testWidgets(
    'Given "Keep it once." added on line 44 as a single comment, on its way to GitHub as Ruddr closed, and Ruddr started again and closed two seconds later, '
    'when it starts once more, '
    "then the new note's card is open on its words, saying that GitHub may have taken them.",
    (tester) async {
      final backend = PullReview.backend()
        ..singleCommentAnsweredAfter = Completer<void>().future;
      final sends = SendsOnDevice();
      await openPicker(tester, backend, sends);
      await writeComment(tester, 'Keep it once.');
      await addSingle(tester);
      await tester.pump(const Duration(seconds: 2));
      await closeWindow(tester);
      await openPicker(tester, backend, sends);
      await settle(tester);
      await tester.pump(const Duration(seconds: 2));
      await closeWindow(tester);

      await openPicker(tester, backend, sends);
      await settle(tester);

      expect(leftOf(tester, backend), (
        posted: 1,
        box: 'Keep it once.',
        why:
            "Not sent · GitHub hadn't answered before Ruddr closed, so it may have taken it.",
      ));
    },
  );

  group(
    'Given "B it is." sent in Search as the connection dropped, its draft still on its way to the server, and Ruddr closed two seconds later,',
    () {
      late CutOff backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = _atRest();
        sends = SendsOnDevice();
      });

      Future<void> sendAndClose(WidgetTester tester) async {
        await _start(tester, backend, sends: sends, server: _same);
        await _sendWithDraftOnItsWay(
          tester,
          backend,
          box: field,
          words: 'B it is.',
        );
      }

      testWidgets(
        'when the server has the draft after all, and Ruddr starts again, '
        'then Search has the message once, and its box is empty, on the server too.',
        (tester) async {
          await sendAndClose(tester);

          await backend.setDraft(_search, 'B it is.');
          await _start(tester, backend, sends: sends, server: _same);

          expect(
            (
              reached: backend.reached.join(' / '),
              shown: _shown('B it is.'),
              box: written(tester),
              draft: backend.draftOf(_search)?.text,
            ),
            (reached: 'B it is.', shown: 1, box: '', draft: ''),
          );
        },
      );

      testWidgets(
        'when a server older than Ruddr has the draft after all, and Ruddr starts again with it, '
        'then the message stands Not sent, and its box is empty, on the server too.',
        (tester) async {
          await sendAndClose(tester);

          await backend.setDraft(_search, 'B it is.');
          await _start(tester, backend, sends: sends, server: _older);
          await _waitForItsFate(tester);

          expect(
            (
              reached: backend.reached.length,
              says: linesSaying('Not sent · '),
              box: written(tester),
              draft: backend.draftOf(_search)?.text,
            ),
            (reached: 0, says: 1, box: '', draft: ''),
          );
        },
      );

      testWidgets(
        'when the server has the draft after all, "Ask them first." is written over it on another device, and Ruddr starts again, '
        'then Search has the message once, and its box holds "Ask them first.", on the server too.',
        (tester) async {
          await sendAndClose(tester);

          await backend.setDraft(_search, 'B it is.');
          await backend.setDraft(_search, 'Ask them first.');
          await _start(tester, backend, sends: sends, server: _same);

          expect(
            (
              reached: backend.reached.join(' / '),
              box: written(tester),
              draft: backend.draftOf(_search)?.text,
            ),
            (
              reached: 'B it is.',
              box: 'Ask them first.',
              draft: 'Ask them first.',
            ),
          );
        },
      );

      testWidgets(
        'when the server has the draft after all, Ruddr starts again, and "B it is." is then written on another device, '
        'then the box holds "B it is.".',
        (tester) async {
          await sendAndClose(tester);
          await backend.setDraft(_search, 'B it is.');
          await _start(tester, backend, sends: sends, server: _same);

          await backend.setDraft(_search, 'B it is.');
          await deliver(tester);
          await settle(tester);

          expect(written(tester), 'B it is.');
        },
      );
    },
  );

  testWidgets(
    'Given "Both, please." sent in Design pages\' thread "A context with no window" as the connection dropped, its draft still on its way to the server, and Ruddr closed two seconds later, '
    'when the server has the draft after all, and Ruddr starts again and the thread is opened, '
    "then the reply stands there once, and the thread's box is empty, on the server too.",
    (tester) async {
      final place = (threadDraft(Threaded.context.id) as PlaceBox).place;
      final backend = CutOff(
        chats: [Threaded.chat],
        threads: {Threaded.chat.id: Threaded.items},
        chatThreads: {Threaded.chat.id: Threaded.threads},
        threadItems: Threaded.threadItems,
        clock: drawingClock(threadsTime),
      );
      final sends = SendsOnDevice();
      final box = find.descendant(
        of: find.byType(ThreadBox),
        matching: find.byType(EditableText),
      );
      await startThreaded(
        tester,
        backend,
        overrides: cutOffStart(backend, sends: sends),
      );
      await tester.tap(pillOf(Threaded.context));
      await settle(tester);
      await _sendWithDraftOnItsWay(
        tester,
        backend,
        box: box,
        words: 'Both, please.',
      );

      await backend.setBoxDraft(place, const BoxDraft(text: 'Both, please.'));
      await startThreaded(
        tester,
        backend,
        overrides: cutOffStart(backend, sends: sends),
      );
      await tester.tap(pillOf(Threaded.context));
      await deliver(tester);
      await settle(tester);

      expect(
        (
          reached: backend.reached.join(' / '),
          box: tester.widget<EditableText>(box).controller.text,
          draft: backend.boxDrafts.heldAt(place)?.text,
        ),
        (reached: 'Both, please.', box: '', draft: null),
      );
    },
  );

  group(
    "Given \"Check the margins.\" noted on P8 as the connection dropped, its box's draft still on its way to the server, and Ruddr closed two seconds later,",
    () {
      final box = DraftPlace.decision(DecisionsPage.p8.id);
      late FakeBackend backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = alone(DecisionsPage.p8, DecisionsPage.p8Card);
        sends = SendsOnDevice();
      });

      Future<void> open(WidgetTester tester) => showBesideItsCard(
        tester,
        backend,
        DecisionsPage.p8,
        overrides: cutOffStart(backend, sends: sends),
      );

      Future<void> noteAndClose(WidgetTester tester) async {
        await open(tester);
        backend.boxDrafts.setsWait.add(Completer<void>().future);
        await writeInDecision(tester, 'Check the margins.');
        await tester.pump(draftPause);
        cutOff(backend);
        await clickFoot(tester, 'Send');
        await tester.pump(const Duration(seconds: 2));
        await closeWindow(tester);
      }

      testWidgets(
        'when the server has the draft after all, and Ruddr starts again, '
        'then the server has the note once, and the box is empty, on the server too.',
        (tester) async {
          await noteAndClose(tester);

          backend.boxDrafts.write(
            box,
            const BoxDraft(text: 'Check the margins.'),
          );
          reachAgain(backend);
          await open(tester);
          await settle(tester);

          expect(
            (
              notes: [
                for (final (_, entry) in backend.decided) entry.text,
              ].join(' / '),
              box: boxOfP8(tester),
              draft: backend.boxDrafts.heldAt(box)?.text,
            ),
            (notes: 'Check the margins.', box: '', draft: null),
          );
        },
      );

      testWidgets(
        'when "Check the margins." is written on its option A on another device, and Ruddr starts again, '
        'then the server has the note once, and the box holds "Check the margins.", on A.',
        (tester) async {
          await noteAndClose(tester);

          backend.boxDrafts.write(
            box,
            const BoxDraft(text: 'Check the margins.', extra: '{"pin":"A"}'),
          );
          reachAgain(backend);
          await open(tester);
          await settle(tester);

          expect(
            (
              notes: [
                for (final (_, entry) in backend.decided) entry.text,
              ].join(' / '),
              box: boxOfP8(tester),
              on: backend.boxDrafts.heldAt(box)?.box.extra,
            ),
            (
              notes: 'Check the margins.',
              box: 'Check the margins.',
              on: '{"pin":"A"}',
            ),
          );
        },
      );
    },
  );

  testWidgets(
    "Given \"Too hard for real projects?\" noted on the decisions page's P7 as the connection dropped, its box's draft still on its way to the server, and Ruddr closed two seconds later, "
    'when the server has the draft after all, and Ruddr starts again on the page, '
    'then the server has the note once, and its box is gone, from the server too.',
    (tester) async {
      final box = DraftPlace.page(PagesPage.id);
      final onP7 = ruleClicked();
      final backend = PagesPage.backend();
      final sends = SendsOnDevice();
      final web = FakePageWeb();
      await startWithPage(
        tester,
        backend,
        web,
        overrides: cutOffStart(backend, sends: sends),
      );
      await openPageIn(tester);
      web.shown.tell(onP7);
      await letPageSettle(tester);
      backend.boxDrafts.setsWait.add(Completer<void>().future);
      await tester.enterText(pageWords, 'Too hard for real projects?');
      await tester.pump(draftPause);
      cutOff(backend);
      await tester.tap(pageSend);
      await tester.pump(const Duration(seconds: 2));
      await closeWindow(tester);

      backend.boxDrafts.write(
        box,
        BoxDraft(
          text: 'Too hard for real projects?',
          extra: jsonEncode({noteOn: onP7.toKept()}),
        ),
      );
      reachAgain(backend);
      await startWithPage(
        tester,
        backend,
        FakePageWeb(),
        overrides: cutOffStart(backend, sends: sends),
      );
      await openPageIn(tester);
      await settle(tester);

      expect(
        (
          notes: [
            for (final (_, entry) in backend.pageNotes) entry.words,
          ].join(' / '),
          boxes: newNoteCard.evaluate().length,
          draft: backend.boxDrafts.heldAt(box)?.text,
        ),
        (notes: 'Too hard for real projects?', boxes: 0, draft: null),
      );
    },
  );

  testWidgets(
    "Given a review of PR #212 started with \"Keep it once.\" on line 44 as the connection dropped, its box's draft still on its way to the server, and Ruddr closed two seconds later, "
    'when the server has the draft after all, and Ruddr starts again on the review, '
    'then the server has the comment once, and its box is gone, from the server too.',
    (tester) async {
      final box = DraftPlace.page(ReviewPage.id);
      final onLine44 = ReviewNoteBox(
        lines: (
          file: ReviewPage.picker,
          first: 44,
          last: 44,
          side: CodeSide.head,
        ),
        at: ReviewPage.second,
      );
      final backend = PullReview.backend();
      final sends = SendsOnDevice();
      await openPicker(tester, backend, sends);
      backend.boxDrafts.setsWait.add(Completer<void>().future);
      await writeComment(tester, 'Keep it once.');
      await tester.pump(draftPause);
      cutOff(backend);
      await clickInNewNote(tester, 'Start a review');
      await tester.pump(const Duration(seconds: 2));
      await closeWindow(tester);

      backend.boxDrafts.write(
        box,
        BoxDraft(
          text: 'Keep it once.',
          extra: jsonEncode({noteOn: onLine44.toKept()}),
        ),
      );
      reachAgain(backend);
      await openPicker(tester, backend, sends);
      await settle(tester);

      expect(
        (
          comments: [
            for (final (_, _, _, words, now: _) in backend.reviewLineComments)
              words,
          ].join(' / '),
          boxes: newNoteBox.evaluate().length,
          draft: backend.boxDrafts.heldAt(box)?.text,
        ),
        (comments: 'Keep it once.', boxes: 0, draft: null),
      );
    },
  );

  group(
    'Given "Check the margins." noted on P8, which the server refused as "the disk is full", and back in its box,',
    () {
      late FakeBackend backend;
      late SendsOnDevice sends;
      final box = DraftPlace.decision(DecisionsPage.p8.id);

      setUp(() {
        backend = alone(DecisionsPage.p8, DecisionsPage.p8Card)
          ..refusals[DecisionsPage.p8.id] = 'the disk is full';
        sends = SendsOnDevice();
      });

      Future<void> show(WidgetTester tester) async {
        await showBesideItsCard(
          tester,
          backend,
          DecisionsPage.p8,
          overrides: cutOffStart(backend, sends: sends, server: _same),
        );
        await deliver(tester);
        await settle(tester);
      }

      Future<void> noteIt(WidgetTester tester) async {
        await show(tester);
        await writeInDecision(tester, 'Check the margins.');
        await tester.tap(footSend);
        await deliver(tester);
        await settle(tester);
        await tester.pump(const Duration(seconds: 2));
      }

      ({String box, int says}) left(WidgetTester tester) => (
        box: boxOfP8(tester),
        says: inPanel(
          find.textContaining('Not sent · the disk is full'),
        ).evaluate().length,
      );

      testWidgets('when Ruddr is closed and starts again, '
          'then the words are in the box, saying why.', (tester) async {
        await noteIt(tester);

        await closeWindow(tester);
        await show(tester);

        expect(left(tester), (box: 'Check the margins.', says: 1));
      });

      testWidgets(
        'when they are written on to "Check the small margin.", and Ruddr is closed two seconds later and starts again, '
        'then the new words are in the box, saying why.',
        (tester) async {
          await noteIt(tester);

          await writeInDecision(tester, 'Check the small margin.');
          await tester.pump(const Duration(seconds: 2));
          await closeWindow(tester);
          await show(tester);

          expect(left(tester), (box: 'Check the small margin.', says: 1));
        },
      );

      testWidgets(
        'when Ruddr is closed, the box is cleared on another device, and Ruddr starts again, '
        'then the box is empty, saying nothing, and the device keeps nothing of it.',
        (tester) async {
          await noteIt(tester);

          await closeWindow(tester);
          backend.boxDrafts.write(box, BoxDraft.none);
          await show(tester);

          expect(
            (left: left(tester), kept: sends.holds),
            (left: (box: '', says: 0), kept: null),
          );
        },
      );

      testWidgets('when the box is cleared, '
          'then the device keeps nothing of it.', (tester) async {
        await noteIt(tester);

        await writeInDecision(tester, '');
        await deliver(tester);

        expect(sends.holds, isNull);
      });
    },
  );
}
