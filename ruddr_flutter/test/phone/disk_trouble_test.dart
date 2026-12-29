import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/phone/push.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/out_of_reach.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/android_notifications.dart';
import '../support/app.dart';
import '../support/calls.dart';
import '../support/disk_trouble.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart' show motionLimit, settle;

// When your PC can't keep anything, on the phone (A536; loading.md, *A disk
// that takes no writes*; design page 128): Home's foot says it over the
// machine's figures, Machine's sheet over its tiles, and the phone is called
// once, by a call of no chat, which a tap opens on Home.

/// The call S749 sends as the disk takes no writes: of no chat, its words
/// its push's.
const diskPush = {
  'type': 'disk',
  'callId': '-3',
  'heading': "Your PC's disk takes no writes",
  'title':
      "Your agents stop where they are. Nothing you send is kept until it's back.",
};

/// The call it sends as the disk's drive has 10 GB left.
const diskLowPush = {
  'type': 'disk',
  'callId': '-3',
  'heading': 'C: has 9 GB left',
  'title': "WSL's disk grows on it, and your agents stop once it's full.",
};

/// How many chats are in sight.
int chatsInSight() => find.byType(ChatArea).hitTestable().evaluate().length;

/// How many lines on Home's foot read [words], in sight.
int footSaysInSight(String words) =>
    onFoot(find.text(words)).hitTestable().evaluate().length;

/// The words Home's foot reads over the machine's figures.
List<String> footWords(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    onFoot(
      find.descendant(
        of: find.byType(PhoneFootWords),
        matching: find.byType(Text),
      ),
    ),
  ))
    ?text.data,
];

/// Whether Home's foot stands on the ground of a server out of reach.
bool footPainted(WidgetTester tester) {
  final palette = Palette.of(tester.element(find.byType(Home)));
  return onFoot(
    find.byWidgetPredicate(
      (widget) =>
          widget is Container &&
          widget.decoration is BoxDecoration &&
          (widget.decoration! as BoxDecoration).color ==
              unreachedPaint(palette, palette.page).ground,
    ),
  ).evaluate().isNotEmpty;
}

/// Whether the machine's figures show on Home's foot, in sight.
bool figuresShow(WidgetTester tester) =>
    onFoot(findGlyph(Glyphs.ram)).hitTestable().evaluate().isNotEmpty;

void main() {
  group('Given Home on the phone, its PC keeping all it writes,', () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: ChatState.atRest,
        machine: MachinePage.drawn,
      ),
    );

    testWidgets("when the PC's disk takes no writes from 14:20, "
        'then the foot is painted and says so over the figures, which stay.', (
      tester,
    ) async {
      await showPhone(tester, backend);

      await tellDisk(tester, backend, DiskState.refuses);
      await tester.pump(motionLimit);

      expect(
        (
          says: footWords(tester).join(' / '),
          painted: footPainted(tester),
          figures: figuresShow(tester),
        ),
        (
          says: '$diskRefusesWords / $diskRefusesDetail',
          painted: true,
          figures: true,
        ),
      );
    });

    testWidgets("when C:, which WSL's disk grows on, has 9 GB left, "
        'then the foot says so over the figures, in its own ground.', (
      tester,
    ) async {
      await showPhone(tester, backend);

      await tellDisk(tester, backend, DiskState.low);
      await tester.pump(motionLimit);

      expect(
        (
          says: footWords(tester).join(' / '),
          painted: footPainted(tester),
          figures: figuresShow(tester),
        ),
        (
          says:
              "C: has 9 GB left / WSL's disk grows on it, and your agents stop once it's full",
          painted: false,
          figures: true,
        ),
      );
    });
  });

  group(
    "Given Home on the phone, its PC's disk taking no writes since 14:20,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: ChatState.atRest,
          machine: MachinePage.drawn.copyWith(diskTrouble: DiskState.refuses),
        ),
      );

      testWidgets('when it does again, '
          'then the foot has the figures alone, in its own ground.', (
        tester,
      ) async {
        await showPhone(tester, backend);

        await tellDisk(tester, backend, null);
        await tester.pump(motionLimit);
        await tester.pump();

        expect(
          (
            says: footWords(tester).join(' / '),
            painted: footPainted(tester),
            figures: figuresShow(tester),
          ),
          (says: '', painted: false, figures: true),
        );
      });

      testWidgets("when the foot's machine is tapped, "
          "then Machine's sheet says it whole over its tiles.", (tester) async {
        await showPhone(tester, backend);

        await openMachineSheet(tester);

        final line = inMachinePanel(find.textContaining(diskRefusesWords));
        expect(
          (
            says: tester.widget<Text>(line).textSpan!.toPlainText(),
            over:
                tester.getRect(line).bottom <=
                tester.getRect(inMachinePanel(find.text('CPU'))).top,
          ),
          (says: '$diskRefusesWords · $diskRefusesDetail', over: true),
        );
      });

      testWidgets(
        'when Home turns to Projects, '
        "then its foot says it there too, with none of the machine's figures.",
        (tester) async {
          await showPhone(tester, backend);

          await tester.tap(find.text('Projects'));
          await settle(tester);

          expect(
            (says: footWords(tester).join(' / '), figures: figuresShow(tester)),
            (says: '$diskRefusesWords / $diskRefusesDetail', figures: false),
          );
        },
      );

      testWidgets("when the server can't be reached, "
          'then the foot says that alone.', (tester) async {
        await showPhone(tester, backend);

        backend.loseServer(after: const Duration(seconds: 3));
        await deliver(tester);

        expect(footWords(tester).first, "Can't reach your server");
      });
    },
  );

  group("Given Projects on the phone, its PC keeping all it writes,", () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: ChatState.atRest,
        machine: MachinePage.drawn,
      ),
    );

    testWidgets(
      "when C:, which WSL's disk grows on, has 9 GB left, "
      "then its foot says so in its own ground, with none of the machine's figures.",
      (tester) async {
        await showPhone(tester, backend);
        await tester.tap(find.text('Projects'));
        await settle(tester);

        await tellDisk(tester, backend, DiskState.low);
        await settle(tester);

        expect(
          (
            says: footWords(tester).join(' / '),
            painted: footPainted(tester),
            figures: figuresShow(tester),
          ),
          (
            says:
                "C: has 9 GB left / WSL's disk grows on it, and your agents stop once it's full",
            painted: false,
            figures: false,
          ),
        );
      },
    );
  });

  group('Given a phone behind Ruddr, with no pairing,', () {
    late FakeAndroidNotifications android;

    setUp(() {
      final messenger =
          TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      android = FakeAndroidNotifications(messenger);
    });

    tearDown(() => debugDefaultTargetPlatformOverride = null);

    test("when FCM brings the disk's call, of no chat, "
        'then the phone is notified in its two lines.', () async {
      await onPushBehind(const RemoteMessage(data: diskPush));

      expect(
        [
          for (final shown in android.shown.values)
            (shown['title'], shown['body']),
        ],
        [(diskPush['heading'], diskPush['title'])],
      );
    });

    test("when FCM brings the disk's call and then its gone, "
        'then no notification of it stands.', () async {
      await onPushBehind(const RemoteMessage(data: diskPush));
      await onPushBehind(
        const RemoteMessage(
          data: {'type': 'disk', 'callId': '-3', 'gone': '1'},
        ),
      );

      expect(android.shown, isEmpty);
    });
  });

  testWidgets(
    "Given the phone with Search open, its PC's disk taking no writes, "
    "when the disk's notification is tapped, "
    'then Home shows, its foot saying so.',
    (tester) async {
      final push = FakePush(first: 'token');
      final backend = FakeBackend(
        chats: ChatState.atRest,
        machine: MachinePage.drawn.copyWith(diskTrouble: DiskState.refuses),
      );
      await showPhone(
        tester,
        backend,
        overrides: [pushProvider.overrideWithValue(push)],
      );
      await showChat(tester, diskChat);

      push.tap(CallItem.fromData(diskPush)!);
      await settle(tester);

      expect(
        (chat: chatsInSight(), foot: footSaysInSight(diskRefusesWords)),
        (chat: 0, foot: 1),
      );
    },
  );

  testWidgets(
    "Given the phone with Search open over Projects, and 9 GB left on its PC's C:, "
    "when the disk's notification is tapped, "
    'then Projects shows, its foot saying so in its own ground.',
    (tester) async {
      final push = FakePush(first: 'token');
      final backend = FakeBackend(
        chats: ChatState.atRest,
        machine: MachinePage.drawn.copyWith(diskTrouble: DiskState.low),
      );
      await showPhone(
        tester,
        backend,
        overrides: [pushProvider.overrideWithValue(push)],
      );
      await tester.tap(find.text('Projects'));
      await settle(tester);
      await showChat(tester, diskChat);

      push.tap(CallItem.fromData(diskLowPush)!);
      await settle(tester);

      expect(
        (
          chat: chatsInSight(),
          foot: footSaysInSight('C: has 9 GB left'),
          painted: footPainted(tester),
        ),
        (chat: 0, foot: 1, painted: false),
      );
    },
  );
}
