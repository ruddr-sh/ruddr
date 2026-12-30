import 'dart:async';
import 'dart:convert' show jsonEncode;

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show YourImage;
import 'package:ruddr_flutter/src/shell/composer_images.dart' show ImageChip;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/kept_boxes.dart' show noteOn;
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadView;

import '../support/app.dart';
import '../support/begun.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/fixtures.dart';
import '../support/handed_view.dart' show closeRuddr;
import '../support/images.dart' hide typeInComposer;
import '../support/motion.dart' show midMotion, opacityOf, settle;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone_decision.dart';
import '../support/semantics.dart';
import '../support/shortcuts.dart' show picksIn;
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'begun_with_no_connection_test.dart' show newThreadBoxOfDesign;
import 'composer_test.dart' show written;
import 'new_chat_draft_test.dart' show draftLines;
import 'not_sent_in_every_box_test.dart' show composeOnTheRule, newThreadFields;
import 'page_pane_test.dart' show pageWords, ruleClicked;
import 'staged_test.dart' show pressCtrlS, serverStages;

// What you've begun writing on one of your devices, on the other (A533;
// chat.md, *Your draft follows you*): the server keeps it, with its pictures
// where they stood and its chips.

/// P8's box, as the server keeps it.
final p8Box = DraftPlace.decision(DecisionsPage.p8.id);

/// A picture of 320 by 160, in the box before "then the belt".
final gauge = searchScreen(width: 320, height: 160);

/// What your phone wrote in a box, once it has put [gauge] up: "Look at", the
/// picture, "in #docs/belt.md", whose file it picked, with the [title] and the
/// [extra] of a box that has them, and what a [newChat] is set to.
Future<BoxDraft> beltDraft(
  FakeBackend backend, {
  String title = '',
  String? extra,
  NewChatDraft? newChat,
}) async {
  final id = await backend.boxDrafts.putUp(
    YourImage(name: 'gauge.png', bytes: gauge),
  );
  return BoxDraft(
    text: 'Look at  in #docs/belt.md',
    images: [DraftImage(id: id, name: 'gauge.png', at: 8)],
    chips: const [
      MessageChip(
        kind: ChipKind.file,
        start: 12,
        end: 25,
        value: 'docs/belt.md',
      ),
    ],
    title: title,
    extra: extra,
    newChat: newChat,
  );
}

/// Your phone writes [beltDraft] in P8's box.
Future<void> phoneWritesInP8(FakeBackend backend) async =>
    backend.boxDrafts.write(p8Box, await beltDraft(backend));

/// What [field] holds of [beltDraft]: its words up to the file, the picture
/// where it stands among them, the files that stand as chips, and how many
/// chips show [gauge] itself.
(String, String, int) beltIn(WidgetTester tester, Finder field) => (
  drawnInField(tester, field).split('in ').first,
  picksIn(tester, field).join(', '),
  imageOf(gauge, within: find.byType(ImageChip)).evaluate().length,
);

/// [beltDraft] as it stands in a box, as [beltIn] reads it.
const beltStands = ('Look at <1> ', '#docs/belt.md', 1);

/// Opens Search on the desktop on [backend], with [overrides].
Future<void> openSearch(
  WidgetTester tester,
  FakeBackend backend, {
  List<Override> overrides = const [],
}) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    overrides: overrides,
  );
  await showChat(tester, ChatState.search.id);
}

void main() {
  readsSemantics();

  group('Given P8 open on the desktop, its box empty,', () {
    late FakeBackend backend;

    setUp(() {
      backend = DecisionsPage.backend();
    });

    group(
      'when your phone writes "Look at", pastes gauge.png and picks docs/belt.md in its box,',
      () {
        Future<void> hearIt(WidgetTester tester) async {
          await showDecision(tester, backend, DecisionsPage.p8.id);
          await phoneWritesInP8(backend);
          await deliver(tester);
          await settle(tester);
        }

        testWidgets('then the box has the picture where it stood.', (
          tester,
        ) async {
          await hearIt(tester);

          expect(
            drawnInField(tester, decisionWords),
            startsWith('Look at <1> in '),
          );
        });

        testWidgets("then the picture's chip shows it.", (tester) async {
          await hearIt(tester);

          expect(imageOf(gauge, within: find.byType(ImageChip)), findsOne);
        });

        testWidgets('then the file stands as its chip.', (tester) async {
          await hearIt(tester);

          expect(picksIn(tester, decisionWords), ['#docs/belt.md']);
        });
      },
    );

    testWidgets('when your phone writes "A, then." there and sends it, '
        'then the box is empty again.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);
      backend.boxDrafts.write(p8Box, const BoxDraft(text: 'A, then.'));
      await deliver(tester);

      backend.boxDrafts.emptied(p8Box, 'from-the-phone');
      await deliver(tester);

      expect(heldIn(tester, decisionWords), isEmpty);
    });
  });

  testWidgets(
    'Given "Look at", gauge.png and docs/belt.md in P8\'s box from the desktop, '
    'when you open P8 on your phone, '
    'then its box has the picture where it stood.',
    (tester) async {
      final backend = DecisionsPage.backend();
      await phoneWritesInP8(backend);

      await showPhoneDecision(tester, backend, DecisionsPage.p8.id);

      expect(
        drawnInField(tester, decisionField),
        startsWith('Look at <1> in '),
      );
    },
  );

  testWidgets(
    'Given 1 and 3 ticked in P3 on your phone, "Both." written beside them, '
    'when you open P3 on the desktop, '
    'then its foot offers Answer 1, 3, your words in its box.',
    (tester) async {
      final backend = DecisionsPage.backend();
      await showPhoneDecision(tester, backend, DecisionsPage.p3.id);
      await swipeLeft(tester);
      await tapAndSettle(tester, onDecision(find.text('Tick 1')));
      await swipeLeft(tester);
      await swipeLeft(tester);
      await tapAndSettle(tester, onDecision(find.text('Tick 3')));
      await tester.enterText(decisionField, 'Both.');
      await tester.pump(draftPause);
      await deliver(tester);
      await closeRuddr(tester);

      await showDecision(tester, backend, DecisionsPage.p3.id);

      expect(
        (
          footButton('Answer 1, 3').evaluate().length,
          heldIn(tester, decisionWords),
        ),
        (1, 'Both.'),
      );
    },
  );

  group('Given 1 ticked in P3 on your phone,', () {
    late FakeBackend backend;

    setUp(() => backend = DecisionsPage.backend());

    Future<void> tickOne(WidgetTester tester) async {
      await showPhoneDecision(tester, backend, DecisionsPage.p3.id);
      await swipeLeft(tester);
      await tapAndSettle(tester, onDecision(find.text('Tick 1')));
    }

    testWidgets('when you write nothing beside it, '
        'then nothing of it goes to the server.', (tester) async {
      await tickOne(tester);

      await tester.pump(draftPause);
      await deliver(tester);

      expect(backend.boxDrafts.written, isEmpty);
    });

    testWidgets(
      'when you write "Both." beside it and erase it once kept, '
      'then the server is given an empty box, the tick staying on the phone.',
      (tester) async {
        await tickOne(tester);

        await tester.enterText(decisionField, 'Both.');
        await tester.pump(draftPause);
        await deliver(tester);
        await tester.enterText(decisionField, '');
        await tester.pump(draftPause);
        await deliver(tester);

        expect(
          (
            before: backend.boxDrafts.written.first.$2.text,
            given: backend.boxDrafts.written.last.$2,
            ticked: onDecision(find.text('Ticked')).evaluate().length,
          ),
          (before: 'Both.', given: BoxDraft.none, ticked: 1),
        );
      },
    );
  });

  group(
    "Given gauge.png's bytes on their way from your phone to P8's box,",
    () {
      late FakeBackend backend;
      late Completer<void> read;

      setUp(() {
        backend = DecisionsPage.backend();
      });

      /// P8 open, your phone's words and its picture's chip in its box.
      Future<void> showIt(WidgetTester tester) async {
        read = Completer<void>();
        backend.boxDrafts.readsWait.add(read.future);
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await phoneWritesInP8(backend);
        await deliver(tester);
        await settle(tester);
      }

      testWidgets('when the box takes your words, '
          "then the picture's chip stands in it at once.", (tester) async {
        await showIt(tester);

        expect(
          (
            find.byType(ImageChip).evaluate().length,
            imageOf(gauge, within: find.byType(ImageChip)).evaluate().length,
          ),
          (1, 0),
        );
      });

      testWidgets('when they come and half a fade passes, '
          'then the picture is fading in on its chip.', (tester) async {
        await showIt(tester);

        read.complete();
        await tester.pump();
        await tester.pump();
        await tester.pump(midMotion);

        expect(
          opacityOf(tester, imageOf(gauge, within: find.byType(ImageChip))),
          inExclusiveRange(0, 1),
        );
      });

      testWidgets('when you send the note, '
          'then the server has the picture with it.', (tester) async {
        await showIt(tester);

        await tester.tap(footSend);
        await deliver(tester);

        final (chat, sent) = backend.sentImages.single;
        expect(
          (chat, sent.name, sent.id),
          (DecisionsPage.p8.chat, 'gauge.png', 'picture-1'),
        );
      });
    },
  );

  group('Given a new chat on your phone, "Sort the crates." in its box,', () {
    late FakeBackend backend;
    const crates = DraftPlace.newChat('from-the-phone');

    setUp(() {
      backend = FakeBackend(chats: ChatState.atRest);
      backend.boxDrafts.write(
        crates,
        const BoxDraft(
          text: 'Sort the crates.',
          newChat: NewChatDraft(kind: AgentKind.claude, seed: 'as56'),
        ),
      );
    });

    testWidgets('when you open Ruddr on the desktop, '
        'then its list has the Draft row.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await settle(tester);

      expect(draftLines(tester), ['Draft: Sort the crates.']);
    });
  });

  testWidgets('Given a page open on the desktop, no note begun, '
      'when your phone begins a note on its rule, '
      'then no card opens here by itself.', (tester) async {
    final backend = PagesPage.backend();
    await startWithPage(tester, backend, FakePageWeb());
    await openPageIn(tester);

    backend.boxDrafts.write(
      DraftPlace.page(PagesPage.id),
      const BoxDraft(
        text: 'Too hard?',
        extra: '{"on":{"path":"li","text":"Try it"}}',
      ),
    );
    await deliver(tester);
    await letPageSettle(tester);

    expect(pageWords, findsNothing);
  });

  testWidgets(
    'Given Search open on the desktop, its box empty, '
    'when your phone writes "Look at", pastes gauge.png and picks docs/belt.md there, '
    'then the box has the picture where it stood, and the file as its chip.',
    (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await openSearch(tester, backend);

      final draft = await beltDraft(backend);
      backend.writeDraftElsewhere(ChatState.search.id, draft.text, box: draft);
      await deliver(tester);
      await settle(tester);

      expect(beltIn(tester, composerField), beltStands);
    },
  );

  testWidgets(
    "Given a note begun on your phone on the rule of Design pages' page, \"Look at\", gauge.png and docs/belt.md in it, "
    'when you click the rule for a new note on the desktop, '
    'then its box has the picture where it stood, and the file as its chip.',
    (tester) async {
      final backend = PagesPage.backend();
      backend.boxDrafts.write(
        DraftPlace.page(PagesPage.id),
        await beltDraft(
          backend,
          extra: jsonEncode({noteOn: ruleClicked().toKept()}),
        ),
      );

      await composeOnTheRule(tester, backend);
      await deliver(tester);
      await letPageSettle(tester);

      expect(beltIn(tester, pageWords), beltStands);
    },
  );

  testWidgets(
    "Given A context with no window's thread open on the desktop, its box empty, "
    'when your phone writes "Look at", pastes gauge.png and picks docs/belt.md in its reply, '
    'then the box has the picture where it stood, and the file as its chip.',
    (tester) async {
      final backend = Threaded.backend();
      await startThreaded(tester, backend);
      await openContextCard(tester);

      backend.boxDrafts.write(
        DraftPlace(DraftPlaceKind.thread, Threaded.context.id.value),
        await beltDraft(backend),
      );
      await deliver(tester);
      await settle(tester);

      expect(beltIn(tester, contextBoxField), beltStands);
    },
  );

  group("Given Design pages' Threads open on the desktop, no thread begun,", () {
    group(
      'when your phone begins one titled Round 5, writes "Look at", pastes gauge.png and picks docs/belt.md in it,',
      () {
        Future<void> hearIt(WidgetTester tester) async {
          final backend = Threaded.backend();
          await showThreads(tester, backend);
          backend.boxDrafts.write(
            newThreadBoxOfDesign,
            await beltDraft(backend, title: 'Round 5'),
          );
          await deliver(tester);
          await settle(tester);
        }

        testWidgets('then the new thread has its title.', (tester) async {
          await hearIt(tester);

          expect(heldIn(tester, newThreadFields.first), 'Round 5');
        });

        testWidgets(
          'then its box has the picture where it stood, and the file as its chip.',
          (tester) async {
            await hearIt(tester);

            expect(beltIn(tester, newThreadFields.last), beltStands);
          },
        );
      },
    );
  });

  testWidgets(
    'Given a new chat on your phone, "Look at", gauge.png and docs/belt.md in its box, '
    'when you open it from its row on the desktop, '
    'then its box has the picture where it stood, and the file as its chip.',
    (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      backend.boxDrafts.write(
        const DraftPlace.newChat('from-the-phone'),
        await beltDraft(
          backend,
          newChat: const NewChatDraft(kind: AgentKind.claude, seed: 'as56'),
        ),
      );
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await settle(tester);

      await tester.tap(find.textContaining('Draft:', findRichText: true));
      await deliver(tester);
      await settle(tester);

      expect(beltIn(tester, composerField), beltStands);
    },
  );

  testWidgets(
    'Given "Both widths." typed in Search on the desktop and gone to the server, '
    'when your phone writes "Both widths, please." there, '
    'then the box holds what your phone wrote.',
    (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      await writeInComposer(tester, 'Both widths.');
      await tester.pump(draftPause);
      await deliver(tester);

      backend.writeDraftElsewhere(ChatState.search.id, 'Both widths, please.');
      await deliver(tester);

      expect(written(tester), 'Both widths, please.');
    },
  );

  testWidgets(
    "Given gauge.png after the words your phone wrote in Search's box, "
    'when you click its × on the desktop, quit Ruddr and open Search again, '
    'then the box holds the words, no picture with them.',
    (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      final id = await backend.boxDrafts.putUp(
        YourImage(name: 'gauge.png', bytes: gauge),
      );
      backend.writeDraftElsewhere(
        ChatState.search.id,
        'Look at the belt',
        box: BoxDraft(
          text: 'Look at the belt',
          images: [DraftImage(id: id, name: 'gauge.png')],
        ),
      );
      await openSearch(tester, backend);

      await tester.tap(find.bySemanticsLabel('Remove image 1'));
      await tester.pump();
      await closeRuddr(tester);
      await openSearch(tester, backend);

      expect(
        (written(tester), find.byType(ImageChip).evaluate().length),
        ('Look at the belt', 0),
      );
    },
  );

  testWidgets(
    'Given gauge.png on its way up from Search\'s box, after the "Look at " you wrote, '
    'when you stage them, the picture gets there, you quit Ruddr, open Search again and bring them back, '
    'then the box has the picture where it stood.',
    (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      final up = Completer<void>();
      backend.boxDrafts.putUpsWait.add(up.future);
      await openSearch(
        tester,
        backend,
        overrides: [GivenImages(clipboard: gauge).override],
      );
      await tester.tap(composerField);
      await type(tester, composerField, 'Look at ');
      await pasteWithCtrlV(tester);

      await pressCtrlS(tester);
      await tester.pump();
      up.complete();
      await deliver(tester);
      await settle(tester);
      await closeRuddr(tester);
      await openSearch(tester, backend);
      await tester.tap(composerField);
      await tester.pump();
      await pressCtrlS(tester);
      await deliver(tester);
      await settle(tester);

      expect(drawnInComposer(tester), startsWith('Look at <1>'));
    },
  );

  testWidgets(
    'Given "Look at " staged from Search\'s box with gauge.png, which is still on its way up, '
    'when you send B it is., '
    'then the server has it, though not the staged message yet.',
    (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      final up = Completer<void>();
      backend.boxDrafts.putUpsWait.add(up.future);
      await openSearch(
        tester,
        backend,
        overrides: [GivenImages(clipboard: gauge).override],
      );
      await tester.tap(composerField);
      await type(tester, composerField, 'Look at ');
      await pasteWithCtrlV(tester);
      await pressCtrlS(tester);
      await settle(tester);

      await sendFromComposer(tester, 'B it is.');
      await deliver(tester);
      await settle(tester);

      expect(
        (
          sent: [for (final (_, words) in backend.sent) words],
          staged: serverStages(backend),
        ).toString(),
        '(sent: [B it is.], staged: [])',
      );
      up.complete();
      await deliver(tester);
      await settle(tester);
    },
  );

  testWidgets(
    'Given "Look at " staged from Search\'s box with gauge.png, which is still on its way up, and Next, the dials written since, '
    'when the picture gets there, '
    'then the server has the staged message, and the box keeps Next, the dials.',
    (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      final up = Completer<void>();
      backend.boxDrafts.putUpsWait.add(up.future);
      await openSearch(
        tester,
        backend,
        overrides: [GivenImages(clipboard: gauge).override],
      );
      await tester.tap(composerField);
      await type(tester, composerField, 'Look at ');
      await pasteWithCtrlV(tester);
      await pressCtrlS(tester);
      await settle(tester);
      await type(tester, composerField, 'Next, the dials');
      await tester.pump(draftPause);
      await deliver(tester);

      up.complete();
      await deliver(tester);
      await settle(tester);

      expect(
        (box: written(tester), staged: serverStages(backend).length).toString(),
        '(box: Next, the dials, staged: 1)',
      );
    },
  );

  testWidgets(
    'Given a message staged in Search on your phone, gauge.png after its "Look at ", '
    'when you bring it back on the desktop, '
    'then the box has the picture where it stood.',
    (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      final id = await backend.boxDrafts.putUp(
        YourImage(name: 'gauge.png', bytes: gauge),
      );
      await backend.stage(
        ChatState.search.id,
        'Look at , then the belt',
        images: [DraftImage(id: id, name: 'gauge.png', at: 8)],
      );
      await openSearch(tester, backend);
      await tester.tap(composerField);
      await tester.pump();

      await pressCtrlS(tester);
      await deliver(tester);
      await settle(tester);

      expect(drawnInComposer(tester), startsWith('Look at <1>,'));
    },
  );

  group(
    'Given a new chat open on the desktop, "Sort the crates." in its box and on the server,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(chats: ChatState.atRest);
      });

      /// Writes the new chat's words, and says the id it's kept by.
      Future<String> writeIt(WidgetTester tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend, frame: FakeFrame());
        await tapPlus(tester);
        await writeInComposer(tester, 'Sort the crates.');
        await tester.pump(draftPause);
        await deliver(tester);
        return backend.boxDrafts.held.keys.single.key;
      }

      Future<void> sendFromThePhone(WidgetTester tester, String id) async {
        await backend.launch(
          kind: AgentKind.claude,
          folder: ChatState.search.folder!,
          task: 'Sort the crates.',
          seed: 'as56',
          sendId: id,
        );
        await deliver(tester);
        await settle(tester);
      }

      testWidgets('when your phone sends it, '
          'then the desktop goes on in its chat, the box empty.', (
        tester,
      ) async {
        final id = await writeIt(tester);

        await sendFromThePhone(tester, id);

        expect(
          (
            find
                .descendant(
                  of: find.byType(ThreadView),
                  matching: find.text('Sort the crates.', findRichText: true),
                )
                .evaluate()
                .length,
            written(tester),
          ),
          (1, ''),
        );
      });

      testWidgets('when your phone sends it, and you write on in the box, '
          "then what you write is its chat's draft, and no new chat's.", (
        tester,
      ) async {
        final id = await writeIt(tester);
        await sendFromThePhone(tester, id);

        await writeInComposer(tester, 'By dock.');
        await tester.pump(draftPause);
        await deliver(tester);

        final (_, words) = backend.draftsWritten.single;
        expect((words, backend.boxDrafts.held.length), ('By dock.', 0));
      });
    },
  );
}
