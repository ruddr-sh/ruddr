import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:command_flutter/src/model/chat.dart';
import 'package:command_flutter/src/shell/chat_area.dart';
import 'package:command_flutter/src/shell/chat_list.dart';
import 'package:command_flutter/src/widgets/avatar.dart';
import 'package:command_flutter/src/theme/palette.dart';
import 'package:command_flutter/src/widgets/beam.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/system.dart';

/// The avatar on the row whose first line reads [line].
Avatar avatarOf(WidgetTester tester, String line) => tester.widget<Avatar>(
  find.descendant(
    of: find.ancestor(of: find.text(line), matching: find.byType(ChatRow)),
    matching: find.byType(Avatar),
  ),
);

/// Where the avatar's beam on the row whose first line reads [line] is
/// drawn, as it rises and falls.
double beamTopOf(WidgetTester tester, String line) {
  final avatar = find.descendant(
    of: find.ancestor(of: find.text(line), matching: find.byType(ChatRow)),
    matching: find.byType(Avatar),
  );
  return tester
      .getTopLeft(
        find.descendant(of: avatar, matching: find.byType(CustomPaint)).first,
      )
      .dy;
}

/// Design pages' agent at work with nothing running, [silent] after its
/// latest message.
Chat workingFor(Duration silent) => ChatState.designPages.copyWith(
  running: false,
  latestAt: ChatState.drawnAt.subtract(silent),
);

void main() {
  testWidgets('Given a quiet avatar, '
      'when its outline is painted, '
      'then its dashes have logical thickness instead of device hairlines.', (
    tester,
  ) async {
    final chat = ChatState.designPages.copyWith(
      running: false,
      latestAt: ChatState.drawnAt.subtract(const Duration(minutes: 11)),
    );
    await pumpApp(tester, backend: FakeBackend(chats: [chat]));
    final painter = find
        .descendant(of: find.byType(Avatar), matching: find.byType(CustomPaint))
        .first;
    final canvas = TestRecordingCanvas();

    tester
        .widget<CustomPaint>(painter)
        .painter!
        .paint(canvas, tester.getSize(painter));
    final dashes = canvas.invocations
        .where((call) => call.invocation.memberName == #drawArc)
        .map(
          (call) =>
              (call.invocation.positionalArguments.last as Paint).strokeWidth,
        );

    expect(dashes, isNotEmpty);
    expect(dashes, everyElement(greaterThan(0)));
  });

  testWidgets('Given a chat whose agent asks an Allow?, '
      'when the app starts, '
      'then its avatar carries the dot that calls you.', (tester) async {
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.retryFix]));

    expect(avatarOf(tester, 'Retry fix · pebble_sync').mark, AvatarMark.need);
  });

  testWidgets('Given a chat whose agent stopped, '
      'when the app starts, '
      'then its avatar carries the stop dot.', (tester) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: [ChatState.search.copyWith(state: AgentState.stopped)],
      ),
    );

    expect(avatarOf(tester, 'Search · Larch').mark, AvatarMark.stop);
  });

  testWidgets('Given a chat whose agent waits on nothing from you, '
      'when the app starts, '
      'then its avatar carries no dot.', (tester) async {
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.search]));

    expect(avatarOf(tester, 'Search · Larch').mark, isNull);
  });

  testWidgets('Given a chat in a project the page names, '
      'when the app starts, '
      'then its avatar takes that project\'s colours.', (tester) async {
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.observacoes]));

    expect(
      avatarOf(tester, 'Observações · field_notebook').colors,
      AvatarPalettes.fieldNotebook,
    );
  });

  testWidgets('Given a working agent, '
      'when time passes, '
      'then its avatar keeps rising and falling within its row.', (
    tester,
  ) async {
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.designPages]));

    final row = tester.getRect(
      find.ancestor(
        of: find.text('Design pages · herdr'),
        matching: find.byType(ChatRow),
      ),
    );
    final avatarHeight = avatarOf(tester, 'Design pages · herdr').size;

    await tester.pump(const Duration(seconds: 10));
    final tops = <double>[];
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 500));
      tops.add(beamTopOf(tester, 'Design pages · herdr'));
    }
    final changes = [
      for (var i = 1; i < tops.length; i++) tops[i] - tops[i - 1],
    ];

    expect(changes.any((change) => change < 0), isTrue);
    expect(changes.any((change) => change > 0), isTrue);
    expect(
      tops,
      everyElement(inInclusiveRange(row.top, row.bottom - avatarHeight)),
    );
  });

  testWidgets('Given agents that don\'t work, '
      'when the app starts, '
      'then nothing moves.', (tester) async {
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('Given reduced motion and a working agent, '
      'when the app starts, '
      'then its avatar holds still in an ink ring.', (tester) async {
    setReducedMotion(tester);
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.designPages]));

    final avatar = find.descendant(
      of: find.ancestor(
        of: find.text('Design pages · herdr'),
        matching: find.byType(ChatRow),
      ),
      matching: find.byType(Avatar),
    );
    final ink = Palette.of(tester.element(avatar)).ink3;
    final rings = tester
        .widgetList<DecoratedBox>(
          find.descendant(of: avatar, matching: find.byType(DecoratedBox)),
        )
        .map((box) => box.decoration as BoxDecoration)
        .where((ring) => ring.boxShadow?.first.color == ink);

    expect(tester.hasRunningAnimations, isFalse);
    expect(rings, hasLength(1));
  });

  group('Given a working agent with nothing running or new for 9 minutes,', () {
    testWidgets('when the app starts, '
        'then its avatar doesn\'t show quiet.', (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: [workingFor(const Duration(minutes: 9))]),
      );

      expect(avatarOf(tester, 'Design pages · herdr').quiet, isFalse);
    });

    testWidgets('when a minute passes, '
        'then its avatar shows quiet.', (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: [workingFor(const Duration(minutes: 9))]),
      );

      await tester.pump(const Duration(minutes: 1));

      expect(avatarOf(tester, 'Design pages · herdr').quiet, isTrue);
    });

    testWidgets('when a minute passes, '
        'then its avatar stops moving.', (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: [workingFor(const Duration(minutes: 9))]),
      );

      await tester.pump(const Duration(minutes: 1));
      await tester.pump();

      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  testWidgets('Given an agent that has run one command for 15 minutes, '
      'when the app starts, '
      'then its avatar doesn\'t show quiet.', (tester) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: [
          workingFor(const Duration(minutes: 15)).copyWith(running: true),
        ],
      ),
    );

    expect(avatarOf(tester, 'Design pages · herdr').quiet, isFalse);
  });

  testWidgets('Given a quiet agent, '
      'when something new comes, '
      'then its avatar moves again.', (tester) async {
    final backend = FakeBackend(
      chats: [workingFor(const Duration(minutes: 15))],
    );
    await pumpApp(tester, backend: backend);
    final quiet = avatarOf(tester, 'Design pages · herdr').quiet;

    backend.chats = [workingFor(Duration.zero)];
    await deliver(tester);

    expect(quiet, isTrue);
    expect(avatarOf(tester, 'Design pages · herdr').quiet, isFalse);
    expect(tester.hasRunningAnimations, isTrue);
  });

  testWidgets('Given chats and none open, '
      'when a chat opens, '
      'then its header shows a smaller avatar before its name.', (
    tester,
  ) async {
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    openChat(tester, ChatState.search.id);
    await tester.pumpAndSettle();
    final header = find.byType(ChatArea);
    final avatar = tester.getRect(
      find.descendant(of: header, matching: find.byType(Avatar)),
    );
    final name = tester.getRect(
      find.descendant(of: header, matching: find.text('Search')),
    );

    final rowAvatar = avatarOf(tester, 'Search · Larch');

    expect(avatar.width, lessThan(rowAvatar.size));
    expect(avatar.height, avatar.width);
    expect(avatar.right, lessThan(name.left));
  });
}
