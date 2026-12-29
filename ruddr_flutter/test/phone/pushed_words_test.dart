import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/push_note.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';
import 'package:ruddr_flutter/src/phone/push.dart';
import 'package:serverpod_client/serverpod_client.dart'
    show SerializationManager;

import '../support/android_notifications.dart';
import '../support/calls.dart';
import '../support/local_servers.dart';
import '../support/paired_runtime.dart';
import '../support/pc_tls.dart';

/// What a call's notification says on an Android phone with Ruddr behind
/// or gone (SPEC §24; A576): the words its push carries, its chat and its
/// kind over its title, which the server sealed there as the desktops'
/// notifications say them (S557), with nothing asked of the PC. Each push
/// goes through the handler FCM calls, sealed as Anywhere's relay sends it.
void main() {
  late TestDefaultBinaryMessenger messenger;
  late FakeAndroidNotifications android;

  setUp(() {
    messenger =
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    FlutterSecureStorage.setMockInitialValues({});
    android = FakeAndroidNotifications(messenger);
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  setUp(reachLoopback);

  /// What Android shows, each notification by its id and its words.
  List<(int, Object?, Object?)> showing() => [
    for (final MapEntry(key: (_, id), value: shown) in android.shown.entries)
      (id, shown['title'], shown['body']),
  ];

  group('Given an Android phone paired with Studio-PC, which is out of its reach,', () {
    late Outside outside;
    late NoteKeyPair noteKey;

    setUp(() async {
      outside = await Outside.stand(messenger);
      await KeychainTokens().writePaired('token-1', outside.studio);
      noteKey = await KeychainTokens().noteKey();
    });

    test(
      "when FCM brings Search's decision's push, its question naming chat 26 by its name, Sync, "
      'then Android shows "Search · Decision" over the question, @Sync in it.',
      () async {
        await onPushBehind(
          sealedPush({
            'type': 'decision',
            'callId': '42',
            'chatId': '2',
            'decisionId': '30',
            'heading': 'Search · Decision',
            'title': 'Which empty state ships first, as @Sync drew it?',
          }, noteKey),
        );

        expect(showing(), [
          (
            42,
            'Search · Decision',
            'Which empty state ships first, as @Sync drew it?',
          ),
        ]);
      },
    );

    test(
      "when FCM brings the push of Search's check, \"Log Claude in before Jan 5\" by the PC's clock, its login ending at 00:30 on Jan 6 by the phone's, "
      'then Android shows "Log Claude in before Jan 6" (S846).',
      () async {
        await onPushBehind(
          sealedPush({
            'type': 'decision',
            'callId': '44',
            'chatId': '2',
            'decisionId': '31',
            'heading': 'Search · Ready to check',
            'title': 'Log Claude in before Jan 5',
            'said': 'Jan 5',
            'saidAt': '${DateTime(2027, 1, 6, 0, 30).millisecondsSinceEpoch}',
          }, noteKey),
        );

        expect(showing(), [
          (44, 'Search · Ready to check', 'Log Claude in before Jan 6'),
        ]);
      },
    );

    test(
      "when FCM brings the push of Search's check, \"Log Claude in before Jan 5\" by the PC's clock, its login ending at 22:30 on Jan 5 by the phone's too, "
      'then Android shows the check as the PC says it (S846).',
      () async {
        await onPushBehind(
          sealedPush({
            'type': 'decision',
            'callId': '44',
            'chatId': '2',
            'decisionId': '31',
            'heading': 'Search · Ready to check',
            'title': 'Log Claude in before Jan 5',
            'said': 'Jan 5',
            'saidAt': '${DateTime(2027, 1, 5, 22, 30).millisecondsSinceEpoch}',
          }, noteKey),
        );

        expect(showing(), [
          (44, 'Search · Ready to check', 'Log Claude in before Jan 5'),
        ]);
      },
    );

    test(
      "when FCM brings Observações's check's push, accents in both its lines and emoji in its title, "
      'then Android shows "Observações · Ready to check" over the check as written.',
      () async {
        await onPushBehind(
          sealedPush({
            'type': 'decision',
            'callId': '41',
            'chatId': '4',
            'decisionId': '31',
            'heading': 'Observações · Ready to check',
            'title': 'A versão nova já está pronta? 🚢👩‍💻',
          }, noteKey),
        );

        expect(showing(), [
          (
            41,
            'Observações · Ready to check',
            'A versão nova já está pronta? 🚢👩‍💻',
          ),
        ]);
      },
    );

    test(
      "when FCM brings Cadernos's finished turn's push, "
      "then Android shows \"Cadernos · Finished\" over its reply's first line.",
      () async {
        await onPushBehind(
          sealedPush({
            'type': 'finished',
            'callId': '44',
            'chatId': '5',
            'heading': 'Cadernos · Finished',
            'title': 'Landed the notes view',
          }, noteKey),
        );

        expect(showing(), [
          (44, 'Cadernos · Finished', 'Landed the notes view'),
        ]);
      },
    );

    test("when FCM brings Retry fix's Allow?'s push, "
        'then Android shows "Retry fix · Allow?" over its command.', () async {
      await onPushBehind(
        sealedPush({
          'type': 'approval',
          'callId': '43',
          'chatId': '6',
          'approvalId': 'ask-1',
          'heading': 'Retry fix · Allow?',
          'title': 'git push origin main',
        }, noteKey),
      );

      expect(showing(), [(43, 'Retry fix · Allow?', 'git push origin main')]);
    });

    test("when FCM brings the push of Harbor's agent's stop, "
        'then Android shows "Harbor · Stopped" over its error.', () async {
      await onPushBehind(
        sealedPush({
          'type': 'stopped',
          'callId': '45',
          'chatId': '7',
          'heading': 'Harbor · Stopped',
          'title': 'API Error: 500',
        }, noteKey),
      );

      expect(showing(), [(45, 'Harbor · Stopped', 'API Error: 500')]);
    });

    test(
      "when FCM brings the pushes of two replies to your notes on Search's decision, calls 46 and 47, alike but for their rows, "
      'then Android shows both, each "Search · Reply" over the decision\'s question.',
      () async {
        await onPushBehind(
          sealedPush({
            'type': 'reply',
            'callId': '46',
            'chatId': '2',
            'decisionId': '30',
            'heading': 'Search · Reply',
            'title': 'Which empty state ships first?',
          }, noteKey),
        );
        await onPushBehind(
          sealedPush({
            'type': 'reply',
            'callId': '47',
            'chatId': '2',
            'decisionId': '30',
            'heading': 'Search · Reply',
            'title': 'Which empty state ships first?',
          }, noteKey),
        );

        expect(showing(), [
          (46, 'Search · Reply', 'Which empty state ships first?'),
          (47, 'Search · Reply', 'Which empty state ships first?'),
        ]);
      },
    );

    test("when FCM brings the push of Atlas's review, which has no title, "
        'then Android shows "Atlas · Review" alone.', () async {
      await onPushBehind(
        sealedPush({
          'type': 'review',
          'callId': '48',
          'chatId': '8',
          'heading': 'Atlas · Review',
        }, noteKey),
      );

      expect(showing(), [(48, 'Atlas · Review', null)]);
    });

    test("when FCM brings the push of Tide's inbox, which has no title, "
        'then Android shows "Tide · GitHub" alone.', () async {
      await onPushBehind(
        sealedPush({
          'type': 'github',
          'callId': '49',
          'chatId': '9',
          'heading': 'Tide · GitHub',
        }, noteKey),
      );

      expect(showing(), [(49, 'Tide · GitHub', null)]);
    });

    test(
      "when FCM brings Retry fix's Allow?'s push, its command cut to what a note holds, an ellipsis at its end, "
      'then Android shows it as cut, whole.',
      () async {
        final cut = '${'echo '.padRight(2100, 'x')}…';

        await onPushBehind(
          sealedPush({
            'type': 'approval',
            'callId': '43',
            'chatId': '6',
            'approvalId': 'ask-1',
            'heading': 'Retry fix · Allow?',
            'title': cut,
          }, noteKey),
        );

        expect(showing(), [(43, 'Retry fix · Allow?', cut)]);
      },
    );

    test(
      "when FCM brings Search's decision's push with no words and no call's row, as a server from before S557 sends it, "
      'then Android shows its kind alone, "Decision".',
      () async {
        await onPushBehind(
          sealedPush({
            'type': 'decision',
            'chatId': '2',
            'decisionId': '30',
          }, noteKey),
        );

        expect(
          [for (final (_, title, body) in showing()) (title, body)],
          [('Decision', null)],
        );
      },
    );

    test(
      "when FCM brings the pushes of Search's decision and Retry fix's Allow?, then the decision's gone, "
      "then Android shows the Allow?'s alone.",
      () async {
        await onPushBehind(
          sealedPush({
            'type': 'decision',
            'callId': '42',
            'chatId': '2',
            'decisionId': '30',
            'heading': 'Search · Decision',
            'title': 'Which empty state ships first?',
          }, noteKey),
        );
        await onPushBehind(
          sealedPush({
            'type': 'approval',
            'callId': '43',
            'chatId': '6',
            'approvalId': 'ask-1',
            'heading': 'Retry fix · Allow?',
            'title': 'git push origin main',
          }, noteKey),
        );
        await onPushBehind(
          sealedPush({
            'type': 'decision',
            'callId': '42',
            'chatId': '2',
            'decisionId': '30',
            'gone': '1',
          }, noteKey),
        );

        expect(showing(), [(43, 'Retry fix · Allow?', 'git push origin main')]);
      },
    );

    test(
      "when FCM brings Search's decision's gone, out of order, before its push, "
      'then Android shows the decision, as a gone takes down only what shows.',
      () async {
        await onPushBehind(
          sealedPush({
            'type': 'decision',
            'callId': '42',
            'chatId': '2',
            'decisionId': '30',
            'gone': '1',
          }, noteKey),
        );
        await onPushBehind(
          sealedPush({
            'type': 'decision',
            'callId': '42',
            'chatId': '2',
            'decisionId': '30',
            'heading': 'Search · Decision',
            'title': 'Which empty state ships first?',
          }, noteKey),
        );

        expect(showing(), [
          (42, 'Search · Decision', 'Which empty state ships first?'),
        ]);
      },
    );

    test(
      "when FCM brings Search's decision's push, "
      'then the handler looks for no PC: nothing reaches outside the phone.',
      () async {
        await onPushBehind(
          sealedPush({
            'type': 'decision',
            'callId': '42',
            'chatId': '2',
            'decisionId': '30',
            'heading': 'Search · Decision',
            'title': 'Which empty state ships first?',
          }, noteKey),
        );

        expect(outside.reached, Outside.nothing);
      },
    );
  });

  group(
    "Given an Android phone paired with Studio-PC, in its reach over https at 127.0.0.1, where Search's decision reads \"Which icon ships first?\" since,",
    () {
      late List<String> asked;

      setUp(() async {
        asked = [];
        final made = StreamController<MadeCall>(sync: true)
          ..stream.listen((call) => asked.add(call.path));
        addTearDown(made.close);
        final [port] = await freePorts(1);
        await fakeRuddr(
          port,
          secure: testPcSecurity(),
          made: made,
          calls: {
            '/calls/read': (_) => jsonDecode(
              SerializationManager.encode(
                wire.CallView(
                  id: 42,
                  type: wire.CallType.decision,
                  chatId: 2,
                  decisionId: 30,
                  at: CallsPage.at,
                  chatName: 'Search',
                  avatarSeed: 'search',
                  title: 'Which icon ships first?',
                ),
              ),
            ),
          },
        );
        await KeychainTokens().writePaired(
          'token-1',
          PairedPc(
            addresses: const ['127.0.0.1'],
            port: port,
            key: testPcKey,
            name: 'Studio-PC',
          ),
        );
      });

      group(
        "when FCM brings Search's decision's push, which reads \"Which empty state ships first?\",",
        () {
          setUp(
            () async => onPushBehind(
              sealedPush({
                'type': 'decision',
                'callId': '42',
                'chatId': '2',
                'decisionId': '30',
                'heading': 'Search · Decision',
                'title': 'Which empty state ships first?',
              }, await KeychainTokens().noteKey()),
            ),
          );

          test('then Android shows the words the push carries.', () {
            expect(showing(), [
              (42, 'Search · Decision', 'Which empty state ships first?'),
            ]);
          });

          test('then Studio-PC is asked for nothing.', () {
            expect(asked, isEmpty);
          });
        },
      );
    },
  );
}
