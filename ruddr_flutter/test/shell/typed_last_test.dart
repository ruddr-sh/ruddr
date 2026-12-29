import 'dart:async';

import 'package:clock/clock.dart' show Clock;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart'
    show ChipKind, MessageChip;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/kept_sends.dart' show keptAfter;

import '../support/app.dart';
import '../support/begun.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/cut_off.dart' hide closeWindow;
import '../support/fixtures.dart';
import '../support/handed_view.dart' show closeRuddr;
import '../support/images.dart';
import '../support/threads.dart';
import 'begun_with_no_connection_test.dart'
    show atRest, designPages, newThreadBoxOfDesign, openSearchOn;
import 'composer_images_test.dart' show pressCtrl;
import 'composer_test.dart' show written;
import 'not_sent_in_every_box_test.dart' show newThreadFields;
import 'staged_test.dart' show pressCtrlS;

// Of two devices' words in one box, those typed last win, by when they were
// typed, and clearing it is typing (A589; chat.md, *Your draft follows you*).

final _search = ChatState.search.id;

/// A server from before it takes when words were typed: it stores each
/// draft as it comes.
class _OlderServer extends CutOff {
  _OlderServer()
    : super(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
        clock: drawingClock(),
      );

  @override
  Future<ChatDraft> setDraft(
    ChatId chat,
    String text, {
    List<DraftImage> images = const [],
    List<MessageChip> chips = const [],
    String? extra,
    DraftTyped? typed,
  }) => super.setDraft(chat, text, images: images, chips: chips, extra: extra);
}

/// A server that takes a chat's draft once [holds] ends, as a slow one does,
/// its pictures at once.
class _SlowDrafts extends CutOff {
  _SlowDrafts()
    : super(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
        clock: drawingClock(),
      );

  Future<void>? holds;

  @override
  Future<ChatDraft> setDraft(
    ChatId chat,
    String text, {
    List<DraftImage> images = const [],
    List<MessageChip> chips = const [],
    String? extra,
    DraftTyped? typed,
  }) async {
    if (holds case final wait?) await wait;
    return super.setDraft(
      chat,
      text,
      images: images,
      chips: chips,
      extra: extra,
      typed: typed,
    );
  }
}

/// Lets the server take what waited for the connection, and each device hear
/// what it holds by then.
Future<void> _allGoes(WidgetTester tester) async {
  await tester.pump(draftPause);
  await deliver(tester);
}

void main() {
  group(
    'Given "Check both" being saved in Search and "Check both widths." typed there before the first write arrives,',
    () {
      late CutOff backend;
      late ({Completer<void> reached, Completer<void> release}) first;

      setUp(() {
        backend = atRest();
      });

      Future<bool> writeWhileSaving(WidgetTester tester) async {
        await openSearchOn(tester, backend, Device());
        first = backend.holdNextDraft(loseAnswer: true);
        await type(tester, composerField, 'Check both');
        await tester.pump(draftPause);
        final sending = first.reached.isCompleted;
        await type(tester, composerField, 'Check both widths.');
        return sending;
      }

      testWidgets(
        'when the first save lands three seconds later with its answer lost and the app reconnects, '
        'then the box and server both keep "Check both widths.".',
        (tester) async {
          final sending = await writeWhileSaving(tester);

          await tester.pump(const Duration(seconds: 3));
          backend.goAway();
          first.release.complete();
          await deliver(tester);
          final savedWhileAway = backend.draftOf(_search)?.text;
          await comeBack(tester, backend);
          await _allGoes(tester);

          expect((sending, savedWhileAway), (true, 'Check both'));
          expect(
            (written(tester), backend.draftOf(_search)?.text),
            ('Check both widths.', 'Check both widths.'),
          );
        },
      );

      testWidgets(
        'when the first save lands 200 ms later with its answer lost and the app reconnects after the next save waits, '
        'then the box and server both keep "Check both widths.".',
        (tester) async {
          final sending = await writeWhileSaving(tester);

          const gap = Duration(milliseconds: 200);
          await tester.pump(gap);
          backend.goAway();
          first.release.complete();
          await tester.pump(draftPause - gap);
          await deliver(tester);
          final savedWhileAway = backend.draftOf(_search)?.text;
          await comeBack(tester, backend);
          await _allGoes(tester);

          expect((sending, savedWhileAway), (true, 'Check both'));
          expect(
            (written(tester), backend.draftOf(_search)?.text),
            ('Check both widths.', 'Check both widths.'),
          );
        },
      );

      testWidgets(
        'when the first save loses its answer and a newer phone draft has the same words with a file chip, '
        'then the server keeps the newer draft and its chip.',
        (tester) async {
          final sending = await writeWhileSaving(tester);

          await tester.pump(const Duration(seconds: 3));
          backend.goAway();
          first.release.complete();
          await deliver(tester);
          await tester.pump(const Duration(seconds: 1));
          const file = MessageChip(
            kind: ChipKind.file,
            start: 6,
            end: 10,
            value: 'both.md',
          );
          backend.writeDraftElsewhere(
            _search,
            'Check both',
            box: const BoxDraft(text: 'Check both', chips: [file]),
          );
          await comeBack(tester, backend);
          await _allGoes(tester);

          final saved = backend.draftOf(_search);
          expect(sending, isTrue);
          expect(saved?.text, 'Check both');
          expect(saved?.chips, [file]);
        },
      );
    },
  );

  group(
    'Given "Check both widths." in Search\'s box, "Check both widths and the footer." typed there on the desktop with its connection gone, and the box cleared on your phone a minute later,',
    () {
      late CutOff backend;
      late Device desktop;
      late Clock desktopClock;

      setUp(() {
        backend = atRest();
        desktop = Device();
      });

      Future<void> writeThenClear(WidgetTester tester) async {
        desktopClock = drawingClock();
        backend.writeDraftElsewhere(_search, 'Check both widths.');
        await openSearchOn(tester, backend, desktop, clock: desktopClock);
        backend.goAway();
        await deliver(tester);
        await tester.pump(const Duration(minutes: 1));
        await type(tester, composerField, 'Check both widths and the footer.');
        await tester.pump(draftPause);
        await tester.pump(keptAfter);
        await tester.pump(const Duration(minutes: 1));
        backend.writeDraftElsewhere(_search, '');
      }

      testWidgets('when the desktop reconnects, '
          'then the box is empty on the desktop and on the server.', (
        tester,
      ) async {
        await writeThenClear(tester);

        await comeBack(tester, backend);
        await _allGoes(tester);

        expect((written(tester), backend.draftOf(_search)?.text), ('', ''));
      });

      testWidgets(
        'when the desktop reconnects and you press Ctrl+Z in the box, '
        'then what you typed there is back.',
        (tester) async {
          await writeThenClear(tester);

          await comeBack(tester, backend);
          await _allGoes(tester);
          await pressCtrl(tester, LogicalKeyboardKey.keyZ);

          expect(written(tester), 'Check both widths and the footer.');
        },
      );

      testWidgets(
        'when you quit Ruddr on the desktop and open it with the connection back, '
        'then the box is empty on the desktop and on the server.',
        (tester) async {
          await writeThenClear(tester);

          await closeRuddr(tester);
          backend.comeBack();
          await openSearchOn(tester, backend, desktop, clock: desktopClock);
          await _allGoes(tester);

          expect((written(tester), backend.draftOf(_search)?.text), ('', ''));
        },
      );

      testWidgets(
        'when you reopen Ruddr and its server reports the draft before its build, '
        'then the box is empty on the desktop and on the server.',
        (tester) async {
          await writeThenClear(tester);
          await closeRuddr(tester);
          final build = Completer<void>();
          backend.serverChangesWait.add(build.future);
          backend.comeBack();

          await openSearchOn(tester, backend, desktop, clock: desktopClock);
          await _allGoes(tester);
          build.complete();
          await _allGoes(tester);

          expect((written(tester), backend.draftOf(_search)?.text), ('', ''));
        },
      );
    },
  );

  testWidgets(
    'Given "Check both widths." in Search\'s box, "And the footer." typed on the offline desktop, and the phone clearing the box before the desktop tries to save, '
    'when the desktop reconnects before its draft save, '
    'then the box is empty on the desktop and on the server.',
    (tester) async {
      final backend = atRest()
        ..writeDraftElsewhere(_search, 'Check both widths.');
      await openSearchOn(tester, backend, Device());
      backend.goAway();
      await deliver(tester);
      await type(tester, composerField, 'And the footer.');
      await tester.pump(draftPause ~/ 4);
      backend.writeDraftElsewhere(_search, '');

      backend.comeBack();
      await deliver(tester);
      await _allGoes(tester);

      expect((written(tester), backend.draftOf(_search)?.text), ('', ''));
    },
  );

  testWidgets(
    'Given "Check both widths." in Search\'s box, cleared on your phone with the desktop\'s connection gone, and "And the footer." typed on the desktop a minute later, '
    'when the desktop reconnects, '
    'then the box holds "And the footer." on the desktop and on the server.',
    (tester) async {
      final backend = atRest()
        ..writeDraftElsewhere(_search, 'Check both widths.');
      await openSearchOn(tester, backend, Device());
      backend.goAway();
      await deliver(tester);
      backend.writeDraftElsewhere(_search, '');
      await tester.pump(const Duration(minutes: 1));
      await type(tester, composerField, 'And the footer.');
      await tester.pump(draftPause);
      await tester.pump(keptAfter);

      await comeBack(tester, backend);
      await _allGoes(tester);

      expect(
        (written(tester), backend.draftOf(_search)?.text),
        ('And the footer.', 'And the footer.'),
      );
    },
  );

  testWidgets(
    'Given a desktop whose clock runs an hour ahead of its server\'s, "Check both widths." typed there with the connection gone, and the box cleared on your phone a minute later, '
    'when the desktop reconnects, '
    'then the box is empty on the desktop and on the server.',
    (tester) async {
      final backend = atRest(ahead: const Duration(hours: -1));
      await openSearchOn(tester, backend, Device());
      backend.goAway();
      await deliver(tester);
      await type(tester, composerField, 'Check both widths.');
      await tester.pump(draftPause);
      await tester.pump(keptAfter);
      await tester.pump(const Duration(minutes: 1));
      backend.writeDraftElsewhere(_search, '');

      await comeBack(tester, backend);
      await _allGoes(tester);

      expect((written(tester), backend.draftOf(_search)?.text), ('', ''));
    },
  );

  testWidgets(
    'Given a desktop whose clock runs an hour behind its server\'s, "Search first." written on your phone with the desktop\'s connection gone, and "Check both widths." typed on the desktop a minute later, '
    'when the desktop reconnects, '
    'then the box holds "Check both widths." on the desktop and on the server.',
    (tester) async {
      final backend = atRest(ahead: const Duration(hours: 1));
      await openSearchOn(tester, backend, Device());
      backend.goAway();
      await deliver(tester);
      backend.writeDraftElsewhere(_search, 'Search first.');
      await tester.pump(const Duration(minutes: 1));
      await type(tester, composerField, 'Check both widths.');
      await tester.pump(draftPause);
      await tester.pump(keptAfter);

      await comeBack(tester, backend);
      await _allGoes(tester);

      expect(
        (written(tester), backend.draftOf(_search)?.text),
        ('Check both widths.', 'Check both widths.'),
      );
    },
  );

  group(
    'Given a server of a build before the desktop\'s, and "Check both widths." typed in Search on the desktop with its connection gone,',
    () {
      late _OlderServer backend;

      setUp(() {
        backend = _OlderServer();
      });

      Future<void> typeIt(WidgetTester tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(
          tester,
          backend: backend,
          frame: FakeFrame(),
          overrides: cutOffStart(
            backend,
            sends: SendsOnDevice(),
            app: 8,
            server: 7,
          ),
        );
        await showChat(tester, _search);
        backend.goAway();
        await deliver(tester);
        await type(tester, composerField, 'Check both widths.');
        await tester.pump(draftPause);
        await tester.pump(keptAfter);
        await tester.pump(const Duration(minutes: 1));
      }

      testWidgets(
        'when your phone writes "Search first." there and the desktop reconnects, '
        'then the box holds "Search first." on the desktop and on the server.',
        (tester) async {
          await typeIt(tester);

          backend.writeDraftElsewhere(_search, 'Search first.');
          await comeBack(tester, backend);
          await _allGoes(tester);

          expect(
            (written(tester), backend.draftOf(_search)?.text),
            ('Search first.', 'Search first.'),
          );
        },
      );

      testWidgets(
        'when your phone clears the box and the desktop reconnects, '
        'then what you typed on the desktop stays, as nothing says which came last.',
        (tester) async {
          await typeIt(tester);

          backend.writeDraftElsewhere(_search, '');
          await comeBack(tester, backend);
          await _allGoes(tester);

          expect(
            (written(tester), backend.draftOf(_search)?.text),
            ('Check both widths.', 'Check both widths.'),
          );
        },
      );
    },
  );

  testWidgets(
    'Given "Check both widths." on its way from Search\'s box as the connection goes, and "And the footer." typed there before the server takes it, '
    'when the server takes it, its answer lost, and the desktop reconnects, '
    'then the box holds "And the footer." on the desktop and on the server.',
    (tester) async {
      final backend = atRest();
      await openSearchOn(tester, backend, Device());
      final takes = Completer<void>();
      backend
        ..holdsNext = takes
        ..losesNextAnswer = true;
      await type(tester, composerField, 'Check both widths.');
      await ctrlEnter(tester);
      await type(tester, composerField, 'And the footer.');
      backend.goAway();
      await tester.pump(const Duration(seconds: 3));

      takes.complete();
      await deliver(tester);
      await comeBack(tester, backend);
      await _allGoes(tester);

      expect(
        (written(tester), backend.draftOf(_search)?.text),
        ('And the footer.', 'And the footer.'),
      );
    },
  );

  testWidgets(
    'Given a message to Search whose answer was lost, gone again by itself, "And the footer." saved after it, then typed on with the connection gone, and the box cleared on your phone a minute later, '
    'when the desktop reconnects, '
    'then the box is empty on the desktop and on the server.',
    (tester) async {
      final backend = atRest();
      await openSearchOn(tester, backend, Device());
      backend.losesNextAnswer = true;
      await type(tester, composerField, 'Check both widths.');
      await ctrlEnter(tester);
      await deliver(tester);
      await type(tester, composerField, 'And the footer.');
      await _allGoes(tester);
      backend.goAway();
      await deliver(tester);
      await type(tester, composerField, 'And the footer, please.');
      await tester.pump(draftPause);
      await tester.pump(keptAfter);
      await tester.pump(const Duration(minutes: 1));
      backend.writeDraftElsewhere(_search, '');

      await comeBack(tester, backend);
      await _allGoes(tester);

      expect((written(tester), backend.draftOf(_search)?.text), ('', ''));
    },
  );

  testWidgets(
    'Given "Check both widths." in Search\'s box, cleared on your phone with the desktop\'s connection gone, and a word typed after it on the desktop a minute later and taken back, '
    'when the desktop reconnects, '
    'then the box holds "Check both widths." on the desktop and on the server.',
    (tester) async {
      final backend = atRest()
        ..writeDraftElsewhere(_search, 'Check both widths.');
      await openSearchOn(tester, backend, Device());
      backend.goAway();
      await deliver(tester);
      backend.writeDraftElsewhere(_search, '');
      await tester.pump(const Duration(minutes: 1));
      await type(tester, composerField, 'Check both widths. Now');
      await tester.pump(draftPause);
      await type(tester, composerField, 'Check both widths.');
      await tester.pump(draftPause);
      await tester.pump(keptAfter);

      await comeBack(tester, backend);
      await _allGoes(tester);

      expect(
        (written(tester), backend.draftOf(_search)?.text),
        ('Check both widths.', 'Check both widths.'),
      );
    },
  );

  testWidgets(
    'Given "Check both widths." staged in Search with the connection gone, and "And the footer." typed there after it, '
    'when the desktop reconnects, '
    'then the server stages the first, and the box holds "And the footer." on the desktop and on the server.',
    (tester) async {
      final backend = atRest();
      await openSearchOn(tester, backend, Device());
      backend.goAway();
      await deliver(tester);
      await type(tester, composerField, 'Check both widths.');
      await pressCtrlS(tester);
      await type(tester, composerField, 'And the footer.');
      await tester.pump(draftPause);
      await tester.pump(keptAfter);
      await tester.pump(const Duration(minutes: 1));

      await comeBack(tester, backend);
      await _allGoes(tester);

      expect(
        (
          staged: backend.draftOf(_search)?.staged.single.text,
          here: written(tester),
          there: backend.draftOf(_search)?.text,
        ),
        (
          staged: 'Check both widths.',
          here: 'And the footer.',
          there: 'And the footer.',
        ),
      );
    },
  );

  testWidgets(
    'Given "Check both widths." typed in Search on the desktop with its connection gone, the box cleared on your phone a minute later, and the connection back, '
    'when it drops once more as the desktop\'s words go, and is back before the server answers, '
    'then the box is empty on the desktop and on the server.',
    (tester) async {
      final backend = _SlowDrafts();
      await openSearchOn(tester, backend, Device());
      backend.goAway();
      await deliver(tester);
      await type(tester, composerField, 'Check both widths.');
      await tester.pump(draftPause);
      await tester.pump(keptAfter);
      await tester.pump(const Duration(minutes: 1));
      backend.writeDraftElsewhere(_search, '');
      final slow = Completer<void>();
      backend.holds = slow.future;
      await comeBack(tester, backend);

      backend.goAway();
      await deliver(tester);
      await comeBack(tester, backend);
      slow.complete();
      await _allGoes(tester);

      expect((written(tester), backend.draftOf(_search)?.text), ('', ''));
    },
  );

  testWidgets(
    'Given "Look at " typed and a picture pasted in Search on the desktop with its connection gone, and the box cleared on your phone a minute later, '
    'when the desktop reconnects and its picture gets there before its words do, '
    'then the words and the picture are gone from the box and the server.',
    (tester) async {
      final backend = _SlowDrafts();
      await openSearchOn(
        tester,
        backend,
        Device(),
        given: GivenImages(clipboard: searchScreen()),
      );
      backend.goAway();
      await deliver(tester);
      await type(tester, composerField, 'Look at ');
      await pasteWithCtrlV(tester);
      await tester.pump(draftPause);
      await tester.pump(keptAfter);
      await tester.pump(const Duration(minutes: 1));
      backend.writeDraftElsewhere(_search, '');
      final slow = Completer<void>();
      backend.holds = slow.future;

      await comeBack(tester, backend);
      slow.complete();
      await _allGoes(tester);

      final draft = backend.draftOf(_search);
      expect(
        (drawnInComposer(tester).trim(), draft?.text, draft?.images.length),
        ('', '', 0),
      );
    },
  );

  testWidgets(
    'Given "Look at " and a picture pasted in Search, with the words saved before the picture uploads and the connection gone before the draft can save the picture, '
    'when you quit Ruddr and open it with the connection back, '
    'then the server has the words with the picture where it stood.',
    (tester) async {
      final backend = atRest();
      final desktop = Device();
      final desktopClock = drawingClock();
      final upload = Completer<void>();
      backend.boxDrafts.putUpsWait.add(upload.future);
      await openSearchOn(
        tester,
        backend,
        desktop,
        clock: desktopClock,
        given: GivenImages(clipboard: searchScreen()),
      );
      await type(tester, composerField, 'Look at ');
      await pasteWithCtrlV(tester);
      await _allGoes(tester);
      upload.complete();
      await deliver(tester);
      backend.goAway();
      await deliver(tester);
      await _allGoes(tester);

      await closeRuddr(tester);
      backend.comeBack();
      await openSearchOn(tester, backend, desktop, clock: desktopClock);
      await _allGoes(tester);

      final saved = backend.draftOf(_search);
      expect(
        [saved?.text, saved?.images.map((image) => image.at).toList()],
        [
          'Look at  ', // The spaces on either side of the picture's marker.
          [8],
        ],
      );
    },
  );

  testWidgets(
    'Given a new thread titled Round 5 begun in Design pages, "What waits for it?" typed in its box on the desktop with the connection gone, and the box cleared on your phone a minute later, '
    'when the desktop reconnects, '
    'then the box is empty on the desktop and on the server.',
    (tester) async {
      final backend = designPages();
      backend.boxDrafts.write(
        newThreadBoxOfDesign,
        const BoxDraft(title: 'Round 5'),
      );
      await showThreads(
        tester,
        backend,
        overrides: cutOffStart(backend, sends: SendsOnDevice()),
      );
      backend.goAway();
      await deliver(tester);
      await type(tester, newThreadFields.last, 'What waits for it?');
      await tester.pump(draftPause);
      await tester.pump(keptAfter);
      await tester.pump(const Duration(minutes: 1));
      backend.boxDrafts.write(newThreadBoxOfDesign, BoxDraft.none);

      await comeBack(tester, backend);
      await _allGoes(tester);

      expect(
        (
          heldIn(tester, newThreadFields.last),
          backend.boxDrafts.heldAt(newThreadBoxOfDesign)?.text,
        ),
        ('', null),
      );
    },
  );

  testWidgets(
    'Given a new chat begun with "Sort the crates.", "Sort the crates by dock." typed in it on the desktop with the connection gone, and its words cleared on your phone a minute later, '
    'when the desktop reconnects, '
    'then its box is empty on the desktop and on the server.',
    (tester) async {
      final backend = CutOff(chats: ChatState.atRest, clock: drawingClock());
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: backend,
        frame: FakeFrame(),
        overrides: cutOffStart(backend, sends: SendsOnDevice()),
      );
      await tapPlus(tester);
      await writeInComposer(tester, 'Sort the crates.');
      await tester.pump(draftPause);
      await deliver(tester);
      final MapEntry(key: place, value: begun) =
          backend.boxDrafts.held.entries.single;
      backend.goAway();
      await deliver(tester);
      await writeInComposer(tester, 'Sort the crates by dock.');
      await tester.pump(draftPause);
      await tester.pump(keptAfter);
      await tester.pump(const Duration(minutes: 1));
      backend.boxDrafts.write(
        place,
        BoxDraft(
          newChat: begun.newChat ?? const NewChatDraft(kind: AgentKind.claude),
        ),
      );

      await comeBack(tester, backend);
      await _allGoes(tester);

      expect(
        (written(tester), backend.boxDrafts.heldAt(place)?.text),
        ('', ''),
      );
    },
  );
}
