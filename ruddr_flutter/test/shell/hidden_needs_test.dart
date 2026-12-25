import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/misc.dart' show Override;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/shell/chat_filter.dart';
import 'package:ruddr_flutter/src/shell/rail_choices.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../phone/home_find_test.dart' show homeGlass, typeIn;
import '../phone/projects_test.dart' show tapAndSettle;
import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/chat_filter.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/focus.dart';
import '../support/list_find.dart' show foundSaid;
import '../support/motion.dart';
import '../support/phone_decision.dart' show showHome;

// What needs you shows in Chats with its project hidden in Filter and group
// (design page 1, *Filter and group*, note 2: "Needs you always shows
// everything"), in All and in Focus, on the desktop and on the phone; and the
// filter's button says that it's on (L644).

/// The shell page's chats at rest with nothing waiting on you, [instead] in
/// place of its own.
List<Chat> _quiet({Chat? instead}) => [
  for (final chat in ChatState.atRest)
    if (chat.id == instead?.id)
      instead!
    else if (chat.id == ChatState.retryFix.id)
      chat.copyWith(approvals: const [])
    else
      chat,
];

/// Retry fix, stopped on an error, which waits for you.
final _stopped = ChatState.retryFix.copyWith(
  approvals: const [],
  state: AgentState.stopped,
  stop: AgentStop.error,
  word: 'error',
  since: DateTime(2026, 11, 6, 14, 29),
);

final _everyProject = {for (final project in Projects.all) project.id};

/// A window that starts with [hidden]'s projects hidden in the filter, and
/// split by project while [grouped].
List<Override> _hiding(Set<ProjectId> hidden, {bool grouped = false}) => [
  railChoicesAtStartProvider.overrideWithValue(
    RailChoices(hidden: hidden, grouped: grouped),
  ),
];

/// Starts the desktop on [backend], [hidden]'s projects hidden.
Future<void> _showDesktop(
  WidgetTester tester,
  FakeBackend backend, {
  required Set<ProjectId> hidden,
  bool grouped = false,
}) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    clock: drawingClock(),
    frame: FakeFrame(),
    overrides: _hiding(hidden, grouped: grouped),
  );
  await readDecisions(tester);
}

/// Starts the phone's Home on [backend], [hidden]'s projects hidden.
Future<void> _showPhone(
  WidgetTester tester,
  FakeBackend backend, {
  required Set<ProjectId> hidden,
  bool grouped = false,
}) => showHome(tester, backend, overrides: _hiding(hidden, grouped: grouped));

/// What the list reads through All, then through Focus, once each has been
/// looked through.
Future<({List<String> all, List<String> focus})> _lookThroughBoth(
  WidgetTester tester,
) async {
  final all = focusLines(tester);
  await lookThrough(tester, 'Focus');
  return (all: all, focus: focusLines(tester));
}

/// The filter's button, as it stands: pressed or not, and its tip.
({bool pressed, String tip}) _filterStands(WidgetTester tester) {
  final button = tester.widget<IconButtonGhost>(filterButton);
  return (pressed: button.pressed ?? false, tip: button.tip ?? button.label);
}

void main() {
  group(
    "Given Observações's question waiting on you, every project hidden,",
    () {
      testWidgets('when you look through All, then Focus, on the desktop, '
          'then each lists Observações alone.', (tester) async {
        await _showDesktop(
          tester,
          ObservacoesWaits.backend(
            chats: _quiet(),
            decisions: [ObservacoesWaits.p2],
          ),
          hidden: _everyProject,
        );

        final read = await _lookThroughBoth(tester);

        expect(read.all, ['Observações']);
        expect(read.focus, ['Needs you', 'Observações']);
      });

      testWidgets("when you look through All, then Focus, on the phone's Home, "
          'then each lists Observações alone.', (tester) async {
        await _showPhone(
          tester,
          ObservacoesWaits.backend(
            chats: _quiet(),
            decisions: [ObservacoesWaits.p2],
          ),
          hidden: _everyProject,
        );

        final read = await _lookThroughBoth(tester);

        expect(read.all, ['Observações']);
        expect(read.focus, ['Needs you', 'Observações']);
      });
    },
  );

  group("Given Retry fix's Allow? waiting on you, every project hidden,", () {
    testWidgets('when you look through All, then Focus, on the desktop, '
        'then each lists Retry fix alone.', (tester) async {
      await _showDesktop(
        tester,
        FakeBackend(chats: ChatState.atRest, projects: Projects.all),
        hidden: _everyProject,
      );

      final read = await _lookThroughBoth(tester);

      expect(read.all, ['Retry fix']);
      expect(read.focus, ['Needs you', 'Retry fix']);
    });

    testWidgets("when you look through All, then Focus, on the phone's Home, "
        'then each lists Retry fix alone.', (tester) async {
      await _showPhone(
        tester,
        FakeBackend(chats: ChatState.atRest, projects: Projects.all),
        hidden: _everyProject,
      );

      final read = await _lookThroughBoth(tester);

      expect(read.all, ['Retry fix']);
      expect(read.focus, ['Needs you', 'Retry fix']);
    });

    testWidgets("when you type 'fix' in Home's Find on the phone, "
        'then it lists Retry fix, 1 found.', (tester) async {
      await _showPhone(
        tester,
        FakeBackend(chats: ChatState.atRest, projects: Projects.all),
        hidden: _everyProject,
      );

      await tapAndSettle(tester, homeGlass);
      await typeIn(tester, Home, 'fix');

      expect(focusLines(tester), ['Retry fix']);
      expect(foundSaid(tester, find.byType(Home)), '1 found');
    });
  });

  group('Given Retry fix stopped on an error, every project hidden,', () {
    testWidgets('when you look through All, then Focus, on the desktop, '
        'then each lists Retry fix alone.', (tester) async {
      await _showDesktop(
        tester,
        FakeBackend(
          chats: _quiet(instead: _stopped),
          projects: Projects.all,
        ),
        hidden: _everyProject,
      );

      final read = await _lookThroughBoth(tester);

      expect(read.all, ['Retry fix']);
      expect(read.focus, ['Needs you', 'Retry fix']);
    });

    testWidgets("when you look through All, then Focus, on the phone's Home, "
        'then each lists Retry fix alone.', (tester) async {
      await _showPhone(
        tester,
        FakeBackend(
          chats: _quiet(instead: _stopped),
          projects: Projects.all,
        ),
        hidden: _everyProject,
      );

      final read = await _lookThroughBoth(tester);

      expect(read.all, ['Retry fix']);
      expect(read.focus, ['Needs you', 'Retry fix']);
    });
  });

  group(
    "Given the Allow? of Search's prototyper forwarded to you, every project hidden,",
    () {
      testWidgets('when you look through All, then Focus, on the desktop, '
          'then each lists Search alone, its coordinator.', (tester) async {
        await _showDesktop(
          tester,
          FakeBackend(
            chats: ForwardState.chatsWith(ForwardState.forwarded),
            projects: Projects.all,
          ),
          hidden: _everyProject,
        );

        final read = await _lookThroughBoth(tester);

        expect(read.all, ['Search']);
        expect(read.focus, ['Needs you', 'Search']);
      });

      testWidgets("when you look through All, then Focus, on the phone's Home, "
          'then each lists Search alone, its coordinator.', (tester) async {
        await _showPhone(
          tester,
          FakeBackend(
            chats: ForwardState.chatsWith(ForwardState.forwarded),
            projects: Projects.all,
          ),
          hidden: _everyProject,
        );

        final read = await _lookThroughBoth(tester);

        expect(read.all, ['Search']);
        expect(read.focus, ['Needs you', 'Search']);
      });
    },
  );

  group(
    'Given Triage working and Observações with two checks its agent goes on without, every project hidden,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = ObservacoesWaits.backend(
          chats: _quiet(
            instead: ChatState.triage.copyWith(state: AgentState.working),
          ),
          decisions: [DecisionsPage.screenCheck, DecisionsPage.releaseCheck],
        );
      });

      testWidgets('when you look through All, then Focus, on the desktop, '
          'then neither lists a chat.', (tester) async {
        await _showDesktop(tester, backend, hidden: _everyProject);

        final read = await _lookThroughBoth(tester);

        expect([...read.all, ...read.focus], isEmpty);
      });

      testWidgets("when you look through All, then Focus, on the phone's Home, "
          'then neither lists a chat.', (tester) async {
        await _showPhone(tester, backend, hidden: _everyProject);

        final read = await _lookThroughBoth(tester);

        expect([...read.all, ...read.focus], isEmpty);
      });
    },
  );

  group(
    "Given Retry fix's Allow? waiting on you, its project pebble_sync hidden,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(chats: ChatState.atRest, projects: Projects.all);
      });

      testWidgets(
        'when it is answered on another device, no chat open on the desktop, '
        'then midway its row is folding away.',
        (tester) async {
          await _showDesktop(tester, backend, hidden: {Projects.pebbleSync.id});
          final whole = tester.getSize(chatRowOf('Retry fix')).height;

          backend.chats = _quiet();
          await tester.pump();
          await tester.pump();
          await tester.pump(midMotion);

          expect(
            uncutOf(tester, chatRowOf('Retry fix')).height,
            inExclusiveRange(0, whole),
          );
        },
      );

      testWidgets(
        'when it is answered on another device, no chat open on the desktop, '
        'then its row is gone.',
        (tester) async {
          await _showDesktop(tester, backend, hidden: {Projects.pebbleSync.id});

          backend.chats = _quiet();
          await letRowsGlide(tester);

          expect(chatRowOf('Retry fix'), findsNothing);
        },
      );

      testWidgets('when you open it on the desktop and it is answered, '
          'then its row stays where it stood, first.', (tester) async {
        await _showDesktop(tester, backend, hidden: {Projects.pebbleSync.id});

        await showChat(tester, ChatState.retryFix.id);
        backend.chats = _quiet();
        await letRowsGlide(tester);

        expect(focusLines(tester).first, 'Retry fix');
      });

      testWidgets(
        'when you open it on the desktop, it is answered, and you open Triage, '
        'then its row is gone.',
        (tester) async {
          await _showDesktop(tester, backend, hidden: {Projects.pebbleSync.id});

          await showChat(tester, ChatState.retryFix.id);
          backend.chats = _quiet();
          await letRowsGlide(tester);
          await showChat(tester, ChatState.triage.id);
          await letRowsGlide(tester);

          expect(chatRowOf('Retry fix'), findsNothing);
        },
      );

      testWidgets(
        "when you open it from the phone's Home, it is answered, and you go back, "
        'then its row is gone.',
        (tester) async {
          await _showPhone(tester, backend, hidden: {Projects.pebbleSync.id});

          await tester.tap(chatRowOf('Retry fix'));
          await settle(tester);
          backend.chats = _quiet();
          await letRowsGlide(tester);
          await tester.binding.handlePopRoute();
          await settle(tester);

          expect(chatRowOf('Retry fix'), findsNothing);
        },
      );

      testWidgets('when the desktop lists All grouped by project, '
          "then pebble_sync's group stands first, over Retry fix.", (
        tester,
      ) async {
        await _showDesktop(
          tester,
          backend,
          hidden: {Projects.pebbleSync.id},
          grouped: true,
        );

        expect(listLines(tester).take(2), ['pebble_sync', 'Retry fix']);
      });

      testWidgets("when the phone's Home lists All grouped by project, "
          "then pebble_sync's group stands first, over Retry fix.", (
        tester,
      ) async {
        await _showPhone(
          tester,
          backend,
          hidden: {Projects.pebbleSync.id},
          grouped: true,
        );

        expect(listLines(tester).take(2), ['pebble_sync', 'Retry fix']);
      });
    },
  );

  group("Given the shell page's chats in their five projects, all shown,", () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(chats: ChatState.atRest, projects: Projects.all);
    });

    testWidgets(
      'when the desktop shows Chats, '
      "then the filter's button isn't pressed, and its tip says what it does.",
      (tester) async {
        await _showDesktop(tester, backend, hidden: const {});

        expect(_filterStands(tester), (pressed: false, tip: ChatFilter.label));
      },
    );

    testWidgets(
      'when you untick Larch on the desktop, '
      "then the filter's button is pressed, and its tip says Larch is hidden.",
      (tester) async {
        await _showDesktop(tester, backend, hidden: const {});

        await openFilter(tester);
        await tickInFilter(tester, 'Larch');

        expect(_filterStands(tester), (pressed: true, tip: 'Larch is hidden'));
      },
    );

    testWidgets(
      "when you untick Larch on the phone's Home, "
      "then the filter's button is pressed, and its tip says Larch is hidden.",
      (tester) async {
        await _showPhone(tester, backend, hidden: const {});

        await openFilter(tester);
        await tickInFilter(tester, 'Larch');

        expect(_filterStands(tester), (pressed: true, tip: 'Larch is hidden'));
      },
    );

    testWidgets(
      'when you untick Larch, kestrel and pebble_sync on the desktop, '
      "then the filter's tip says 3 projects are hidden.",
      (tester) async {
        await _showDesktop(tester, backend, hidden: const {});

        await openFilter(tester);
        await tickInFilter(tester, 'Larch');
        await tickInFilter(tester, 'kestrel');
        await tickInFilter(tester, 'pebble_sync');

        expect(_filterStands(tester).tip, '3 projects are hidden');
      },
    );

    testWidgets(
      'when you untick Larch on the desktop and tick it again, '
      "then the filter's button isn't pressed, and its tip says what it does.",
      (tester) async {
        await _showDesktop(tester, backend, hidden: const {});

        await openFilter(tester);
        await tickInFilter(tester, 'Larch');
        await tickInFilter(tester, 'Larch');

        expect(_filterStands(tester), (pressed: false, tip: ChatFilter.label));
      },
    );
  });
}
