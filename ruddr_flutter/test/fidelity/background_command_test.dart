import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart';
import 'package:ruddr_flutter/src/shell/team.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/state_strip.dart' show restMouseOn;
import '../support/system.dart';

/// The team drawing's chats at rest, Search's reviewer done with dart test
/// test/integration left running in the background since 14:19, 12 minutes
/// before the drawing, a command its adapter marks as code (S426).
final List<Chat> testingInBackground = [
  for (final chat in TeamState.atRest)
    if (chat.id == TeamState.reviewer.id)
      TeamState.reviewer.copyWith(
        running: true,
        command: 'dart test test/integration',
        commandSince: DateTime(2026, 11, 6, 14, 19),
        commandCode: true,
      )
    else
      chat,
];

/// The drawing's backend with [testingInBackground] and Search's thread.
FakeBackend testingBackend() => FakeBackend(
  chats: testingInBackground,
  threads: {TeamState.search.id: TeamState.searchThread},
);

/// The drawing's chats at rest, Design pages done with a long flutter build web
/// left running in the background since 14:25.
List<Chat> buildingInBackground() => [
  for (final chat in ChatState.atRest)
    if (chat.id == ChatState.designPages.id)
      ChatState.designPages.copyWith(
        state: AgentState.idle,
        word: 'done',
        machineAtWork: false,
        running: true,
        command:
            'flutter build web --release --base-href /ruddr/ --source-maps',
        commandSince: DateTime(2026, 11, 6, 14, 25),
      )
    else
      chat,
];

/// The drawing's chats at rest, Search's team five strong (L578): its
/// prototyper on its turn, its implementer and its tester with commands left
/// running in the background since 14:19 and 12:20, the tester's wider than
/// the phone, its reviewer done, and its writer idle with no status.
List<Chat> teamOfFive() {
  final members = [
    TeamState.prototyper,
    TeamState.implementer.copyWith(
      running: true,
      command: 'dart test test/integration',
      commandSince: DateTime(2026, 11, 6, 14, 19),
      commandCode: true,
    ),
    TeamState.reviewer,
    TeamState.member(
      id: 24,
      name: 'tester',
      of: ChatState.search,
      kind: AgentKind.claude,
      seed: 'ajuy',
      agentId: 't14',
      word: 'done',
    ).copyWith(
      running: true,
      command:
          'dart test test/server/pairing test/server/chats --concurrency 4 '
          '--reporter expanded',
      commandSince: DateTime(2026, 11, 6, 12, 20),
      commandCode: true,
    ),
    TeamState.member(
      id: 25,
      name: 'writer',
      of: ChatState.search,
      kind: AgentKind.codex,
      seed: '252m',
      agentId: 't15',
      word: 'idle',
    ),
  ];
  return [
    for (final chat in TeamState.atRest)
      if (chat.id == TeamState.search.id)
        TeamState.teamOf(chat, members)
      else if (!members.any((member) => member.id == chat.id))
        chat,
    ...members,
  ];
}

/// The reviewer's word in Search's strip, which reads running.
final runningWord = find.descendant(
  of: find.widgetWithText(StripRow, 'reviewer'),
  matching: find.byType(StatusWord),
);

/// Lets the window come to rest but for the avatars that move, which never
/// do.
Future<void> waitOutMotion(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  testWidgets(
    "Given Search's reviewer done with a command running in the background, "
    'in the light theme, '
    "when Search's strip opens and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(tester, backend: testingBackend(), frame: FakeFrame());
      openChat(tester, TeamState.search.id);
      await waitOutMotion(tester);
      await tester.tap(find.byType(TeamButton));
      await waitOutMotion(tester);

      final size = await captureWindow(tester, 'team-background.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's reviewer done with a command running in the background, "
    'in the dark theme, '
    "when Search's strip opens and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await pumpApp(tester, backend: testingBackend(), frame: FakeFrame());
      openChat(tester, TeamState.search.id);
      await waitOutMotion(tester);
      await tester.tap(find.byType(TeamButton));
      await waitOutMotion(tester);

      final size = await captureWindow(tester, 'team-background.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's reviewer done with a command running in the background, in the light theme, "
    "when Search's strip opens and the mouse rests on the reviewer's word, "
    'and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(tester, backend: testingBackend(), frame: FakeFrame());
      openChat(tester, TeamState.search.id);
      await waitOutMotion(tester);
      await tester.tap(find.byType(TeamButton));
      await waitOutMotion(tester);
      await restMouseOn(tester, runningWord);

      final size = await captureWindow(tester, 'team-running-tip.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's reviewer done with a command running in the background, in the dark theme, "
    "when Search's strip opens and the mouse rests on the reviewer's word, "
    'and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await pumpApp(tester, backend: testingBackend(), frame: FakeFrame());
      openChat(tester, TeamState.search.id);
      await waitOutMotion(tester);
      await tester.tap(find.byType(TeamButton));
      await waitOutMotion(tester);
      await restMouseOn(tester, runningWord);

      final size = await captureWindow(tester, 'team-running-tip.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's reviewer done with a command running in the background, "
    'in the light theme, '
    'when the phone shows Home and the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(tester, backend: testingBackend());
      await waitOutMotion(tester);

      final size = await captureWindow(tester, 'phone-home-background.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Search's reviewer done with a command running in the background, "
    'in the dark theme, '
    'when the phone shows Home and the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await pumpApp(tester, backend: testingBackend());
      await waitOutMotion(tester);

      final size = await captureWindow(tester, 'phone-home-background.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Search's reviewer done with a command running in the background, "
    'in the light theme, '
    "when Search's team sheet opens on the phone and the window is captured, "
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(tester, backend: testingBackend());
      await tester.tap(find.text('Search · Larch'));
      await waitOutMotion(tester);
      await tester.tap(find.byType(TeamButton));
      await waitOutMotion(tester);

      final size = await captureWindow(tester, 'phone-team-background.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Search's reviewer done with a command running in the background, "
    'in the dark theme, '
    "when Search's team sheet opens on the phone and the window is captured, "
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await pumpApp(tester, backend: testingBackend());
      await tester.tap(find.text('Search · Larch'));
      await waitOutMotion(tester);
      await tester.tap(find.byType(TeamButton));
      await waitOutMotion(tester);

      final size = await captureWindow(tester, 'phone-team-background.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Design pages done with a long command running in the background, '
    'and the rail at its narrowest, in the light theme, '
    'when the list shows and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: buildingInBackground()),
        frame: FakeFrame(
          sideWidths: const SideWidths(rail: SideWidths.railLeast),
        ),
      );
      await waitOutMotion(tester);

      final size = await captureWindow(tester, 'list-background-narrow.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Design pages done with a long command running in the background, '
    'and the light theme, '
    'when the phone shows Home and the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: buildingInBackground()),
      );
      await waitOutMotion(tester);

      final size = await captureWindow(
        tester,
        'phone-home-long-background.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Search's team of five, two of them with a command running in the background, in the light theme, "
    "when Search's team sheet opens on the phone and the window is captured, "
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(tester, backend: FakeBackend(chats: teamOfFive()));
      await tester.tap(find.text('Search · Larch'));
      await waitOutMotion(tester);
      await tester.tap(find.byType(TeamButton));
      await waitOutMotion(tester);

      final size = await captureWindow(tester, 'phone-team-steps.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Search's team of five, two of them with a command running in the background, in the dark theme, "
    "when Search's team sheet opens on the phone and the window is captured, "
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await pumpApp(tester, backend: FakeBackend(chats: teamOfFive()));
      await tester.tap(find.text('Search · Larch'));
      await waitOutMotion(tester);
      await tester.tap(find.byType(TeamButton));
      await waitOutMotion(tester);

      final size = await captureWindow(tester, 'phone-team-steps.dark');

      expect(size, phoneDrawing);
    },
  );
}
