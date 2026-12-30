import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show KeptList;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pairing.dart';
import 'package:ruddr_flutter/src/phone/push.dart';
import 'package:ruddr_flutter/src/shell/notifications_off.dart';
import 'package:ruddr_flutter/src/shell/system_settings.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/calls.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/notifications_off.dart';
import '../support/pair_with_pc.dart';
import '../support/threads.dart' show iconNamed;

// A phone whose notifications are off (A599): Machine has a row while they
// are, and Home's foot says it once something called you with Ruddr put
// away; Open Settings turns them on, and × takes the foot's line away.

/// The phones the app runs on, each with its own switch for them.
final _phones = TargetPlatformVariant(const {
  TargetPlatform.android,
  TargetPlatform.iOS,
});

/// Machine's row, and the foot's line.
const rowWords = 'Notifications are off on this phone';
const lineWords = 'Notifications are off: what waited is here';

/// [hour]:[minute] on the day the drawings read the machine, at 14:31, which
/// every test here starts at.
DateTime _at(int hour, int minute) => DateTime(2026, 11, 6, hour, minute);

/// How many lines [words] has in sight.
int inSight(String words) => find
    .textContaining(words, findRichText: true)
    .hitTestable()
    .evaluate()
    .length;

/// Home on the phone, on [backend] and [push], with what the phone [kept] of
/// it and its [settings] when given.
Future<void> showHome(
  WidgetTester tester,
  FakeBackend backend,
  FakePush push, {
  KeptOff? kept,
  OpenedSettings? settings,
}) => showPhone(
  tester,
  backend,
  overrides: [
    pushProvider.overrideWithValue(push),
    ...?kept?.overrides,
    ?settings?.override,
  ],
);

/// Puts Ruddr away for 10 minutes, in which Search's agent has something for
/// you [at] then, [read] on another device when given, and comes back.
Future<void> callWhileAway(
  WidgetTester tester,
  FakeBackend backend, {
  required DateTime at,
  DateTime? read,
}) async {
  await putAway(tester);
  await callsYou(tester, backend, ChatState.search.id, at: at, seen: read);
  await tester.pump(const Duration(minutes: 10));
  await comeBack(tester);
  await settle(tester);
}

/// Taps × on the foot's line, and lets it fold away.
Future<void> closeLine(WidgetTester tester) async {
  await tester.tap(onFoot(iconNamed('Close')));
  await settle(tester);
}

void main() {
  late FakeBackend backend;

  setUp(
    () => backend = FakeBackend(
      chats: ChatState.atRest,
      machine: MachinePage.drawn,
    ),
  );

  group('Given a phone whose notifications are off, Machine open on it,', () {
    late FakePush push;
    late OpenedSettings settings;

    setUp(() {
      push = FakePush()..shows = false;
      settings = OpenedSettings();
    });

    testWidgets('when you read it, '
        'then a row over its tiles says they are off on this phone.', (
      tester,
    ) async {
      await showHome(tester, backend, push);

      await openMachineSheet(tester);

      final row = inMachinePanel(
        find.textContaining(rowWords, findRichText: true),
      );
      expect(
        tester.getRect(row).bottom,
        lessThanOrEqualTo(tester.getRect(inMachinePanel(find.text('CPU'))).top),
      );
    }, variant: _phones);

    testWidgets('when you read it, '
        "then Open Settings stands level with the row's words.", (
      tester,
    ) async {
      await showHome(tester, backend, push);

      await openMachineSheet(tester);

      final row = inMachinePanel(
        find.textContaining(rowWords, findRichText: true),
      );
      expect(
        tester.getCenter(inMachinePanel(find.text('Open Settings'))).dy,
        moreOrLessEquals(tester.getCenter(row).dy),
      );
    }, variant: _phones);

    testWidgets('when Open Settings is tapped, '
        "then Ruddr's notifications open in the phone's settings.", (
      tester,
    ) async {
      await showHome(tester, backend, push, settings: settings);
      await openMachineSheet(tester);

      await tapInMachine(tester, find.text('Open Settings'));

      expect(settings.parts, [SettingsPart.notifications]);
    }, variant: _phones);

    testWidgets('when you turn them on in Settings and come back, '
        'then the row is gone, with nothing pressed.', (tester) async {
      await showHome(tester, backend, push);
      await openMachineSheet(tester);
      final before = inSight(rowWords);

      await putAway(tester);
      push.shows = true;
      await comeBack(tester);
      await settle(tester);

      expect((before: before, after: inSight(rowWords)), (before: 1, after: 0));
    }, variant: _phones);
  });

  group('Given an Android phone where you refused them once,', () {
    late FakePush push;
    late OpenedSettings settings;

    setUp(() {
      push = FakePush()..shows = false;
      settings = OpenedSettings();
    });

    testWidgets(
      "when Machine's Open Settings is tapped and you allow them as Android asks again, "
      'then the row is gone, and no settings opened.',
      (tester) async {
        push.answersAgain = true;
        await showHome(tester, backend, push, settings: settings);
        await openMachineSheet(tester);

        await tapInMachine(tester, find.text('Open Settings'));
        await settle(tester);

        expect(
          (row: inSight(rowWords), opened: settings.parts.length),
          (row: 0, opened: 0),
        );
      },
    );

    testWidgets(
      "when Machine's Open Settings is tapped twice and you refuse them as Android asks again, "
      "then the row stands, and the second tap opened the phone's settings.",
      (tester) async {
        push.answersAgain = false;
        await showHome(tester, backend, push, settings: settings);
        await openMachineSheet(tester);

        await tapInMachine(tester, find.text('Open Settings'));
        final opened = settings.parts.length;
        await tapInMachine(tester, find.text('Open Settings'));

        expect(
          (
            row: inSight(rowWords),
            opened: opened,
            then: settings.parts.join(', '),
          ),
          (row: 1, opened: 0, then: '${SettingsPart.notifications}'),
        );
      },
    );
  });

  group('Given a phone whose notifications are on,', () {
    late FakePush push;

    setUp(() => push = FakePush());

    testWidgets('when Machine opens, '
        'then nothing in it speaks of them.', (tester) async {
      await showHome(tester, backend, push);

      await openMachineSheet(tester);

      expect(inSight('Notifications'), 0);
    }, variant: _phones);

    testWidgets('when you turn them off in Settings and come back to Machine, '
        'then its row says so.', (tester) async {
      await showHome(tester, backend, push);
      await openMachineSheet(tester);

      await putAway(tester);
      push.shows = false;
      await comeBack(tester);
      await settle(tester);

      expect(inSight(rowWords), 1);
    }, variant: _phones);

    testWidgets(
      "when Search's agent calls you at 14:36 with Ruddr away and you open it at 14:41, "
      "then Home's foot says nothing of them.",
      (tester) async {
        await showHome(tester, backend, push);

        await callWhileAway(tester, backend, at: _at(14, 36));

        expect(inSight('Notifications'), 0);
      },
      variant: _phones,
    );
  });

  testWidgets(
    "Given a phone that showed Search's call at 14:36, its notifications on, and Ruddr opened at 14:41, "
    'when you turn them off in Settings and come back, Search not read yet, '
    "then Home's foot says nothing of them.",
    (tester) async {
      final push = FakePush();
      await showHome(tester, backend, push);
      await callWhileAway(tester, backend, at: _at(14, 36));

      await putAway(tester);
      push.shows = false;
      await comeBack(tester);
      await settle(tester);

      expect(inSight(lineWords), 0);
    },
  );

  testWidgets('Given an unpaired phone, '
      "when it pairs with its PC's code and you refuse its notifications, "
      "then Machine's row says they are off, and Home's foot nothing.", (
    tester,
  ) async {
    backend
      ..pairing.value = AppPairing.unpaired
      ..pairedToken = null;
    late final FakePush push;
    push = FakePush(first: 'fcm-1', onAsked: () => push.shows = false)
      ..shows = null;
    await showPairingPhone(
      tester,
      backend,
      scanner: StillScanner(),
      overrides: [pushProvider.overrideWithValue(push)],
    );

    push.pushCode('C1');
    await deliver(tester);
    await tester.pump(motionLimit);
    await settle(tester);
    final line = inSight(lineWords);
    await openMachineSheet(tester);

    expect((line: line, row: inSight(rowWords)), (line: 0, row: 1));
  }, variant: _phones);

  testWidgets(
    'Given a phone whose notifications are off, Ruddr away since 14:21 and opened at 14:31 on its chats as the phone kept them, '
    "when it's put away before its PC tells of Search's call at 14:26, and you open it again at 14:41, "
    "then Home's foot says they are off (A674).",
    (tester) async {
      backend.asKept.value = const {KeptList.chats};
      await showHome(
        tester,
        backend,
        FakePush()..shows = false,
        kept: KeptOff(OffKept(away: _at(14, 21))),
      );

      await putAway(tester);
      await tester.pump(const Duration(minutes: 10));
      await comeBack(tester);
      backend.asKept.value = const {};
      await callsYou(tester, backend, ChatState.search.id, at: _at(14, 26));
      await settle(tester);

      expect(inSight(lineWords), 1);
    },
  );

  group('Given Home on a phone whose notifications are off, at 14:31,', () {
    late FakePush push;

    setUp(() => push = FakePush()..shows = false);

    testWidgets(
      "when Search's agent calls you at 14:36 with Ruddr away and you open it at 14:41, "
      'then its foot says they are off, over the figures.',
      (tester) async {
        await showHome(tester, backend, push);

        await callWhileAway(tester, backend, at: _at(14, 36));

        expect(
          tester.getRect(onFoot(find.text(lineWords))).bottom,
          lessThanOrEqualTo(tester.getRect(onFoot(findGlyph(Glyphs.ram))).top),
        );
      },
      variant: _phones,
    );

    testWidgets(
      "when its PC tells of Search's call at 14:36 only once you opened Ruddr at 14:41, "
      'then its foot says they are off.',
      (tester) async {
        await showHome(tester, backend, push);

        await putAway(tester);
        await tester.pump(const Duration(minutes: 10));
        await comeBack(tester);
        await callsYou(tester, backend, ChatState.search.id, at: _at(14, 36));
        await settle(tester);

        expect(inSight(lineWords), 1);
      },
    );

    testWidgets('when nothing calls you with Ruddr away for 10 minutes, '
        'then its foot says nothing of them.', (tester) async {
      await showHome(tester, backend, push);

      await putAway(tester);
      await tester.pump(const Duration(minutes: 10));
      await comeBack(tester);
      await settle(tester);

      expect(inSight(lineWords), 0);
    }, variant: _phones);

    testWidgets(
      "when Search's agent calls you at 14:36, you read it on your PC at 14:38 and open Ruddr at 14:41, "
      'then its foot says nothing of them.',
      (tester) async {
        await showHome(tester, backend, push);

        await callWhileAway(
          tester,
          backend,
          at: _at(14, 36),
          read: _at(14, 38),
        );

        expect(inSight(lineWords), 0);
      },
    );

    testWidgets(
      "when Search's agent calls you at 14:36, you read it on your PC at 14:38, open Ruddr at 14:41 and read it there too at 14:45, "
      'then its foot says nothing of them.',
      (tester) async {
        await showHome(tester, backend, push);

        await callWhileAway(
          tester,
          backend,
          at: _at(14, 36),
          read: _at(14, 38),
        );
        await callsYou(
          tester,
          backend,
          ChatState.search.id,
          at: _at(14, 36),
          seen: _at(14, 45),
        );
        await settle(tester);

        expect(inSight(lineWords), 0);
      },
    );

    testWidgets(
      "when Ruddr, opened at 14:41, is put away before its PC tells of Search's call at 14:36, and you open it again at 14:51, "
      'then its foot says they are off.',
      (tester) async {
        await showHome(tester, backend, push);

        await putAway(tester);
        await tester.pump(const Duration(minutes: 10));
        await comeBack(tester);
        await putAway(tester);
        await tester.pump(const Duration(minutes: 10));
        await comeBack(tester);
        await callsYou(tester, backend, ChatState.search.id, at: _at(14, 36));
        await settle(tester);

        expect(inSight(lineWords), 1);
      },
    );

    testWidgets("when Search's agent calls you at 14:32 with Ruddr in front, "
        'then its foot says nothing of them.', (tester) async {
      await showHome(tester, backend, push);

      await tester.pump(const Duration(minutes: 1));
      await callsYou(tester, backend, ChatState.search.id, at: _at(14, 32));
      await settle(tester);

      expect(inSight(lineWords), 0);
    });

    testWidgets(
      "when Search's agent calls you with Ruddr away and you turn Home to Projects, "
      'then its foot says so there too.',
      (tester) async {
        await showHome(tester, backend, push);

        await callWhileAway(tester, backend, at: _at(14, 36));
        await tester.tap(find.text('Projects'));
        await settle(tester);

        expect(inSight(lineWords), 1);
      },
    );

    testWidgets(
      "when Search's chat, left open as Ruddr is put away, calls you, and coming back marks it read, "
      "then Home's foot says so once you go back there.",
      (tester) async {
        await showHome(tester, backend, push);
        await showChat(tester, ChatState.search.id);
        await settle(tester);

        await callWhileAway(tester, backend, at: _at(14, 36));
        await callsYou(
          tester,
          backend,
          ChatState.search.id,
          at: _at(14, 36),
          seen: _at(14, 42),
        );
        await tester.binding.handlePopRoute();
        await settle(tester);

        expect(inSight(lineWords), 1);
      },
    );
  });

  group(
    'Given a phone whose notifications are off, Ruddr closed on it from 14:21 to 14:31, and Search calling you at 14:26,',
    () {
      late FakePush push;
      late KeptOff kept;

      setUp(() {
        push = FakePush()..shows = false;
        kept = KeptOff(OffKept(away: _at(14, 21)));
        backend.chats = [
          for (final chat in backend.chats)
            chat.id == ChatState.search.id
                ? chat.copyWith(forYouAt: _at(14, 26))
                : chat,
        ];
      });

      testWidgets('when Ruddr starts, '
          "then Home's foot says they are off.", (tester) async {
        await showHome(tester, backend, push, kept: kept);
        await settle(tester);

        expect(inSight(lineWords), 1);
      }, variant: _phones);

      testWidgets("when Open Settings is tapped on Home's foot, "
          "then Ruddr's notifications open in the phone's settings.", (
        tester,
      ) async {
        final settings = OpenedSettings();
        await showHome(tester, backend, push, kept: kept, settings: settings);
        await settle(tester);

        await tester.tap(onFoot(find.text('Open Settings')));
        await tester.pump();

        expect(settings.parts, [SettingsPart.notifications]);
      }, variant: _phones);

      testWidgets('when you turn them on in Settings and come back, '
          "then Home's foot says it no more, with nothing pressed.", (
        tester,
      ) async {
        await showHome(tester, backend, push, kept: kept);
        await settle(tester);
        final before = inSight(lineWords);

        await putAway(tester);
        push.shows = true;
        await comeBack(tester);
        await settle(tester);

        expect(
          (before: before, after: inSight(lineWords)),
          (before: 1, after: 0),
        );
      }, variant: _phones);

      testWidgets('when Ruddr starts twice, '
          "then Home's foot says so still.", (tester) async {
        await showHome(tester, backend, push, kept: kept);
        await settle(tester);

        await tester.pumpWidget(const SizedBox());
        await showHome(tester, backend, push, kept: kept);
        await settle(tester);

        expect(inSight(lineWords), 1);
      });

      testWidgets("when × is tapped on Home's foot and Ruddr starts again, "
          'then its foot says nothing of them, before or after.', (
        tester,
      ) async {
        await showHome(tester, backend, push, kept: kept);
        await settle(tester);
        await closeLine(tester);
        final closed = inSight(lineWords);

        await tester.pumpWidget(const SizedBox());
        await showHome(tester, backend, push, kept: kept);
        await settle(tester);

        expect(
          (closed: closed, again: inSight(lineWords)),
          (closed: 0, again: 0),
        );
      });

      testWidgets(
        "when × is tapped on Home's foot and Search calls you at 14:36 with Ruddr away, "
        'then its foot says nothing of them.',
        (tester) async {
          await showHome(tester, backend, push, kept: kept);
          await settle(tester);
          await closeLine(tester);

          await callWhileAway(tester, backend, at: _at(14, 36));

          expect(inSight(lineWords), 0);
        },
      );

      testWidgets(
        'when × is tapped, you turn them on and later off, and Search calls you at 14:36 with Ruddr away, '
        "then Home's foot says so again.",
        (tester) async {
          await showHome(tester, backend, push, kept: kept);
          await settle(tester);
          await closeLine(tester);

          await putAway(tester);
          push.shows = true;
          await comeBack(tester);
          await putAway(tester);
          push.shows = false;
          await comeBack(tester);
          await callWhileAway(tester, backend, at: _at(14, 36));

          expect(inSight(lineWords), 1);
        },
      );
    },
  );
}
