import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/server_lacks.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/markdown_edits.dart' show MarkdownEdit;
import 'package:ruddr_flutter/src/model/named_file.dart' show FileIn;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;

import '../support/app.dart' show drawingClock, showChat;
import '../support/editing_devices.dart';
import '../support/files_fixtures.dart';
import '../support/fixtures.dart';
import '../support/keys.dart' show tipSays;
import '../support/page_field.dart' show SystemKeyboard;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone_typing.dart' show inPhoneHead;
import '../support/read_page.dart';
import '../support/semantics.dart';
import '../support/type_in_page.dart' show caretInRead, typeInRead;
import 'files_markdown_test.dart'
    show changeBlock, filesBackend, inHead, paragraph, yourParagraph;
import 'page_edit_test.dart'
    show
        firstItemReads,
        openInEdit,
        paragraphV2,
        publishV2,
        yourItem,
        yourItemReads,
        yours;
import 'page_notes_test.dart' show restOn;

// What you change in a page or a file, on your other device (docs.md, *Your changes
// follow you*; A772): one device in a window, or none, and the other with no window.

/// The page's v1, and its paragraph, line 3, as you write it on another device.
final _v1 = '${MarkdownPage.v1Lines.join('\n')}\n';
const _paragraph = "A decision opens from its chat's card.";
const _yourParagraph = 'A decision opens from its chat.';

/// threads.md of kestrel's Files.
final FileIn _threads = (
  project: Projects.kestrel.id,
  worktree: CodeFiles.kestrel,
  path: CodeFiles.threadsDoc,
);

/// How many blocks of the page in sight read [words].
int _reading(String words) => readBlock(words).evaluate().length;

/// What lines 3 and 5 of the page read on the device that has it as [there].
(String, String) _changed(PageThere there) => (there.reads(3), there.reads(5));

/// Opens the page on the phone, in a window that starts as [device] does.
Future<void> _openOnPhone(WidgetTester tester, EditingDevice device) async {
  await startPhoneWithPage(
    tester,
    device.line,
    FakePageWeb(),
    overrides: device.start,
  );
  await showChat(tester, PagesPage.chat.id);
  await openPageIn(tester);
}

/// What was done on the other device reaches the window, and the page there settles.
Future<void> _reachesTheWindow(WidgetTester tester) async {
  await followsYou(tester);
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given Design pages' Markdown page at v1, open to read on your PC, and Ruddr open on your phone,",
    () {
      late FakeBackend server;
      late EditingDevice pc, phone;

      setUp(() {
        server = MarkdownPage.backend();
        pc = EditingDevice(server);
        phone = EditingDevice(server);
      });

      Future<void> open(WidgetTester tester) async {
        await phone.opens(tester);
        await startWithPage(tester, server, FakePageWeb(), overrides: pc.start);
        await openPageIn(tester);
      }

      testWidgets("when its list's first item is changed on the phone, "
          'then it reads your words on the PC, and its head counts 1 change.', (
        tester,
      ) async {
        await open(tester);

        phone.page(PagesPage.id, version: 1, text: _v1).types(5, yourItem);
        await _reachesTheWindow(tester);

        expect(
          (
            yours: _reading(yourItemReads),
            counted: inLiveHead(find.text('1 change')).evaluate().length,
          ),
          (yours: 1, counted: 1),
        );
      });

      testWidgets(
        'when that item is changed on the phone, and the change discarded there, '
        'then it reads as v1 has it on the PC, and its head counts no change.',
        (tester) async {
          await open(tester);
          final there = phone.page(PagesPage.id, version: 1, text: _v1);

          there.types(5, yourItem);
          await _reachesTheWindow(tester);
          final before = _reading(yourItemReads);
          there.discards();
          await _reachesTheWindow(tester);

          expect(
            (
              yoursBefore: before,
              asItWas: _reading(firstItemReads),
              counted: inLiveHead(
                find.textContaining('change'),
              ).evaluate().length,
            ),
            (yoursBefore: 1, asItWas: 1, counted: 0),
          );
        },
      );
    },
  );

  group(
    "Given Design pages' Markdown page at v1, its list's first item changed in Edit on your PC, and Ruddr open on your phone,",
    () {
      late FakeBackend server;
      late EditingDevice pc, phone;
      late SystemKeyboard keyboard;

      setUp(() {
        server = MarkdownPage.backend();
        pc = EditingDevice(server);
        phone = EditingDevice(server);
      });

      /// Changes it, by the PC's [keyboard], and returns the page on the phone.
      Future<PageThere> change(WidgetTester tester) async {
        await phone.opens(tester);
        await openInEdit(tester, server, FakePageWeb(), overrides: pc.start);
        await caretInRead(tester, firstItemReads, before: '.');
        keyboard = SystemKeyboard(tester);
        await keyboard.type(yours);
        await letPageSettle(tester);
        return phone.page(PagesPage.id, version: 1, text: _v1);
      }

      testWidgets('when a moment goes by, '
          'then the phone has your words.', (tester) async {
        final there = await change(tester);

        await followsYou(tester);

        expect(there.reads(5), yourItem);
      });

      testWidgets('when it is saved on the PC, '
          'then no change waits on the phone.', (tester) async {
        final there = await change(tester);

        await followsYou(tester);
        final before = there.waiting;
        await tester.tap(inLiveHead(find.text('Save as v2')));
        await _reachesTheWindow(tester);

        expect((before: before, after: there.waiting), (before: 1, after: 0));
      });

      testWidgets('when a letter more is typed there and Save pressed at once, '
          'then no change waits on the phone, nor in any box of yours.', (
        tester,
      ) async {
        final there = await change(tester);
        await followsYou(tester);

        await keyboard.type('!');
        await tester.tap(inLiveHead(find.text('Save as v2')));
        await _reachesTheWindow(tester);

        expect((there.waiting, server.boxDrafts.held.length), (0, 0));
      });

      testWidgets(
        'when a letter more is typed there, and Save is answered before that letter has reached its box, '
        'then no change waits on the phone, nor in any box of yours.',
        (tester) async {
          final there = await change(tester);
          await followsYou(tester);
          final reaches = Completer<void>();

          server.boxDrafts.setsWait.add(reaches.future);
          await keyboard.type('!');
          await tester.pump(draftPause);
          await tester.tap(inLiveHead(find.text('Save as v2')));
          await _reachesTheWindow(tester);
          reaches.complete();
          await _reachesTheWindow(tester);

          expect((there.waiting, server.boxDrafts.held.length), (0, 0));
        },
      );

      testWidgets(
        'when Save is pressed there, which the server refuses, and pressed again, '
        'then nothing more was written in its box, and the phone has your words.',
        (tester) async {
          final there = await change(tester);
          await followsYou(tester);
          final before = server.boxDrafts.written.length;

          server.refusesSaves = {(from: 5, to: 5)};
          for (var press = 0; press < 2; press++) {
            await tester.tap(inLiveHead(find.text('Save as v2')));
            await _reachesTheWindow(tester);
          }

          expect(
            (
              written: server.boxDrafts.written.length - before,
              onPhone: there.reads(5),
            ),
            (written: 0, onPhone: yourItem),
          );
        },
      );

      testWidgets(
        'when its paragraph is changed there too, and a save writes that and leaves the item out, '
        'then the item alone waits on the phone, written once in its box.',
        (tester) async {
          final there = await change(tester);
          await typeInRead(tester, _paragraph, ', or its page', before: '.');
          await followsYou(tester);
          final before = server.boxDrafts.written.length;

          server.refusesSaves = {(from: 5, to: 5)};
          await tester.tap(inLiveHead(find.text('Save as v2')));
          await _reachesTheWindow(tester);

          expect(
            (
              written: server.boxDrafts.written.length - before,
              waiting: there.waiting,
              item: there.reads(5),
            ),
            (written: 1, waiting: 1, item: yourItem),
          );
        },
      );

      /// Presses Save on the PC, whose answer [answers] holds, and changes the page's
      /// paragraph on the phone, [there], meanwhile.
      Future<void> saveAsThePhoneTypes(
        WidgetTester tester,
        PageThere there, {
        required Completer<void> answers,
      }) async {
        server.saveAnswers = answers.future;
        await tester.tap(inLiveHead(find.text('Save as v2')));
        await tester.pump();
        there.types(3, _yourParagraph);
        await followsYou(tester);
      }

      /// How the paragraph reads on the PC and on the phone, [there], and how many of
      /// your boxes the server holds.
      ({int onPc, String onPhone, int boxes}) stands(PageThere there) => (
        onPc: _reading(_yourParagraph),
        onPhone: there.reads(3),
        boxes: server.boxDrafts.held.length,
      );

      testWidgets(
        'when Save is pressed on the PC, and its paragraph changed on the phone, which the PC hears of before the save answers, '
        "then the phone's change waits on both.",
        (tester) async {
          final there = await change(tester);
          await followsYou(tester);
          final answers = Completer<void>();

          await saveAsThePhoneTypes(tester, there, answers: answers);
          answers.complete();
          await _reachesTheWindow(tester);

          expect(stands(there), (onPc: 1, onPhone: _yourParagraph, boxes: 1));
        },
      );

      testWidgets(
        'when Save is pressed on the PC, and its paragraph changed on the phone, which the PC hears of once the save has answered, '
        "then the phone's change waits on both.",
        (tester) async {
          final there = await change(tester);
          await followsYou(tester);
          final (answers, hears) = (Completer<void>(), Completer<void>());

          server.boxDrafts.changesWait = hears.future;
          await saveAsThePhoneTypes(tester, there, answers: answers);
          answers.complete();
          await followsYou(tester);
          server.boxDrafts.changesWait = null;
          hears.complete();
          await _reachesTheWindow(tester);

          expect(stands(there), (onPc: 1, onPhone: _yourParagraph, boxes: 1));
        },
      );

      testWidgets(
        'when its paragraph is changed on the phone, which the PC hears of between two letters typed there, and Save is pressed at once, '
        "then the phone's change waits on both.",
        (tester) async {
          final there = await change(tester);
          await followsYou(tester);

          there.types(3, _yourParagraph);
          await tester.pump(draftPause ~/ 2);
          await keyboard.type('!');
          await tester.pump(draftPause * 0.75);
          await keyboard.type('!');
          await tester.tap(inLiveHead(find.text('Save as v2')));
          await _reachesTheWindow(tester);

          expect(stands(there), (onPc: 1, onPhone: _yourParagraph, boxes: 1));
        },
      );

      testWidgets(
        'when its paragraph is changed on the phone, and a save on the PC, which the server refuses, is pressed before the PC hears of that, '
        "then the phone's change waits on both.",
        (tester) async {
          final there = await change(tester);
          await followsYou(tester);
          final hears = Completer<void>();

          server
            ..boxDrafts.changesWait = hears.future
            ..refusesSaves = {(from: 5, to: 5)};
          there.types(3, _yourParagraph);
          await followsYou(tester);
          await tester.tap(inLiveHead(find.text('Save as v2')));
          await followsYou(tester);
          server.boxDrafts.changesWait = null;
          hears.complete();
          await _reachesTheWindow(tester);

          expect(stands(there), (onPc: 1, onPhone: _yourParagraph, boxes: 1));
        },
      );

      testWidgets(
        'when a save on the PC is refused, its paragraph is changed on the phone, and Save is pressed again before the PC hears of that, '
        "then the phone's change waits on both.",
        (tester) async {
          final there = await change(tester);
          await followsYou(tester);
          final (answers, hears) = (Completer<void>(), Completer<void>());

          server.refusesSaves = {(from: 5, to: 5)};
          await tester.tap(inLiveHead(find.text('Save as v2')));
          await _reachesTheWindow(tester);
          server
            ..boxDrafts.changesWait = hears.future
            ..refusesSaves = {}
            ..saveAnswers = answers.future;
          there.types(3, _yourParagraph);
          await followsYou(tester);
          await tester.tap(inLiveHead(find.text('Save as v2')));
          await followsYou(tester);
          answers.complete();
          await followsYou(tester);
          server.boxDrafts.changesWait = null;
          hears.complete();
          await _reachesTheWindow(tester);

          expect(stands(there), (onPc: 1, onPhone: _yourParagraph, boxes: 1));
        },
      );

      testWidgets(
        'when its paragraph is changed on the phone, and a letter typed on the PC before that comes, '
        'then both have what the PC has, typed last.',
        (tester) async {
          final there = await change(tester);
          await followsYou(tester);

          there.types(3, _yourParagraph);
          await tester.pump(draftPause ~/ 2);
          await keyboard.type('!');
          await _reachesTheWindow(tester);

          final yourLast = yourItem.replaceFirst('$yours.', '$yours!.');
          expect(
            (
              paragraph: _reading(_paragraph),
              paragraphThere: there.reads(3),
              itemThere: there.reads(5),
            ),
            (paragraph: 1, paragraphThere: _paragraph, itemThere: yourLast),
          );
        },
      );

      testWidgets(
        'when its paragraph is changed on the phone, and a letter typed on the PC once that has come, '
        'then the PC reads both changes, the letter where its caret stood.',
        (tester) async {
          final there = await change(tester);
          await followsYou(tester);

          there.types(3, _yourParagraph);
          await _reachesTheWindow(tester);
          await keyboard.type('!');
          await letPageSettle(tester);

          expect(
            (
              paragraph: _reading(_yourParagraph),
              item: _reading(yourItemReads.replaceFirst('$yours.', '$yours!.')),
            ),
            (paragraph: 1, item: 1),
          );
        },
      );
    },
  );

  group(
    "Given Design pages' Markdown page at v1, its list's first item changed in Edit on your PC, and then its paragraph on your phone, out of the PC's reach,",
    () {
      late FakeBackend server;
      late OwnLine phonesLine;
      late PageThere there;
      late SystemKeyboard keyboard;

      Future<void> changeBoth(WidgetTester tester) async {
        server = MarkdownPage.backend(clock: drawingClock());
        phonesLine = OwnLine(server.boxDrafts);
        final phone = EditingDevice(phonesLine);
        await phone.opens(tester);
        await loseReach(tester, [phonesLine]);
        await openInEdit(
          tester,
          server,
          FakePageWeb(),
          overrides: EditingDevice(server).start,
        );
        await caretInRead(tester, firstItemReads, before: '.');
        keyboard = SystemKeyboard(tester);
        await keyboard.type(yours);
        await followsYou(tester);
        there = phone.page(PagesPage.id, version: 1, text: _v1)
          ..types(3, _yourParagraph);
        await followsYou(tester);
      }

      testWidgets(
        'when a letter more is typed on the PC and Save pressed at once, which the server refuses, and the phone is back, '
        "then both have the PC's, typed last.",
        (tester) async {
          await changeBoth(tester);

          server.refusesSaves = {(from: 5, to: 5)};
          await keyboard.type('!');
          await tester.tap(inLiveHead(find.text('Save as v2')));
          await followsYou(tester);
          phonesLine.comeBack();
          await _reachesTheWindow(tester);

          expect(
            (
              item: _reading(yourItemReads.replaceFirst('$yours.', '$yours!.')),
              onPhone: _changed(there),
            ),
            (
              item: 1,
              onPhone: (
                _paragraph,
                yourItem.replaceFirst('$yours.', '$yours!.'),
              ),
            ),
          );
        },
      );

      testWidgets(
        'when a letter more is typed on the PC and Save pressed at once, and the phone is back, '
        "then the phone's change waits on both.",
        (tester) async {
          await changeBoth(tester);

          await keyboard.type('!');
          await tester.tap(inLiveHead(find.text('Save as v2')));
          await followsYou(tester);
          phonesLine.comeBack();
          await _reachesTheWindow(tester);

          expect(
            (
              onPc: _reading(_yourParagraph),
              onPhone: _changed(there),
              boxes: server.boxDrafts.held.length,
            ),
            (
              onPc: 1,
              onPhone: (_yourParagraph, MarkdownPage.v1Lines[4]),
              boxes: 1,
            ),
          );
        },
      );
    },
  );

  group(
    "Given Design pages' Markdown page at v1, open to read on your phone, and Ruddr open on your PC,",
    () {
      late FakeBackend server;
      late EditingDevice pc, phone;

      setUp(() {
        server = MarkdownPage.backend();
        pc = EditingDevice(server);
        phone = EditingDevice(server);
      });

      testWidgets(
        "when its list's first item is changed on the PC, "
        'then it reads your words on the phone, and its head counts 1 change.',
        (tester) async {
          await pc.opens(tester);
          await _openOnPhone(tester, phone);

          pc.page(PagesPage.id, version: 1, text: _v1).types(5, yourItem);
          await _reachesTheWindow(tester);

          expect(
            (
              yours: _reading(yourItemReads),
              counted: inPhoneHead(find.text('1 change')).evaluate().length,
            ),
            (yours: 1, counted: 1),
          );
        },
      );

      testWidgets(
        'when that item is changed on the PC, and the change discarded there, '
        'then the phone reads it as v1 has it, its pen back in its head.',
        (tester) async {
          await pc.opens(tester);
          await _openOnPhone(tester, phone);
          final there = pc.page(PagesPage.id, version: 1, text: _v1);
          final pen = inPhoneHead(find.bySemanticsLabel('Edit'));

          there.types(5, yourItem);
          await _reachesTheWindow(tester);
          final penMeanwhile = pen.evaluate().length;
          there.discards();
          await _reachesTheWindow(tester);

          expect(
            (
              penMeanwhile: penMeanwhile,
              asItWas: _reading(firstItemReads),
              pen: pen.evaluate().length,
            ),
            (penMeanwhile: 0, asItWas: 1, pen: 1),
          );
        },
      );
    },
  );

  group(
    "Given Design pages' Markdown page at v1 on your phone, out of the PC's reach, its list's first item changed there, and v2 published since, open on the PC,",
    () {
      late FakeBackend server;
      late OwnLine phonesLine;

      Future<void> open(WidgetTester tester) async {
        server = MarkdownPage.backend(clock: drawingClock());
        phonesLine = OwnLine(server.boxDrafts);
        final phone = EditingDevice(phonesLine);
        await phone.opens(tester);
        await loseReach(tester, [phonesLine]);
        phone.page(PagesPage.id, version: 1, text: _v1).types(5, yourItem);
        await followsYou(tester);
        publishV2(server);
        await startWithPage(
          tester,
          server,
          FakePageWeb(),
          overrides: EditingDevice(server).start,
        );
        await openPageIn(tester);
      }

      testWidgets('when the phone is back, '
          'then the PC reads your words over v1, where it read v2.', (
        tester,
      ) async {
        await open(tester);
        final before = _reading(paragraphV2);

        phonesLine.comeBack();
        await _reachesTheWindow(tester);

        expect(
          (
            v2Before: before,
            v2: _reading(paragraphV2),
            v1: _reading(_paragraph),
            yours: _reading(yourItemReads),
          ),
          (v2Before: 1, v2: 0, v1: 1, yours: 1),
        );
      });

      testWidgets('when the phone is back, and Save is pressed on the PC, '
          'then the server is sent your change to v1.', (tester) async {
        await open(tester);

        phonesLine.comeBack();
        await _reachesTheWindow(tester);
        await tester.tap(inLiveHead(find.text('Save as v3')));
        await _reachesTheWindow(tester);

        final (page: _, :version, :changes) = server.markdownSaves.single;
        expect(version, 1);
        expect(changes, [
          const MarkdownEdit(from: 5, to: 5, lines: [yourItem]),
        ]);
      });
    },
  );

  testWidgets(
    "Given Design pages' Markdown page at v1 on your phone and on your PC, "
    "when its paragraph is changed on the phone to words with an icon font's characters, "
    'then the PC has them as you wrote them.',
    (tester) async {
      const words = 'A decision \u{E0A0} opens from its chat \u{F115}.';
      final server = FakeBackend();
      final (pc, phone) = (EditingDevice(server), EditingDevice(server));
      await pc.opens(tester);
      await phone.opens(tester);

      phone.page(PagesPage.id, version: 1, text: _v1).types(3, words);
      await followsYou(tester);

      expect(pc.page(PagesPage.id, version: 1, text: _v1).reads(3), words);
    },
  );

  group(
    "Given Design pages' Markdown page at v1 on your phone and on your laptop, both out of the PC's reach, its paragraph changed on the phone, then its list's first item on the laptop,",
    () {
      late OwnLine phonesLine, laptopsLine;
      late PageThere onPhone, onLaptop;

      Future<void> changeBoth(WidgetTester tester) async {
        final server = FakeBackend(clock: drawingClock());
        phonesLine = OwnLine(server.boxDrafts);
        laptopsLine = OwnLine(server.boxDrafts);
        final phone = EditingDevice(phonesLine);
        final laptop = EditingDevice(laptopsLine);
        await phone.opens(tester);
        await laptop.opens(tester);
        await loseReach(tester, [phonesLine, laptopsLine]);
        onPhone = phone.page(PagesPage.id, version: 1, text: _v1)
          ..types(3, _yourParagraph);
        await followsYou(tester);
        onLaptop = laptop.page(PagesPage.id, version: 1, text: _v1)
          ..types(5, yourItem);
        await followsYou(tester);
      }

      /// What each has of the two: the phone, then the laptop.
      List<(String, String)> has() => [
        for (final there in [onPhone, onLaptop]) _changed(there),
      ];

      testWidgets('when the phone is back, then the laptop, '
          "then both have the laptop's, typed last.", (tester) async {
        await changeBoth(tester);

        phonesLine.comeBack();
        await followsYou(tester);
        laptopsLine.comeBack();
        await followsYou(tester);

        expect(has(), [(_paragraph, yourItem), (_paragraph, yourItem)]);
      });

      testWidgets('when the laptop is back, then the phone, '
          "then both have the laptop's, typed last.", (tester) async {
        await changeBoth(tester);

        laptopsLine.comeBack();
        await followsYou(tester);
        phonesLine.comeBack();
        await followsYou(tester);

        expect(has(), [(_paragraph, yourItem), (_paragraph, yourItem)]);
      });
    },
  );

  group(
    "Given Design pages' Markdown page at v1, its list's first item changed on your phone as Ruddr ended there,",
    () {
      late OwnLine line;
      late EditingDevice phone, pc;

      Future<void> changeAndEnd(
        WidgetTester tester, {
        required bool outOfReach,
      }) async {
        final server = FakeBackend(clock: drawingClock());
        line = OwnLine(server.boxDrafts);
        phone = EditingDevice(line);
        pc = EditingDevice(OwnLine(server.boxDrafts));
        await pc.opens(tester);
        await phone.opens(tester);
        if (outOfReach) await loseReach(tester, [line]);
        phone.page(PagesPage.id, version: 1, text: _v1).types(5, yourItem);
        // The PC has them, but where the phone can't reach it.
        await followsYou(tester);
        await phone.ends(tester);
      }

      testWidgets(
        "when Ruddr starts on the phone, still out of the PC's reach, and that is back a while later, "
        'then the phone has your words all along, and the PC from then on.',
        (tester) async {
          await changeAndEnd(tester, outOfReach: true);
          final there = pc.page(PagesPage.id, version: 1, text: _v1);

          await phone.opens(tester);
          final onPhone = phone
              .page(PagesPage.id, version: 1, text: _v1)
              .reads(5);
          final onPc = there.waiting;
          line.comeBack();
          await followsYou(tester);

          expect(
            (onPhone: onPhone, onPc: onPc, onPcOnceBack: there.reads(5)),
            (onPhone: yourItem, onPc: 0, onPcOnceBack: yourItem),
          );
        },
      );

      testWidgets(
        'when the change is discarded on the PC, and Ruddr starts on the phone, '
        'then none waits on either.',
        (tester) async {
          await changeAndEnd(tester, outOfReach: false);
          final there = pc.page(PagesPage.id, version: 1, text: _v1);
          final before = there.waiting;

          there.discards();
          await followsYou(tester);
          await phone.opens(tester);

          expect(
            (
              before: before,
              onPc: there.waiting,
              onPhone: phone.page(PagesPage.id, version: 1, text: _v1).waiting,
            ),
            (before: 1, onPc: 0, onPhone: 0),
          );
        },
      );

      testWidgets(
        'when its paragraph is changed on the PC too, and Ruddr starts on the phone, '
        "then the phone has the PC's, typed last, with both.",
        (tester) async {
          await changeAndEnd(tester, outOfReach: false);

          pc.page(PagesPage.id, version: 1, text: _v1).types(3, _yourParagraph);
          await followsYou(tester);
          await phone.opens(tester);

          final onPhone = phone.page(PagesPage.id, version: 1, text: _v1);
          expect(
            (onPhone.reads(3), onPhone.reads(5)),
            (_yourParagraph, yourItem),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Design pages' Markdown page at v1, its paragraph changed on your laptop, then its list's first item on your phone, whose Ruddr ended at that letter, "
    'when Ruddr starts on the phone, '
    'then both have the two changes.',
    (tester) async {
      final server = FakeBackend();
      final (laptop, phone) = (EditingDevice(server), EditingDevice(server));
      await laptop.opens(tester);
      await phone.opens(tester);
      laptop.page(PagesPage.id, version: 1, text: _v1).types(3, _yourParagraph);
      await followsYou(tester);
      phone.page(PagesPage.id, version: 1, text: _v1).types(5, yourItem);
      await phone.ends(tester);

      await phone.opens(tester);

      expect(
        [
          for (final device in [laptop, phone])
            _changed(device.page(PagesPage.id, version: 1, text: _v1)),
        ],
        [(_yourParagraph, yourItem), (_yourParagraph, yourItem)],
      );
    },
  );

  testWidgets(
    "Given Design pages' Markdown page at v1, its list's first item changed on your phone, whose Ruddr ended at that letter, then its paragraph on your laptop, "
    'when Ruddr starts on the phone, '
    "then both have the laptop's change alone, typed last.",
    (tester) async {
      final server = FakeBackend();
      final (laptop, phone) = (EditingDevice(server), EditingDevice(server));
      await laptop.opens(tester);
      await phone.opens(tester);
      phone.page(PagesPage.id, version: 1, text: _v1).types(5, yourItem);
      await phone.ends(tester);
      await tester.pump(draftPause);
      laptop.page(PagesPage.id, version: 1, text: _v1).types(3, _yourParagraph);
      await followsYou(tester);

      await phone.opens(tester);

      final item = MarkdownPage.v1Lines[4];
      expect(
        [
          for (final device in [laptop, phone])
            _changed(device.page(PagesPage.id, version: 1, text: _v1)),
        ],
        [(_yourParagraph, item), (_yourParagraph, item)],
      );
    },
  );

  group(
    "Given threads.md changed on your phone as its agent has it, then on your laptop as it was before, then on the phone again, both out of the PC's reach,",
    () {
      const was = CodeFiles.threadsDocText;
      const another = 'Another paragraph.';
      const anotherOfYours = 'Another paragraph, of yours.';
      final now = was.replaceFirst('\n\n', '\n\n$another\n\n');
      late FakeBackend server;
      late OwnLine phonesLine, laptopsLine;

      Future<void> changeAll(WidgetTester tester) async {
        server = FakeBackend(clock: drawingClock());
        phonesLine = OwnLine(server.boxDrafts);
        laptopsLine = OwnLine(server.boxDrafts);
        final phone = EditingDevice(phonesLine);
        final laptop = EditingDevice(laptopsLine);
        await phone.opens(tester);
        await laptop.opens(tester);
        await loseReach(tester, [phonesLine, laptopsLine]);
        phone.file(_threads, text: now).types(3, anotherOfYours);
        await followsYou(tester);
        laptop.file(_threads, text: was).types(3, yourParagraph);
        await followsYou(tester);
        phone.file(_threads, text: now).types(5, yourParagraph);
        await followsYou(tester);
      }

      /// What Ruddr has of the file on your tablet, opened only then.
      Future<({String? changedOn, String third, String fifth})> onTablet(
        WidgetTester tester,
      ) async {
        final tablet = EditingDevice(server);
        await tablet.opens(tester);
        final there = tablet.file(_threads, text: now);
        return (
          changedOn: there.changedOn,
          third: there.reads(3),
          fifth: there.reads(5),
        );
      }

      testWidgets(
        'when the phone is back, then the laptop, and Ruddr opens on your tablet, '
        "then the tablet has both of the phone's changes, on the text they're to.",
        (tester) async {
          await changeAll(tester);

          phonesLine.comeBack();
          await followsYou(tester);
          laptopsLine.comeBack();
          await followsYou(tester);
          final has = await onTablet(tester);

          expect(has, (
            changedOn: now,
            third: anotherOfYours,
            fifth: yourParagraph,
          ));
        },
      );

      testWidgets(
        'when the laptop is back, then the phone, and Ruddr opens on your tablet, '
        "then the tablet has both of the phone's changes, on the text they're to.",
        (tester) async {
          await changeAll(tester);

          laptopsLine.comeBack();
          await followsYou(tester);
          phonesLine.comeBack();
          await followsYou(tester);
          final has = await onTablet(tester);

          expect(has, (
            changedOn: now,
            third: anotherOfYours,
            fifth: yourParagraph,
          ));
        },
      );
    },
  );

  group("Given threads.md in kestrel's Files, and Ruddr open on your phone,", () {
    const text = CodeFiles.threadsDocText;
    late FakeBackend server;
    late EditingDevice pc, phone;

    setUp(() {
      server = filesBackend([CodeFiles.markdown(CodeFiles.threadsDoc, text)]);
      pc = EditingDevice(server);
      phone = EditingDevice(server);
    });

    testWidgets(
      'when it is open on the PC, and its paragraph is changed on the phone, '
      'then it reads your words on the PC, and its head counts 1 change.',
      (tester) async {
        await phone.opens(tester);
        await showFilesOn(tester, server, FakePageWeb(), overrides: pc.start);
        await openFileInFiles(tester, CodeFiles.threadsDoc);

        phone.file(_threads, text: text).types(3, yourParagraph);
        await _reachesTheWindow(tester);

        expect(
          (
            yours: _reading(yourParagraph),
            counted: inHead('1 change').evaluate().length,
          ),
          (yours: 1, counted: 1),
        );
      },
    );

    testWidgets(
      'when its paragraph is changed on the phone, its agent writes another over it, and it opens on the PC, '
      'then it reads your words over the text you changed.',
      (tester) async {
        const another = 'Another paragraph.';
        await phone.opens(tester);

        phone.file(_threads, text: text).types(3, yourParagraph);
        await followsYou(tester);
        server.tellFile(
          CodeFiles.markdown(
            CodeFiles.threadsDoc,
            text.replaceFirst('\n\n', '\n\n$another\n\n'),
          ),
        );
        await showFilesOn(tester, server, FakePageWeb(), overrides: pc.start);
        await openFileInFiles(tester, CodeFiles.threadsDoc);
        await letPageSettle(tester);

        expect(
          (yours: _reading(yourParagraph), another: _reading(another)),
          (yours: 1, another: 0),
        );
      },
    );

    testWidgets(
      'when " at all" is typed in it on the PC, before the period its paragraph ends with, '
      'then it reads those letters there, in their order.',
      (tester) async {
        await phone.opens(tester);
        await showFilesOn(tester, server, FakePageWeb(), overrides: pc.start);
        await openFileInFiles(tester, CodeFiles.threadsDoc);
        await chooseMode(tester, 'Edit');

        await typeInRead(tester, paragraph, ' at all', before: '.');

        expect(
          _reading('A thread starts from a message, or from nothing at all.'),
          1,
        );
      },
    );

    testWidgets('when its paragraph is changed on the PC, '
        'then the phone has your words, and the text you changed.', (
      tester,
    ) async {
      await phone.opens(tester);
      await showFilesOn(tester, server, FakePageWeb(), overrides: pc.start);
      await openFileInFiles(tester, CodeFiles.threadsDoc);

      await changeBlock(tester, paragraph, yourParagraph);
      await followsYou(tester);

      final there = phone.file(_threads, text: text);
      expect((there.reads(3), there.changedOn), (yourParagraph, text));
    });

    testWidgets(
      'when its paragraph is changed on the phone and that discarded on the PC, '
      'then none waits on the phone, nor in any box of yours.',
      (tester) async {
        await phone.opens(tester);
        await showFilesOn(tester, server, FakePageWeb(), overrides: pc.start);
        await openFileInFiles(tester, CodeFiles.threadsDoc);
        final there = phone.file(_threads, text: text);

        there.types(3, yourParagraph);
        await _reachesTheWindow(tester);
        final before = server.boxDrafts.held.length;
        await tester.tap(inHead('Discard'));
        await _reachesTheWindow(tester);

        expect(
          (
            boxesBefore: before,
            waiting: there.waiting,
            boxes: server.boxDrafts.held.length,
          ),
          (boxesBefore: 1, waiting: 0, boxes: 0),
        );
      },
    );
  });

  testWidgets(
    "Given a Markdown file of 300 KB in kestrel's Files, open on your PC, and Ruddr open on your phone, "
    'when its paragraph is changed on the PC, '
    'then the change waits there alone, as the tip on its count says.',
    (tester) async {
      // A comment under the paragraph makes it that large.
      final comment = [for (var at = 0; at < 300; at++) 'x' * 1023].join('\n');
      final text = '$paragraph\n\n<!--\n$comment\n-->\n';
      final server = filesBackend([
        CodeFiles.markdown(CodeFiles.threadsDoc, text),
      ]);
      final (pc, phone) = (EditingDevice(server), EditingDevice(server));
      await phone.opens(tester);
      await showFilesOn(tester, server, FakePageWeb(), overrides: pc.start);
      await openFileInFiles(tester, CodeFiles.threadsDoc);

      await changeBlock(tester, paragraph, yourParagraph);
      await followsYou(tester);
      await restOn(tester, inHead('1 change'));

      expect(phone.file(_threads, text: text).waiting, 0);
      expect(
        tipSays(
          inHead('1 change'),
          'Show your changes · kept on this device alone, as the file is over 256 KB',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given a PC whose Ruddr is from before it kept your boxes, and a page's paragraph changed on your phone, "
    'when Ruddr ends on the phone and starts again, '
    'then the change waits there, and none on your laptop.',
    (tester) async {
      final server = KeepsNoBoxes();
      final phone = EditingDevice(server, pcBuild: 1);
      final laptop = EditingDevice(server, pcBuild: 1);
      await laptop.opens(tester);
      await phone.opens(tester);
      phone.page(PagesPage.id, version: 1, text: _v1).types(3, _yourParagraph);
      await followsYou(tester);
      // Any box you write in says so to such a PC's app (S748).
      expect(tester.takeException(), isA<ServerLacks>());

      await phone.ends(tester);
      await phone.opens(tester);

      expect(
        (
          onPhone: phone.page(PagesPage.id, version: 1, text: _v1).reads(3),
          onLaptop: laptop.page(PagesPage.id, version: 1, text: _v1).waiting,
        ),
        (onPhone: _yourParagraph, onLaptop: 0),
      );
    },
  );
}
