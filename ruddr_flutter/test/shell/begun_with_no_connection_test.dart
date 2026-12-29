import 'dart:async';

import 'package:clock/clock.dart' show Clock;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/kept_sends.dart' show keptAfter;
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadView;

import '../support/app.dart';
import '../support/begun.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/cut_off.dart' hide closeWindow;
import '../support/fixtures.dart';
import '../support/handed_view.dart' show closeRuddr;
import '../support/images.dart' hide typeInComposer;
import '../support/motion.dart' show settle;
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'composer_test.dart' show written;
import 'not_sent_in_every_box_test.dart' show newThreadFields;
import 'staged_test.dart' show pressCtrlS;

// What you begin with no connection is this device's until the server is
// back, and stays through a quit (A533; chat.md, *Your draft follows you*).

/// The new thread's box of Design pages, as the server keeps it.
final newThreadBoxOfDesign = DraftPlace.chat(Threaded.chat.id, 'thread');

/// Design pages and its threads, on a server whose connection can go.
CutOff designPages() => CutOff(
  chats: [Threaded.chat],
  projects: Projects.all,
  threads: {Threaded.chat.id: Threaded.items},
  chatThreads: {Threaded.chat.id: Threaded.threads},
  threadItems: Threaded.threadItems,
  clock: drawingClock(threadsTime),
);

/// The shell page's chats at rest, on a server whose connection can go, its
/// clock [ahead] of the device's.
CutOff atRest({Duration ahead = Duration.zero}) => CutOff(
  chats: ChatState.atRest,
  threads: {ChatState.search.id: ChatState.searchThread},
  clock: drawingClock(ChatState.drawnAt.add(ahead)),
);

/// Opens Search on [backend] on [device]'s desktop, with the images [given]
/// has where any. A restarted desktop can keep using the same [clock].
Future<void> openSearchOn(
  WidgetTester tester,
  CutOff backend,
  Device device, {
  GivenImages? given,
  Clock? clock,
}) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: clock,
    overrides: [
      ...cutOffStart(backend, sends: device.file),
      ?given?.override,
    ],
  );
  await showChat(tester, ChatState.search.id);
}

void main() {
  group(
    'Given a new thread titled Round 5, "What waits for it?" typed in its box with the connection gone,',
    () {
      late CutOff backend;
      late Device desktop;

      setUp(() {
        backend = designPages();
        desktop = Device();
      });

      Future<void> typeIt(WidgetTester tester) async {
        await showThreads(tester, backend, overrides: desktop.start);
        backend.goAway();
        await deliver(tester);
        await type(tester, newThreadFields.first, 'Round 5');
        await type(tester, newThreadFields.last, 'What waits for it?');
        await tester.pump(draftPause);
        await tester.pump(keptAfter);
      }

      testWidgets(
        'when you quit Ruddr and open its Threads again, the connection still gone, '
        'then the box holds the title and the words.',
        (tester) async {
          await typeIt(tester);

          await closeRuddr(tester);
          await showThreads(tester, backend, overrides: desktop.start);

          expect(
            (
              heldIn(tester, newThreadFields.first),
              heldIn(tester, newThreadFields.last),
            ),
            ('Round 5', 'What waits for it?'),
          );
        },
      );

      testWidgets('when the connection is back, '
          'then the server has the title and the words.', (tester) async {
        await typeIt(tester);

        await comeBack(tester, backend);

        final held = backend.boxDrafts.heldAt(newThreadBoxOfDesign);
        expect((held?.title, held?.text), ('Round 5', 'What waits for it?'));
      });

      testWidgets(
        'when you quit, and open Ruddr with the connection back, '
        'then the server has the words, and this device keeps nothing of them.',
        (tester) async {
          await typeIt(tester);
          await closeRuddr(tester);
          backend.comeBack();

          await showThreads(tester, backend, overrides: desktop.start);
          await tester.pump(draftPause);
          await deliver(tester);

          expect(
            (
              backend.boxDrafts.heldAt(newThreadBoxOfDesign)?.text,
              desktop.keeps,
            ),
            ('What waits for it?', false),
          );
        },
      );
    },
  );

  group(
    'Given "Both widths." typed in Search on the desktop with the connection gone,',
    () {
      late CutOff backend;
      late Device desktop;

      setUp(() {
        backend = atRest();
        desktop = Device();
      });

      Future<void> typeIt(WidgetTester tester) async {
        await openSearchOn(tester, backend, desktop);
        backend.goAway();
        await deliver(tester);
        await tester.pump(const Duration(minutes: 2));
        await type(tester, composerField, 'Both widths.');
        await tester.pump(draftPause);
        await tester.pump(keptAfter);
      }

      testWidgets(
        'when your phone writes "Search first." there a minute later, and the connection is back, '
        'then the box holds what your phone wrote.',
        (tester) async {
          await typeIt(tester);
          await tester.pump(const Duration(minutes: 1));
          backend.writeDraftElsewhere(ChatState.search.id, 'Search first.');

          await comeBack(tester, backend);

          expect(written(tester), 'Search first.');
        },
      );

      testWidgets(
        'when you send it, quit, and open Ruddr again, the connection still gone, '
        'then the box is empty, the message on its way in the chat.',
        (tester) async {
          await typeIt(tester);
          await ctrlEnter(tester);
          await tester.pump(keptAfter);

          await closeRuddr(tester);
          await openSearchOn(tester, backend, desktop);

          expect(
            (
              written(tester),
              find
                  .descendant(
                    of: find.byType(ThreadView),
                    matching: find.text('Both widths.', findRichText: true),
                  )
                  .evaluate()
                  .length,
            ),
            ('', 1),
          );
        },
      );
    },
  );

  testWidgets(
    'Given "Search first." written in Search by your phone, and "Both widths." typed over it a minute later on the desktop, its connection gone, '
    'when the connection is back, '
    'then the server has what the desktop typed.',
    (tester) async {
      final backend = atRest();
      final desktop = Device();
      await openSearchOn(tester, backend, desktop);
      backend.goAway();
      await deliver(tester);
      backend.writeDraftElsewhere(ChatState.search.id, 'Search first.');
      await tester.pump(const Duration(minutes: 1));
      await type(tester, composerField, 'Both widths.');
      await tester.pump(draftPause);
      await tester.pump(keptAfter);

      await comeBack(tester, backend);
      await tester.pump(draftPause);
      await deliver(tester);

      expect(written(tester), 'Both widths.');
    },
  );

  testWidgets(
    'Given a picture pasted in Search after "Look at " with the connection gone, '
    'when you quit Ruddr and open Search again, the connection still gone, '
    'then the box has the picture where it stood.',
    (tester) async {
      final backend = atRest();
      final desktop = Device();
      final given = GivenImages(clipboard: searchScreen());
      await openSearchOn(tester, backend, desktop, given: given);
      backend.goAway();
      await deliver(tester);
      await tester.tap(composerField);
      await type(tester, composerField, 'Look at ');
      await pasteWithCtrlV(tester);
      await tester.pump(draftPause);
      await tester.pump(keptAfter);

      await closeRuddr(tester);
      await openSearchOn(tester, backend, desktop);
      await settle(tester);

      expect(drawnInComposer(tester), startsWith('Look at <1>'));
    },
  );

  testWidgets(
    "Given Search's server with the \"Look at \" you wrote there, its picture after it still on its way up, "
    'when you quit Ruddr and open Search again, '
    'then the box has the picture where it stood.',
    (tester) async {
      final backend = atRest();
      final desktop = Device();
      backend.boxDrafts.putUpsWait.add(Completer<void>().future);
      await openSearchOn(
        tester,
        backend,
        desktop,
        given: GivenImages(clipboard: searchScreen()),
      );
      await tester.tap(composerField);
      await type(tester, composerField, 'Look at ');
      await pasteWithCtrlV(tester);
      await tester.pump(draftPause);
      await deliver(tester);

      await closeRuddr(tester);
      await openSearchOn(tester, backend, desktop);
      await deliver(tester);
      await settle(tester);

      expect(drawnInComposer(tester), startsWith('Look at <1>'));
    },
  );

  testWidgets(
    "Given \"Look at \" and a picture on its way up in Search's box, which this device keeps meanwhile, "
    'when you stage them, the picture gets there, and you quit Ruddr and open Search again, '
    'then the box is empty.',
    (tester) async {
      final backend = atRest();
      final desktop = Device();
      final up = Completer<void>();
      backend.boxDrafts.putUpsWait.add(up.future);
      await openSearchOn(
        tester,
        backend,
        desktop,
        given: GivenImages(clipboard: searchScreen()),
      );
      await tester.tap(composerField);
      await type(tester, composerField, 'Look at ');
      await pasteWithCtrlV(tester);
      await tester.pump(draftPause);
      await deliver(tester);
      final kept = desktop.keeps;

      await pressCtrlS(tester);
      up.complete();
      await deliver(tester);
      await closeRuddr(tester);
      await openSearchOn(tester, backend, desktop);
      await deliver(tester);

      expect((kept, written(tester)), (true, ''));
    },
  );

  testWidgets(
    "Given a desktop whose clock runs ten minutes behind its server's, \"Both widths\" kept of Search's box, and \", please.\" typed after it as the connection went, "
    'when you quit Ruddr, the connection comes back and you open Search again, '
    'then the box holds all you typed.',
    (tester) async {
      final backend = atRest(ahead: const Duration(minutes: 10));
      final desktop = Device();
      await openSearchOn(tester, backend, desktop);
      await type(tester, composerField, 'Both widths');
      await tester.pump(draftPause);
      await deliver(tester);
      backend.goAway();
      await deliver(tester);
      await type(tester, composerField, 'Both widths, please.');
      await tester.pump(draftPause);
      await tester.pump(keptAfter);

      await closeRuddr(tester);
      backend.comeBack();
      await openSearchOn(tester, backend, desktop);
      await deliver(tester);

      expect(written(tester), 'Both widths, please.');
    },
  );
}
