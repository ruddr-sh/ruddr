import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/disk_trouble.dart';
import 'package:ruddr_flutter/src/shell/out_of_reach.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/shell/time.dart' show Hours;
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/disk_trouble.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart' show motionLimit, settle;
import '../support/not_sent.dart';
import '../support/wsl.dart' show figuresDimmed, footSays;
import 'not_sent_in_every_box_test.dart' show FailsMessages, sendFrom;
import 'waits_for_test.dart' show statusBarGround;

// When your PC can't keep anything (A536; loading.md, *A disk that takes no
// writes*; design page 128): the window's foot says it, a box says why what
// you sent came back, an agent's words show from the server's memory until
// they're kept, and the chat says from when to when it was.

/// What the thread shows of [text].
Finder inThread(String text) => find.descendant(
  of: find.byType(ThreadView),
  matching: find.text(text, findRichText: true),
);

/// How the foot stands: what it says, whether it's painted as a server out
/// of reach, and whether its figures are dimmed.
({String? says, bool painted, bool dimmed}) footNow(WidgetTester tester) {
  final palette = Palette.of(tester.element(statusBar));
  return (
    says: footSays(tester),
    painted:
        statusBarGround(tester) ==
        unreachedPaint(palette, palette.surface).ground,
    dimmed: figuresDimmed(tester),
  );
}

/// The ink Machine says [words] in.
Color? inkIn(WidgetTester tester, String words) =>
    tester.widget<Text>(inMachinePanel(find.text(words))).style?.color;

void main() {
  group('Given a window whose PC keeps all it writes,', () {
    late FakeBackend backend;

    setUp(() => backend = FakeBackend(machine: MachinePage.drawn));

    testWidgets(
      'when its disk takes no writes from 14:20, '
      'then the foot is painted and says so, since when, and that nothing you send is kept, its figures as current as before.',
      (tester) async {
        await showDesktop(tester, backend);

        await tellDisk(tester, backend, DiskState.refuses);

        expect(footNow(tester), (
          says: '$diskRefusesWords · $diskRefusesDetail',
          painted: true,
          dimmed: false,
        ));
      },
    );

    testWidgets(
      'when its disk is full from 14:20, '
      'then the foot is painted and says so, since when, and that Ruddr continues once it has room.',
      (tester) async {
        await showDesktop(tester, backend);

        await tellDisk(tester, backend, DiskState.full);

        expect(footNow(tester), (
          says:
              "Your PC's disk is full · since 14:20 · Ruddr continues once it has room",
          painted: true,
          dimmed: false,
        ));
      },
    );

    testWidgets(
      "when C:, which WSL's disk grows on, has 9 GB left, "
      "then the foot says so and what comes once it's full, in its own ground.",
      (tester) async {
        await showDesktop(tester, backend);

        await tellDisk(tester, backend, DiskState.low);

        expect(footNow(tester), (
          says:
              "C: has 9 GB left · WSL's disk grows on it, and your agents stop once it's full",
          painted: false,
          dimmed: false,
        ));
      },
    );
  });

  group("Given a window whose PC's disk takes no writes since 14:20,", () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        machine: MachinePage.drawn.copyWith(diskTrouble: DiskState.refuses),
      ),
    );

    testWidgets('when it does again, '
        'then the foot says nothing, as always.', (tester) async {
      await showDesktop(tester, backend);

      await tellDisk(tester, backend, null);
      await tester.pump(motionLimit);

      expect(footNow(tester), (says: null, painted: false, dimmed: false));
    });

    testWidgets("when the server can't be reached, "
        'then the foot says that alone, as nothing newer is known.', (
      tester,
    ) async {
      await showDesktop(tester, backend);

      backend.loseServer(after: const Duration(seconds: 3));
      await deliver(tester);

      expect(footSays(tester), startsWith(unreachedWords));
    });

    testWidgets("when hc's core stops answering, "
        "then the foot still says the disk's.", (tester) async {
      await showDesktop(tester, backend);

      await tellMachine(
        tester,
        backend,
        backend.machine.copyWith(coreAnswers: false),
      );

      expect(footSays(tester), '$diskRefusesWords · $diskRefusesDetail');
    });
  });

  testWidgets("Given a window whose PC's C: has 9 GB left, "
      "when hc's core stops answering, "
      "then the foot says the core's, which stops your agents now.", (
    tester,
  ) async {
    final backend = FakeBackend(
      machine: MachinePage.drawn.copyWith(diskTrouble: DiskState.low),
    );
    await showDesktop(tester, backend);

    await tellMachine(
      tester,
      backend,
      backend.machine.copyWith(coreAnswers: false),
    );

    expect(footSays(tester), "hc's core isn't running · start it");
  });

  testWidgets(
    'Given Search open, and a server whose disk takes no writes refusing what you send, '
    'when "Is it full, or broken?" is sent, '
    'then its box holds it again and says that the disk takes no writes.',
    (tester) async {
      final backend = FailsMessages(chats: ChatState.atRest)
        ..failure = const Refused("your PC's disk takes no writes");
      await pumpApp(tester, backend: backend);
      await showChat(tester, diskChat);

      await sendFrom(tester, composerField, 'Is it full, or broken?');

      expect(boxSays(tester, composerField), [
        'Is it full, or broken?',
        "Not sent · your PC's disk takes no writes",
      ]);
    },
  );

  group("Given Search open, its agent's last words in memory alone,", () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(chats: ChatState.atRest)
        ..write(diskChat, [heldWords(fromMemory: true)]);
    });

    testWidgets('when it shows, '
        'then a line under them says so.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, diskChat);

      final words = tester.getRect(inThread(heldWords(fromMemory: true).text));
      final line = tester.getRect(inThread(fromMemoryWords));
      expect(line.top, greaterThanOrEqualTo(words.bottom));
    });

    testWidgets('when the server keeps them, '
        'then the words stand once, with no line under them.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, diskChat);

      await tellThread(tester, backend, diskChat, [
        heldWords(fromMemory: false),
      ]);
      await settle(tester);

      expect(
        (
          words: inThread(heldWords(fromMemory: false).text).evaluate().length,
          line: inThread(fromMemoryWords).evaluate().length,
        ),
        (words: 1, line: 0),
      );
    });
  });

  group('Given Search open on 6 November,', () {
    late FakeBackend backend;

    setUp(() => backend = FakeBackend(chats: ChatState.atRest));

    testWidgets(
      "when its PC's disk is back at 14:28 after taking no writes from 14:20, "
      'then the chat says from when to when, by their hours.',
      (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, diskChat);

        await tellThread(tester, backend, diskChat, [
          DiskOutage(
            id: 'disk:1',
            at: DateTime(2026, 11, 6, 14, 28),
            since: DateTime(2026, 11, 6, 14, 20),
            until: DateTime(2026, 11, 6, 14, 28),
          ),
        ]);
        await settle(tester);

        expect(
          inThread("Your PC's disk took no writes from 14:20 to 14:28"),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      "when the server says that its agent stopped as the PC's disk took no writes, "
      'then the chat says it in those words.',
      (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, diskChat);

        await tellThread(tester, backend, diskChat, [
          DiskOutage(
            id: 'disk:stopped',
            at: DateTime(2026, 11, 6, 14, 20),
            since: DateTime(2026, 11, 6, 14, 20),
            words: "Stopped as your PC's disk took no writes",
          ),
        ]);
        await settle(tester);

        expect(
          inThread("Stopped as your PC's disk took no writes"),
          findsOneWidget,
        );
      },
    );
  });

  group("Given an outage from 4 November's 21:39 to 5 November's 06:10,", () {
    final outage = DiskOutage(
      id: 'disk:2',
      at: DateTime(2026, 11, 5, 6, 10),
      since: DateTime(2026, 11, 4, 21, 39),
      until: DateTime(2026, 11, 5, 6, 10),
    );

    test('when its line is read on the day it ended, '
        'then it says yesterday for the night before.', () {
      final says = diskOutageLabel(
        outage,
        DateTime(2026, 11, 5, 9),
        Hours.twentyFour,
      );

      expect(
        says,
        "Your PC's disk took no writes from yesterday 21:39 to 06:10",
      );
    });

    test('when its line is read a week later, '
        'then it names both days.', () {
      final says = diskOutageLabel(
        outage,
        DateTime(2026, 11, 12, 9),
        Hours.twentyFour,
      );

      expect(
        says,
        "Your PC's disk took no writes from Nov 4 21:39 to Nov 5 06:10",
      );
    });
  });

  group("Given Machine open, its Disk 57% in use, with 430 GB free,", () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        machine: const Machine(
          diskTotal: 1000 * MachinePage.gb,
          diskFree: 430 * MachinePage.gb,
          diskName: 'C:',
        ),
      ),
    );

    testWidgets('when the disk takes no writes, '
        'then its tile says so beside its share, both in red.', (tester) async {
      await showDesktop(tester, backend);
      await openMachinePanel(tester, barFigure(Glyphs.disk));

      await tellDisk(tester, backend, DiskState.refuses);

      final bad = Palette.of(tester.element(statusBar)).levelBad;
      expect(
        (share: inkIn(tester, '57%'), fact: inkIn(tester, 'takes no writes')),
        (share: bad, fact: bad),
      );
    });

    testWidgets('when the disk is full, '
        'then its tile says so beside its share, both in red.', (tester) async {
      await showDesktop(tester, backend);
      await openMachinePanel(tester, barFigure(Glyphs.disk));

      await tellDisk(tester, backend, DiskState.full);

      final bad = Palette.of(tester.element(statusBar)).levelBad;
      expect(
        (share: inkIn(tester, '57%'), fact: inkIn(tester, 'full')),
        (share: bad, fact: bad),
      );
    });

    testWidgets(
      'when 10 GB or less are left, '
      "then its tile's free space is in the warning's ink, its share as it was.",
      (tester) async {
        await showDesktop(tester, backend);
        await openMachinePanel(tester, barFigure(Glyphs.disk));

        await tellDisk(tester, backend, DiskState.low);

        final palette = Palette.of(tester.element(statusBar));
        expect(
          (share: inkIn(tester, '57%'), fact: inkIn(tester, '430 GB free')),
          (share: palette.levelOk, fact: palette.levelWarn),
        );
      },
    );
  });
}
