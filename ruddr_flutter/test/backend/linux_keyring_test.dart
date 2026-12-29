import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/linux_keyring.dart';

import '../support/iroh.dart' show until;
import '../support/secret_service.dart';

/// A Linux desktop's keyring, asked over D-Bus (A542): what it keeps is read
/// and written with nothing held while it asks you for its password.
void main() {
  /// The failure of [ask]; none when it went through.
  Future<Object?> failureOf(Future<Object?> ask) =>
      ask.then<Object?>((_) => null, onError: (Object error) => error);

  group(
    'Given an open keyring that keeps "token-1" as the app before this one wrote it,',
    () {
      late SecretService desktop;
      late LinuxKeyring keyring;

      setUp(() async {
        desktop = await SecretService.start(
          locked: false,
          entries: {'ruddr.pairing.token': 'token-1'},
        );
        keyring = LinuxKeyring(session: desktop.session);
      });

      test('when the app reads its token, then it is "token-1".', () async {
        expect(await keyring.read(key: 'ruddr.pairing.token'), 'token-1');
      });

      test(
        'when the app keeps that you were told, then the keyring keeps both.',
        () async {
          await keyring.write(key: 'ruddr.pairing.told', value: '1');

          expect(desktop.kept, {
            'ruddr.pairing.token': 'token-1',
            'ruddr.pairing.told': '1',
          });
        },
      );

      test(
        'when the app forgets its token, then the keyring keeps it no more.',
        () async {
          await keyring.delete(key: 'ruddr.pairing.token');

          expect(desktop.kept, isEmpty);
        },
      );
    },
  );

  group(
    'Given a locked keyring that keeps "token-1", and the app reading its token, so that the keyring asks for its password,',
    () {
      late SecretService desktop;
      late LinuxKeyring keyring;
      late Future<String?> reading;
      late Future<Object?> failing;

      setUp(() async {
        desktop = await SecretService.start(
          locked: true,
          entries: {'ruddr.pairing.token': 'token-1'},
        );
        keyring = LinuxKeyring(session: desktop.session);
        reading = keyring.read(key: 'ruddr.pairing.token');
        failing = failureOf(reading);
        await until(
          () => keyring.asks.value && desktop.asked == 1,
          what: 'the keyring to ask',
        );
      });

      group('when you give it,', () {
        late String? read;

        setUp(() async {
          await desktop.answers();
          read = await reading;
        });

        test('then the app reads "token-1".', () {
          expect(read, 'token-1');
        });

        test('then the keyring asks no more.', () {
          expect(keyring.asks.value, isFalse);
        });
      });

      group('when you cancel it,', () {
        late Object? failure;

        setUp(() async {
          await desktop.cancels();
          failure = await failing;
        });

        test('then the app is told that the keyring stays closed.', () {
          expect(failure, isA<KeyringClosed>());
        });

        test('then the keyring asks no more.', () {
          expect(keyring.asks.value, isFalse);
        });
      });

      test(
        'when the keyring goes before you answer, then the app is told that it stays closed.',
        () async {
          await desktop.goes();

          expect(await failing, isA<KeyringClosed>());
        },
      );
    },
  );

  test(
    'Given a locked keyring that keeps "token-1", and turns its question down by itself the moment it is shown, '
    'when the app reads its token, '
    'then the app is told that it stays closed.',
    () async {
      final desktop = await SecretService.start(
        locked: true,
        entries: {'ruddr.pairing.token': 'token-1'},
      );
      desktop.turnsDown = true;

      final failure = await failureOf(
        LinuxKeyring(
          session: desktop.sessionSlowToName,
        ).read(key: 'ruddr.pairing.token').timeout(const Duration(seconds: 20)),
      );

      expect(failure, isA<KeyringClosed>());
    },
  );

  group('Given a locked keyring that keeps nothing of the app\'s,', () {
    late SecretService desktop;
    late LinuxKeyring keyring;

    setUp(() async {
      desktop = await SecretService.start(locked: true, entries: null);
      keyring = LinuxKeyring(session: desktop.session);
    });

    test(
      'when the app reads its token, then there is none, and nothing was asked of you.',
      () async {
        final read = await keyring.read(key: 'ruddr.pairing.token');

        expect((read, desktop.asked), (null, 0));
      },
    );

    test(
      'when the app keeps "token-1", and you give the password it asks for, then the keyring keeps it.',
      () async {
        final keeping = keyring.write(
          key: 'ruddr.pairing.token',
          value: 'token-1',
        );
        await until(() => desktop.asked == 1, what: 'the keyring to ask');
        await desktop.answers();
        await keeping;

        expect(desktop.kept, {'ruddr.pairing.token': 'token-1'});
      },
    );
  });

  test('Given a desktop with no keyring made yet, '
      'when the app keeps "token-1", and you give the new one its password, '
      'then it keeps it.', () async {
    final desktop = await SecretService.start(
      locked: false,
      entries: null,
      keyring: false,
    );
    final keeping = LinuxKeyring(
      session: desktop.session,
    ).write(key: 'ruddr.pairing.token', value: 'token-1');
    await until(() => desktop.asked == 1, what: 'the desktop to ask');
    await desktop.answers();
    await keeping;

    expect(desktop.kept, {'ruddr.pairing.token': 'token-1'});
  });

  test('Given a desktop with no Secret Service, '
      'when the app reads its token, '
      'then it is told that there is no keyring to open.', () async {
    final desktop = await SecretService.none();

    final failure = await failureOf(
      LinuxKeyring(session: desktop.session).read(key: 'ruddr.pairing.token'),
    );

    expect(failure, isA<KeyringClosed>());
  });
}
