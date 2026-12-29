import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart'
    show chatsProvider, decisionsProvider;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/shell/calls.dart';
import 'package:ruddr_flutter/src/shell/projects_rail.dart';
import 'package:ruddr_flutter/src/shell/system_notifications.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/app.dart';
import '../support/calls.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/focus.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'attention_test.dart' show inThread, threadButton;
import 'needs_you_test.dart' show needsShown;
import 'projects_rail_test.dart' show footRow, showView;
import 'team_test.dart' show avatarIn, openStrip, rowAvatar, stripAvatarOf;
import 'window_bar_test.dart' show railDotOf;

/// Rests a mouse on Search's row until its card of what waits shows.
Future<void> restOnSearch(WidgetTester tester) async {
  final mouse = await mouseIn(tester);
  await mouse.moveTo(tester.getCenter(chatRowOf(TeamState.search.name)));
  await tester.pump(Motion.hoverDelay);
  await tester.pump(motionLimit);
}

/// How far the forward on the open chat's card, [ForwardState.note], stands
/// open: 1 once it stands, less while it opens in.
double noteOpen(WidgetTester tester) => tester
    .widget<SizeTransition>(
      find
          .ancestor(
            of: inThread(ForwardState.note),
            matching: find.bySubtype<SizeTransition>(),
          )
          .first,
    )
    .sizeFactor
    .value;

/// The prototyper's capture, an Allow? for you once Search forwarded it,
/// called behind the window.
final captureCall = Call(
  id: 51,
  item: CallItem(
    CallType.approval,
    TeamState.prototyper.id,
    approval: ForwardState.capture.id,
  ),
  at: ChatState.drawnAt,
  showAs: CallShow.notification,
  chatName: TeamState.search.name,
  avatarSeed: TeamState.prototyper.seed!,
  project: TeamState.search.project,
  title: ForwardState.capture.summary,
);

void main() {
  group("Given Search's prototyper waiting on an Allow? Search hasn't forwarded,", () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: ForwardState.chatsWith(ForwardState.asking),
      ),
    );

    testWidgets('when the window opens, '
        "then Search's row counts nothing that needs you.", (tester) async {
      await pumpApp(tester, backend: backend);

      expect(countsOn(tester, TeamState.search.name), '');
    });

    testWidgets('when the window opens, '
        "then Search's row's avatar carries no dot.", (tester) async {
      await pumpApp(tester, backend: backend);

      expect(rowAvatar(tester, TeamState.search).mark, isNull);
    });

    testWidgets('when a desktop window opens, '
        "then the rail's mark's dot keeps the colour of its r.", (
      tester,
    ) async {
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await settle(tester);

      expect(railDotOf(tester), Palette.light.page);
    });

    testWidgets('when Projects shows, '
        "then Larch's row doesn't need you.", (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend);

      await showView(tester, 'Projects');

      expect(tester.widget<ProjectRow>(footRow('Larch')).needsYou, isFalse);
    });

    testWidgets(
      'when the chats arrive, '
      "then the calls read the prototyper's as waiting on nothing of yours.",
      (tester) async {
        await pumpApp(tester, backend: backend);

        expect(
          stillWaits(
            notifiedCallOf(captureCall),
            containerOf(tester).read(chatsProvider).value,
            containerOf(tester).read(decisionsProvider).value,
          ),
          isFalse,
        );
      },
    );

    testWidgets("when Search's strip opens, "
        "then the prototyper's avatar carries the dot of one that needs you.", (
      tester,
    ) async {
      await openStrip(tester, TeamState.search.id, backend: backend);

      expect(stripAvatarOf(tester, 'prototyper').mark, AvatarMark.need);
    });

    testWidgets("when the prototyper's chat shows, "
        'then its card says when it came, with its coordinator.', (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);

      await showChat(tester, TeamState.prototyper.id);

      expect(inThread('14:28 · with its coordinator'), findsOneWidget);
    });

    testWidgets("when you tap Allow on its card in the prototyper's chat, "
        'then the capture is allowed.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, TeamState.prototyper.id);

      await tester.tap(threadButton('Allow'));
      await tester.pump();

      expect(backend.answered, [(ForwardState.capture.id, true)]);
    });

    testWidgets('when Search forwards it with its note, '
        "then halfway through, Search's gold count has partly opened in.", (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);

      backend.forward(
        TeamState.prototyper.id,
        ForwardState.capture.id,
        ForwardState.note,
      );
      await deliver(tester);
      await tester.pump(midMotion);

      expect(goldOpen(tester, TeamState.search.name), inExclusiveRange(0, 1));
    });

    testWidgets(
      'when Search forwards it with its note, '
      "then within motion.md's limit Focus's Needs you lists Search, its wait, and the prototyper's Allow?.",
      (tester) async {
        await pumpApp(tester, backend: backend);
        await lookThrough(tester, 'Focus');

        backend.forward(
          TeamState.prototyper.id,
          ForwardState.capture.id,
          ForwardState.note,
        );
        await deliver(tester);
        await tester.pump(motionLimit);

        expect(needsShown(tester), [
          'Search | 3 min | Allow? · prototyper: '
              '${ForwardState.capture.summary}',
        ]);
      },
    );

    testWidgets(
      "when Search forwards it with its note while the prototyper's chat shows, "
      'then halfway through, the note has partly opened in on its card.',
      (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, TeamState.prototyper.id);

        backend.forward(
          TeamState.prototyper.id,
          ForwardState.capture.id,
          ForwardState.note,
        );
        await deliver(tester);
        await tester.pump(midMotion);

        expect(noteOpen(tester), inExclusiveRange(0, 1));
      },
    );

    testWidgets(
      "when Search forwards it with its note while the prototyper's chat shows, "
      "then within motion.md's limit the note stands whole on its card, and nothing moves.",
      (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, TeamState.prototyper.id);

        backend.forward(
          TeamState.prototyper.id,
          ForwardState.capture.id,
          ForwardState.note,
        );
        await deliver(tester);
        await tester.pump(motionLimit);

        expect((noteOpen(tester), tester.hasRunningAnimations), (1.0, false));
      },
    );

    testWidgets(
      "when Search forwards it with its note while the prototyper's chat shows, "
      'then within motion.md\'s limit its card says when it came, in Needs you.',
      (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, TeamState.prototyper.id);

        backend.forward(
          TeamState.prototyper.id,
          ForwardState.capture.id,
          ForwardState.note,
        );
        await deliver(tester);
        await tester.pump(motionLimit);

        expect(inThread('14:28 · in Needs you'), findsOneWidget);
      },
    );
  });

  testWidgets(
    "Given reduced motion and the prototyper's chat open on its Allow? Search hasn't forwarded, "
    'when Search forwards it with its note, '
    'then one frame shows the note whole on its card, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      final backend = FakeBackend(
        chats: ForwardState.chatsWith(ForwardState.asking),
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, TeamState.prototyper.id);

      backend.forward(
        TeamState.prototyper.id,
        ForwardState.capture.id,
        ForwardState.note,
      );
      await deliver(tester);

      expect((noteOpen(tester), tester.hasRunningAnimations), (1.0, false));
    },
  );

  group("Given Search's prototyper's Allow? forwarded with Search's note,", () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: ForwardState.chatsWith(ForwardState.forwarded),
      ),
    );

    testWidgets('when Focus lists Needs you, '
        "then Search's row reads its wait and the prototyper's Allow?.", (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);

      await lookThrough(tester, 'Focus');

      expect(needsShown(tester), [
        'Search | 3 min | Allow? · prototyper: '
            '${ForwardState.capture.summary}',
      ]);
    });

    testWidgets(
      "when the mouse rests on Search's row, "
      "then its card holds the capture, the prototyper's Allow?, and Search's note.",
      (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend);

        await restOnSearch(tester);

        expect(cardLines(tester), [
          'Search',
          '1 needs you',
          'NEEDS YOU',
          ForwardState.capture.summary,
          '3 min',
          'Allow? · prototyper',
          ForwardState.note,
        ]);
      },
    );

    testWidgets(
      'when the window opens, '
      "then Search's row's avatar carries the dot of a chat that needs you.",
      (tester) async {
        await pumpApp(tester, backend: backend);

        expect(rowAvatar(tester, TeamState.search).mark, AvatarMark.need);
      },
    );

    testWidgets("when the prototyper's chat shows, "
        'then its card reads the note between what it asks and its Allow.', (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);

      await showChat(tester, TeamState.prototyper.id);

      final asks = tester.getRect(inThread(ForwardState.capture.summary));
      final note = tester.getRect(inThread(ForwardState.note));
      final allow = tester.getRect(threadButton('Allow'));
      expect((note.top >= asks.bottom, note.bottom <= allow.top), (true, true));
    });

    testWidgets("when the prototyper's chat shows, "
        "then Search's face leads the note.", (tester) async {
      await pumpApp(tester, backend: backend);

      await showChat(tester, TeamState.prototyper.id);

      final note = tester.getRect(inThread(ForwardState.note));
      final face = tester.getRect(
        avatarIn(find.byType(ThreadView), TeamState.search.avatarSeed),
      );
      expect(
        (
          face.right <= note.left,
          face.top >= note.top,
          face.bottom <= note.bottom,
        ),
        (true, true, true),
      );
    });

    testWidgets("when the prototyper's chat shows, "
        'then its card says when it came, in Needs you.', (tester) async {
      await pumpApp(tester, backend: backend);

      await showChat(tester, TeamState.prototyper.id);

      expect(inThread('14:28 · in Needs you'), findsOneWidget);
    });
  });

  testWidgets(
    "Given Search's prototyper's Allow? forwarded with Search's note, in a Windows notification, "
    'when it is answered elsewhere and leaves Needs you, '
    'then its notification is taken down.',
    (tester) async {
      final backend = FakeBackend(
        chats: ForwardState.chatsWith(ForwardState.forwarded),
      );
      final notifications = FakeNotifications();
      await pumpApp(
        tester,
        backend: backend,
        frame: FakeFrame(focused: false),
        overrides: [
          systemNotificationsProvider.overrideWithValue(notifications),
        ],
      );
      backend.call(captureCall);
      await deliver(tester);

      backend.chats = ForwardState.chatsWith(
        ForwardState.forwarded.copyWith(approvals: const []),
      );
      await deliver(tester);

      expect(notifications.removed, [captureCall]);
    },
  );

  group(
    "Given Search's reviewer stopped on an error Search hasn't forwarded,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: ForwardState.chatsWith(ForwardState.stopped),
        ),
      );

      testWidgets('when the window opens, '
          "then Search's row counts nothing that needs you.", (tester) async {
        await pumpApp(tester, backend: backend);

        expect(countsOn(tester, TeamState.search.name), '');
      });

      testWidgets('when the window opens, '
          "then Search's row's avatar carries no dot.", (tester) async {
        await pumpApp(tester, backend: backend);

        expect(rowAvatar(tester, TeamState.search).mark, isNull);
      });

      testWidgets("when the reviewer's chat shows, "
          'then its card says when it stopped, with its coordinator.', (
        tester,
      ) async {
        await pumpApp(tester, backend: backend);

        await showChat(tester, TeamState.reviewer.id);

        expect(inThread('14:29 · with its coordinator'), findsOneWidget);
      });
    },
  );

  group(
    "Given Search's reviewer stopped on an error, its stop forwarded with the server's reason, as Search isn't running,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: ForwardState.chatsWith(ForwardState.stopForwarded),
        ),
      );

      testWidgets('when Focus lists Needs you, '
          "then Search's row reads its wait and why the reviewer stopped.", (
        tester,
      ) async {
        await pumpApp(tester, backend: backend);

        await lookThrough(tester, 'Focus');

        expect(needsShown(tester), [
          'Search | 2 min | Stopped · reviewer: Stopped on an error',
        ]);
      });

      testWidgets(
        "when the mouse rests on Search's row, "
        "then its card holds why the reviewer stopped, and the server's reason.",
        (tester) async {
          setDesktopDrawingSize(tester);
          await pumpApp(tester, backend: backend);

          await restOnSearch(tester);

          expect(cardLines(tester), [
            'Search',
            '1 needs you',
            'NEEDS YOU',
            'Stopped on an error',
            '2 min',
            'Stopped · reviewer',
            ForwardState.notRunning,
          ]);
        },
      );

      testWidgets('when the window opens, '
          "then Search's row's avatar carries the dot of a stop.", (
        tester,
      ) async {
        await pumpApp(tester, backend: backend);

        expect(rowAvatar(tester, TeamState.search).mark, AvatarMark.stop);
      });

      testWidgets("when the reviewer's chat shows, "
          'then its card reads the reason above Open its terminal.', (
        tester,
      ) async {
        await pumpApp(tester, backend: backend);

        await showChat(tester, TeamState.reviewer.id);

        expect(
          tester.getRect(inThread(ForwardState.notRunning)).bottom,
          lessThanOrEqualTo(
            tester.getRect(threadButton('Open its terminal')).top,
          ),
        );
      });

      testWidgets("when the reviewer's chat shows, "
          'then its card says when it stopped, in Needs you.', (tester) async {
        await pumpApp(tester, backend: backend);

        await showChat(tester, TeamState.reviewer.id);

        expect(inThread('14:29 · in Needs you'), findsOneWidget);
      });
    },
  );

  testWidgets(
    "Given the phone, and Search's prototyper waiting on an Allow? Search hasn't forwarded, "
    'when Home shows, '
    'then it shows no Needs you.',
    (tester) async {
      setPhoneDrawingSize(tester);

      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ForwardState.chatsWith(ForwardState.asking),
        ),
      );

      expect(find.text('NEEDS YOU'), findsNothing);
    },
  );
}
