import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart' show PairedPc;
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/code_screen.dart' show ReviewScreen;
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/shell/out_of_reach.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../shell/goes_once_test.dart' show searchCutOff;
import '../shell/on_its_way_test.dart' show send;
import '../support/app.dart';
import '../support/computer_asleep.dart';
import '../support/cut_off.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/keys.dart' show tipSays;
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart'
    show largestText, phoneDrawing, setTextScale, setWindowSize;
import '../support/phone_decision.dart';
import '../support/phone_head_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/unreached_head.dart';
import 'staged_test.dart' show openSearchOnThePhone;
import 'unreached_head_test.dart' show coordinators;

// The phone says that your computer is asleep, and since when, where it would
// say that it can't reach it (A669; loading.md, *Your computer asleep*; design
// page 139, #phone): on a calm ground, since nothing is wrong.

/// The night page 139 draws: asleep since 22:35.
final _slept = DateTime(2026, 11, 14, 22, 35);

/// A minute before the shell page's figures were read, 14:31 on 6 November.
final _justNow = DateTime(2026, 11, 6, 14, 30);

/// Studio-PC, as the phone keeps it.
const _studio = PairedPc(
  addresses: ['192.168.1.23'],
  port: 8744,
  key: 'studio-key',
  name: studioName,
);

/// Conflict resolution v2 open on the phone at [now], its head.
Future<Finder> _openCoordinator(
  WidgetTester tester,
  FakeBackend backend, {
  required DateTime now,
  Size size = phoneDrawing,
}) async {
  setWindowSize(tester, size);
  await pumpApp(tester, backend: backend, clock: drawingClock(now));
  openChat(tester, PhoneHead.alone.id);
  await settle(tester);
  return headOf(find.byType(ChatScreen));
}

/// Ten notes of yours on the review's picker, each a thread of its own.
final _tenNotes = [
  for (var number = 10; number < 20; number++)
    PageEntry(
      kind: PageEntryKind.note,
      at: DateTime(2026, 11, 6, 14, number),
      id: 'n$number',
      note: 'n$number',
      words: 'Does line $number belong here?',
      path: '${ReviewPage.picker}:11',
      text: ReviewPage.pickerAtHead[10],
      address: ReviewPage.second,
    ),
];

/// What [head]'s line draws, whether it's cut, and whether it stands inside
/// the head.
({String said, bool cut, bool inside}) _lineOf(
  WidgetTester tester,
  Finder head,
) {
  final line = find.descendant(
    of: find.descendant(of: head, matching: find.byType(AsleepLine)),
    matching: find.byType(RichText),
  );
  final drawn = tester.renderObject<RenderParagraph>(line);
  final at = tester.getRect(line);
  return (
    said: drawn.text.toPlainText(),
    cut: drawn.didExceedMaxLines,
    inside: tester.getRect(head).expandToInclude(at) == tester.getRect(head),
  );
}

/// What [head] says in words beside its moon, and whether the moon stands
/// inside the head.
({String said, bool inside}) _moonOf(WidgetTester tester, Finder head) {
  final moon = find.descendant(of: head, matching: findGlyph(Glyphs.moon));
  final within = tester.getRect(head);
  return (
    said: saidIn(tester, head),
    inside: within.expandToInclude(tester.getRect(moon)) == within,
  );
}

/// The calm ground a head and Home's foot take.
Color _calm(WidgetTester tester, Finder of) =>
    asleepPaint(Palette.of(tester.element(of))).ground;

/// The ground Home's foot paints; null for none.
Color? _footGround(WidgetTester tester) =>
    (tester.widget<Container>(onFoot(find.byType(Container)).first).decoration
            as BoxDecoration?)
        ?.color;

/// Whether each line of [words] on Home's foot stands whole in it.
bool _footShowsWhole(WidgetTester tester, String words) {
  final line = tester.renderObject<RenderParagraph>(
    find.descendant(
      of: onFoot(find.text(words)),
      matching: find.byType(RichText),
    ),
  );
  final foot = tester.getRect(machineFoot);
  final at = tester.getRect(onFoot(find.text(words)));
  return !line.didExceedMaxLines &&
      at.left >= foot.left &&
      at.right <= foot.right;
}

void main() {
  readsSemantics();

  group('Given a chat open on the phone,', () {
    testWidgets(
      'when its computer says at 22:35 that it goes to sleep, and is gone at 22:40, '
      'then its head says so and since when, on a calm ground, and nothing in it moves (A669).',
      (tester) async {
        final backend = coordinators();
        final head = await _openCoordinator(
          tester,
          backend,
          now: DateTime(2026, 11, 14, 22, 40),
        );
        final places = placesOf(tester, head);

        await studioSleeps(tester, backend, at: _slept);

        expect(saidIn(tester, head), 'Studio-PC is asleep · since 22:35');
        expect(groundOf(tester, head), _calm(tester, head));
        expect(placesOf(tester, head), places);
      },
    );

    testWidgets(
      'when its computer slept at 22:35, and you look at 07:02 the next morning, '
      "then its head still gives the hour, which can only be last night's (A669).",
      (tester) async {
        final backend = coordinators();
        final head = await _openCoordinator(
          tester,
          backend,
          now: DateTime(2026, 11, 15, 7, 2),
        );

        await studioSleeps(tester, backend, at: _slept);

        expect(saidIn(tester, head), 'Studio-PC is asleep · since 22:35');
      },
    );

    testWidgets(
      'when its computer slept at 22:35, and you look at 23:00 the next evening, '
      'then its head gives the day alone (A669).',
      (tester) async {
        final backend = coordinators();
        final head = await _openCoordinator(
          tester,
          backend,
          now: DateTime(2026, 11, 15, 23),
        );

        await studioSleeps(tester, backend, at: _slept);

        expect(saidIn(tester, head), 'Studio-PC is asleep · since yesterday');
      },
    );

    testWidgets(
      'when its computer slept at 22:35, and you look three days later, '
      'then its head gives the date (A669).',
      (tester) async {
        final backend = coordinators();
        final head = await _openCoordinator(
          tester,
          backend,
          now: DateTime(2026, 11, 17, 9),
        );

        await studioSleeps(tester, backend, at: _slept);

        expect(saidIn(tester, head), 'Studio-PC is asleep · since Nov 14');
      },
    );

    testWidgets(
      "when its head says that it can't reach your server, and the word that its computer sleeps comes, "
      'then its head says that in its place, on a calm ground (A669).',
      (tester) async {
        final backend = coordinators();
        final head = await _openCoordinator(
          tester,
          backend,
          now: DateTime(2026, 11, 15, 7, 2),
        );
        await serverGoes(tester, backend, after: const Duration(seconds: 9));
        final before = saidIn(tester, head);

        await studioSleptPushed(tester, backend, at: _slept);

        expect(before, startsWith("Can't reach your server"));
        expect(saidIn(tester, head), 'Studio-PC is asleep · since 22:35');
        expect(groundOf(tester, head), _calm(tester, head));
      },
    );

    testWidgets('when its computer sleeps and then answers, '
        'then its head says nothing of it, unpainted (A669).', (tester) async {
      final backend = coordinators();
      final head = await _openCoordinator(
        tester,
        backend,
        now: DateTime(2026, 11, 15, 7, 2),
      );
      await studioSleeps(tester, backend, at: _slept);
      final said = saidIn(tester, head);

      await serverComesBack(tester, backend);

      expect(said, 'Studio-PC is asleep · since 22:35');
      expect(
        (said: saidIn(tester, head), ground: groundOf(tester, head)),
        (said: '', ground: null),
      );
    });

    testWidgets(
      'when its computer sleeps and then answers, '
      'then midway its line still says that it sleeps, part of the way out (A669).',
      (tester) async {
        final backend = coordinators();
        final head = await _openCoordinator(
          tester,
          backend,
          now: DateTime(2026, 11, 15, 7, 2),
        );
        await studioSleeps(tester, backend, at: _slept);

        backend.reachServer();
        await deliver(tester);
        await tester.pump(midMotion);

        expect(saidIn(tester, head), 'Studio-PC is asleep · since 22:35');
        expect(
          drawnOpacityOf(
            tester,
            find.descendant(of: head, matching: find.byType(AsleepLine)),
          ),
          inExclusiveRange(0, 1),
        );
      },
    );

    testWidgets(
      'when its computer sleeps, answers, and the server is then lost with no word, '
      "then its head says that it can't reach your server (A669).",
      (tester) async {
        final backend = coordinators();
        final head = await _openCoordinator(
          tester,
          backend,
          now: DateTime(2026, 11, 15, 7, 2),
        );
        await studioSleeps(tester, backend, at: _slept);
        await serverComesBack(tester, backend);

        await serverGoes(tester, backend, after: const Duration(seconds: 9));

        expect(saidIn(tester, head), startsWith("Can't reach your server"));
      },
    );

    testWidgets(
      'when its computer sleeps and the line that says so is tapped, '
      'then the server is asked for at once, and the line says the same (A669).',
      (tester) async {
        final backend = coordinators();
        final head = await _openCoordinator(
          tester,
          backend,
          now: DateTime(2026, 11, 15, 7, 2),
        );
        await studioSleeps(tester, backend, at: _slept);
        final asked = backend.tryNows;

        await tester.tap(
          find.descendant(of: head, matching: find.byType(AsleepLine)),
        );
        await deliver(tester);

        expect(
          (tries: backend.tryNows - asked, said: saidIn(tester, head)),
          (tries: 1, said: 'Studio-PC is asleep · since 22:35'),
        );
      },
    );
  });

  group('Given a chat open on a phone 320 px wide, its text at 200 %,', () {
    late FakeBackend backend;

    setUp(() => backend = coordinators());

    testWidgets(
      'when its computer goes to sleep at 22:35, '
      'then its head says that it sleeps and the hour, whole and inside it (A669).',
      (tester) async {
        setTextScale(tester, largestText);
        final head = await _openCoordinator(
          tester,
          backend,
          now: DateTime(2026, 11, 14, 22, 40),
          size: const Size(320, 800),
        );

        await studioSleeps(tester, backend, at: _slept);

        expect(_lineOf(tester, head), (
          said: 'Asleep · 22:35',
          cut: false,
          inside: true,
        ));
      },
    );

    testWidgets(
      'when its computer slept at 22:35, and you look at 23:00 the next evening, '
      'then its head shows its moon and the date alone, whole and inside it (A669).',
      (tester) async {
        setTextScale(tester, largestText);
        final head = await _openCoordinator(
          tester,
          backend,
          now: DateTime(2026, 11, 15, 23),
          size: const Size(320, 800),
        );

        await studioSleeps(tester, backend, at: _slept);

        expect(
          (moon: _moonOf(tester, head).inside, line: _lineOf(tester, head)),
          (moon: true, line: (said: 'Nov 14', cut: false, inside: true)),
        );
      },
    );

    testWidgets('when its computer goes to sleep at 22:35, '
        'then a screen reader hears its name and since when too (A669).', (
      tester,
    ) async {
      setTextScale(tester, largestText);
      await _openCoordinator(
        tester,
        backend,
        now: DateTime(2026, 11, 14, 22, 40),
        size: const Size(320, 800),
      );

      await studioSleeps(tester, backend, at: _slept);

      expect(
        find.bySemanticsLabel('Studio-PC is asleep · since 22:35'),
        findsOneWidget,
      );
    });
  });

  group(
    'Given a review with one thread waiting on you, open on a phone 320 px wide, its text at 200 %,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          row: ReviewPage.row.copyWith(sentUpTo: 1),
          view: ReviewPage.viewOf([ReviewPage.note, ReviewPage.reply]),
        ),
      );

      testWidgets('when its computer slept at 22:35 the evening before, '
          "then its head's line shows the hour, whole and inside it (A669).", (
        tester,
      ) async {
        setTextScale(tester, largestText);
        await openReviewOnPhone(tester, backend, size: const Size(320, 800));
        final head = headOf(find.byType(ReviewScreen));

        await studioSleeps(tester, backend, at: DateTime(2026, 11, 5, 22, 35));

        final line = _lineOf(tester, head);
        expect(line.said, endsWith('22:35'));
        expect(
          (cut: line.cut, inside: line.inside),
          (cut: false, inside: true),
        );
      });

      testWidgets('when its computer slept two evenings before, '
          "then its head's line shows the date, whole and inside it (A669).", (
        tester,
      ) async {
        setTextScale(tester, largestText);
        await openReviewOnPhone(tester, backend, size: const Size(320, 800));
        final head = headOf(find.byType(ReviewScreen));

        await studioSleeps(tester, backend, at: DateTime(2026, 11, 4, 22, 35));

        final line = _lineOf(tester, head);
        expect(line.said, endsWith('Nov 4'));
        expect(
          (cut: line.cut, inside: line.inside),
          (cut: false, inside: true),
        );
      });
    },
  );

  group(
    'Given a review with one thread waiting on you and one note to send, open on a phone 320 px wide, its text at 200 %,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: ReviewPage.viewOf([ReviewPage.note, ReviewPage.reply]),
        ),
      );

      testWidgets('when its computer slept at 22:35 the evening before, '
          'then the moon stands in its head alone, whole (A669).', (
        tester,
      ) async {
        setTextScale(tester, largestText);
        await openReviewOnPhone(tester, backend, size: const Size(320, 800));

        await studioSleeps(tester, backend, at: DateTime(2026, 11, 5, 22, 35));

        expect(_moonOf(tester, headOf(find.byType(ReviewScreen))), (
          said: '',
          inside: true,
        ));
      });

      testWidgets('when its computer slept at 22:35 the evening before, '
          'then a screen reader hears its name and since when too (A669).', (
        tester,
      ) async {
        setTextScale(tester, largestText);
        await openReviewOnPhone(tester, backend, size: const Size(320, 800));

        await studioSleeps(tester, backend, at: DateTime(2026, 11, 5, 22, 35));

        expect(
          find.bySemanticsLabel('Studio-PC is asleep · since 22:35'),
          findsOneWidget,
        );
      });
    },
  );

  group(
    'Given a review with one thread waiting on you and ten notes to send, open on a phone 320 px wide, its text at 200 %, '
    'and its computer asleep since 20 May, which its head has no room to say whole,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          row: ReviewPage.row.copyWith(sentUpTo: 1),
          view: ReviewPage.viewOf([
            ReviewPage.note,
            ReviewPage.reply,
            ..._tenNotes,
          ]),
        ),
      );

      Future<Finder> openAsleep(WidgetTester tester) async {
        setTextScale(tester, largestText);
        await openReviewOnPhone(tester, backend, size: const Size(320, 800));
        await studioSleeps(tester, backend, at: DateTime(2026, 5, 20, 22, 35));
        return headOf(find.byType(ReviewScreen));
      }

      testWidgets('when its head shows, '
          'then the moon stands in it alone, whole (A669).', (tester) async {
        final head = await openAsleep(tester);

        expect(_moonOf(tester, head), (said: '', inside: true));
      });

      testWidgets('when a screen reader reads its head, '
          'then it hears the whole line (A669).', (tester) async {
        await openAsleep(tester);

        expect(
          find.bySemanticsLabel('Studio-PC is asleep · since May 20'),
          findsOneWidget,
        );
      });

      testWidgets(
        'when the moon is tapped, '
        'then the server is asked for at once, and a tip says the whole line (A669).',
        (tester) async {
          final head = await openAsleep(tester);
          final asked = backend.tryNows;
          final moon = find.descendant(
            of: head,
            matching: findGlyph(Glyphs.moon),
          );

          await tester.tap(moon);
          await deliver(tester);
          await tester.pump(motionLimit);

          expect(backend.tryNows - asked, 1);
          expect(
            tipSays(moon, 'Studio-PC is asleep · since May 20'),
            findsOneWidget,
          );
        },
      );
    },
  );

  testWidgets(
    'Given a chat open on the phone, '
    'when its computer, Studio-PC-under-the-desk-by-the-window, goes to sleep at 22:35, '
    "then its head cuts the computer's name, and says the rest whole and inside it (A669).",
    (tester) async {
      final backend = coordinators();
      final head = await _openCoordinator(
        tester,
        backend,
        now: DateTime(2026, 11, 14, 22, 40),
      );

      await studioSleeps(
        tester,
        backend,
        at: _slept,
        name: 'Studio-PC-under-the-desk-by-the-window',
      );

      final line = _lineOf(tester, head);
      expect(line.said, startsWith('Studio-PC-'));
      expect(line.said, endsWith('… is asleep · since 22:35'));
      expect((cut: line.cut, inside: line.inside), (cut: false, inside: true));
    },
  );

  testWidgets('Given a decision open on the phone, '
      'when its computer goes to sleep, '
      'then its head says so, and stands where it stood (A669).', (
    tester,
  ) async {
    final backend = DecisionsPage.backend(
      clock: drawingClock(DecisionsPage.drawnAt),
    );
    await showPhoneDecision(tester, backend, DecisionsPage.p8.id);
    final head = headOf(find.byType(DecisionScreen));
    final places = placesOf(tester, head);

    await studioSleeps(tester, backend, at: DecisionsPage.drawnAt);

    expect(saidIn(tester, head), startsWith('Studio-PC is asleep · since '));
    expect(placesOf(tester, head), places);
  });

  group('Given Home open on the phone,', () {
    testWidgets(
      'when its computer goes to sleep, '
      "then Home's foot says so and since when, on a calm ground, in place of the machine's figures (A669).",
      (tester) async {
        final backend = FakeBackend(
          machine: MachineDrawn.pc,
          chats: ChatState.atRest,
        );
        await showPhone(tester, backend);

        await studioSleeps(tester, backend, at: _justNow);

        expect(onFoot(find.text('Studio-PC is asleep')), findsOneWidget);
        expect(onFoot(find.text('since 14:30')), findsOneWidget);
        expect(_footGround(tester), _calm(tester, machineFoot));
      },
    );

    testWidgets(
      'when its computer goes to sleep, and a look for it finds it nowhere, '
      "then Home's foot says that it sleeps, with no Scan again (A669).",
      (tester) async {
        final backend = FakeBackend(
          machine: MachineDrawn.pc,
          chats: ChatState.atRest,
        )..pairedPc.value = _studio;
        await showPhone(tester, backend);

        backend.pcAnswers.value = false;
        await studioSleeps(tester, backend, at: _justNow);

        expect(
          (
            asleep: onFoot(find.text('Studio-PC is asleep')).evaluate().length,
            scans: onFoot(find.text('Scan again')).evaluate().length,
          ),
          (asleep: 1, scans: 0),
        );
      },
    );

    testWidgets("when Machine's sheet is open and its computer goes to sleep, "
        'then the sheet says so under its title (A669).', (tester) async {
      final backend = FakeBackend(
        machine: MachineDrawn.pc,
        chats: ChatState.atRest,
      );
      await showPhone(tester, backend);
      await openMachineSheet(tester);

      await studioSleeps(tester, backend, at: _justNow);

      expect(
        find.descendant(
          of: find.byType(SheetUnreached),
          matching: find.byType(AsleepLine),
        ),
        findsOneWidget,
      );
    });
  });

  testWidgets('Given Home open on a phone 320 px wide, its text at 200 %, '
      'when its computer goes to sleep, '
      "then Home's foot says it whole, and since when (A669).", (tester) async {
    setTextScale(tester, largestText);
    final backend = FakeBackend(
      machine: MachineDrawn.pc,
      chats: ChatState.atRest,
    );
    await showPhone(tester, backend);
    setWindowSize(tester, const Size(320, 800));
    await settle(tester);

    await studioSleeps(tester, backend, at: _justNow);

    expect(
      (
        words: _footShowsWhole(tester, 'Studio-PC is asleep'),
        since: _footShowsWhole(tester, 'since 14:30'),
      ),
      (words: true, since: true),
    );
  });

  testWidgets('Given Search open on the phone, its computer asleep, '
      'when B it is. is sent, and the computer wakes, '
      'then it reaches Search once, by itself (A669).', (tester) async {
    final backend = searchCutOff();
    await openSearchOnThePhone(
      tester,
      backend,
      overrides: cutOffStart(backend, sends: SendsOnDevice()),
    );
    backend.goAway();
    await studioSleptPushed(tester, backend, at: ChatState.drawnAt);

    await send(tester, 'B it is.');
    final asleep = [...backend.reached];
    await comeBack(tester, backend);

    expect(
      (asleep: '$asleep', awake: '${backend.reached}'),
      (asleep: '[]', awake: '[B it is.]'),
    );
  });
}
