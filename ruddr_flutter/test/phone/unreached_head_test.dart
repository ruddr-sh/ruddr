import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/reach.dart';
import 'package:ruddr_flutter/src/demo/demo_backend.dart';
import 'package:ruddr_flutter/src/demo/demo_world.dart';
import 'package:ruddr_flutter/src/model/pairing.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/code_screen.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/phone/file_screen.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/phone/issue_screen.dart';
import 'package:ruddr_flutter/src/phone/machine_foot.dart';
import 'package:ruddr_flutter/src/phone/page_screen.dart';
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart';
import 'package:ruddr_flutter/src/phone/project_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_doors.dart';
import 'package:ruddr_flutter/src/shell/out_of_reach.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../shell/projects_rail_test.dart' show projectView;
import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/files_fixtures.dart';
import '../support/fixtures.dart';
import '../support/issue_threads.dart' show backendOn;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/pair_with_pc.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/phone_head_fixtures.dart';
import '../support/phone_issues.dart' show openLocalDatabaseOnPhone;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart' show setReducedMotion;
import '../support/unreached_head.dart';
import '../support/work_fixtures.dart';
import 'files_test.dart' show showFilesOnPhone;

// The phone out of reach (L610; design page 124, A; loading.md, *Out of
// reach*): while the server can't be reached, the head of every screen over
// Home is painted as Home's foot is, and its second line says so.

/// What a head says first, whatever it says after.
const cantReach = "Can't reach your server · ";

/// The ground Home's foot takes while the server can't be reached.
Color painted(WidgetTester tester, Finder head) {
  final palette = Palette.of(tester.element(head));
  return unreachedPaint(palette, palette.page).ground;
}

/// Conflict resolution v2 on the phone, its team of three and its doors under
/// its name, in a window of [size].
Future<Finder> openCoordinator(
  WidgetTester tester,
  FakeBackend backend, {
  Size size = phoneDrawing,
}) async {
  setWindowSize(tester, size);
  await pumpApp(
    tester,
    backend: backend,
    clock: drawingClock(PhoneHead.drawnAt),
  );
  openChat(tester, PhoneHead.alone.id);
  await settle(tester);
  return headOf(find.byType(ChatScreen));
}

/// Conflict resolution v2's backend, its team and every door with it.
FakeBackend coordinators() =>
    PhoneHead.backend(team: 3, doors: PhoneHead.allDoors);

/// The chat's title in [head].
Rect titleIn(WidgetTester tester, Finder head, String title) =>
    tester.getRect(find.descendant(of: head, matching: find.text(title)));

void main() {
  group('Given a chat with a team and doors open on the phone,', () {
    testWidgets(
      'when the server is lost, its next try in 9 s, '
      "then its head, its doors' row with it, is painted and says it whole under the chat's name, and nothing in it moves.",
      (tester) async {
        final backend = coordinators();
        final head = await openCoordinator(tester, backend);
        final places = placesOf(tester, head);
        final title = titleIn(tester, head, PhoneHead.alone.name);

        await serverGoes(tester, backend, after: const Duration(seconds: 9));

        final doors = tester.getRect(find.byType(DoorsRow));
        final line = tester.renderObject<RenderParagraph>(
          find
              .descendant(
                of: unreachedIn(head),
                matching: find.byType(RichText),
              )
              .last,
        );
        expect(line.didExceedMaxLines, isFalse);
        expect(
          saidIn(tester, head),
          startsWith('${cantReach}trying again in '),
        );
        expect(groundOf(tester, head), painted(tester, head));
        expect(placesOf(tester, head), places);
        expect(titleIn(tester, head, PhoneHead.alone.name), title);
        expect(places.head.bottom, doors.bottom);
        expect(
          tester.getRect(unreachedIn(head)).top,
          greaterThanOrEqualTo(title.bottom),
        );
      },
    );

    testWidgets(
      'when the server is lost and answers again, '
      "then its head says nothing of it, unpainted, the chat's project under its name.",
      (tester) async {
        final backend = coordinators();
        final head = await openCoordinator(tester, backend);
        await serverGoes(tester, backend, after: const Duration(seconds: 9));
        final said = saidIn(tester, head);

        await serverComesBack(tester, backend);

        expect(said, isNotEmpty);
        expect(saidIn(tester, head), '');
        expect(groundOf(tester, head), isNull);
        expect(
          find
              .descendant(
                of: head,
                matching: find.text(PhoneHead.alone.project),
              )
              .hitTestable(),
          findsOneWidget,
        );
      },
    );

    testWidgets('when the server is lost and the line that says so is tapped, '
        'then every stream waiting to open again is asked to, at once.', (
      tester,
    ) async {
      final backend = coordinators();
      final head = await openCoordinator(tester, backend);
      await serverGoes(tester, backend, after: const Duration(seconds: 9));

      await tester.tap(unreachedIn(head));
      await tester.pump();

      expect(backend.tryNows, 1);
    });

    testWidgets(
      'when the server says it restarts, drops its streams, and comes back, '
      'then its head has said nothing of it.',
      (tester) async {
        final backend = coordinators();
        final head = await openCoordinator(tester, backend);

        backend.announceRestart();
        await serverGoes(tester, backend, after: const Duration(seconds: 9));
        final away = (
          said: saidIn(tester, head),
          ground: groundOf(tester, head),
        );
        await serverComesBack(tester, backend);

        expect(away, (said: '', ground: null));
      },
    );

    testWidgets(
      "when the server says it restarts, drops its streams, and isn't back in its minute, "
      'then its head says it.',
      (tester) async {
        final backend = coordinators();
        final head = await openCoordinator(tester, backend);

        backend.announceRestart();
        await serverGoes(tester, backend, after: const Duration(seconds: 9));
        await tester.pump(Reach.restartWithin);
        await tester.pump(motionLimit);

        expect(saidIn(tester, head), startsWith(cantReach));
        expect(groundOf(tester, head), painted(tester, head));
      },
    );

    testWidgets(
      'when the server is lost, '
      "then midway its head's paint has come part of the way, and its line shows part of the way.",
      (tester) async {
        final backend = coordinators();
        final head = await openCoordinator(tester, backend);

        backend.loseServer(after: const Duration(seconds: 9));
        await deliver(tester);
        await tester.pump(midMotion);

        final palette = Palette.of(tester.element(head));
        expect(
          groundOf(tester, head),
          isNot(anyOf(isNull, palette.page, painted(tester, head))),
        );
        expect(
          drawnOpacityOf(tester, unreachedIn(head)),
          inExclusiveRange(0, 1),
        );
      },
    );

    testWidgets('when the server is lost under reduced motion, '
        'then its head is painted and says it at once.', (tester) async {
      setReducedMotion(tester);
      final backend = coordinators();
      final head = await openCoordinator(tester, backend);

      backend.loseServer(after: const Duration(seconds: 9));
      await deliver(tester);

      expect(groundOf(tester, head), painted(tester, head));
      expect(drawnOpacityOf(tester, unreachedIn(head)), 1);
    });
  });

  testWidgets(
    "Given a team member's chat open on the phone, its head its name alone, "
    'when the server is lost, '
    'then its head is painted and says it under the name, which rises to make room, the head as tall as before.',
    (tester) async {
      final backend = coordinators();
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: backend,
        clock: drawingClock(PhoneHead.drawnAt),
      );
      openChat(tester, PhoneHead.members.first.id);
      await settle(tester);
      final head = headOf(
        find.byWidgetPredicate(
          (widget) =>
              widget is ChatScreen && widget.chat == PhoneHead.members.first.id,
        ),
      );
      final places = placesOf(tester, head);
      final title = titleIn(tester, head, 'implementer');

      await serverGoes(tester, backend, after: const Duration(seconds: 9));

      final risen = titleIn(tester, head, 'implementer');
      final line = tester.getRect(unreachedIn(head));
      expect(saidIn(tester, head), startsWith(cantReach));
      expect(groundOf(tester, head), painted(tester, head));
      expect(placesOf(tester, head), places);
      expect(risen.top, lessThan(title.top));
      expect(risen.top, greaterThanOrEqualTo(places.head.top));
      expect(line.top, greaterThanOrEqualTo(risen.bottom));
      expect(line.bottom, lessThanOrEqualTo(places.head.bottom));
    },
  );

  testWidgets('Given a decision open on the phone, '
      'when the server is lost, '
      'then its head is painted and says it, and stands where it stood.', (
    tester,
  ) async {
    final backend = DecisionsPage.backend();
    await showPhoneDecision(tester, backend, DecisionsPage.p8.id);
    final head = headOf(find.byType(DecisionScreen));
    final places = placesOf(tester, head);

    await serverGoes(tester, backend, after: const Duration(seconds: 9));

    expect(saidIn(tester, head), startsWith(cantReach));
    expect(groundOf(tester, head), painted(tester, head));
    expect(placesOf(tester, head), places);
  });

  testWidgets(
    "Given a decision open on the phone that the app hasn't read yet, "
    'when the server is lost, '
    'then its head, with no title to show, is painted and says it in its lower half.',
    (tester) async {
      final backend = DecisionsPage.backend(decisions: const []);
      await showPhoneDecision(tester, backend, DecisionsPage.p8.id);
      final head = headOf(find.byType(DecisionScreen));

      await serverGoes(tester, backend, after: const Duration(seconds: 9));

      expect(saidIn(tester, head), startsWith(cantReach));
      expect(groundOf(tester, head), painted(tester, head));
      expect(
        tester.getRect(unreachedIn(head)).top,
        greaterThanOrEqualTo(tester.getCenter(head).dy),
      );
    },
  );

  testWidgets('Given a page open on the phone, '
      'when the server is lost, '
      'then its head is painted and says it, and stands where it stood.', (
    tester,
  ) async {
    final backend = PagesPage.backend();
    await startPhoneWithPage(tester, backend, FakePageWeb());
    await showChat(tester, PagesPage.chat.id);
    await tester.tap(find.text('Open page'));
    await letPageSettle(tester);
    final head = headOf(find.byType(PageScreen));
    final places = placesOf(tester, head);

    await serverGoes(tester, backend, after: const Duration(seconds: 9));

    expect(saidIn(tester, head), startsWith(cantReach));
    expect(groundOf(tester, head), painted(tester, head));
    expect(placesOf(tester, head), places);
  });

  testWidgets('Given a review open on the phone, '
      'when the server is lost, '
      'then its head is painted and says it, and stands where it stood.', (
    tester,
  ) async {
    final backend = ReviewPage.backend();
    await openReviewOnPhone(tester, backend);
    final head = headOf(find.byType(ReviewScreen));
    final places = placesOf(tester, head);

    await serverGoes(tester, backend, after: const Duration(seconds: 9));

    expect(saidIn(tester, head), startsWith(cantReach));
    expect(groundOf(tester, head), painted(tester, head));
    expect(placesOf(tester, head), places);
  });

  testWidgets("Given a file of kestrel's open on the phone, "
      'when the server is lost, '
      'then its head is painted and says it, and stands where it stood.', (
    tester,
  ) async {
    final backend = CodeFiles.backend(
      chats: CodeWork.chats,
      worktrees: CodeFiles.worktrees,
      files: CodeFiles.files,
    );
    await showFilesOnPhone(tester, backend);
    await openInTree(tester, ['docs', 'SPEC.md']);
    final head = headOf(find.byType(FilesFileScreen));
    final places = placesOf(tester, head);

    await serverGoes(tester, backend, after: const Duration(seconds: 9));

    expect(saidIn(tester, head), startsWith(cantReach));
    expect(groundOf(tester, head), painted(tester, head));
    expect(placesOf(tester, head), places);
  });

  testWidgets("Given an issue of harbor's open on the phone, "
      'when the server is lost, '
      'then its head is painted and says it, and stands where it stood.', (
    tester,
  ) async {
    final backend = backendOn();
    await openLocalDatabaseOnPhone(tester, backend);
    final head = headOf(find.byType(IssueScreen));
    final places = placesOf(tester, head);

    await serverGoes(tester, backend, after: const Duration(seconds: 9));

    expect(saidIn(tester, head), startsWith(cantReach));
    expect(groundOf(tester, head), painted(tester, head));
    expect(placesOf(tester, head), places);
  });

  testWidgets("Given kestrel's Code open on the phone, "
      'when the server is lost, '
      'then its head is painted and says it, and stands where it stood.', (
    tester,
  ) async {
    final backend = CodeWork.backend();
    await startOnKestrelPhone(tester, backend);
    await tester.tap(projectView('Code'));
    await letPageSettle(tester);
    final head = headOf(find.byType(ProjectScreen));
    final places = placesOf(tester, head);

    await serverGoes(tester, backend, after: const Duration(seconds: 9));

    expect(saidIn(tester, head), startsWith(cantReach));
    expect(groundOf(tester, head), painted(tester, head));
    expect(placesOf(tester, head), places);
  });

  testWidgets('Given Home on the phone, '
      'when the server is lost, '
      'then its foot alone says so.', (tester) async {
    final backend = FakeBackend(chats: ChatState.atRest);
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: backend);

    await serverGoes(tester, backend, after: const Duration(seconds: 9));

    expect(
      find.descendant(
        of: find.byType(MachineFoot),
        matching: find.text("Can't reach your server"),
      ),
      findsOneWidget,
    );
    expect(headOf(find.byType(Home)), findsNothing);
  });

  testWidgets(
    'Given a chat open on the phone, its server at a Tailscale address, '
    'when the server is lost, '
    'then its head says Tailscale may be off.',
    (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: backend,
        overrides: [
          serverAddressProvider.overrideWithValue(
            Uri.parse('http://pc.tailnet.ts.net:8740/'),
          ),
        ],
      );
      openChat(tester, ChatState.search.id);
      await settle(tester);

      await serverGoes(tester, backend, after: const Duration(seconds: 9));

      expect(
        saidIn(tester, headOf(find.byType(ChatScreen))),
        "Can't reach your server · Tailscale may be off",
      );
    },
  );

  testWidgets(
    'Given a chat with a long name open on a phone 360 points wide, its text at 130 %, '
    'when the server is lost, '
    'then its line is cut at its end inside the head, and its name is drawn as before.',
    (tester) async {
      const name = 'Conflict resolution for every field that two phones wrote';
      setTextScale(tester, largestBefore14);
      final backend = FakeBackend(
        chats: [PhoneHead.alone.copyWith(name: name)],
        projects: Projects.all,
      );
      final head = await openCoordinator(
        tester,
        backend,
        size: const Size(360, 740),
      );
      final title = titleIn(tester, head, name);

      await serverGoes(tester, backend, after: const Duration(seconds: 9));

      final line = tester.renderObject<RenderParagraph>(
        find
            .descendant(of: unreachedIn(head), matching: find.byType(RichText))
            .last,
      );
      final places = placesOf(tester, head);
      final said = tester.getRect(unreachedIn(head));
      expect(line.didExceedMaxLines, isTrue);
      expect(titleIn(tester, head, name), title);
      expect(places.head.expandToInclude(said), places.head);
    },
  );

  testWidgets(
    "Given a chat open in a desktop's window narrowed to the phone's frame, "
    'when the server is lost, '
    "then its head says nothing of it, which the window's foot says.",
    (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: backend,
        frame: FakeFrame(),
        onPhone: false,
      );
      openChat(tester, ChatState.search.id);
      await settle(tester);

      await serverGoes(tester, backend, after: const Duration(seconds: 9));

      final head = headOf(find.byType(ChatScreen));
      expect(find.text("Can't reach the server"), findsOneWidget);
      expect(saidIn(tester, head), '');
      expect(groundOf(tester, head), isNull);
    },
  );

  testWidgets('Given Type it open on a phone that has never paired, '
      'when its streams fail to open, '
      'then its head says nothing of a server.', (tester) async {
    final backend = FakeBackend()
      ..pairing.value = AppPairing.unpaired
      ..pairedToken = null;
    await showPairingPhone(tester, backend, scanner: StillScanner());
    await tapAndSlide(tester, find.text('Type it instead'));

    await serverGoes(tester, backend, after: const Duration(seconds: 9));

    final head = headOf(find.byType(TypeItScreen));
    expect(saidIn(tester, head), '');
    expect(groundOf(tester, head), isNull);
  });

  testWidgets("Given a chat of the demo's open on the phone, "
      'when a minute passes, '
      'then its head says nothing of a server.', (tester) async {
    final demo = DemoBackend();
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: demo);
    openChat(tester, DemoWorld.searchId);
    await settle(tester);

    await tester.pump(const Duration(minutes: 1));

    final head = headOf(find.byType(ChatScreen));
    expect(saidIn(tester, head), '');
    expect(groundOf(tester, head), isNull);
  });
}
