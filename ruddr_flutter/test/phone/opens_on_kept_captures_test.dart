import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/as_told.dart';
import 'package:ruddr_flutter/src/backend/reach.dart' show Reach;
import 'package:ruddr_flutter/src/backend/reconnecting.dart' show backoff;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart' show NamedPalette;

import '../support/captures.dart';
import '../support/fake_api.dart';
import '../support/fixtures.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart' show settle;
import '../support/phone.dart' show phoneDrawing;
import '../support/phone_copy.dart';
import '../support/system.dart' show setSystemBrightness;
import '../support/wire_fixtures.dart' show pushRequest;

// Captures of the phone as Ruddr opens on the chats it kept, its PC silent
// (A785), beside design page 132's A (`design/phone/opening.html#open-a`,
// phone-open/p3 A): at once, and once the PC has gone unheard for ten
// seconds.

/// The shell page's projects, as its PC lists them.
final _projects = {
  for (final project in Projects.all)
    project.id.value: wire.ProjectView(
      id: project.id.value,
      name: project.name,
      folder: project.folder,
      palette: wire.ProjectPalette.fromJson(
        (project.palette as NamedPalette).name,
      ),
      notes: 0,
    ),
};

/// [chat]'s row, as its PC lists it, its agent resting or asking for the push.
wire.ChatListRow _rowOf(Chat chat) => wire.ChatListRow(
  chatId: chat.id.value,
  name: chat.name,
  projectId: chat.projectId!.value,
  avatarSeed: chat.seed!,
  cwd: chat.folder!,
  agentKind: wire.AgentKind.claude,
  agentId: 't${chat.id.value}',
  pendingApprovals: [if (chat.approvals.isNotEmpty) pushRequest()],
  latestMessage: chat.latest,
  latestMessageAt: chat.latestAt!.toUtc(),
  createdAt: DateTime.utc(2026, 11, 2),
);

/// What a week's figure of [vendor], [left]% of it, reads.
wire.UsageWindow _weekOf(wire.AgentKind vendor, {required double left}) =>
    wire.UsageWindow(
      vendor: vendor,
      kind: wire.UsageWindowKind.week,
      usedPercent: 100 - left,
      resetsAt: MachinePage.readAt.add(const Duration(days: 2)).toUtc(),
    );

/// The page's foot: 58% and 94% left, CPU at 48%, RAM at 55% and the disk
/// at 87%.
final _machine = wire.Machine(
  cpu: 48,
  ramTotal: 80 * MachinePage.gb,
  ramUsed: 44 * MachinePage.gb,
  diskTotal: 930 * MachinePage.gb,
  diskFree: 124 * MachinePage.gb,
  remaining: [
    _weekOf(wire.AgentKind.claude, left: 58),
    _weekOf(wire.AgentKind.codex, left: 94),
  ],
);

/// Opens Ruddr on a phone that kept the shell page's chats, in the system's
/// [brightness], its PC silent.
Future<void> _opens(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  final phone = KeptPhone();
  await tester.runAsync(
    () => phone.left(
      lists: ListsAsTold(
        rows: {
          for (final chat in ChatState.atRest) chat.id.value: _rowOf(chat),
        },
        projects: _projects,
        agents: const [],
        decisions: const {},
        pages: const {},
        machine: _machine,
      ),
    ),
  );
  await openKept(tester, phone, FakeApi()..isThere = false);
  await settle(tester);
}

/// Opens Ruddr as [_opens] does, by the page's time, which its foot counts the
/// next try by, and captures its window as [name] once it says that its PC went
/// unheard.
Future<Size> _captureUnheard(
  WidgetTester tester,
  Brightness brightness,
  String name,
) {
  final (own, from) = (clock, clock.now());
  return withClock(
    Clock(() => ChatState.drawnAt.add(own.now().difference(from))),
    () async {
      await _opens(tester, brightness);
      await tester.pump(Reach.lostAfter);
      await settle(tester);
      final size = await captureWindow(tester, name);
      // Its streams, ended by the silence, have opened again as it closes.
      await tester.pump(backoff(0));
      return size;
    },
  );
}

void main() {
  testWidgets(
    "Given a phone that kept the shell page's chats, its PC silent, in the light theme, "
    'when Ruddr opens and its window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _opens(tester, Brightness.light);

      final size = await captureWindow(tester, 'opens-on-kept.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a phone that kept the shell page's chats, its PC silent, in the dark theme, "
    'when Ruddr opens and its window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _opens(tester, Brightness.dark);

      final size = await captureWindow(tester, 'opens-on-kept.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a phone that kept the shell page's chats, its PC silent, in the light theme, "
    'when Ruddr opens, ten seconds pass and its window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      final size = await _captureUnheard(
        tester,
        Brightness.light,
        'opens-on-kept.unheard.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a phone that kept the shell page's chats, its PC silent, in the dark theme, "
    'when Ruddr opens, ten seconds pass and its window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      final size = await _captureUnheard(
        tester,
        Brightness.dark,
        'opens-on-kept.unheard.dark',
      );

      expect(size, phoneDrawing);
    },
  );
}
