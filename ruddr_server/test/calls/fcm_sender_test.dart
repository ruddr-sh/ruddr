import 'package:ruddr_server/src/calls/devices.dart';
import 'package:ruddr_server/src/calls/fcm_sender.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fake_fcm.dart';

/// The push (S51; SPEC §24): a data message with no content, at high
/// priority, to each phone, through FCM's HTTP v1 API as the owner's service
/// account. Against a local fake of FCM and of Google's token endpoint.
void main() {
  withServerpod('Pushing a call', (sessionBuilder, _) {
    late FakeFcm fake;
    late Devices devices;
    late String folder;

    setUp(() async {
      fake = await FakeFcm.start();
      devices = devicesOn(sessionBuilder.build);
      folder = await accountFolder();
    });

    group(
      'Given a service account of the project "ruddr-test" at mode 0600, '
      'and the phones "phone-1" and "phone-2" registered,',
      () {
        late List<String> log;
        late FcmSender sender;

        setUp(() async {
          await writeServiceAccount(
            '$folder/account.json',
            project: 'ruddr-test',
            mode: '600',
          );
          await devices.register(DevicePlatform.android, 'phone-1');
          await devices.register(DevicePlatform.android, 'phone-2');
          log = [];
          sender = senderThrough(
            fake,
            devices: devices,
            accountPath: '$folder/account.json',
            log: log,
          );
        });

        group('when a decision call on chat 12, decision 7, is pushed,', () {
          setUp(() async {
            await sender.push((
              type: CallType.decision,
              chatId: 12,
              decisionId: 7,
              approvalId: null,
            ));
          });

          test(
            'then each phone gets one high-priority data message, '
            'with the call\'s type and ids as strings.',
            () {
              expect(
                [for (final send in fake.sent) send.message],
                unorderedEquals([
                  for (final token in ['phone-1', 'phone-2'])
                    {
                      'token': token,
                      'data': {
                        'type': 'decision',
                        'chatId': '12',
                        'decisionId': '7',
                      },
                      'android': {'priority': 'high'},
                    },
                ]),
              );
            },
          );

          test(
            'then each goes to "ruddr-test"\'s endpoint with Google\'s token.',
            () {
              expect(
                [
                  for (final send in fake.sent)
                    (send.project, send.authorization),
                ],
                [
                  ('ruddr-test', 'Bearer fake-access-token-1'),
                  ('ruddr-test', 'Bearer fake-access-token-1'),
                ],
              );
            },
          );

          test('then nothing is logged.', () {
            expect(log, isEmpty);
          });
        });

        group('when a pairing code is pushed to "phone-1" (S269),', () {
          late bool took;

          setUp(() async {
            final phone = (await devices.all()).firstWhere(
              (device) => device.fcmToken == 'phone-1',
            );
            took = await sender.pushPairing(phone, 'CODE-FOR-PHONE-1');
          });

          test(
            'then "phone-1" alone gets one high-priority data message of type pairing, with its code.',
            () {
              expect(
                [for (final send in fake.sent) send.message],
                [
                  {
                    'token': 'phone-1',
                    'data': {'type': 'pairing', 'code': 'CODE-FOR-PHONE-1'},
                    'android': {'priority': 'high'},
                  },
                ],
              );
            },
          );

          test('then it says FCM took it.', () {
            expect(took, isTrue);
          });

          test('then nothing is logged.', () {
            expect(log, isEmpty);
          });
        });

        test(
          'when FCM refuses a pairing code pushed to "phone-1" (S269), then the log names a pairing code, never the code.',
          () async {
            fake.answer('phone-1', [const FcmAnswer(400, body: '{}')]);
            final phone = (await devices.all()).firstWhere(
              (device) => device.fcmToken == 'phone-1',
            );

            await sender.pushPairing(phone, 'CODE-FOR-PHONE-1');

            expect(log, ['FCM refused a pairing code (400): {}']);
          },
        );

        test(
          'when an approval call on chat 3 is pushed after a stopped one on chat 4, '
          'then Google is asked for a token once.',
          () async {
            await sender.push((
              type: CallType.stopped,
              chatId: 4,
              decisionId: null,
              approvalId: null,
            ));
            await sender.push((
              type: CallType.approval,
              chatId: 3,
              decisionId: null,
              approvalId: 'approval-1',
            ));

            expect(fake.tokenRequests, 1);
          },
        );

        group(
          'when a call is pushed, '
          'the account becomes the project "ruddr-other"\'s, '
          'and a second call is pushed,',
          () {
            setUp(() async {
              await sender.push((
                type: CallType.stopped,
                chatId: 4,
                decisionId: null,
                approvalId: null,
              ));
              await writeServiceAccount(
                '$folder/account.json',
                project: 'ruddr-other',
                mode: '600',
              );
              await sender.push((
                type: CallType.finished,
                chatId: 5,
                decisionId: null,
                approvalId: null,
              ));
            });

            test(
              'then the second goes to "ruddr-other"\'s endpoint, '
              'with a second token from Google.',
              () {
                expect(
                  {
                    for (final send in fake.sent)
                      if ((send.message['data'] as Map)['type'] == 'finished')
                        (send.project, send.authorization),
                  },
                  {('ruddr-other', 'Bearer fake-access-token-2')},
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given no service account file, and the phone "phone-1" registered,',
      () {
        late List<String> log;
        late FcmSender sender;

        setUp(() async {
          await devices.register(DevicePlatform.android, 'phone-1');
          log = [];
          sender = senderThrough(
            fake,
            devices: devices,
            accountPath: '$folder/account.json',
            log: log,
          );
        });

        group('when two calls are pushed,', () {
          setUp(() async {
            await sender.push((
              type: CallType.decision,
              chatId: 12,
              decisionId: 7,
              approvalId: null,
            ));
            await sender.push((
              type: CallType.stopped,
              chatId: 4,
              decisionId: null,
              approvalId: null,
            ));
          });

          test('then neither Google nor FCM is asked.', () {
            expect((fake.tokenRequests, fake.sent.length), (0, 0));
          });

          test('then the log says once that there is no account.', () {
            expect(log, [
              'no FCM service account at $folder/account.json: no push',
            ]);
          });
        });

        group(
          'when a call is pushed, '
          'the account is put there at mode 0600, '
          'and a second call is pushed,',
          () {
            setUp(() async {
              await sender.push((
                type: CallType.decision,
                chatId: 12,
                decisionId: 7,
                approvalId: null,
              ));
              await writeServiceAccount(
                '$folder/account.json',
                project: 'ruddr-test',
                mode: '600',
              );
              await sender.push((
                type: CallType.stopped,
                chatId: 4,
                decisionId: null,
                approvalId: null,
              ));
            });

            test('then only the second reaches the phone.', () {
              expect(
                [for (final send in fake.sent) send.message['data']],
                [
                  {'type': 'stopped', 'chatId': '4'},
                ],
              );
            });
          },
        );
      },
    );

    group(
      'Given a service account at mode 0644, '
      'and the phone "phone-1" registered,',
      () {
        late List<String> log;

        setUp(() async {
          await writeServiceAccount(
            '$folder/account.json',
            project: 'ruddr-test',
            mode: '644',
          );
          await devices.register(DevicePlatform.android, 'phone-1');
          log = [];
        });

        group('when two calls are pushed,', () {
          setUp(() async {
            final sender = senderThrough(
              fake,
              devices: devices,
              accountPath: '$folder/account.json',
              log: log,
            );
            await sender.push((
              type: CallType.decision,
              chatId: 12,
              decisionId: 7,
              approvalId: null,
            ));
            await sender.push((
              type: CallType.stopped,
              chatId: 4,
              decisionId: null,
              approvalId: null,
            ));
          });

          test('then neither Google nor FCM is asked.', () {
            expect((fake.tokenRequests, fake.sent.length), (0, 0));
          });

          test('then the log says once that others can read it.', () {
            expect(log, [
              '$folder/account.json can be read by others (mode 644), '
                  'not 0600: no push',
            ]);
          });
        });
      },
    );

    group(
      'Given a service account at mode 0600, '
      'the phones "phone-gone" and "phone-kept" registered, '
      'and FCM calling "phone-gone" unregistered,',
      () {
        late List<String> log;
        late FcmSender sender;

        setUp(() async {
          await writeServiceAccount(
            '$folder/account.json',
            project: 'ruddr-test',
            mode: '600',
          );
          await devices.register(DevicePlatform.android, 'phone-gone');
          await devices.register(DevicePlatform.android, 'phone-kept');
          fake.answer('phone-gone', [const FcmAnswer.unregistered()]);
          log = [];
          sender = senderThrough(
            fake,
            devices: devices,
            accountPath: '$folder/account.json',
            log: log,
          );
        });

        group('when a call is pushed,', () {
          late List<String> kept;

          setUp(() async {
            await sender.push((
              type: CallType.decision,
              chatId: 12,
              decisionId: 7,
              approvalId: null,
            ));
            kept = [for (final device in await devices.all()) device.fcmToken];
          });

          test(
            'then "phone-gone"\'s device is forgotten, and "phone-kept"\'s stays.',
            () {
              expect(kept, ['phone-kept']);
            },
          );

          test('then the log says a device was forgotten.', () {
            expect(log, [
              'FCM no longer knows a device\'s token: it is forgotten',
            ]);
          });
        });
      },
    );

    group(
      'Given a service account at mode 0600, '
      'the phone "phone-1" registered, '
      'and FCM answering 503 once to it, with Retry-After 0,',
      () {
        late List<String> log;
        late FcmSender sender;

        setUp(() async {
          await writeServiceAccount(
            '$folder/account.json',
            project: 'ruddr-test',
            mode: '600',
          );
          await devices.register(DevicePlatform.android, 'phone-1');
          fake.answer('phone-1', [const FcmAnswer(503, retryAfter: '0')]);
          log = [];
          sender = senderThrough(
            fake,
            devices: devices,
            accountPath: '$folder/account.json',
            log: log,
            backoff: (_) => const Duration(hours: 1),
          );
        });

        group('when a call is pushed,', () {
          setUp(() async {
            await sender.push((
              type: CallType.decision,
              chatId: 12,
              decisionId: 7,
              approvalId: null,
            ));
          });

          test('then FCM gets it twice, at once rather than in an hour.', () {
            expect(fake.sentTo('phone-1'), hasLength(2));
          });

          test('then nothing is logged.', () {
            expect(log, isEmpty);
          });
        });
      },
    );

    group(
      'Given a service account at mode 0600, '
      'the phone "phone-1" registered, '
      'and FCM answering 503 to it four times,',
      () {
        late List<String> log;
        late FcmSender sender;

        setUp(() async {
          await writeServiceAccount(
            '$folder/account.json',
            project: 'ruddr-test',
            mode: '600',
          );
          await devices.register(DevicePlatform.android, 'phone-1');
          fake.answer('phone-1', [
            for (var i = 0; i < 4; i++)
              const FcmAnswer(503, body: '{"error":{"code":503}}'),
          ]);
          log = [];
          sender = senderThrough(
            fake,
            devices: devices,
            accountPath: '$folder/account.json',
            log: log,
          );
        });

        group('when a call is pushed,', () {
          late List<String> kept;

          setUp(() async {
            await sender.push((
              type: CallType.decision,
              chatId: 12,
              decisionId: 7,
              approvalId: null,
            ));
            kept = [for (final device in await devices.all()) device.fcmToken];
          });

          test('then FCM gets it four times, once and three retries.', () {
            expect(fake.sentTo('phone-1'), hasLength(4));
          });

          test('then the log says FCM refused it.', () {
            expect(log, [
              'FCM refused a decision call (503): {"error":{"code":503}}',
            ]);
          });

          test('then the phone\'s device stays.', () {
            expect(kept, ['phone-1']);
          });
        });
      },
    );

    group(
      'Given a service account at mode 0600, '
      'the phone "phone-1" registered, '
      'and FCM answering 400 to it,',
      () {
        late List<String> log;
        late FcmSender sender;

        setUp(() async {
          await writeServiceAccount(
            '$folder/account.json',
            project: 'ruddr-test',
            mode: '600',
          );
          await devices.register(DevicePlatform.android, 'phone-1');
          fake.answer('phone-1', [
            const FcmAnswer(400, body: '{"error":{"code":400}}'),
          ]);
          log = [];
          sender = senderThrough(
            fake,
            devices: devices,
            accountPath: '$folder/account.json',
            log: log,
          );
        });

        group('when a call is pushed,', () {
          late List<String> kept;

          setUp(() async {
            await sender.push((
              type: CallType.decision,
              chatId: 12,
              decisionId: 7,
              approvalId: null,
            ));
            kept = [for (final device in await devices.all()) device.fcmToken];
          });

          test('then FCM gets it once.', () {
            expect(fake.sentTo('phone-1'), hasLength(1));
          });

          test('then the log says FCM refused it.', () {
            expect(log, [
              'FCM refused a decision call (400): {"error":{"code":400}}',
            ]);
          });

          test('then the phone\'s device stays.', () {
            expect(kept, ['phone-1']);
          });
        });
      },
    );
  });
}
