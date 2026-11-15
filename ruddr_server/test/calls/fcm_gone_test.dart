import 'package:ruddr_server/src/calls/devices.dart';
import 'package:ruddr_server/src/calls/fcm_sender.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fake_fcm.dart';

/// A call's gone (S112): the push's data message with `gone: "1"`, at high
/// priority, to the devices its push reached, which a push names by their
/// ids. Against a local fake of FCM and of Google's token endpoint.
void main() {
  withServerpod('Telling a pushed call gone', (sessionBuilder, _) {
    late FakeFcm fake;
    late Devices devices;
    late String folder;

    setUp(() async {
      fake = await FakeFcm.start();
      devices = devicesOn(sessionBuilder.build);
      folder = await accountFolder();
    });

    group(
      'Given a service account of the project "ruddr-test" at mode 0600, and the phones "phone-1" and "phone-2" registered,',
      () {
        late FcmSender sender;
        late Map<String, int> ids;

        setUp(() async {
          await writeServiceAccount(
            '$folder/account.json',
            project: 'ruddr-test',
            mode: '600',
          );
          await devices.register(DevicePlatform.android, 'phone-1');
          await devices.register(DevicePlatform.android, 'phone-2');
          ids = {
            for (final device in await devices.all())
              device.fcmToken: device.id!,
          };
          sender = senderThrough(
            fake,
            devices: devices,
            accountPath: '$folder/account.json',
            log: [],
          );
        });

        test(
          'when a decision call on chat 12, decision 7, is pushed, '
          'then it gives both phones\' devices as reached.',
          () async {
            final reached = await sender.push((
              type: CallType.decision,
              chatId: 12,
              decisionId: 7,
              approvalId: null,
            ));

            expect(reached, unorderedEquals([ids['phone-1'], ids['phone-2']]));
          },
        );

        test(
          'when the gone of an approval call on chat 3, Allow? "a1", goes to "phone-1"\'s device alone, '
          'then "phone-1" alone gets one high-priority data message, with gone "1" beside the call\'s type and ids.',
          () async {
            await sender.gone(
              (
                type: CallType.approval,
                chatId: 3,
                decisionId: null,
                approvalId: 'a1',
              ),
              [ids['phone-1']!],
            );

            expect(
              [for (final send in fake.sent) send.message],
              [
                {
                  'token': 'phone-1',
                  'data': {
                    'type': 'approval',
                    'chatId': '3',
                    'approvalId': 'a1',
                    'gone': '1',
                  },
                  'android': {'priority': 'high'},
                },
              ],
            );
          },
        );
      },
    );

    group(
      'Given a service account at mode 0600, the phones "phone-gone" and "phone-kept" registered, and FCM calling "phone-gone" unregistered,',
      () {
        late FcmSender sender;
        late Map<String, int> ids;

        setUp(() async {
          await writeServiceAccount(
            '$folder/account.json',
            project: 'ruddr-test',
            mode: '600',
          );
          await devices.register(DevicePlatform.android, 'phone-gone');
          await devices.register(DevicePlatform.android, 'phone-kept');
          ids = {
            for (final device in await devices.all())
              device.fcmToken: device.id!,
          };
          fake.answer('phone-gone', [const FcmAnswer.unregistered()]);
          sender = senderThrough(
            fake,
            devices: devices,
            accountPath: '$folder/account.json',
            log: [],
          );
        });

        test(
          'when a call is pushed, '
          'then it gives "phone-kept"\'s device alone as reached.',
          () async {
            final reached = await sender.push((
              type: CallType.stopped,
              chatId: 4,
              decisionId: null,
              approvalId: null,
            ));

            expect(reached, [ids['phone-kept']]);
          },
        );

        test(
          'when a stopped call\'s gone goes to both devices, '
          'then "phone-gone"\'s device is forgotten, and "phone-kept"\'s stays.',
          () async {
            await sender.gone(
              (
                type: CallType.stopped,
                chatId: 4,
                decisionId: null,
                approvalId: null,
              ),
              [ids['phone-gone']!, ids['phone-kept']!],
            );

            expect(
              [for (final device in await devices.all()) device.fcmToken],
              ['phone-kept'],
            );
          },
        );
      },
    );

    group('Given no service account, and the phone "phone-1" registered,', () {
      late FcmSender sender;

      setUp(() async {
        await devices.register(DevicePlatform.android, 'phone-1');
        sender = senderThrough(
          fake,
          devices: devices,
          accountPath: '$folder/account.json',
          log: [],
        );
      });

      test(
        'when a call is pushed, '
        'then it gives no device as reached.',
        () async {
          final reached = await sender.push((
            type: CallType.finished,
            chatId: 5,
            decisionId: null,
            approvalId: null,
          ));

          expect(reached, isEmpty);
        },
      );
    });
  });
}
