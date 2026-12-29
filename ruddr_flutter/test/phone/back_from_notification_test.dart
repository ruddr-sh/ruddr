import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart' show IssueGlance;
import 'package:ruddr_flutter/src/model/project.dart' show ProjectId;
import 'package:ruddr_flutter/src/model/thread.dart' show ThreadItem;
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart'
    show ScanScreen, TypeItScreen;
import 'package:ruddr_flutter/src/phone/push.dart';
import 'package:ruddr_flutter/src/shell/machine_panel.dart' show MachinePanel;
import 'package:ruddr_flutter/src/shell/message_images.dart' show WholeImage;
import 'package:ruddr_flutter/src/shell/system_notifications.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadView;

import '../shell/call_toast_test.dart' show toastOpen;
import '../support/app.dart';
import '../support/ask_once.dart' show question;
import '../support/calls.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/machine.dart' hide onFoot;
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/pair_with_pc.dart'
    show StillScanner, showPairingPhone, studioKept, tapAndSlide;
import '../support/phone.dart';
import '../support/phone_decision.dart' show tapAndSettle;
import '../support/semantics.dart';
import '../support/system.dart' show moveAppTo;
import '../support/way_back.dart';
import '../support/work_fixtures.dart' show CodeWork;
import 'pair_with_pc_test.dart' show onFoot;
import 'phone_line_test.dart' show naming, tapItsMention;
import 'unpair_test.dart' show tapOnPhone, unpairLink;

// Back from what a notification opened, however Ruddr was started: to where
// it lives, a decision or a page to its chat, a member's chat to its
// coordinator's, then Home, with nothing left open over it (A586;
// navigation.md, *One history holds where you came from*). An iPhone's swipe
// is in back_from_notification_iphone_test.dart.

/// Design pages' member, app-implementer.
final member = CodeWork.implementer.id;

/// P14, which app-implementer asks.
final memberDecision = Decision(
  id: const DecisionId(114),
  project: Projects.kestrel.id,
  topic: 'shell',
  code: 'p14',
  chat: member,
  state: DecisionState.waiting,
  kind: DecisionKind.one,
  latestVersion: 1,
  openedAt: DateTime(2026, 11, 6, 14, 31),
);

/// C3, which app-implementer has ready for you to check.
final memberCheck = Decision(
  id: const DecisionId(103),
  project: Projects.kestrel.id,
  topic: 'shell',
  code: 'c3',
  chat: member,
  state: DecisionState.waiting,
  kind: DecisionKind.check,
  latestVersion: 1,
  openedAt: DateTime(2026, 11, 6, 14, 31),
);

/// Design pages and its member app-implementer, with what each asks and the
/// decisions page.
FakeBackend teamBackend({
  List<Chat>? chats,
  Map<ChatId, List<ThreadItem>> threads = const {},
  Map<(ProjectId, int), IssueGlance> issues = const {},
}) => FakeBackend(
  issues: issues,
  chats: chats ?? [...DecisionsPage.chats, CodeWork.implementer],
  projects: Projects.all,
  threads: threads,
  machine: MachinePage.drawn,
  decisions: [memberDecision, memberCheck, PagesPage.p9],
  decisionViews: {
    memberDecision.id: DecisionsPage.screenCheckView,
    memberCheck.id: DecisionsPage.screenCheckView,
    PagesPage.p9.id: PagesPage.p9View,
  },
  pages: [PagesPage.page],
  pageViews: {PagesPage.id: PagesPage.v1Bare},
  pageFiles: PagesPage.files,
);

/// What a PC the phone hasn't reached yet lists once it answers.
class Lists {
  Lists(this._backend) {
    _backend
      ..holdsChats = true
      ..decisionsHeld = _held.future
      ..pagesHeld = _held.future;
  }

  final FakeBackend _backend;
  final _held = Completer<void>();

  /// It answers, listing its chats, its decisions and its pages.
  Future<void> come(WidgetTester tester) async {
    _backend.listChats();
    _held.complete();
    await letPageSettle(tester);
  }
}

/// Starts Ruddr on the phone, on [backend].
Future<FakePush> startPhone(WidgetTester tester, FakeBackend backend) async {
  final push = FakePush();
  await startPhoneWithPage(
    tester,
    backend,
    FakePageWeb(),
    overrides: [pushProvider.overrideWithValue(push)],
  );
  return push;
}

/// Taps the notification of [item], and waits out what that moves.
Future<void> tapNotification(
  WidgetTester tester,
  FakePush push,
  CallItem item,
) async {
  push.tap(item);
  await letPageSettle(tester);
}

/// The screen of chat [id], where it stands in sight.
Finder chatDrawn(ChatId id) => find
    .byWidgetPredicate((widget) => widget is ChatScreen && widget.chat == id)
    .hitTestable();

/// Home, where it stands in sight.
Finder get homeDrawn => find.byType(Home).hitTestable();

/// Presses Android's Back, and waits out what that moves.
Future<void> back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group('Given Ruddr just started on the phone, its PC yet to answer,', () {
    late FakeBackend backend;

    setUp(() => backend = teamBackend());

    testWidgets(
      "when app-implementer's Finished is tapped, the lists come and Back is pressed until Home, "
      "then you go back to its coordinator's chat first.",
      (tester) async {
        final lists = Lists(backend);
        final push = await startPhone(tester, backend);
        await tapNotification(
          tester,
          push,
          CallItem(CallType.finished, member),
        );
        await lists.come(tester);

        final way = await backToHome(tester);

        expect(way, ['app-implementer', 'Design pages', 'Home']);
      },
    );

    testWidgets(
      "when app-implementer's Stopped is tapped, the lists come and Back is pressed until Home, "
      "then you go back to its coordinator's chat first.",
      (tester) async {
        final lists = Lists(backend);
        final push = await startPhone(tester, backend);
        await tapNotification(tester, push, CallItem(CallType.stopped, member));
        await lists.come(tester);

        final way = await backToHome(tester);

        expect(way, ['app-implementer', 'Design pages', 'Home']);
      },
    );

    testWidgets(
      "when app-implementer's Allow? is tapped, the lists come and Back is pressed until Home, "
      "then you go back to its coordinator's chat first.",
      (tester) async {
        final lists = Lists(backend);
        final push = await startPhone(tester, backend);
        await tapNotification(
          tester,
          push,
          CallItem(CallType.approval, member, approval: 'a1'),
        );
        await lists.come(tester);

        final way = await backToHome(tester);

        expect(way, ['app-implementer', 'Design pages', 'Home']);
      },
    );

    testWidgets(
      "when app-implementer's decision P14 is tapped, the lists come and Back is pressed until Home, "
      "then you go back to its chat, then its coordinator's.",
      (tester) async {
        final lists = Lists(backend);
        final push = await startPhone(tester, backend);
        await tapNotification(
          tester,
          push,
          CallItem(CallType.decision, member, decision: memberDecision.id),
        );
        await lists.come(tester);

        final way = await backToHome(tester);

        expect(way, ['P14', 'app-implementer', 'Design pages', 'Home']);
      },
    );

    testWidgets(
      "when app-implementer's check C3 is tapped, the lists come and Back is pressed until Home, "
      "then you go back to its chat, then its coordinator's.",
      (tester) async {
        final lists = Lists(backend);
        final push = await startPhone(tester, backend);
        await tapNotification(
          tester,
          push,
          CallItem(CallType.decision, member, decision: memberCheck.id),
        );
        await lists.come(tester);

        final way = await backToHome(tester);

        expect(way, ['C3', 'app-implementer', 'Design pages', 'Home']);
      },
    );

    testWidgets("when P14 is tapped, Back pressed and then the lists come, "
        "then its chat shows, its coordinator's under it.", (tester) async {
      final lists = Lists(backend);
      final push = await startPhone(tester, backend);
      await tapNotification(
        tester,
        push,
        CallItem(CallType.decision, member, decision: memberDecision.id),
      );
      await back(tester);
      await lists.come(tester);

      final way = await backToHome(tester);

      expect(way, ['app-implementer', 'Design pages', 'Home']);
    });

    testWidgets(
      "when the reply to your note on the decisions page's P9 is tapped, the lists come and Back is pressed until Home, "
      "then you go back to its page's threads, the page, Design pages' chat, then Home.",
      (tester) async {
        final lists = Lists(backend);
        final push = await startPhone(tester, backend);
        await tapNotification(
          tester,
          push,
          CallItem(
            CallType.reply,
            PagesPage.p9.chat,
            decision: PagesPage.p9.id,
          ),
        );
        await lists.come(tester);

        final way = await backToHome(tester);

        expect(way, [
          'P9 on Decisions page',
          "Decisions page's threads",
          'Decisions page',
          'Design pages',
          'Home',
        ]);
      },
    );

    testWidgets(
      "when app-implementer's Finished is tapped and Back is pressed, its PC never answering, "
      'then Home shows, and the app is still open.',
      (tester) async {
        final left = hearLeaving(tester);
        Lists(backend);
        final push = await startPhone(tester, backend);
        await tapNotification(
          tester,
          push,
          CallItem(CallType.finished, member),
        );

        await back(tester);

        expect(
          (homes: homeDrawn.evaluate().length, left: left.length),
          (homes: 1, left: 0),
        );
      },
    );

    testWidgets(
      "when app-implementer's Stopped is tapped and Back is pressed, its PC never answering, "
      'then Home shows, and the app is still open.',
      (tester) async {
        final left = hearLeaving(tester);
        Lists(backend);
        final push = await startPhone(tester, backend);
        await tapNotification(tester, push, CallItem(CallType.stopped, member));

        await back(tester);

        expect(
          (homes: homeDrawn.evaluate().length, left: left.length),
          (homes: 1, left: 0),
        );
      },
    );

    testWidgets(
      "when app-implementer's Allow? is tapped and Back is pressed, its PC never answering, "
      'then Home shows, and the app is still open.',
      (tester) async {
        final left = hearLeaving(tester);
        Lists(backend);
        final push = await startPhone(tester, backend);
        await tapNotification(
          tester,
          push,
          CallItem(CallType.approval, member, approval: 'a1'),
        );

        await back(tester);

        expect(
          (homes: homeDrawn.evaluate().length, left: left.length),
          (homes: 1, left: 0),
        );
      },
    );

    testWidgets(
      "when app-implementer's Finished is tapped, Back pressed and then the lists come, "
      'then Home shows still, and the next Back leaves the app.',
      (tester) async {
        final left = hearLeaving(tester);
        final lists = Lists(backend);
        final push = await startPhone(tester, backend);
        await tapNotification(
          tester,
          push,
          CallItem(CallType.finished, member),
        );

        await back(tester);
        await lists.come(tester);
        final shown = (
          homes: homeDrawn.evaluate().length,
          chats: chatDrawn(member).evaluate().length,
          left: left.length,
        );
        await back(tester);

        expect(
          (shown: shown, left: left.length),
          (shown: (homes: 1, chats: 0, left: 0), left: 1),
        );
      },
    );

    testWidgets(
      "when P14 is tapped and Back is pressed, its PC never answering, "
      'then Home shows, and the app is still open.',
      (tester) async {
        final left = hearLeaving(tester);
        Lists(backend);
        final push = await startPhone(tester, backend);
        await tapNotification(
          tester,
          push,
          CallItem(CallType.decision, member, decision: memberDecision.id),
        );
        final opened = find.byType(DecisionScreen).hitTestable();
        final before = opened.evaluate().length;

        await back(tester);

        expect(
          (
            before: before,
            decisions: opened.evaluate().length,
            homes: find.byType(Home).hitTestable().evaluate().length,
            left: left.length,
          ),
          (before: 1, decisions: 0, homes: 1, left: 0),
        );
      },
    );
  });

  group("Given app-implementer's chat open from its notification,", () {
    late FakeBackend backend;

    /// Taps its Finished on Home, its chat naming its coordinator's.
    Future<void> openMember(WidgetTester tester) async {
      backend = teamBackend(threads: naming({member: 'Design pages'}));
      final push = await startPhone(tester, backend);
      await tapNotification(tester, push, CallItem(CallType.finished, member));
    }

    testWidgets("when its coordinator's chat is archived and Back pressed, "
        'then that chat shows, as it lives there still.', (tester) async {
      await openMember(tester);
      await backend.archive(CodeWork.designPages.id);
      await letPageSettle(tester);

      await back(tester);

      expect(phoneShows(tester), 'Design pages');
    });

    testWidgets("when its coordinator's chat is deleted and Back pressed, "
        'then Home shows.', (tester) async {
      await openMember(tester);
      await backend.deleteChat(CodeWork.designPages.id);
      await letPageSettle(tester);

      await back(tester);

      expect(phoneShows(tester), 'Home');
    });

    testWidgets('when it is made a chat of its own and Back pressed, '
        'then Home shows.', (tester) async {
      await openMember(tester);
      backend.chats = [
        ...DecisionsPage.chats,
        // Its row with no coordinator, as the server lists it then.
        Chat(
          id: member,
          name: CodeWork.implementer.name,
          project: CodeWork.implementer.project,
          projectId: CodeWork.implementer.projectId,
          palette: CodeWork.implementer.palette,
          folder: CodeWork.implementer.folder,
          seed: CodeWork.implementer.seed,
          agentId: CodeWork.implementer.agentId,
        ),
      ];
      await letPageSettle(tester);

      await back(tester);

      expect(phoneShows(tester), 'Home');
    });

    testWidgets('when it is deleted, '
        "then its coordinator's chat shows.", (tester) async {
      await openMember(tester);

      await backend.deleteChat(member);
      await letPageSettle(tester);

      expect(phoneShows(tester), 'Design pages');
    });

    testWidgets(
      "when its coordinator's name is tapped in it and Back pressed until Home, "
      'then each of the two shows once.',
      (tester) async {
        await openMember(tester);
        await tapItsMention(tester);

        final way = await backToHome(tester);

        expect(way, ['Design pages', 'app-implementer', 'Home']);
      },
    );
  });

  testWidgets(
    "Given Search's chat open and Ruddr behind another app, "
    "when P14's notification is tapped, which brings it back, and Back pressed until Home, "
    "then you go back to its chat, then its coordinator's, never Search.",
    (tester) async {
      final push = await startPhone(tester, teamBackend());
      await showChat(tester, ChatState.search.id);
      await moveAppTo(tester, AppLifecycleState.paused);
      push.tap(
        CallItem(CallType.decision, member, decision: memberDecision.id),
      );
      await moveAppTo(tester, AppLifecycleState.resumed);
      await letPageSettle(tester);

      final way = await backToHome(tester);

      expect(way, ['P14', 'app-implementer', 'Design pages', 'Home']);
    },
  );

  testWidgets(
    "Given a narrow window on the desktop, Ruddr just started in it, its server yet to answer, "
    "when Windows' notification of app-implementer's Finished is clicked, the lists come and ← is clicked, "
    "then its coordinator's chat shows.",
    (tester) async {
      final backend = teamBackend();
      final lists = Lists(backend);
      final notifications = FakeNotifications();
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: backend,
        frame: FakeFrame(),
        onPhone: false,
        overrides: [
          systemNotificationsProvider.overrideWithValue(notifications),
        ],
      );
      notifications.open(
        Call(
          id: 51,
          item: CallItem(CallType.finished, member),
          at: DecisionsPage.drawnAt,
          avatarSeed: CodeWork.implementer.seed!,
        ),
      );
      await letPageSettle(tester);
      await lists.come(tester);

      final members = chatDrawn(member).evaluate().length;

      await tester.tap(screenBack);
      await letPageSettle(tester);

      expect(
        (
          members: members,
          coordinators: chatDrawn(PagesPage.chat.id).evaluate().length,
        ),
        (members: 1, coordinators: 1),
      );
    },
  );

  testWidgets(
    "Given Search's chat in front on the phone, and app-implementer's Finished in a toast over it, "
    'when its Open is tapped and Back pressed until Home, '
    "then you go back to its coordinator's chat first, never Search.",
    (tester) async {
      final backend = teamBackend();
      await startPhone(tester, backend);
      await showChat(tester, ChatState.search.id);
      backend.call(
        Call(
          id: 51,
          item: CallItem(CallType.finished, member),
          at: DecisionsPage.drawnAt,
          showAs: CallShow.toast,
          avatarSeed: CodeWork.implementer.seed!,
        ),
      );
      await deliver(tester);
      await tester.pump(motionLimit);

      await tester.tap(toastOpen);
      await letPageSettle(tester);
      final way = await backToHome(tester);

      expect(way, ['app-implementer', 'Design pages', 'Home']);
    },
  );

  group('Given a paired phone on Scan again, its PC out of reach,', () {
    Future<FakePush> scanAgain(WidgetTester tester) async {
      final push = FakePush();
      await showPairingPhone(
        tester,
        teamBackend()
          ..pairedPc.value = studioKept
          ..pcAnswers.value = false
          ..loseServer(after: const Duration(seconds: 5)),
        scanner: StillScanner(),
        overrides: [pushProvider.overrideWithValue(push)],
      );
      await tapAndSlide(tester, onFoot('Scan again'));
      return push;
    }

    testWidgets("when P14's notification is tapped, "
        'then P14 shows, the camera gone.', (tester) async {
      final push = await scanAgain(tester);
      final cameras = find.byType(ScanScreen);
      final before = cameras.evaluate().length;

      await tapNotification(
        tester,
        push,
        CallItem(CallType.decision, member, decision: memberDecision.id),
      );

      expect(
        (
          before: before,
          after: cameras.evaluate().length,
          decisions: find
              .byType(DecisionScreen)
              .hitTestable()
              .evaluate()
              .length,
        ),
        (before: 1, after: 0, decisions: 1),
      );
    });

    testWidgets("when Type it instead and then P14's notification are tapped, "
        'then P14 shows, Type it gone.', (tester) async {
      final push = await scanAgain(tester);
      await tapAndSlide(tester, find.text('Type it instead'));
      final typed = find.byType(TypeItScreen);
      final before = typed.evaluate().length;

      await tapNotification(
        tester,
        push,
        CallItem(CallType.decision, member, decision: memberDecision.id),
      );

      expect(
        (
          before: before,
          after: typed.evaluate().length,
          decisions: find
              .byType(DecisionScreen)
              .hitTestable()
              .evaluate()
              .length,
        ),
        (before: 1, after: 0, decisions: 1),
      );
    });
  });

  group("Given Machine's sheet open on the phone's Home,", () {
    Future<FakePush> openMachine(WidgetTester tester) async {
      final push = await startPhone(tester, teamBackend());
      await openMachineSheet(tester);
      return push;
    }

    testWidgets(
      "when P14's notification is tapped and Back pressed until Home, "
      'then no sheet stands over Home.',
      (tester) async {
        final push = await openMachine(tester);
        final before = machinePanel.evaluate().length;
        await tapNotification(
          tester,
          push,
          CallItem(CallType.decision, member, decision: memberDecision.id),
        );

        final way = await backToHome(tester);

        expect(
          (
            before: before,
            way: way.join(', '),
            after: find
                .byType(MachinePanel, skipOffstage: false)
                .evaluate()
                .length,
          ),
          (
            before: 1,
            way: 'P14, app-implementer, Design pages, Home',
            after: 0,
          ),
        );
      },
    );

    testWidgets("when the PC's disk's notification is tapped, "
        'then no sheet stands over Home.', (tester) async {
      final push = await openMachine(tester);

      await tapNotification(tester, push, const CallItem(CallType.disk, null));

      expect(
        (shows: phoneShows(tester), sheets: machinePanel.evaluate().length),
        (shows: 'Home', sheets: 0),
      );
    });

    testWidgets("when app-implementer's notification is tapped, "
        'then the sheet goes down, a step each frame.', (tester) async {
      final push = await openMachine(tester);

      push.tap(CallItem(CallType.finished, member));
      await tester.pump();
      final leaves = await eachFrame(tester, motionLimit, () {
        final sheet = machinePanel.evaluate();
        return sheet.isEmpty
            ? null
            : 1 -
                  tester.getTopLeft(machinePanel).dy /
                      tester.view.physicalSize.height;
      });

      expect(leaves, fadesEachFrameAway);
    });

    testWidgets(
      "when Unpair… is asked from it, P14's notification tapped and Back pressed until Home, "
      'then neither stands over Home.',
      (tester) async {
        final push = await openMachine(tester);
        await tapOnPhone(tester, unpairLink);
        final before = question.evaluate().length;
        await tapNotification(
          tester,
          push,
          CallItem(CallType.decision, member, decision: memberDecision.id),
        );

        await backToHome(tester);

        expect(
          (
            before: before,
            questions: question.evaluate().length,
            sheets: machinePanel.evaluate().length,
          ),
          (before: 1, questions: 0, sheets: 0),
        );
      },
    );

    testWidgets(
      "when Search's chat opens over it, P14's notification is tapped and Back pressed until Home, "
      'then no sheet stands over Home.',
      (tester) async {
        final push = await openMachine(tester);
        await showChat(tester, ChatState.search.id);
        await tapNotification(
          tester,
          push,
          CallItem(CallType.decision, member, decision: memberDecision.id),
        );

        await backToHome(tester);

        expect(find.byType(MachinePanel, skipOffstage: false), findsNothing);
      },
    );

    testWidgets("when Search's chat opens over it and Back is pressed, "
        'then you go back to the sheet.', (tester) async {
      await openMachine(tester);
      await showChat(tester, ChatState.search.id);

      await back(tester);

      expect(
        (shows: phoneShows(tester), sheets: machinePanel.evaluate().length),
        (shows: 'Home', sheets: 1),
      );
    });
  });

  testWidgets("Given a screenshot of Search's opened whole on the phone, "
      "when Search's Finished's notification is tapped, "
      'then its chat shows with no picture over it.', (tester) async {
    final screen = searchScreen(width: 640, height: 400);
    final push = await startPhone(
      tester,
      FakeBackend(
        chats: TeamState.atRest,
        threads: {ChatState.search.id: ChatState.searchThreadWithShot},
        images: {(ChatState.search.id, ChatState.searchShotId): screen},
      ),
    );
    await showChat(tester, ChatState.search.id);
    await tapAndSettle(
      tester,
      imageOf(screen, within: find.byType(ThreadView)),
    );
    final before = find.byType(WholeImage).evaluate().length;

    await tapNotification(
      tester,
      push,
      CallItem(CallType.finished, ChatState.search.id),
    );

    expect(
      (
        before: before,
        pictures: find.byType(WholeImage).evaluate().length,
        chats: find.byType(ChatScreen).hitTestable().evaluate().length,
      ),
      (before: 1, pictures: 0, chats: 1),
    );
  });
}
