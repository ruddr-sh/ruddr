import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fake_fcm.dart';

/// The phone app's `devices.register` (S51; SPEC §11, §12): the push
/// targets, one `device` row per FCM token.
void main() {
  withServerpod('Registering a phone', (sessionBuilder, endpoints) {
    setUp(() {
      RuddrServices.devices = devicesOn(sessionBuilder.build);
      addTearDown(() => RuddrServices.devices = null);
    });

    group('Given no device registered,', () {
      group('when a phone registers the token "phone-1" on Android,', () {
        late List<Device> devices;

        setUp(() async {
          await endpoints.devices.register(
            sessionBuilder,
            DevicePlatform.android,
            'phone-1',
          );
          devices = await Device.db.find(sessionBuilder.build());
        });

        test('then one device holds "phone-1", on Android.', () {
          expect(
            [for (final device in devices) (device.fcmToken, device.platform)],
            [('phone-1', DevicePlatform.android)],
          );
        });
      });

      group('when a phone registers a blank token,', () {
        late Object? failure;
        late List<Device> devices;

        setUp(() async {
          failure = await endpoints.devices
              .register(sessionBuilder, DevicePlatform.android, '  ')
              .then<Object?>((_) => null, onError: (Object error) => error);
          devices = await Device.db.find(sessionBuilder.build());
        });

        test('then it fails as invalid.', () {
          expect(
            failure,
            isA<AgentException>().having(
              (e) => e.kind,
              'kind',
              AgentErrorKind.invalid,
            ),
          );
        });

        test('then no device is kept.', () {
          expect(devices, isEmpty);
        });
      });
    });

    group(
      'Given the token "phone-1" registered on Windows on 2026-01-01,',
      () {
        final registeredBefore = DateTime.utc(2026, 1, 1);

        setUp(() async {
          await Device.db.insertRow(
            sessionBuilder.build(),
            Device(
              platform: DevicePlatform.windows,
              fcmToken: 'phone-1',
              registeredAt: registeredBefore,
            ),
          );
        });

        group('when a phone registers "phone-1" again, on Android,', () {
          late List<Device> devices;

          setUp(() async {
            await endpoints.devices.register(
              sessionBuilder,
              DevicePlatform.android,
              'phone-1',
            );
            devices = await Device.db.find(sessionBuilder.build());
          });

          test('then one device holds "phone-1", now on Android.', () {
            expect(
              [
                for (final device in devices)
                  (device.fcmToken, device.platform),
              ],
              [('phone-1', DevicePlatform.android)],
            );
          });

          test('then its registration is the new one.', () {
            expect(
              devices.single.registeredAt.isAfter(registeredBefore),
              isTrue,
            );
          });
        });
      },
    );
  });
}
