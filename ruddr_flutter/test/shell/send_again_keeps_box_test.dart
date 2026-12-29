import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart'
    show BoxDraft, DraftPlace;
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/kept_boxes.dart' show PlaceBox;
import 'package:ruddr_flutter/src/shell/thread_state.dart' show threadDraft;

import '../support/app.dart';
import '../support/captures.dart' show desktopDrawing;
import '../support/cut_off.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/fixtures.dart';
import '../support/kept_not_sent.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show setPhoneDrawingSize, setWindowSize;
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'answer_on_its_way_test.dart' show boxOfP8;
import 'answer_unreached_test.dart' show alone, showBesideItsCard;
import 'composer_test.dart' show written;
import 'new_chat_test.dart' show SlowStarts;
import 'on_its_way_test.dart' show send;
import 'page_pane_test.dart' show ruleClicked, sendNote;
import 'review_note_card_test.dart' show clickInNewNote;
import 'single_comment_once_test.dart' show openPicker, writeComment;
import 'staged_test.dart'
    show codex, efforts, openSearch, pressCtrlS, searchStaging, serverStages;

// Only a Send pressed in a box empties that box (A612): Send again under a
// message Not sent, and one that goes by itself once the server is back, leave
// what you've begun there since, here or on another device. The message's own
// words, still the box's draft, go with it.

final _search = ChatState.search.id;

/// The numbers of the server's build: one older than the app's, 7, which may
/// take one send twice, so that a lost one stands Not sent, and the app's own.
const _older = 6;
const _same = 7;

/// Starts Ruddr on [backend], its server's build numbered [server], with
/// [sends] the device's file, and opens Search, on the phone when [phone].
Future<void> _openSearch(
  WidgetTester tester,
  CutOff backend, {
  required SendsOnDevice sends,
  required int server,
  bool phone = false,
}) async {
  phone ? setPhoneDrawingSize(tester) : setWindowSize(tester, desktopDrawing);
  await pumpApp(
    tester,
    backend: backend,
    overrides: cutOffStart(backend, sends: sends, server: server),
  );
  await showChat(tester, _search);
  await deliver(tester);
  await settle(tester);
}

/// The connection to [backend] is back, and the 10 s pass in which a send's
/// message can still come, so that the server says it has none.
Future<void> _comeBackWithoutIt(WidgetTester tester, CutOff backend) async {
  await comeBack(tester, backend);
  await tester.pump(const Duration(seconds: 10));
  await deliver(tester);
  await settle(tester);
}

/// Presses Send again, and lets what it moves settle, and what's in the box be
/// written to the server.
Future<void> _sendAgain(WidgetTester tester) async {
  await tester.tap(find.text('Send again'));
  await deliver(tester);
  await settle(tester);
  await _pauseWriting(tester);
}

/// Lets the pause pass after which what you wrote goes to the server.
Future<void> _pauseWriting(WidgetTester tester) async {
  await tester.pump(draftPause);
  await deliver(tester);
  await settle(tester);
}

void main() {
  readsSemantics();

  group(
    'Given "B it is." standing Not sent in Search, sent to a server older than Ruddr as its connection dropped,',
    () {
      late CutOff backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = CutOff(
          chats: ChatState.atRest,
          threads: {_search: ChatState.searchThread},
          clock: drawingClock(),
        );
        sends = SendsOnDevice();
      });

      Future<void> standNotSent(
        WidgetTester tester, {
        bool phone = false,
      }) async {
        await _openSearch(
          tester,
          backend,
          sends: sends,
          server: _older,
          phone: phone,
        );
        backend.goAway();
        await send(tester, 'B it is.');
        await _comeBackWithoutIt(tester, backend);
      }

      /// What reached Search, and what its box holds, here and on the server.
      ({String reached, String box, String? draft}) left(WidgetTester tester) =>
          (
            reached: backend.reached.join(' / '),
            box: written(tester),
            draft: backend.draftOf(_search)?.text,
          );

      testWidgets(
        'when "Also the" is begun in its box, and Send again is pressed, '
        'then Search has the message, and the box holds "Also the", on the server too.',
        (tester) async {
          await standNotSent(tester);
          await writeInComposer(tester, 'Also the');
          await _pauseWriting(tester);

          await _sendAgain(tester);

          expect(left(tester), (
            reached: 'B it is.',
            box: 'Also the',
            draft: 'Also the',
          ));
        },
      );

      testWidgets(
        'when "Also the" is begun in its box on the phone, and Send again is pressed there, '
        'then Search has the message, and the box holds "Also the", on the server too.',
        (tester) async {
          await standNotSent(tester, phone: true);
          await writeInComposer(tester, 'Also the');
          await _pauseWriting(tester);

          await _sendAgain(tester);

          expect(left(tester), (
            reached: 'B it is.',
            box: 'Also the',
            draft: 'Also the',
          ));
        },
      );

      testWidgets(
        'when "From the laptop" is written in its box on another device, and Send again is pressed, '
        'then Search has the message, and the box holds "From the laptop", on the server too.',
        (tester) async {
          await standNotSent(tester);
          backend.writeDraftElsewhere(_search, 'From the laptop');
          await deliver(tester);

          await _sendAgain(tester);

          expect(left(tester), (
            reached: 'B it is.',
            box: 'From the laptop',
            draft: 'From the laptop',
          ));
        },
      );

      testWidgets(
        'when "Also the" is begun in its box, Ruddr is closed and started again, and Send again is pressed, '
        'then Search has the message, and the box holds "Also the", on the server too.',
        (tester) async {
          await standNotSent(tester);
          await writeInComposer(tester, 'Also the');
          await _pauseWriting(tester);
          await closeWindow(tester);
          await _openSearch(tester, backend, sends: sends, server: _older);

          await _sendAgain(tester);

          expect(left(tester), (
            reached: 'B it is.',
            box: 'Also the',
            draft: 'Also the',
          ));
        },
      );

      testWidgets(
        'when "Also the" is begun in its box, Send again is pressed with the connection gone, and Ruddr is closed and started again with a server as new as Ruddr, '
        'then Search has the message, and the box holds "Also the", on the server too.',
        (tester) async {
          await standNotSent(tester);
          await writeInComposer(tester, 'Also the');
          await _pauseWriting(tester);
          backend.goAway();
          await _sendAgain(tester);
          await closeWindow(tester);
          backend.comeBack();

          await _openSearch(tester, backend, sends: sends, server: _same);
          await _pauseWriting(tester);

          expect(left(tester), (
            reached: 'B it is.',
            box: 'Also the',
            draft: 'Also the',
          ));
        },
      );
    },
  );

  group(
    'Given "Both widths" standing Not sent in Search, which its server, older than Ruddr, still holds as its draft,',
    () {
      late CutOff backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = CutOff(
          chats: ChatState.atRest,
          threads: {_search: ChatState.searchThread},
          clock: drawingClock(),
        );
        sends = SendsOnDevice();
      });

      /// What the server held as the draft once the message stood so.
      Future<String?> standNotSent(WidgetTester tester) async {
        await _openSearch(tester, backend, sends: sends, server: _older);
        await writeInComposer(tester, 'Both widths');
        await _pauseWriting(tester);
        backend.goAway();
        await ctrlEnter(tester);
        await settle(tester);
        await _comeBackWithoutIt(tester, backend);
        return backend.draftOf(_search)?.text;
      }

      testWidgets(
        'when Send again is pressed, '
        'then Search has the message, and its box is empty, on the server too.',
        (tester) async {
          final before = await standNotSent(tester);

          await _sendAgain(tester);

          expect(
            (
              before: before,
              reached: backend.reached.join(' / '),
              box: written(tester),
              draft: backend.draftOf(_search)?.text,
            ),
            (before: 'Both widths', reached: 'Both widths', box: '', draft: ''),
          );
        },
      );

      testWidgets(
        'when Ruddr is closed and started again, and Send again is pressed, '
        'then Search has the message, and its box is empty, on the server too.',
        (tester) async {
          final before = await standNotSent(tester);
          await closeWindow(tester);
          await _openSearch(tester, backend, sends: sends, server: _older);

          await _sendAgain(tester);

          expect(
            (
              before: before,
              reached: backend.reached.join(' / '),
              box: written(tester),
              draft: backend.draftOf(_search)?.text,
            ),
            (before: 'Both widths', reached: 'Both widths', box: '', draft: ''),
          );
        },
      );
    },
  );

  group(
    'Given "And the empty state." left Not sent in Search by the server, as its agent ended,',
    () {
      late CutOff backend;

      setUp(
        () => backend = searchKeeping([
          keptMessage('And the empty state.', notSent: 'its agent ended'),
        ]),
      );

      Future<void> open(WidgetTester tester) =>
          _openSearch(tester, backend, sends: SendsOnDevice(), server: _same);

      testWidgets(
        'when "Also the" is begun in its box, and Send again is pressed, '
        'then the server sends it, and the box holds "Also the", on the server too.',
        (tester) async {
          await open(tester);
          await writeInComposer(tester, 'Also the');
          await _pauseWriting(tester);

          await _sendAgain(tester);

          expect(
            (
              again: backend.sentAgain.length,
              box: written(tester),
              draft: backend.draftOf(_search)?.text,
            ),
            (again: 1, box: 'Also the', draft: 'Also the'),
          );
        },
      );

      testWidgets(
        'when "From the laptop" is written in its box on another device, and Send again is pressed, '
        'then the server sends it, and the box holds "From the laptop", on the server too.',
        (tester) async {
          await open(tester);
          backend.writeDraftElsewhere(_search, 'From the laptop');
          await deliver(tester);

          await _sendAgain(tester);

          expect(
            (
              again: backend.sentAgain.length,
              box: written(tester),
              draft: backend.draftOf(_search)?.text,
            ),
            (again: 1, box: 'From the laptop', draft: 'From the laptop'),
          );
        },
      );
    },
  );

  group(
    'Given "Both, please." sent in Design pages\' thread "A context with no window" as the connection dropped,',
    () {
      final place = (threadDraft(Threaded.context.id) as PlaceBox).place;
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

      Future<void> open(WidgetTester tester, {required int server}) async {
        await startThreaded(
          tester,
          backend,
          overrides: cutOffStart(backend, sends: sends, server: server),
        );
        await openContextCard(tester);
        await deliver(tester);
        await settle(tester);
      }

      Future<void> reply(WidgetTester tester, {required int server}) async {
        await open(tester, server: server);
        backend.goAway();
        await tester.enterText(contextBoxField, 'Both, please.');
        await ctrlEnter(tester);
        await settle(tester);
      }

      /// What reached the thread, and what its box holds, here and on the
      /// server.
      ({String reached, String box, String? draft}) left(WidgetTester tester) =>
          (
            reached: backend.reached.join(' / '),
            box: textIn(tester, contextBoxField),
            draft: backend.boxDrafts.heldAt(place)?.text,
          );

      testWidgets(
        'when it stands Not sent, as the server is older than Ruddr, "Both, now" is begun in the box, and Send again is pressed, '
        'then the thread has the reply, and the box holds "Both, now", on the server too.',
        (tester) async {
          await reply(tester, server: _older);
          await _comeBackWithoutIt(tester, backend);
          await tester.enterText(contextBoxField, 'Both, now');
          await _pauseWriting(tester);

          await _sendAgain(tester);

          expect(left(tester), (
            reached: 'Both, please.',
            box: 'Both, now',
            draft: 'Both, now',
          ));
        },
      );

      testWidgets(
        'when it stands Not sent, as the server is older than Ruddr, "From the laptop" is written in the box on another device, and Send again is pressed, '
        'then the thread has the reply, and the box holds "From the laptop", on the server too.',
        (tester) async {
          await reply(tester, server: _older);
          await _comeBackWithoutIt(tester, backend);
          backend.boxDrafts.write(
            place,
            const BoxDraft(text: 'From the laptop'),
          );
          await deliver(tester);

          await _sendAgain(tester);

          expect(left(tester), (
            reached: 'Both, please.',
            box: 'From the laptop',
            draft: 'From the laptop',
          ));
        },
      );

      testWidgets(
        'when it stands Not sent, as the server is older than Ruddr, "Both, now" is begun in the box, Ruddr is closed and started again, and Send again is pressed, '
        'then the thread has the reply, and the box holds "Both, now", on the server too.',
        (tester) async {
          await reply(tester, server: _older);
          await _comeBackWithoutIt(tester, backend);
          await tester.enterText(contextBoxField, 'Both, now');
          await _pauseWriting(tester);
          await closeWindow(tester);
          await open(tester, server: _older);

          await _sendAgain(tester);

          expect(left(tester), (
            reached: 'Both, please.',
            box: 'Both, now',
            draft: 'Both, now',
          ));
        },
      );

      testWidgets(
        'when "Both, now" is begun in the box, and a server as new as Ruddr is back, '
        'then the thread has the reply, and the box holds "Both, now", on the server too.',
        (tester) async {
          await reply(tester, server: _same);
          await tester.enterText(contextBoxField, 'Both, now');
          await _pauseWriting(tester);

          await comeBack(tester, backend);
          await _pauseWriting(tester);

          expect(left(tester), (
            reached: 'Both, please.',
            box: 'Both, now',
            draft: 'Both, now',
          ));
        },
      );
    },
  );

  testWidgets(
    'Given "Check the margins." noted on P8 as the connection dropped, '
    'when "Keep the small margin." is begun in its box, and the server is back, '
    'then the server has the note, and the box holds "Keep the small margin.", on the server too.',
    (tester) async {
      final backend = alone(DecisionsPage.p8, DecisionsPage.p8Card);
      await showBesideItsCard(
        tester,
        backend,
        DecisionsPage.p8,
        overrides: cutOffStart(backend, sends: SendsOnDevice()),
      );
      cutOff(backend);
      await writeInDecision(tester, 'Check the margins.');
      await clickFoot(tester, 'Send');
      await settle(tester);

      await writeInDecision(tester, 'Keep the small margin.');
      await _pauseWriting(tester);
      reachAgain(backend);
      await deliver(tester);
      await settle(tester);
      await _pauseWriting(tester);

      expect(
        (
          notes: [
            for (final (_, entry) in backend.decided) entry.text,
          ].join(' / '),
          box: boxOfP8(tester),
          draft: backend.boxDrafts
              .heldAt(DraftPlace.decision(DecisionsPage.p8.id))
              ?.text,
        ),
        (
          notes: 'Check the margins.',
          box: 'Keep the small margin.',
          draft: 'Keep the small margin.',
        ),
      );
    },
  );

  testWidgets(
    "Given \"Too hard for real projects?\" noted on the decisions page's P7 as the connection dropped, "
    'when "Say which ones." is written in the box of a new note on another device, and the server is back, '
    'then the server has the note, and still holds "Say which ones.".',
    (tester) async {
      final place = DraftPlace.page(PagesPage.id);
      final backend = PagesPage.backend();
      final web = FakePageWeb();
      await startWithPage(
        tester,
        backend,
        web,
        overrides: cutOffStart(backend, sends: SendsOnDevice()),
      );
      await openPageIn(tester);
      web.shown.tell(ruleClicked());
      await letPageSettle(tester);
      cutOff(backend);
      await sendNote(tester, 'Too hard for real projects?');

      backend.boxDrafts.write(place, const BoxDraft(text: 'Say which ones.'));
      reachAgain(backend);
      await deliver(tester);
      await letPageSettle(tester);
      await _pauseWriting(tester);

      expect(
        (
          notes: [
            for (final (_, entry) in backend.pageNotes) entry.words,
          ].join(' / '),
          draft: backend.boxDrafts.heldAt(place)?.text,
        ),
        (notes: 'Too hard for real projects?', draft: 'Say which ones.'),
      );
    },
  );

  testWidgets(
    'Given a review of PR #212 started with "Keep it once." on line 44 as the connection dropped, '
    'when "Name it once." is written in the box of a new note on another device, and the server is back, '
    'then the server has the comment, and still holds "Name it once.".',
    (tester) async {
      final place = DraftPlace.page(ReviewPage.id);
      final backend = PullReview.backend();
      await openPicker(tester, backend, SendsOnDevice());
      cutOff(backend);
      await writeComment(tester, 'Keep it once.');
      await clickInNewNote(tester, 'Start a review');

      backend.boxDrafts.write(place, const BoxDraft(text: 'Name it once.'));
      reachAgain(backend);
      await deliver(tester);
      await settle(tester);
      await _pauseWriting(tester);

      expect(
        (
          comments: [
            for (final (_, _, _, words, now: _) in backend.reviewLineComments)
              words,
          ].join(' / '),
          draft: backend.boxDrafts.heldAt(place)?.text,
        ),
        (comments: 'Keep it once.', draft: 'Name it once.'),
      );
    },
  );

  testWidgets(
    "Given On the picker's card, keep the efforts on one row. staged in Search as the connection dropped, and Ruddr closed on it, "
    'when "From the laptop" is written in its box on another device, and Ruddr starts again with the server there, '
    'then the server stages it, and the box holds "From the laptop", on the server too.',
    (tester) async {
      final backend = searchStaging([codex]);
      final sends = SendsOnDevice();
      await openSearch(
        tester,
        backend,
        words: efforts,
        overrides: cutOffStart(backend, sends: sends),
      );
      cutOff(backend);
      await pressCtrlS(tester);
      await settle(tester);
      await closeWindow(tester);

      backend.writeDraftElsewhere(_search, 'From the laptop');
      reachAgain(backend);
      await openSearch(
        tester,
        backend,
        words: '',
        overrides: cutOffStart(backend, sends: sends),
      );
      await _pauseWriting(tester);

      expect(
        (
          staged: serverStages(backend).join(' / '),
          box: written(tester),
          draft: backend.draftOf(_search)?.text,
        ),
        (
          staged: '$efforts / $codex',
          box: 'From the laptop',
          draft: 'From the laptop',
        ),
      );
    },
  );

  testWidgets(
    'Given a new chat whose agent is still starting on "Plan the release.", and "Then the notes." sent in it, '
    'when "And the" is begun in its box, and its agent starts, '
    'then the chat has the second message, and the box holds "And the", on the server too.',
    (tester) async {
      const started = ChatId(9);
      final backend = SlowStarts(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await showChat(tester, _search);
      await tapPlus(tester);
      await settle(tester);
      await sendFromComposer(tester, 'Plan the release.');
      await settle(tester);
      await sendFromComposer(tester, 'Then the notes.');
      await settle(tester);

      await writeInComposer(tester, 'And the');
      await _pauseWriting(tester);
      backend.letThrough();
      await deliver(tester);
      await settle(tester);
      await _pauseWriting(tester);

      expect(
        (
          sent: [
            for (final (chat, words) in backend.sent)
              if (chat == started) words,
          ].join(' / '),
          box: written(tester),
          draft: backend.draftOf(started)?.text,
        ),
        (sent: 'Then the notes.', box: 'And the', draft: 'And the'),
      );
    },
  );

  testWidgets(
    'Given a new chat whose agent is still starting on "Plan the release.", and "Then the notes." left in its box for a while, then sent, '
    'when its agent starts, '
    'then the chat has the second message, and the box is empty, on the server too.',
    (tester) async {
      const started = ChatId(9);
      final backend = SlowStarts(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await showChat(tester, _search);
      await tapPlus(tester);
      await settle(tester);
      await sendFromComposer(tester, 'Plan the release.');
      await settle(tester);
      await writeInComposer(tester, 'Then the notes.');
      await _pauseWriting(tester);
      await ctrlEnter(tester);
      await settle(tester);

      backend.letThrough();
      await deliver(tester);
      await settle(tester);
      await _pauseWriting(tester);

      expect(
        (
          sent: [
            for (final (chat, words) in backend.sent)
              if (chat == started) words,
          ].join(' / '),
          box: written(tester),
          draft: backend.draftOf(started)?.text ?? '',
        ),
        (sent: 'Then the notes.', box: '', draft: ''),
      );
    },
  );
}
