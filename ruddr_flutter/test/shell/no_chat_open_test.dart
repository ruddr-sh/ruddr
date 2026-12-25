import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart' show ChatArea;

import '../support/app.dart';
import '../support/bring_in.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/chat_menu.dart';
import '../support/first_minutes.dart'
    show notAnsweringYet, readingWith, startFirst;
import '../support/fixtures.dart' show MadeUp;
import '../support/handed_view.dart';
import '../support/motion.dart';
import '../support/semantics.dart';
import '../support/system.dart' show setReducedMotion;
import '../support/wait_faces.dart';
import 'empty_views_test.dart' show ChatsLate;
import 'new_chat_draft_test.dart' show draftRow, newChatWith;

// A window with no chat open says so (L620): Ruddr's face at rest over one
// line, as a project's empty views have it (github.md, *A view that holds
// nothing says so with its face at rest*), however it came to have none
// open, and nothing said while a chat, a first start's minutes or your
// running agents may still come in by themselves (loading.md, *No empty
// state before the view knows*).

/// The chat's place in the window.
Finder get chatArea => find.byType(ChatArea);

/// What the chat's place says under Ruddr's face; none with no face there.
List<String> saysWithNone(WidgetTester tester) => faceRead(tester, chatArea);

/// Starts the app on [backend] in a desktop window, with [chat] open when
/// given.
Future<void> startWith(
  WidgetTester tester,
  FakeBackend backend, {
  ChatId? chat,
}) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend, frame: FakeFrame());
  await letWindowRest(tester);
  if (chat != null) await showChat(tester, chat);
}

/// Lets what the backend told reach the window, and what it moves end.
Future<void> letWindowRest(WidgetTester tester) async {
  await deliver(tester);
  await settle(tester);
}

/// Chooses Delete… in the open chat's ⋯, then Delete in its sheet, and
/// draws the frame after the click.
Future<void> deleteOpenChat(WidgetTester tester) async {
  await chooseInChatMenu(tester, 'Delete…');
  await tester.tap(inDeleteSheet(find.text('Delete')));
  await tester.pump();
}

void main() {
  readsSemantics();

  group("Given the made-up projects' three chats, Ship 2.1 open,", () {
    late FakeBackend backend;

    setUp(() => backend = FakeBackend(chats: MadeUp.chats));

    testWidgets('when you delete it, '
        "then Ruddr's face rests over the line to choose a chat.", (
      tester,
    ) async {
      await startWith(tester, backend, chat: MadeUp.ship.id);

      await deleteOpenChat(tester);
      await letWindowRest(tester);

      expect(saysWithNone(tester), ['Choose a chat, or start a new one.']);
      expect(faceWorks(tester, chatArea), isFalse);
    });

    testWidgets("when it's deleted from another device, "
        'then the window says to choose a chat.', (tester) async {
      await startWith(tester, backend, chat: MadeUp.ship.id);

      backend.chats = [MadeUp.mapTiles, MadeUp.docsPass];
      await letWindowRest(tester);

      expect(saysWithNone(tester), ['Choose a chat, or start a new one.']);
    });

    testWidgets(
      'when you delete it with words of yours in its box, and the server refuses it, '
      'then it stands open again with your words, and nothing says to choose a chat.',
      (tester) async {
        final held = holdChatActs(backend);
        backend.chatMenuRefusal = const Refused('Ship 2.1 is moving.');
        await startWith(tester, backend, chat: MadeUp.ship.id);
        await tester.enterText(composerField, 'Name the tides in it.');
        await deleteOpenChat(tester);
        await letWindowRest(tester);
        final meanwhile = saysWithNone(tester);

        held.complete();
        await letWindowRest(tester);
        final reported = tester.takeException();

        expect(
          {
            'meanwhile': meanwhile,
            'now': saysWithNone(tester),
            'open': inChatArea('Ship 2.1').evaluate().length,
            'box': tester.widget<EditableText>(composerField).controller.text,
            'reported': '$reported',
          },
          {
            'meanwhile': ['Choose a chat, or start a new one.'],
            'now': <String>[],
            'open': 1,
            'box': 'Name the tides in it.',
            'reported': 'Refused: Ship 2.1 is moving.',
          },
        );
      },
    );

    testWidgets('when you archive it, '
        'then it stays open with Reopen at its foot.', (tester) async {
      await startWith(tester, backend, chat: MadeUp.ship.id);

      await chooseInChatMenu(tester, 'Archive');
      await letWindowRest(tester);

      expect(inChatArea('Ship 2.1'), findsOneWidget);
      expect(
        find.descendant(of: archivedBar, matching: find.text('Reopen')),
        findsOneWidget,
      );
      expect(saysWithNone(tester), isEmpty);
    });

    testWidgets(
      'when you delete it, '
      'then the line fades in frame by frame, in full within the motion limit.',
      (tester) async {
        await startWith(tester, backend, chat: MadeUp.ship.id);
        final line = inChatArea('Choose a chat, or start a new one.');

        await deleteOpenChat(tester);
        final shown = [
          opacityOf(tester, line),
          ...await eachFrame(
            tester,
            motionLimit,
            () => opacityOf(tester, line),
          ),
        ];

        expect(shown.first, lessThan(1));
        expect(shown, stepsEachFrameTo(1));
      },
    );

    testWidgets('when you delete it under reduced motion, '
        'then the next frame shows the line in full.', (tester) async {
      setReducedMotion(tester);
      await startWith(tester, backend, chat: MadeUp.ship.id);

      await deleteOpenChat(tester);

      expect(
        opacityOf(tester, inChatArea('Choose a chat, or start a new one.')),
        1,
      );
    });
  });

  testWidgets('Given Ship 2.1 alone in the list, and open, '
      'when you delete it, '
      'then the window says to start a new chat.', (tester) async {
    await startWith(
      tester,
      FakeBackend(chats: [MadeUp.ship]),
      chat: MadeUp.ship.id,
    );

    await deleteOpenChat(tester);
    await letWindowRest(tester);

    expect(saysWithNone(tester), ['Start a new chat.']);
  });

  testWidgets(
    'Given Ship 2.1 alone in the list beside a new chat you left with words, and open, '
    'when you delete it, '
    'then the window says to choose a chat.',
    (tester) async {
      await startWith(tester, FakeBackend(chats: [MadeUp.ship]));
      await newChatWith(tester, 'Name the tides.');
      await showChat(tester, MadeUp.ship.id);

      await deleteOpenChat(tester);
      await letWindowRest(tester);

      expect(draftRow('Name the tides.'), findsOneWidget);
      expect(saysWithNone(tester), ['Choose a chat, or start a new one.']);
    },
  );

  testWidgets('Given chats in the list, '
      'when Ruddr starts with none to open, '
      'then the window says to choose a chat.', (tester) async {
    await startWith(tester, FakeBackend(chats: MadeUp.chats));

    expect(saysWithNone(tester), ['Choose a chat, or start a new one.']);
  });

  testWidgets('Given no chat and no agent of yours running, '
      'when Ruddr starts, '
      'then a new chat opens, with nothing to choose (L633).', (tester) async {
    await startWith(tester, FakeBackend()..machine = readingWith());

    expect(newChatCard, findsOneWidget);
    expect(saysWithNone(tester), isEmpty);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('Given a window that says to start a new chat, '
      'when a first chat comes from another device, '
      'then it says to choose a chat.', (tester) async {
    final backend = FakeBackend(chats: [MadeUp.ship]);
    await startWith(tester, backend, chat: MadeUp.ship.id);
    await deleteOpenChat(tester);
    await letWindowRest(tester);

    backend.chats = [MadeUp.docsPass];
    await letWindowRest(tester);

    expect(saysWithNone(tester), ['Choose a chat, or start a new one.']);
  });

  testWidgets("Given a server that hasn't listed the chats, "
      'when Ruddr starts, '
      'then the window says nothing.', (tester) async {
    await startWith(tester, ChatsLate());

    expect(
      find.descendant(of: chatArea, matching: find.byType(Text)),
      findsNothing,
    );
  });

  testWidgets('Given a window closed on Ship 2.1, '
      'when Ruddr starts again and the chats come, '
      'then no frame says to choose a chat before Ship 2.1 stands open.', (
    tester,
  ) async {
    final kept = FakeHandedView();
    await startRuddr(tester, FakeBackend(chats: MadeUp.chats), kept: kept);
    await showChat(tester, MadeUp.ship.id);
    await closeRuddr(tester);
    final late = ChatsLate();
    await startRuddr(tester, late, kept: kept);
    final before = saysWithNone(tester);

    late.chatsCome.complete();
    await tester.pump();
    final said = await eachFrame(
      tester,
      motionLimit,
      () => saysWithNone(tester),
    );

    expect(
      (
        said: [...before, for (final frame in said) ...frame].join(),
        open: inChatArea('Ship 2.1').evaluate().length,
      ),
      (said: '', open: 1),
    );
  });

  testWidgets(
    "Given a later start, a server of Ruddr's having answered here before, and not yet now, "
    'when it lists no chat, its machine still to be read, and the look at what runs finds none, '
    'then the window says nothing.',
    (tester) async {
      final backend = notAnsweringYet();
      await startFirst(tester, backend, later: true);

      backend.listChats();
      await letWindowRest(tester);

      expect(
        find.descendant(of: chatArea, matching: find.byType(Text)),
        findsNothing,
      );
    },
  );

  group(
    'Given a first start, no chat, and the look at what runs under way,',
    () {
      late Completer<void> looked;
      late FakeBackend backend;

      setUp(() => backend = BringInPage.backend(found: []));

      testWidgets('when Ruddr starts, '
          'then the window says nothing.', (tester) async {
        looked = Completer<void>();
        backend.foundRead = looked.future;

        await showBringInPage(tester, backend);

        expect(saysWithNone(tester), isEmpty);
      });

      testWidgets('when the look finds your agents running, '
          'then Bring in comes with no line before it.', (tester) async {
        looked = Completer<void>();
        backend.foundRead = looked.future;
        await showBringInPage(tester, backend);
        final before = saysWithNone(tester);

        backend.found = BringInPage.found;
        looked.complete();
        await letBringInCome(tester);

        expect(before, isEmpty);
        expect(heading('Your running agents'), findsOneWidget);
        expect(saysWithNone(tester), isEmpty);
      });

      testWidgets('when the look finds none, '
          'then a new chat opens, with nothing to choose (L633).', (
        tester,
      ) async {
        looked = Completer<void>();
        backend
          ..foundRead = looked.future
          ..machine = readingWith();
        await showBringInPage(tester, backend);

        looked.complete();
        await letBringInCome(tester);

        expect(newChatCard, findsOneWidget);
        expect(saysWithNone(tester), isEmpty);
      }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
    },
  );
}
