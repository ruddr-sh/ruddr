import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/phone/machine_foot.dart';
import 'package:ruddr_flutter/src/shell/out_of_reach.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/disk_trouble.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/unreached_head.dart';

// When your PC can't keep anything, over Home on the phone (A536; loading.md,
// *A disk that takes no writes*; design page 128, `#phone-chat`): the head of
// every screen says it, in the paint and the place it says that the server
// can't be reached (L610).

/// The ground a head takes while something's wrong.
Color painted(WidgetTester tester, Finder head) {
  final palette = Palette.of(tester.element(head));
  return unreachedPaint(palette, palette.page).ground;
}

/// Search open on the phone, whose PC [backend] tells of.
Future<Finder> openSearch(WidgetTester tester, FakeBackend backend) async {
  await showPhone(tester, backend);
  await showChat(tester, diskChat);
  await settle(tester);
  return headOf(find.byType(ChatScreen));
}

void main() {
  group('Given a chat open on the phone, its PC keeping all it writes,', () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: ChatState.atRest,
        machine: MachinePage.drawn,
      ),
    );

    testWidgets(
      "when the PC's disk takes no writes from 14:20, "
      'then its head is painted and says so since when, and nothing in it moves.',
      (tester) async {
        final head = await openSearch(tester, backend);
        final places = placesOf(tester, head);

        await tellDisk(tester, backend, DiskState.refuses);
        await tester.pump(motionLimit);

        expect(
          saidIn(tester, head),
          "Your PC's disk takes no writes · since 14:20",
        );
        expect(groundOf(tester, head), painted(tester, head));
        expect(placesOf(tester, head), places);
      },
    );

    testWidgets("when the PC's disk is full from 14:20, "
        'then its head is painted and says so since when.', (tester) async {
      final head = await openSearch(tester, backend);

      await tellDisk(tester, backend, DiskState.full);
      await tester.pump(motionLimit);

      expect(saidIn(tester, head), "Your PC's disk is full · since 14:20");
      expect(groundOf(tester, head), painted(tester, head));
    });

    testWidgets("when C:, which WSL's disk grows on, has 9 GB left, "
        "then its head says nothing of it, which is Home's foot's.", (
      tester,
    ) async {
      final head = await openSearch(tester, backend);

      await tellDisk(tester, backend, DiskState.low);
      await tester.pump(motionLimit);

      expect(saidIn(tester, head), '');
      expect(groundOf(tester, head), isNull);
    });
  });

  group("Given a chat open on the phone, its PC's disk taking no writes,", () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: ChatState.atRest,
        machine: MachinePage.drawn.copyWith(diskTrouble: DiskState.refuses),
      ),
    );

    testWidgets(
      'when it does again, '
      "then its head says nothing, unpainted, the chat's project under its name.",
      (tester) async {
        final head = await openSearch(tester, backend);
        final said = saidIn(tester, head);

        await tellDisk(tester, backend, null);
        await tester.pump(motionLimit);
        await tester.pump();

        expect(said, isNotEmpty);
        expect(saidIn(tester, head), '');
        expect(groundOf(tester, head), isNull);
        expect(
          find
              .descendant(
                of: head,
                matching: find.text(ChatState.search.project),
              )
              .hitTestable(),
          findsOneWidget,
        );
      },
    );

    testWidgets('when it does again, with 9 GB left on C:, '
        'then midway its head still says what it said, fading out.', (
      tester,
    ) async {
      final head = await openSearch(tester, backend);

      await tellDisk(tester, backend, DiskState.low);
      await tester.pump(midMotion);

      expect(
        saidIn(tester, head),
        "Your PC's disk takes no writes · since 14:20",
      );
      expect(
        drawnOpacityOf(
          tester,
          find.descendant(of: head, matching: find.byType(PhoneHeadWords)),
        ),
        inExclusiveRange(0, 1),
      );
    });

    testWidgets("when the server can't be reached either, "
        'then its head says that alone, painted still.', (tester) async {
      final head = await openSearch(tester, backend);

      await serverGoes(tester, backend, after: const Duration(seconds: 9));

      expect(
        saidIn(tester, head),
        startsWith("Can't reach your server · trying again in "),
      );
      expect(groundOf(tester, head), painted(tester, head));
    });

    testWidgets("when the server can't be reached, "
        "then midway the disk's line fades out as the server's fades in.", (
      tester,
    ) async {
      final head = await openSearch(tester, backend);

      backend.loseServer(after: const Duration(seconds: 9));
      await deliver(tester);
      await tester.pump(midMotion);

      final lines = find.descendant(
        of: head,
        matching: find.byType(PhoneHeadWords),
      );
      expect(
        {
          for (final line in tester.widgetList<PhoneHeadWords>(lines))
            line.words: drawnOpacityOf(tester, find.byWidget(line)),
        },
        {
          "Your PC's disk takes no writes": inExclusiveRange(0, 1),
          "Can't reach your server": inExclusiveRange(0, 1),
        },
      );
    });
  });

  testWidgets('Given a decision open on the phone, '
      "when the PC's disk takes no writes from 14:20, "
      'then its head is painted and says so, and stands where it stood.', (
    tester,
  ) async {
    final backend = DecisionsPage.backend();
    await showPhoneDecision(tester, backend, DecisionsPage.p8.id);
    final head = headOf(find.byType(DecisionScreen));
    final places = placesOf(tester, head);

    await tellDisk(tester, backend, DiskState.refuses);
    await tester.pump(motionLimit);

    expect(
      saidIn(tester, head),
      startsWith("Your PC's disk takes no writes · since "),
    );
    expect(groundOf(tester, head), painted(tester, head));
    expect(placesOf(tester, head), places);
  });

  group(
    "Given a desktop's window narrowed to the phone's frame, its PC's disk taking no writes,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: ChatState.atRest,
          machine: MachinePage.drawn.copyWith(diskTrouble: DiskState.refuses),
        ),
      );

      testWidgets("when a chat opens, "
          "then its head says nothing of it, which the window's foot says.", (
        tester,
      ) async {
        setPhoneDrawingSize(tester);
        await pumpApp(
          tester,
          backend: backend,
          clock: drawingClock(MachinePage.readAt),
          frame: FakeFrame(),
          onPhone: false,
        );

        await showChat(tester, diskChat);
        await settle(tester);

        final head = headOf(find.byType(ChatScreen));
        expect(find.text(diskRefusesWords), findsOneWidget);
        expect(saidIn(tester, head), '');
        expect(groundOf(tester, head), isNull);
      });

      testWidgets('when Home turns to Projects, '
          "then no foot of its own stands over the window's, which says it.", (
        tester,
      ) async {
        setPhoneDrawingSize(tester);
        await pumpApp(
          tester,
          backend: backend,
          clock: drawingClock(MachinePage.readAt),
          frame: FakeFrame(),
          onPhone: false,
        );

        await tester.tap(find.text('Projects'));
        await settle(tester);

        expect(find.text(diskRefusesWords), findsOneWidget);
        expect(find.byType(MachineFoot), findsNothing);
      });
    },
  );
}
